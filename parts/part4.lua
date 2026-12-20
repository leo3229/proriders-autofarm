
		if CONFIG.AutoMount then
			setStatus("Suche Roller …", "info")
			setMode("Lenkung: –")
			tryAutoMount(now)
		else
			setStatus("Warte auf Roller (Handy → Garage → Spawn)", "info")
			setMode("Lenkung: –")
		end
		return
	end

	if not rideSession then
		local _, startYaw = readMotion(ride)
		rideSession = true
		activeSeat = ride.seat
		pausedStuck = false
		reverseUntil = 0
		stuckTimer = 0
		unstickCount = 0
		skipStreak = 0
		boxedStreak = 0
		goodMovingTime = 0
		lastTurnSign = 0
		steerMode = if steerOverride == "auto" then "unknown" else steerOverride
		goalYaw = startYaw
		desiredYaw = startYaw
		camYaw = startYaw
		probe.active = false
		lastScanAt = 0
		buildScanFilter(ride)
		-- A preset route starts where the scooter currently is and faces.
		if routeFollow and #routes[activeRouteIndex].points < 2 then
			routeAnchor = { pos = ride.root.Position, yaw = startYaw }
			waypointIndex = 1
			rebuildActiveWaypoints()
		end
		resetProbe(now, startYaw)
		notify("Roller gefunden", "Auto Farm fährt los – Lenkmodus wird getestet.")
	end

	if pausedStuck then
		releaseMovementKeys()
		setStatus("Festgefahren – bitte Roller neu setzen", "error")
		return
	end

	local speed, travelYaw = readMotion(ride)

	-- Reverse phase after getting stuck.
	if reverseUntil > 0 then
		if now < reverseUntil then
			setKey(CONFIG.BrakeKey, true)
			driveThrottle = -1
			driveSteer = 0
			setStatus("Festgefahren – setze zurück", "warn")
			return
		end
		reverseUntil = 0
		setKey(CONFIG.BrakeKey, false)
		stuckTimer = 0
		goalYaw = pickEscapeYaw(ride, travelYaw)
		if routeFollow and #activeWaypoints > 0 then
			local wp = activeWaypoints[waypointIndex]
			if wp then
				local flatToWp = Vector3.new(wp.X - ride.root.Position.X, 0, wp.Z - ride.root.Position.Z)
				if flatToWp.Magnitude > 1 then
					goalYaw = yawFromDir(flatToWp)
				end
			end
		end
		desiredYaw = travelYaw
		resetProbe(now, travelYaw)
		lastScanAt = 0
	end

	if steerMode == "unknown" and not probe.active then
		resetProbe(now, travelYaw)
	end
	updateProbe(speed, travelYaw, now)

	-- Keep the preset route anchored near the rider; re-anchor when far away.
	if routeFollow and #routes[activeRouteIndex].points < 2 then
		if not routeAnchor then
			routeAnchor = { pos = ride.root.Position, yaw = travelYaw }
			waypointIndex = 1
			rebuildActiveWaypoints()
		elseif Vector3.new(ride.root.Position.X - routeAnchor.pos.X, 0, ride.root.Position.Z - routeAnchor.pos.Z).Magnitude > 420 then
			routeAnchor = { pos = ride.root.Position, yaw = travelYaw }
			waypointIndex = 1
			rebuildActiveWaypoints()
		end
	elseif #routes[activeRouteIndex].points >= 2 and #activeWaypoints ~= #routes[activeRouteIndex].points then
		rebuildActiveWaypoints()
	end

	-- Pick the heading for this tick.
	local routeTarget = nil
	if routeFollow and #activeWaypoints > 0 then
		if waypointIndex > #activeWaypoints then
			waypointIndex = 1
		end
		routeTarget = activeWaypoints[waypointIndex]
		local flatToTarget = Vector3.new(routeTarget.X - ride.root.Position.X, 0, routeTarget.Z - ride.root.Position.Z)
		local targetDist = flatToTarget.Magnitude
		if targetDist <= CONFIG.WaypointRadius then
			advanceWaypoint()
			routeTarget = activeWaypoints[waypointIndex]
			flatToTarget = Vector3.new(routeTarget.X - ride.root.Position.X, 0, routeTarget.Z - ride.root.Position.Z)
			targetDist = flatToTarget.Magnitude
		end
		if targetDist > 0.5 then
			goalYaw = yawFromDir(flatToTarget)
		end
		if targetDist < waypointBestDist - 0.5 then
			waypointBestDist = targetDist
			waypointStallTime = 0
		else
			waypointStallTime += dt
			if waypointStallTime >= CONFIG.WaypointTimeout then
				advanceWaypoint()
			end
		end
	else
		-- No route active: gentle wander so long straights do not end at the next wall every time.
		goalYaw = wrapAngle(goalYaw + CONFIG.WanderDirection * math.rad(CONFIG.WanderDrift) * dt)
	end

	-- Look ahead and steer around obstacles.
	if now - lastScanAt >= CONFIG.ScanInterval then
		lastScanAt = now
		local scanYaw = if speed > 4 then travelYaw else goalYaw
		local origin = ride.root.Position + Vector3.new(0, CONFIG.ScanLift, 0)
		local forwardClear = clearance(origin, scanYaw)

		if forwardClear < CONFIG.ObstacleDistance then
			local bestOffset = 0
			local bestClearance = forwardClear
			local bestScore = forwardClear
			for _, offset in ipairs(SCAN_OFFSETS) do
				local clear = clearance(origin, scanYaw + math.rad(offset))
				local score = clear - math.abs(offset) * CONFIG.AnglePenalty
				if lastTurnSign ~= 0 and offset * lastTurnSign > 0 then
					score += 3 -- hysteresis: keep turning to the same side
				end
				if score > bestScore then
					bestScore = score
					bestOffset = offset
					bestClearance = clear
				end
			end

			if bestClearance < CONFIG.BoxedInDistance then
				boxedStreak += 1
				startReverse(now)
				if boxedStreak >= 2 and routeFollow and #activeWaypoints > 1 then
					advanceWaypoint()
					boxedStreak = 0
					setStatus("Eingeklemmt – nächster Wegpunkt", "warn")
				else
					setStatus("Eingeklemmt – setze zurück", "warn")
				end
				return
			end

			if bestOffset ~= 0 then
				goalYaw = wrapAngle(scanYaw + math.rad(bestOffset))
				lastTurnSign = signOf(bestOffset)
			end
		end
	end

	-- Smooth the heading actually used for steering and camera.
	local maxYawStep = math.rad(CONFIG.TurnSpeed) * dt
	local yawDiff = wrapAngle(goalYaw - desiredYaw)
	desiredYaw = wrapAngle(desiredYaw + math.clamp(yawDiff, -maxYawStep, maxYawStep))

	-- Throttle.
	setKey(CONFIG.ThrottleKey, true)
	setKey(CONFIG.BrakeKey, false)

	-- A/D steering only when the camera probe showed the scooter ignores the camera.
	driveThrottle = 1
	driveSteer = 0
	if steerMode == "keys" then
		local errorYaw = wrapAngle(desiredYaw - travelYaw)
		if errorYaw > math.rad(CONFIG.KeySteerDeadzone) then
			setKey(CONFIG.LeftKey, true)
			setKey(CONFIG.RightKey, false)
			driveSteer = -1
		elseif errorYaw < -math.rad(CONFIG.KeySteerDeadzone) then
			setKey(CONFIG.LeftKey, false)
			setKey(CONFIG.RightKey, true)
			driveSteer = 1
		else
			setKey(CONFIG.LeftKey, false)
			setKey(CONFIG.RightKey, false)
		end
	else
		setKey(CONFIG.LeftKey, false)
		setKey(CONFIG.RightKey, false)
	end

	-- Stuck detection and recovery.
	if speed < CONFIG.StuckSpeed then
		stuckTimer += dt
		goodMovingTime = 0
	else
		goodMovingTime += dt
		if goodMovingTime > 2 then
			unstickCount = 0
			skipStreak = 0
			boxedStreak = 0
		end
		stuckTimer = math.max(0, stuckTimer - dt * 2)
	end

	if stuckTimer >= CONFIG.StuckTime then
		unstickCount += 1
		if steerMode == "unknown" then
			-- Camera steering never showed up before the first stall: try A/D.
			steerMode = "keys"
		end
		if routeFollow and #activeWaypoints > 1 and unstickCount == 2 and skipStreak < 3 then
			-- Stuck twice on the way to this waypoint: try the next one first.
			skipStreak += 1
			advanceWaypoint()
			unstickCount = 0
			startReverse(now)
			setStatus("Festgefahren – nächster Wegpunkt", "warn")
			return
		end
		if unstickCount > CONFIG.MaxUnstickFails then
			pausedStuck = true
			releaseMovementKeys()
			setStatus("Festgefahren – bitte Roller neu setzen", "error")
			notify("Festgefahren", "Der Roller steckt fest. Setz ihn neu oder drücke im Farm-Tab 'Fahrt neu starten'.")
			return
		end
		startReverse(now)
		setStatus("Festgefahren – setze zurück", "warn")
		return
	end

	local modeTextValue = "wird geprüft"
	if steerMode == "camera" then
		modeTextValue = "Kamera"
	elseif steerMode == "keys" then
		modeTextValue = "A/D"
	end
	setMode("Lenkung: " .. modeTextValue .. "   Tempo: " .. string.format("%.0f", speed) .. " stud/s")
	if routeFollow and routeTarget then
		setStatus(string.format("Fahre · %s · Wegpunkt %d/%d", currentRouteName(), waypointIndex, #activeWaypoints), "ok")
	else
		setStatus("Fahre (frei)", "ok")
	end
end

-- Camera follow ----------------------------------------------------------------

local RENDER_NAME = "ProRidersAutoFarmCamera"

local function onRenderStep(dt)
	if not farmOn or pausedStuck or scriptStopped or recording then
		return
	end
	local ride = getRide()
	if not ride then
		return
	end
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end

	local maxCamStep = math.rad(CONFIG.CameraTurnSpeed) * dt
	local camDiff = wrapAngle(desiredYaw - camYaw)
	camYaw = wrapAngle(camYaw + math.clamp(camDiff, -maxCamStep, maxCamStep))

	local dir = dirFromYaw(camYaw)
	local focus = ride.root.Position + Vector3.new(0, 1.5, 0)
	local camPos = focus - dir * CONFIG.CameraDistance + Vector3.new(0, CONFIG.CameraHeight, 0)
	local pitch = math.rad(CONFIG.CameraPitch)
	local lookDir = dir * math.cos(pitch) + Vector3.new(0, math.sin(pitch), 0)
	cam.CFrame = CFrame.lookAt(camPos, camPos + lookDir)

	if CONFIG.DirectSeatDrive then
		writeSeatDrive(ride.seat, driveThrottle, driveSteer)
	end
end

RunService:BindToRenderStep(RENDER_NAME, Enum.RenderPriority.Camera.Value + 1, onRenderStep)

-- Toggle, Status, Konto ---------------------------------------------------------

applyFarmState = function(state)
	state = state and true or false
	if farmOn == state then
		return
	end
	farmOn = state
	rideSession = false
	pausedStuck = false
	reverseUntil = 0
	stuckTimer = 0
	unstickCount = 0
	skipStreak = 0
	boxedStreak = 0
	goodMovingTime = 0
	steerMode = "unknown"
	probe.active = false
	waypointStallTime = 0
	waypointBestDist = math.huge
	releaseMovementKeys()
	activeSeat = nil

	if farmOn then
		setStatus("Auto Farm an", "ok")
		notify("ProRiders Auto Farm", "Auto Farm ist an.")
	else
		setStatus("Aus", "info")
		setMode("Lenkung: –")
		notify("ProRiders Auto Farm", "Auto Farm ist aus.")
	end
end

restartRide = function()
	releaseMovementKeys()
	activeSeat = nil
	rideSession = false
	pausedStuck = false
	reverseUntil = 0
	stuckTimer = 0
	unstickCount = 0
	skipStreak = 0
	boxedStreak = 0
	goodMovingTime = 0
	waypointStallTime = 0
	waypointBestDist = math.huge
	probe.active = false
	steerMode = "unknown"
	setStatus("Fahrt neu gestartet", "info")
end

local function refreshMoney(now)
	if moneyValue and moneyValue.Parent then
		moneyText = tostring(moneyValue.Value)
		return
	end
	if now < lastMoneyRefresh then
		return
	end
	lastMoneyRefresh = now + 2
	moneyValue = nil
	moneyText = "–"

	local containers = { localPlayer }
	local leaderstats = localPlayer:FindFirstChild("leaderstats")
	if leaderstats then
		table.insert(containers, 1, leaderstats)
	end
	local patterns = { "cash", "money", "geld", "dollar", "balance", "coins", "wallet", "bank" }

	for _, container in ipairs(containers) do
		for _, child in ipairs(container:GetChildren()) do
			if child:IsA("ValueBase") then
				local name = string.lower(child.Name)
				for _, pattern in ipairs(patterns) do
					if string.find(name, pattern, 1, true) then
						moneyValue = child
						moneyText = tostring(child.Value)
						return
					end
				end
			end
		end
	end
end

toggleFarm = function()
	if scriptStopped then
		return
	end
	local target = not farmOn
	pcall(function()
		if FarmToggle and type(FarmToggle.Set) == "function" then
			FarmToggle:Set(target)
		end
	end)
	applyFarmState(target)
end

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed or scriptStopped then
		return
	end
	if input.KeyCode == CONFIG.ToggleKey then
		toggleFarm()
	end
end)

local function visibleButtonList()
	local list = {}
	local seen = {}
	local roots = {}
	local playerGui = localPlayer:FindFirstChild("PlayerGui")
	if playerGui then
		table.insert(roots, playerGui)
	end
	if guiParent and guiParent ~= playerGui then
		table.insert(roots, guiParent)
	end
	for _, root in ipairs(roots) do
		local ok, descendants = pcall(function()
			return root:GetDescendants()
		end)
		if ok then
			for _, descendant in ipairs(descendants) do
				if #list >= 8 then
					break
				end
				if descendant:IsA("GuiButton") and not isOwnInterface(descendant) and isButtonVisible(descendant) then
					local label = tostring(descendant.Name)
					if descendant:IsA("TextButton") then
						local text = tostring(descendant.Text)
						if text ~= "" and string.lower(text) ~= string.lower(label) then
							label = label .. " \"" .. text .. "\""
						end
					end
					if not seen[label] then
						seen[label] = true
						table.insert(list, label)
					end
				end
			end
		end
	end
	return list
end

local function buildDiagnostics()
	local lines = {}
	table.insert(lines, "Status: " .. statusText)
	table.insert(lines, "Hinweis: " .. tostring(mountNote))
	table.insert(lines, "Route: " .. routeStatusText())

	local character = localPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		local seat = humanoid.SeatPart
		table.insert(
			lines,
			"Sitzt: "
				.. (humanoid.Sit and "ja" or "nein")
				.. " · Sitz: "
				.. (seat and (seat.ClassName .. " \"" .. seat.Name .. "\"") or "keins")
		)
	else
		table.insert(lines, "Sitzt: kein Charakter")
	end
	table.insert(
		lines,
		string.format(
			"Gefunden: %d Sitze · %d Roller-Modelle · %d Prompts · Tasten: %s",
			#cachedSeats,
			#cachedScooters,
			#cachedPrompts,
			canInput and "ok" or "nicht verfügbar"
		)
	)

	local sortedPrompts = {}
	for _, entry in ipairs(cachedPrompts) do
		table.insert(sortedPrompts, entry)
	end
	table.sort(sortedPrompts, function(a, b)
		return (a.dist or 0) < (b.dist or 0)
	end)
	for index = 1, math.min(3, #sortedPrompts) do
		local entry = sortedPrompts[index]
		local info = entry.prompt
		local action = tostring(info.ActionText or "")
		local object = tostring(info.ObjectText or "")
		local label = action
		if object ~= "" then
			label = label .. " / " .. object
		end
		if label == "" or label == " / " then
			label = "<ohne Text>"
		end
		table.insert(lines, string.format("Prompt %d: %s (%d studs)", index, string.sub(label, 1, 34), math.floor(entry.dist or 0)))
	end

	local buttons = visibleButtonList()
	if #buttons > 0 then
		table.insert(lines, "Buttons: " .. string.sub(table.concat(buttons, " | "), 1, 220))
	else
		table.insert(lines, "Buttons: keine sichtbaren gefunden")
	end
	return table.concat(lines, "\n")
end

local lastStatusShown = nil
local lastDriveShown = nil
local lastErrorNotified = nil
local lastDiagShown = nil
local lastDiagAt = 0
local lastRouteShown = nil

task.spawn(function()
	while not scriptStopped do
		task.wait(0.2)
		local now = os.clock()
		refreshMoney(now)

		if lineDirty then
			pcall(rebuildRouteLine)
		end

		local routeContent = routeStatusText()
		if routeContent ~= lastRouteShown then
			lastRouteShown = routeContent
			pcall(function()
				RouteInfo:SetDesc(routeContent)
			end)
		end

		if now - lastDiagAt >= 0.6 then
			lastDiagAt = now
			local ok, content = pcall(buildDiagnostics)
			if ok and content ~= lastDiagShown then
				lastDiagShown = content
				pcall(function()
					DiagParagraph:SetDesc(content)
				end)
			end
		end

		if statusText ~= lastStatusShown then
			lastStatusShown = statusText
			pcall(function()
				StatusParagraph:SetDesc(statusText)
			end)
		end
		local driveContent = modeText .. "\nKonto: " .. moneyText
		if driveContent ~= lastDriveShown then
			lastDriveShown = driveContent
			pcall(function()
				DriveParagraph:SetDesc(driveContent)
			end)
		end

		if statusKind == "error" and statusText ~= lastErrorNotified then
			lastErrorNotified = statusText
			notify("ProRiders Auto Farm", statusText)
		elseif statusKind ~= "error" then
			lastErrorNotified = nil
		end
	end
end)

task.spawn(function()
	local last = os.clock()
	while not scriptStopped do
		task.wait(0.05)
		local now = os.clock()
		local dt = now - last
		last = now
		local ok, err = xpcall(function()
			tick(dt, now)
		end, debug.traceback)
		if not ok then
			local message = tostring(err)
			if #message > 160 then
				message = string.sub(message, 1, 160) .. " …"
			end
			setStatus("Fehler: " .. message, "error")
			releaseMovementKeys()
			task.wait(1)
		end
	end
end)

stopScript = function()
	if scriptStopped then
		return
	end
	scriptStopped = true
	farmOn = false
	recording = false
	releaseMovementKeys()
	pcall(function()
		RunService:UnbindFromRenderStep(RENDER_NAME)
	end)
	pcall(function()
		if routeFolder then
			routeFolder:Destroy()
			routeFolder = nil
		end
	end)
	pcall(function()
		Window:Destroy()
	end)
end

executorEnv.ProRidersAutoFarmStop = stopScript

setStatus("Suche Roller …", "info")
