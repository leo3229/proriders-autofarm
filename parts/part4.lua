local function rebuildActiveWaypoints()
	table.clear(activeWaypoints)
	local route = routes[activeRouteIndex]
	if #route.points >= 2 then
		for _, point in ipairs(route.points) do
			table.insert(activeWaypoints, point)
		end
	elseif #route.learned >= 2 then
		for _, point in ipairs(route.learned) do
			table.insert(activeWaypoints, point)
		end
	elseif
		routeAnchor
		and generatedRoute
		and generatedRouteIndex == activeRouteIndex
		and generatedRouteAnchor == routeAnchor
	then
		for _, point in ipairs(generatedRoute) do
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
	learnBuffer = {}
	learnLastPos = nil
	learnSkips = 0
	invalidateNavigation()
	lineDirty = true
end

-- Moves the preset route to a new start position and rebuilds it from the map.
local function setRouteAnchor(pos, yaw)
	cancelRouteGeneration()
	routeAnchor = { pos = pos, yaw = yaw }
	waypointIndex = 1
	rebuildActiveWaypoints()
end

-- Runs the route generation in the background (PathfindingService yields).
startRouteGeneration = function()
	if routeGenActive or not routeAnchor or usingStoredRoute() then
		return
	end
	routeGenActive = true
	routeGenId += 1
	local id = routeGenId
	local index = activeRouteIndex
	local anchor = routeAnchor
	task.spawn(function()
		local ok, stops = pcall(generatePresetRoute, index, anchor)
		if id ~= routeGenId or activeRouteIndex ~= index or routeAnchor ~= anchor then
			return -- cancelled or moved on
		end
		if usingStoredRoute() or recording then
			routeGenActive = false
			return
		end
		if ok and type(stops) == "table" and #stops >= 2 then
			generatedRoute = stops
			generatedRouteIndex = index
			generatedRouteAnchor = anchor
			routeGenActive = false
			waypointIndex = 1
			rebuildActiveWaypoints()
			notify("Route liegt auf der Map", string.format("%s: %d Haltepunkte aus dem Pathfinding.", currentRouteName(), #stops))
		else
			routeGenActive = false
			generatedRoute = nil
			routeGenRetryAt = os.clock() + 6
			notify("Route nicht gefunden", "Pathfinding hat keinen freien Weg gefunden. Fahr ein Stück und versuch es erneut.")
		end
	end)
end

-- While a preset route is active, every driven stud is collected. If the loop
-- finishes without a skipped waypoint, the collected line becomes the route.
local function recordLearnedPoint(pos)
	if not routeFollow or recording or usingStoredRoute() or #activeWaypoints == 0 then
		return
	end
	if learnLastPos and flatDistance(pos, learnLastPos) < CONFIG.RecordSpacing then
		return
	end
	if #learnBuffer >= 140 then
		return
	end
	local point = snapPointToGround(pos.X, pos.Z, pos.Y) or Vector3.new(pos.X, pos.Y - 3, pos.Z)
	table.insert(learnBuffer, point)
	learnLastPos = pos
end

local function onRouteLoopCompleted()
	if not routeFollow or recording or usingStoredRoute() then
		return
	end
	if learnSkips > 0 or #learnBuffer < 4 then
		learnBuffer = {}
		learnLastPos = nil
		learnSkips = 0
		return
	end
	local learned = {}
	for _, point in ipairs(learnBuffer) do
		table.insert(learned, point)
	end
	routes[activeRouteIndex].learned = learned
	saveRoutesToDisk()
	waypointIndex = 1
	rebuildActiveWaypoints()
	notify("Route gelernt", string.format("%s: %d Punkte gespeichert – die Route kennt die Strecke jetzt.", currentRouteName(), #learned))
end

local function advanceWaypoint(skip)
	local count = #activeWaypoints
	if count == 0 then
		waypointIndex = 1
		return
	end
	local previous = waypointIndex
	waypointIndex = (waypointIndex % count) + 1
	if skip then
		learnSkips += 1
	end
	waypointBestDist = math.huge
	waypointStallTime = 0
	lineDirty = true
	invalidateNavigation()
	if previous == count and waypointIndex == 1 and not skip then
		onRouteLoopCompleted()
	end
end

local function skipWaypoint()
	advanceWaypoint(true)
end

local function routeStatusText()
	local route = routes[activeRouteIndex]
	local custom = route.points
	if recording then
		return string.format("%s · Aufzeichnung: %d Punkte", currentRouteName(), #custom)
	end
	local source = "Vorgabe"
	if #custom >= 2 then
		source = "eigene Route"
	elseif #route.learned >= 2 then
		source = "gelernte Route"
	elseif routeGenActive then
		source = "Route wird berechnet"
	elseif generatedRoute and generatedRouteIndex == activeRouteIndex and generatedRouteAnchor == routeAnchor then
		source = "Karten-Route"
	end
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
		learnBuffer = {}
		learnLastPos = nil
		learnSkips = 0
		invalidateNavigation()
		cancelRouteGeneration()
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
	cancelRouteGeneration()
	activeRouteIndex = index
	waypointIndex = 1
	routeAnchor = nil
	lastChosenOffset = 0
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
	cancelRouteGeneration()
	routes[activeRouteIndex].points = {}
	routes[activeRouteIndex].learned = {}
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

local requestPath

-- Asks PathfindingService for a walking path from the scooter to the stop. The
-- pathfinder builds a navmesh from the real map, so the path goes around
-- buildings, walls and water. Runs in the background; on failure the stop is
-- approached directly and the request is retried a bit later.
requestPath = function(ride, stop, stopIdx)
	if navComputing or not CONFIG.UsePathfinding then
		return
	end
	navComputing = true
	local startPos = ride.root.Position
	local generation = navGeneration
	task.spawn(function()
		local ok, result = pcall(function()
			local path = PathfindingService:CreatePath({
				AgentRadius = CONFIG.PathAgentRadius,
				AgentHeight = CONFIG.PathAgentHeight,
				AgentCanJump = false,
				WaypointSpacing = CONFIG.PathSpacing,
			})
			path:ComputeAsync(startPos, stop)
			if path.Status ~= Enum.PathStatus.Success then
				return nil
			end
			local list = {}
			local waypoints = path:GetWaypoints()
			for index = 2, #waypoints do
				table.insert(list, waypoints[index].Position)
			end
			if #list == 0 then
				table.insert(list, stop)
			end
			return list
		end)
		navComputing = false
		if generation ~= navGeneration or waypointIndex ~= stopIdx then
			return -- the route moved on while the pathfinder was working
		end
		if ok and type(result) == "table" then
			navPath = result
			navIndex = 1
			navPathFor = stopIdx
			navIndexAt = os.clock()
			navRetryAt = os.clock() + 0.4
		else
			navPath = {}
			navIndex = 1
			navPathFor = stopIdx
			navRetryAt = os.clock() + 2.5
		end
	end)
end

-- Follows the computed path to the current stop and returns the point the
-- scooter should drive toward this tick (path point or stop itself).
local function updateNavigation(now, dt, ride)
	local count = #activeWaypoints
	if count == 0 then
		return nil
	end
	if waypointIndex < 1 or waypointIndex > count then
		waypointIndex = ((math.max(waypointIndex, 1) - 1) % count) + 1
		invalidateNavigation()
	end
	local pos = ride.root.Position
	local stop = activeWaypoints[waypointIndex]
	local distToStop = flatDistance(pos, stop)

	if distToStop <= CONFIG.WaypointRadius then
		advanceWaypoint(false)
		stop = activeWaypoints[waypointIndex]
		distToStop = flatDistance(pos, stop)
	end

	if distToStop < waypointBestDist - 0.5 then
		waypointBestDist = distToStop
		waypointStallTime = 0
	else
		waypointBestDist = math.min(waypointBestDist, distToStop)
		waypointStallTime += dt
		if waypointStallTime >= CONFIG.WaypointTimeout then
			skipWaypoint()
			stop = activeWaypoints[waypointIndex]
		end
	end

	if CONFIG.UsePathfinding and navPathFor == waypointIndex and navIndex <= #navPath then
		while navIndex <= #navPath do
			local wp = navPath[navIndex]
			if flatDistance(pos, wp) <= CONFIG.PathWaypointRadius then
				navIndex += 1
				navIndexAt = now
			else
				break
			end
		end
		if navIndex <= #navPath and now - navIndexAt > CONFIG.PathWaypointTimeout then
			navIndex += 1
			navIndexAt = now
		end
		if navIndex <= #navPath then
			return navPath[navIndex]
		end
		navPath = {}
		navIndex = 1
		navPathFor = nil
		navRetryAt = math.min(navRetryAt, now + 0.3)
	end

	if CONFIG.UsePathfinding and not navComputing and now >= navRetryAt then
		requestPath(ride, stop, waypointIndex)
	end
	return stop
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
		desiredYaw = startYaw
		camYaw = startYaw
		lastChosenYaw = startYaw
		lastChosenOffset = 0
		probe.active = false
		lastScanAt = 0
		learnBuffer = {}
		learnLastPos = nil
		learnSkips = 0
		invalidateNavigation()
		buildScanFilter(ride)
		-- A preset route starts where the scooter currently is and faces.
		if routeFollow and not usingStoredRoute() then
			setRouteAnchor(ride.root.Position, startYaw)
		end
		resetProbe(now, startYaw)
		notify("Roller gefunden", "Auto Farm fährt los – Lenkmodus wird getestet.")
	end

	if pausedStuck then
		releaseMovementKeys()
		setStatus("Festgefahren – bitte Roller neu setzen", "error")
		return
	end

