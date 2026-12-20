	if pausedStuck then
		releaseMovementKeys()
		setStatus("Festgefahren – bitte Roller neu setzen", "error")
		return
	end

	local speed, travelYaw = readMotion(ride)

	-- Reverse phase after getting stuck.
	if reverseUntil > 0 then
		if now < reverseUntil then
			setKey(CONFIG.ThrottleKey, false)
			setKey(CONFIG.BrakeKey, true)
			setKey(CONFIG.LeftKey, false)
			setKey(CONFIG.RightKey, false)
			driveThrottle = -1
			driveSteer = 0
			setStatus("Festgefahren – setze zurück", "warn")
			return
		end
		reverseUntil = 0
		setKey(CONFIG.BrakeKey, false)
		stuckTimer = 0
		lastChosenYaw = travelYaw
		lastChosenOffset = 0
		desiredYaw = travelYaw
		resetProbe(now, travelYaw)
		lastScanAt = 0
	end

	if steerMode == "unknown" and not probe.active then
		resetProbe(now, travelYaw)
	end
	updateProbe(speed, travelYaw, now)

	-- Keep the preset route anchored near the rider; re-anchor when far away.
	if routeFollow and not usingStoredRoute() then
		if not routeAnchor then
			setRouteAnchor(ride.root.Position, travelYaw)
		elseif flatDistance(ride.root.Position, routeAnchor.pos) > 420 then
			setRouteAnchor(ride.root.Position, travelYaw)
		end
		-- The route is still being built from the map: wait instead of driving blind.
		if #activeWaypoints == 0 and routeAnchor then
			releaseMovementKeys()
			if not routeGenActive and generatedRoute == nil and now >= routeGenRetryAt then
				startRouteGeneration()
			end
			if routeGenActive then
				setStatus("Erzeuge Route aus der Map …", "info")
			else
				setStatus("Suche freie Route – warte auf Position …", "warn")
			end
			setMode("Lenkung: –   Route wird berechnet")
			return
		end
	elseif usingStoredRoute() then
		local route = routes[activeRouteIndex]
		local expected = if #route.points >= 2 then #route.points else #route.learned
		if #activeWaypoints ~= expected then
			rebuildActiveWaypoints()
		end
	end

	-- Pick the point to drive toward: pathfinder point, route stop, or straight ahead.
	local routeTarget = nil
	local seekYaw = travelYaw
	local origin = ride.root.Position
	if routeFollow then
		routeTarget = updateNavigation(now, dt, ride)
		if routeTarget then
			local flatToSeek = Vector3.new(routeTarget.X - origin.X, 0, routeTarget.Z - origin.Z)
			if flatToSeek.Magnitude > 0.5 then
				seekYaw = yawFromDir(flatToSeek)
			end
		end
		recordLearnedPoint(origin)
	end

	-- Corridor scan: pick the freest direction near seekYaw.
	if now - lastScanAt >= CONFIG.ScanInterval then
		lastScanAt = now
		local chosenYaw, chosenClear, chosenOffset = scanCorridors(origin, seekYaw, speed < 3)
		if chosenClear < CONFIG.BoxedInDistance then
			boxedStreak += 1
			startReverse(now)
			if boxedStreak >= 2 and routeFollow and #activeWaypoints > 1 then
				skipWaypoint()
				boxedStreak = 0
				setStatus("Eingeklemmt – nächster Wegpunkt", "warn")
			else
				setStatus("Eingeklemmt – setze zurück", "warn")
			end
			return
		end
		lastChosenYaw = chosenYaw
		lastChosenOffset = chosenOffset
		if chosenOffset ~= 0 then
			lastTurnSign = signOf(chosenOffset)
		end
	end

	-- Smooth the heading actually used for steering and camera.
	local maxYawStep = math.rad(CONFIG.TurnSpeed) * dt
	local yawDiff = wrapAngle(lastChosenYaw - desiredYaw)
	desiredYaw = wrapAngle(desiredYaw + math.clamp(yawDiff, -maxYawStep, maxYawStep))

	-- Throttle and brake: look straight ahead along the direction of travel.
	local aheadYaw = if speed > 4 then travelYaw else desiredYaw
	local aheadClear = corridorClear(origin, aheadYaw, CONFIG.ScanRange)
	local brakeDist = CONFIG.BrakeDistance + speed * CONFIG.BrakeSpeedFactor
	local slowDist = brakeDist + CONFIG.SlowExtra
	local wantForward = false
	local wantBrake = false
	local seatThrottle = 0
	if aheadClear <= brakeDist then
		if speed > 2.5 then
			-- Brake hard instead of driving into the obstacle.
			wantBrake = true
			seatThrottle = -1
		else
			-- Standing: creep toward the open corridor while turning.
			wantForward = true
			seatThrottle = 0.4
		end
	elseif aheadClear <= slowDist then
		if speed > CONFIG.SlowSpeed then
			seatThrottle = 0 -- coast
		else
			wantForward = true
			seatThrottle = 0.5
		end
	else
		wantForward = true
		seatThrottle = 1
	end

	setKey(CONFIG.ThrottleKey, wantForward)
	setKey(CONFIG.BrakeKey, wantBrake)
	driveThrottle = seatThrottle
	driveSteer = 0

	-- A/D steering only when the camera probe showed the scooter ignores the camera.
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

	-- Stuck detection and recovery (only while the script wants to move).
	if wantForward then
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
	else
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
			skipWaypoint()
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
	local stateText = "Fahre"
	if wantBrake then
		stateText = "Bremse"
	elseif seatThrottle == 0 then
		stateText = "Rolle"
	end
	if routeFollow and routeTarget then
		setStatus(string.format("%s · %s · Wegpunkt %d/%d", stateText, currentRouteName(), waypointIndex, #activeWaypoints), "ok")
	else
		setStatus(stateText .. " (frei)", "ok")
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
	lastChosenOffset = 0
	learnBuffer = {}
	learnLastPos = nil
	learnSkips = 0
	invalidateNavigation()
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
	lastChosenOffset = 0
	learnBuffer = {}
	learnLastPos = nil
	learnSkips = 0
	invalidateNavigation()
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
	local pathText = "aus"
	if CONFIG.UsePathfinding then
		if navComputing then
			pathText = "rechnet …"
		elseif navPathFor and navIndex <= #navPath then
			pathText = string.format("Punkt %d/%d", navIndex, #navPath)
		else
			pathText = "direkt"
		end
	end
	table.insert(lines, "Map: Pathfinding " .. pathText)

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
