local function tryUiFlow(now)
	if not CONFIG.AutoUiClick then
		return
	end
	if now - lastUiActionAt < 1.0 then
		return
	end

	local spawnButton = findButton({ "spawn", "ausfahren", "losfahren", "scooter rufen", "roller rufen", "call scooter", "call vehicle" })
	if spawnButton then
		lastUiActionAt = now
		clickButton(spawnButton)
		return
	end

	local garageButton = findButton({ "garage" })
	if garageButton then
		lastUiActionAt = now
		clickButton(garageButton)
		return
	end

	local phoneButton = findButton({ "phone", "handy", "telefon", "smartphone", "mobile", "cellphone" })
	if phoneButton then
		lastUiActionAt = now
		clickButton(phoneButton)
	end
end

local function promptText(prompt)
	local pieces = {
		tostring(prompt.ActionText or ""),
		tostring(prompt.ObjectText or ""),
		tostring(prompt.Parent and prompt.Parent.Name or ""),
	}
	local model = prompt:FindFirstAncestorOfClass("Model")
	if model then
		table.insert(pieces, model.Name)
	end
	return string.lower(table.concat(pieces, " "))
end

local function modelMatches(a, b)
	if not a or not b then
		return false
	end
	if a == b then
		return true
	end
	local ok, related = pcall(function()
		return a:IsAncestorOf(b) or b:IsAncestorOf(a)
	end)
	return ok and related
end

local function refreshMountCache(now)
	if now - mountCacheAt < CONFIG.MountCacheSeconds then
		return
	end
	mountCacheAt = now
	table.clear(cachedSeats)
	table.clear(cachedPrompts)
	table.clear(cachedScooters)

	local character = localPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	local origin = root.Position
	local range = CONFIG.MountSearchRange

	local ok, descendants = pcall(function()
		return workspace:GetDescendants()
	end)
	if not ok then
		return
	end

	for _, instance in ipairs(descendants) do
		local class = instance.ClassName
		if class == "VehicleSeat" or class == "Seat" then
			local dist = (instance.Position - origin).Magnitude
			if dist <= range then
				table.insert(cachedSeats, {
					instance = instance,
					pos = instance.Position,
					dist = dist,
					model = instance:FindFirstAncestorOfClass("Model"),
				})
			end
		elseif class == "ProximityPrompt" then
			local pos = promptPosition(instance)
			if pos then
				local dist = (pos - origin).Magnitude
				if dist <= range then
					table.insert(cachedPrompts, {
						prompt = instance,
						pos = pos,
						dist = dist,
						text = promptText(instance),
						model = instance:FindFirstAncestorOfClass("Model"),
					})
				end
			end
		elseif class == "Model" then
			if matchesAny(string.lower(instance.Name), SCOOTER_WORDS) then
				local part = instance.PrimaryPart
				if not part then
					for _, child in ipairs(instance:GetChildren()) do
						if child:IsA("BasePart") then
							part = child
							break
						end
					end
				end
				if not part then
					part = instance:FindFirstChildWhichIsA("BasePart", true)
				end
				if part then
					local dist = (part.Position - origin).Magnitude
					if dist <= range then
						table.insert(cachedScooters, {
							model = instance,
							part = part,
							pos = part.Position,
							dist = dist,
						})
					end
				end
			end
		end
	end
end

local function pickMountTarget(origin)
	local targets = {}

	local function findByKey(key)
		for _, target in ipairs(targets) do
			if target.key == key then
				return target
			end
		end
		return nil
	end

	-- 1) Seats are the most reliable way to mount.
	for _, entry in ipairs(cachedSeats) do
		local key = entry.model or entry.instance
		local target = findByKey(key)
		if not target then
			target = { key = key, model = entry.model, pos = entry.pos, dist = entry.dist }
			table.insert(targets, target)
		end
		if target.seat == nil or entry.dist < target.dist then
			target.seat = entry.instance
			target.pos = entry.pos
			target.dist = entry.dist
		end
	end

	-- 2) Scooter models: walk to them, click them and press E even without a seat class.
	for _, entry in ipairs(cachedScooters) do
		local target = findByKey(entry.model)
		if not target then
			target = { key = entry.model, model = entry.model, pos = entry.pos, dist = entry.dist, part = entry.part }
			table.insert(targets, target)
		end
		if not target.part then
			target.part = entry.part
		end
		if not target.seat and not target.prompt and entry.dist < target.dist then
			target.pos = entry.pos
			target.dist = entry.dist
		end
	end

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

-- routes[i].points holds recorded waypoints, routes[i].learned holds a route the
-- script learned itself by driving a preset once without mistakes. Without both
-- the preset of the route is used, built around the position where the route starts.
local routes = {
	{ points = {}, learned = {} },
	{ points = {}, learned = {} },
	{ points = {}, learned = {} },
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

-- Map memory and navigation state.
local learnBuffer = {}
local learnLastPos = nil
local learnSkips = 0
local navPath = {}
local navIndex = 1
local navPathFor = nil
local navComputing = false
local navGeneration = 0
local navRetryAt = 0
local navIndexAt = 0

local function currentRouteName()
	return PRESET_ROUTES[activeRouteIndex].name
end

local function parsePointList(list)
	local points = {}
	if type(list) ~= "table" then
		return points
	end
	for _, pt in ipairs(list) do
		if type(pt) == "table" and tonumber(pt[1]) and tonumber(pt[2]) and tonumber(pt[3]) then
			table.insert(points, Vector3.new(pt[1], pt[2], pt[3]))
		end
	end
	return points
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
			if type(entry.points) == "table" or type(entry.learned) == "table" then
				routes[index].points = parsePointList(entry.points)
				routes[index].learned = parsePointList(entry.learned)
			else
				-- v5 file format: a plain list of recorded points.
				routes[index].points = parsePointList(entry)
				routes[index].learned = {}
			end
		end
	end
end

local function saveRoutesToDisk()
	if type(writefileFn) ~= "function" then
		return false
	end
	local data = {}
	for index = 1, #routes do
		local custom = {}
		for _, pt in ipairs(routes[index].points) do
			table.insert(custom, { pt.X, pt.Y, pt.Z })
		end
		local learned = {}
		for _, pt in ipairs(routes[index].learned) do
			table.insert(learned, { pt.X, pt.Y, pt.Z })
		end
		data[tostring(index)] = { points = custom, learned = learned }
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
	local origin = Vector3.new(x, refY + 4, z)
	local hit = workspace:Raycast(origin, Vector3.new(0, -80, 0), snapParams)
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

local function usingStoredRoute()
	local route = routes[activeRouteIndex]
	return #route.points >= 2 or #route.learned >= 2
end

invalidateNavigation = function()
	navGeneration += 1
	navPath = {}
	navIndex = 1
	navPathFor = nil
	navRetryAt = 0
	navIndexAt = 0
end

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
	learnBuffer = {}
	learnLastPos = nil
	learnSkips = 0
	invalidateNavigation()
	lineDirty = true
end

