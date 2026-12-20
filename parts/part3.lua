
	-- 3) Ride prompts: attach them to the matching target or make them their own target.
	for _, entry in ipairs(cachedPrompts) do
		local info = entry.prompt
		if info.Enabled then
			local blocked = matchesAny(entry.text, BLOCK_PROMPT_WORDS)
			local scooterContext = entry.model ~= nil and matchesAny(string.lower(entry.model.Name), SCOOTER_WORDS)
			local rideLike = matchesAny(entry.text, RIDE_PROMPT_WORDS)
			if not blocked and (rideLike or scooterContext) then
				local target = nil
				if entry.model then
					for _, existing in ipairs(targets) do
						if existing.model and modelMatches(existing.model, entry.model) then
							target = existing
							break
						end
					end
				end
				if not target then
					target = {
						key = entry.model or info.Parent or info,
						model = entry.model,
						pos = entry.pos,
						dist = entry.dist,
					}
					table.insert(targets, target)
				end
				if not target.prompt or entry.dist < (target.promptDist or math.huge) then
					target.prompt = info
					target.promptDist = entry.dist
					if not target.seat then
						target.pos = entry.pos
						target.dist = entry.dist
					end
				end
			end
		end
	end

	-- Nearest target wins; targets with a seat or prompt get a small bonus.
	local best = nil
	local bestScore = math.huge
	for _, target in ipairs(targets) do
		local score = target.dist or math.huge
		if target.seat or target.prompt then
			score -= 6
		end
		if score < bestScore then
			bestScore = score
			best = target
		end
	end
	return best
end

local function triggerPrompt(prompt)
	if type(executorEnv.fireproximityprompt) == "function" then
		pcall(executorEnv.fireproximityprompt, prompt)
	end
	local hold = 0
	pcall(function()
		hold = tonumber(prompt.HoldDuration) or 0
	end)
	local begun = pcall(function()
		prompt:InputHoldBegin()
	end)
	if begun then
		task.delay(math.max(hold, 0.1) + 0.08, function()
			pcall(function()
				prompt:InputHoldEnd()
			end)
		end)
	end
	local key = prompt.KeyboardKeyCode
	if key == Enum.KeyCode.Unknown then
		key = Enum.KeyCode.E
	end
	pressKey(key, math.max(hold, 0.2) + 0.35)
end

local function clickWorldPart(part)
	local cam = workspace.CurrentCamera
	if not cam or not VIM or not part then
		return
	end
	local pos, onScreen = cam:WorldToViewportPoint(part.Position)
	if not onScreen then
		return
	end
	local x = math.floor(pos.X)
	local y = math.floor(pos.Y)
	pcall(function()
		VIM:SendMouseMoveEvent(x, y, game)
		VIM:SendMouseButtonEvent(x, y, 0, true, game, 1)
		VIM:SendMouseButtonEvent(x, y, 0, false, game, 1)
	end)
end

local function tryAutoMount(now)
	local character = localPlayer.Character
	if not character then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not humanoid:IsA("Humanoid") or not root or not root:IsA("BasePart") or humanoid.Health <= 0 then
		return
	end
	local origin = root.Position

	refreshMountCache(now)

	local target = pickMountTarget(origin)
	if not target then
		mountNote = "kein Roller in Reichweite"
		setStatus("Kein Roller in der Nähe – Handy → Garage → Spawn", "info")
		tryUiFlow(now)
		return
	end
	local targetName = "Roller"
	if target.model then
		targetName = target.model.Name
	elseif target.seat then
		targetName = target.seat.Name
	elseif target.prompt and target.prompt.Parent then
		targetName = target.prompt.Parent.Name
	end
	mountNote = "Ziel: " .. tostring(targetName)

	local dist = (target.pos - origin).Magnitude
	local interactDist = 6
	if target.prompt then
		local maxDist = 10
		pcall(function()
			maxDist = tonumber(target.prompt.MaxActivationDistance) or 10
		end)
		interactDist = math.clamp(maxDist - 1, 3, 12)
	end

	if dist > interactDist + 2 then
		setStatus(string.format("Laufe zu Roller (%d studs)", math.floor(dist)), "info")
		if now - lastWalkAt > 0.35 then
			lastWalkAt = now
			humanoid:MoveTo(target.pos)
		end
		-- Jump over small obstacles when walking gets stuck.
		if now - lastProgressAt > 1.0 then
			if lastWalkPos and (root.Position - lastWalkPos).Magnitude < 2 and now - lastJumpAt > 1.5 then
				lastJumpAt = now
				pressKey(Enum.KeyCode.Space, 0.15)
			end
			lastWalkPos = root.Position
			lastProgressAt = now
		end
		return
	end

	setStatus("Steige auf Roller …", "ok")

	if target.prompt and target.prompt.Enabled and now - lastPromptAt > 0.9 then
		lastPromptAt = now
		triggerPrompt(target.prompt)
	end

	if target.seat and target.seat.Occupant == nil and now - lastSeatAt > 0.9 then
		lastSeatAt = now
		pcall(function()
			target.seat:Sit(humanoid)
		end)
	end

	if target.part and now - lastClickAt > 0.9 then
		lastClickAt = now
		clickWorldPart(target.part)
	end

	if now - lastWalkAt > 0.35 then
		lastWalkAt = now
		humanoid:MoveTo(target.pos)
	end

	if not target.prompt and not target.seat and now - lastUseKeyAt > 1.2 then
		lastUseKeyAt = now
		pressKey(Enum.KeyCode.E, 0.3)
	end
end

-- Routes, recording and route line ---------------------------------------------

local ROUTE_FILE = "ProRidersRoutes.json"

-- routes[i].points holds recorded waypoints. Without recorded points the preset
-- of the route is used, built around the position where the route starts.
local routes = {
	{ points = {} },
	{ points = {} },
	{ points = {} },
}
local activeRouteIndex = 1
local routeAnchor = nil -- { pos = Vector3, yaw = number }
local activeWaypoints = {}
local waypointIndex = 1
local waypointBestDist = math.huge
local waypointStallTime = 0
local recording = false
local recordFresh = false
local recordLastPos = nil
local routeFolder = nil

local function currentRouteName()
	return PRESET_ROUTES[activeRouteIndex].name
end

local function loadRoutesFromDisk()
	if type(readfileFn) ~= "function" or type(isfileFn) ~= "function" then
		return
	end
	local okFile, exists = pcall(isfileFn, ROUTE_FILE)
	if not okFile or not exists then
		return
	end
	local okRead, raw = pcall(readfileFn, ROUTE_FILE)
	if not okRead or type(raw) ~= "string" or raw == "" then
		return
	end
	local okDecode, data = pcall(function()
		return HttpService:JSONDecode(raw)
	end)
	if not okDecode or type(data) ~= "table" then
		return
	end
	for index = 1, #routes do
		local entry = data[tostring(index)] or data[index]
		if type(entry) == "table" then
			local points = {}
			for _, pt in ipairs(entry) do
				if type(pt) == "table" and tonumber(pt[1]) and tonumber(pt[2]) and tonumber(pt[3]) then
					table.insert(points, Vector3.new(pt[1], pt[2], pt[3]))
				end
			end
			routes[index].points = points
		end
	end
end

local function saveRoutesToDisk()
	if type(writefileFn) ~= "function" then
		return false
	end
	local data = {}
	for index = 1, #routes do
		local list = {}
		for _, pt in ipairs(routes[index].points) do
			table.insert(list, { pt.X, pt.Y, pt.Z })
		end
		data[tostring(index)] = list
	end
	local okEncode, raw = pcall(function()
		return HttpService:JSONEncode(data)
	end)
	if not okEncode or type(raw) ~= "string" then
		return false
	end
	local okWrite = pcall(writefileFn, ROUTE_FILE, raw)
	return okWrite
end

local snapParams = RaycastParams.new()
snapParams.FilterType = Enum.RaycastFilterType.Exclude
snapParams.IgnoreWater = false

local function snapPointToGround(x, z, refY)
	local filter = {}
	local character = localPlayer.Character
	if character then
		table.insert(filter, character)
	end
	if routeFolder then
		table.insert(filter, routeFolder)
	end
	snapParams.FilterDescendantsInstances = filter
	local origin = Vector3.new(x, refY + 30, z)
	local hit = workspace:Raycast(origin, Vector3.new(0, -400, 0), snapParams)
	if not hit then
		return nil
	end
	if hit.Material == Enum.Material.Water then
		return nil
	end
	return Vector3.new(x, hit.Position.Y, z)
end

local function buildPresetWaypoints(index, anchor)
	local preset = PRESET_ROUTES[index]
	local list = {}
	local forwardDir = dirFromYaw(anchor.yaw)
	local rightDir = dirFromYaw(anchor.yaw - math.pi / 2)
	for _, offset in ipairs(preset.offsets) do
		local raw = anchor.pos + forwardDir * offset[1] + rightDir * offset[2]
		local snapped = snapPointToGround(raw.X, raw.Z, anchor.pos.Y)
		if snapped then
			table.insert(list, snapped)
		end
	end
	return list
end

local function rebuildActiveWaypoints()
	table.clear(activeWaypoints)
	local custom = routes[activeRouteIndex].points
	if #custom >= 2 then
		for _, point in ipairs(custom) do
			table.insert(activeWaypoints, point)
		end
	elseif routeAnchor then
		for _, point in ipairs(buildPresetWaypoints(activeRouteIndex, routeAnchor)) do
			table.insert(activeWaypoints, point)
		end
	end
	local count = #activeWaypoints
	if count == 0 then
		waypointIndex = 1
	else
		waypointIndex = ((waypointIndex - 1) % count) + 1
	end
	waypointBestDist = math.huge
	waypointStallTime = 0
	lineDirty = true
end

local function advanceWaypoint()
	local count = #activeWaypoints
	if count == 0 then
		waypointIndex = 1
		return
	end
	waypointIndex = (waypointIndex % count) + 1
	waypointBestDist = math.huge
	waypointStallTime = 0
	lineDirty = true
end

local function routeStatusText()
	local custom = routes[activeRouteIndex].points
	if recording then
		return string.format("%s · Aufzeichnung: %d Punkte", currentRouteName(), #custom)
	end
	local source = if #custom >= 2 then "eigene Route" else "Vorgabe"
	local count = #activeWaypoints
	if count == 0 then
		return string.format("%s · %s · wartet auf Roller", currentRouteName(), source)
	end
	return string.format("%s · %s · Wegpunkt %d/%d", currentRouteName(), source, waypointIndex, count)
end

local LINE_HEIGHT = 0.45
local LINE_COLOR = Color3.fromRGB(0, 200, 255)
local LINE_NEXT_COLOR = Color3.fromRGB(70, 255, 150)

local function newLinePart(size, cframe, color, transparency)
	local part = Instance.new("Part")
	part.Name = "ProRidersRouteLinePart"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = color
	part.Transparency = transparency
	part.Size = size
	part.CFrame = cframe
	part.Parent = routeFolder
	return part
end

rebuildRouteLine = function()
	lineDirty = false
	if not routeFolder or not routeFolder.Parent then
		routeFolder = Instance.new("Folder")
		routeFolder.Name = "ProRidersRouteLine"
		routeFolder.Parent = workspace
	end
	for _, child in ipairs(routeFolder:GetChildren()) do
		child:Destroy()
	end
	if not showRouteLine then
		return
	end

	local points = if recording then routes[activeRouteIndex].points else activeWaypoints
	local count = #points
	if count < 2 then
		return
	end

	local closed = not recording
	local segments = if closed then count else count - 1
	for i = 1, segments do
		local from = points[i]
		local to = points[(i % count) + 1]
		local a = from + Vector3.new(0, LINE_HEIGHT, 0)
		local b = to + Vector3.new(0, LINE_HEIGHT, 0)
		local delta = b - a
		local length = delta.Magnitude
		if length > 0.1 then
			local mid = (a + b) * 0.5
			local isNext = closed and i == waypointIndex
			newLinePart(
				Vector3.new(0.4, 0.4, length),
				CFrame.lookAt(mid, mid + delta.Unit),
				if isNext then LINE_NEXT_COLOR else LINE_COLOR,
				if isNext then 0.1 else 0.4
			)
		end
	end

	if closed then
		local target = points[waypointIndex]
		if target then
			newLinePart(Vector3.new(0.7, 16, 0.7), CFrame.new(target + Vector3.new(0, 8, 0)), LINE_NEXT_COLOR, 0.1)
		end
	end
end

local function stopRecordingUi()
	if RecordButton then
		pcall(function()
			RecordButton:SetTitle("Aufzeichnung starten")
		end)
	end
end

toggleRecording = function()
	if recording then
		recording = false
		recordFresh = false
		recordLastPos = nil
		stopRecordingUi()
		local count = #routes[activeRouteIndex].points
		if count >= 2 then
			local saved = saveRoutesToDisk()
			waypointIndex = 1
			rebuildActiveWaypoints()
			notify("Route gespeichert", string.format("%s: %d Punkte%s", currentRouteName(), count, if saved then " (Datei)" else " (nur diese Sitzung)"))
		else
			rebuildActiveWaypoints()
			notify("Aufzeichnung beendet", "Zu wenig Punkte – die Route wurde nicht übernommen.")
		end
		restartRide()
	else
		recording = true
		recordFresh = true
		recordLastPos = nil
		waypointIndex = 1
		releaseMovementKeys()
		activeSeat = nil
		if RecordButton then
			pcall(function()
				RecordButton:SetTitle("Aufzeichnung stoppen")
			end)
		end
		notify("Aufzeichnung läuft", "Fahre selbst mit dem Roller. Nochmal drücken beendet die Aufzeichnung.")
	end
	lineDirty = true
end

selectRoute = function(choice)
	local index = nil
	for i, preset in ipairs(PRESET_ROUTES) do
		if preset.name == choice then
			index = i
			break
		end
	end
	if not index or index == activeRouteIndex then
		return
	end
	if recording then
		recording = false
		recordFresh = false
		recordLastPos = nil
		stopRecordingUi()
	end
	activeRouteIndex = index
	waypointIndex = 1
	routeAnchor = nil
	boxedStreak = 0
	skipStreak = 0
	unstickCount = 0
	stuckTimer = 0
	rebuildActiveWaypoints()
	notify("Route gewechselt", currentRouteName())
end

clearActiveRoute = function()
	if recording then
		recording = false
		recordFresh = false
		recordLastPos = nil
		stopRecordingUi()
	end
	routes[activeRouteIndex].points = {}
	routeAnchor = nil
	waypointIndex = 1
	rebuildActiveWaypoints()
	saveRoutesToDisk()
	notify("Route gelöscht", currentRouteName() .. " nutzt wieder die Vorgabe.")
end

local function updateRecording(now)
	if not recording then
		return
	end
	local ride = getRide()
	if not ride then
		return
	end
	local pos = ride.root.Position
	if recordLastPos then
		local flat = Vector3.new(pos.X - recordLastPos.X, 0, pos.Z - recordLastPos.Z)
		if flat.Magnitude < CONFIG.RecordSpacing then
			return
		end
	end
	local point = snapPointToGround(pos.X, pos.Z, pos.Y) or pos
	if recordFresh then
		routes[activeRouteIndex].points = {}
		recordFresh = false
	end
	table.insert(routes[activeRouteIndex].points, point)
	recordLastPos = pos
	lineDirty = true
end

loadRoutesFromDisk()
rebuildActiveWaypoints()

-- Steering probe ---------------------------------------------------------------

local function resetProbe(now, travelYaw)
	probe.active = true
	probe.startTime = now
	probe.camStart = camYaw
	probe.travelStart = travelYaw
	probe.quietWindows = 0
end

local function updateProbe(speed, travelYaw, now)
	if steerOverride ~= "auto" or steerMode ~= "unknown" or not probe.active then
		return
	end
	if now - probe.startTime < CONFIG.ProbeWindow then
		return
	end

	local camDelta = wrapAngle(camYaw - probe.camStart)
	local travelDelta = wrapAngle(travelYaw - probe.travelStart)

	if speed > 6 and math.abs(camDelta) >= math.rad(CONFIG.ProbeCamTurn) then
		if math.abs(travelDelta) >= math.rad(5) and signOf(travelDelta) == signOf(camDelta) then
			-- The scooter turned with the camera, so camera steering works.
			steerMode = "camera"
		elseif math.abs(travelDelta) < math.rad(2.5) then
			probe.quietWindows += 1
			if probe.quietWindows >= CONFIG.ProbeQuietLimit then
				-- Camera turned, scooter did not: it must use A/D steering.
				steerMode = "keys"
			end
		else
			probe.quietWindows = 0
		end
	end

	probe.startTime = now
	probe.camStart = camYaw
	probe.travelStart = travelYaw
end

-- Auto farm logic --------------------------------------------------------------

local function startReverse(now)
	reverseUntil = now + CONFIG.ReverseTime
	stuckTimer = 0
	setKey(CONFIG.ThrottleKey, false)
	setKey(CONFIG.LeftKey, false)
	setKey(CONFIG.RightKey, false)
	setKey(CONFIG.BrakeKey, true)
end

local function tick(dt, now)
	-- Recording: the player drives, the script only collects waypoints.
	if recording then
		updateRecording(now)
		releaseMovementKeys()
		activeSeat = nil
		setStatus("Zeichne Route auf – fahre selbst", "warn")
		setMode("Lenkung: –   Aufzeichnung")
		return
	end

	if not farmOn then
		return
	end

	local ride = getRide()

	if not ride then
		-- On foot or dead: clear the riding session and try to get back on the scooter.
		if rideSession then
			rideSession = false
			releaseMovementKeys()
			activeSeat = nil
			reverseUntil = 0
			stuckTimer = 0
			unstickCount = 0
			skipStreak = 0
			boxedStreak = 0
			goodMovingTime = 0
			steerMode = "unknown"
			probe.active = false
		end
		pausedStuck = false
		releaseMovementKeys()
