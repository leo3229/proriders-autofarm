-- ============================================================================
--  ASTRO HUB · v4.0 · Teil 5/5 · Logik: Ziele, Aimbot, ESP, Status, Beenden
-- ============================================================================

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local lp = Players.LocalPlayer

local State = Astro.State
local espGui = Astro.espGui
local P = Astro.PALETTE
local create = Astro.create
local corner = Astro.corner
local label = Astro.label

local ACCENT = P.cyan
local GOOD = P.green
local BAD = P.red
local ENEMY = Color3.fromRGB(255, 92, 116)
local ALLY = P.cyan
local NPC_COLOR = Color3.fromRGB(255, 172, 80)
local LINE = Color3.fromRGB(46, 54, 82)

local function stroke(parent, color, thickness, transparency)
	return create("UIStroke", {
		Color = color or LINE,
		Thickness = thickness or 1,
		Transparency = transparency or 0.2,
	}, parent)
end

local lastError = nil

local function noteError(where, err)
	local ok, text = pcall(tostring, err)
	if not ok then
		text = "?"
	end
	local newline = string.find(text, "\n", 1, true)
	if newline then
		text = string.sub(text, 1, newline - 1)
	end
	local msg = where .. ": " .. text
	if msg ~= lastError then
		lastError = msg
		warn("[Astro Hub] " .. msg)
		Astro.setDiag("Fehler " .. msg)
	end
end

-- Team / Clan & Charaktere --------------------------------------------------------

local TEAM_ATTRS = { "Team", "TeamName", "Clan", "Guild" }
local TEAM_STATS = { "Team", "Clan", "Guild" }

local function readTeamValue(player)
	for _, name in ipairs(TEAM_ATTRS) do
		local ok, v = pcall(player.GetAttribute, player, name)
		if ok and v ~= nil and v ~= false and v ~= 0 and v ~= "" and v ~= "None" then
			return tostring(v)
		end
	end
	local stats = player:FindFirstChild("leaderstats")
	if stats then
		for _, name in ipairs(TEAM_STATS) do
			local item = stats:FindFirstChild(name)
			if item and item:IsA("ValueBase") then
				local text = tostring(item.Value)
				if text ~= "" and text ~= "0" and text ~= "None" then
					return text
				end
			end
		end
	end
	return nil
end

local function isTeammateRaw(player)
	if player == nil or player == lp then
		return false
	end
	local myTeam, theirTeam = lp.Team, player.Team
	if myTeam ~= nil and theirTeam ~= nil and myTeam == theirTeam then
		return true
	end
	local myColor, theirColor = lp.TeamColor, player.TeamColor
	if myColor ~= nil and theirColor ~= nil and myColor ~= Enum.TeamColor.White and myColor == theirColor then
		return true
	end
	local mine = readTeamValue(lp)
	if mine ~= nil then
		local theirs = readTeamValue(player)
		return theirs ~= nil and theirs == mine
	end
	return false
end

local function isTeammate(player)
	local ok, result = pcall(isTeammateRaw, player)
	return ok and result == true
end

-- Liefert Modell, Humanoid (optional), Wurzelteil und Kopf (optional).
-- holder darf ein Spieler (mit .Character) oder ein Modell sein.
local function characterInfo(holder)
	if not holder then
		return nil
	end
	local char = holder.Character
	if char == nil then
		char = holder
	end
	if not char or not char:IsA("Model") or not char.Parent then
		return nil
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health <= 0 then
		return nil
	end
	local root = char:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		root = char.PrimaryPart
	end
	if not (root and root:IsA("BasePart")) then
		root = char:FindFirstChildWhichIsA("BasePart")
	end
	if not root then
		return nil
	end
	local head = char:FindFirstChild("Head")
	if not (head and head:IsA("BasePart")) then
		head = nil
	end
	return char, hum, root, head
end

-- Bots / NPCs: begrenzter Breitensuche-Scan (schonend fuer Handys) ---------------

local npcModels = {}
local npcCount = 0
local MAX_NPCS = 60
local MAX_VISIT = 2500

local function refreshNpcList()
	local found = {}
	local queue = {}
	local head = 1
	local visited = 0
	for _, child in ipairs(Workspace:GetChildren()) do
		queue[#queue + 1] = child
	end
	while head <= #queue and visited < MAX_VISIT and #found < MAX_NPCS do
		local inst = queue[head]
		head += 1
		visited += 1
		if inst ~= lp.Character then
			local cls = inst.ClassName
			if cls == "Model" then
				local hum = inst:FindFirstChildOfClass("Humanoid")
				if hum then
					if hum.Health > 0 and Players:GetPlayerFromCharacter(inst) == nil then
						local root = inst:FindFirstChild("HumanoidRootPart") or inst.PrimaryPart
						if root and root:IsA("BasePart") then
							found[#found + 1] = inst
						end
					end
				else
					for _, sub in ipairs(inst:GetChildren()) do
						queue[#queue + 1] = sub
					end
				end
			elseif cls == "Folder" or cls == "Configuration" then
				for _, sub in ipairs(inst:GetChildren()) do
					queue[#queue + 1] = sub
				end
			end
		end
	end
	npcModels = found
	npcCount = #found
end

-- Ziele: einmal pro Frame sammeln, Aimbot und ESP teilen sich die Liste --------

local function collectTargets(includeNpc)
	local list = {}
	for _, player in ipairs(Players:GetPlayers()) do
		if player ~= lp then
			local char, hum, root, head = characterInfo(player)
			if char and not char:FindFirstChildOfClass("ForceField") then
				list[#list + 1] = { model = char, player = player, isNpc = false, hum = hum, root = root, head = head }
			end
		end
	end
	if includeNpc then
		for _, model in ipairs(npcModels) do
			if model.Parent then
				local char, hum, root, head = characterInfo(model)
				if char and not char:FindFirstChildOfClass("ForceField") then
					list[#list + 1] = { model = char, player = nil, isNpc = true, hum = hum, root = root, head = head }
				end
			end
		end
	end
	return list
end

local function countPlayerTargets()
	local n = 0
	for _, player in ipairs(Players:GetPlayers()) do
		if player ~= lp and characterInfo(player) then
			n += 1
		end
	end
	return n
end

local frameTick = 0
local targetCache = { tick = -1, flag = nil, list = {} }

local function getTargets(includeNpc)
	includeNpc = includeNpc and true or false
	if targetCache.tick == frameTick and targetCache.flag == includeNpc then
		return targetCache.list
	end
	local ok, list = pcall(collectTargets, includeNpc)
	if not ok then
		noteError("Ziele", list)
		list = {}
	end
	targetCache.tick, targetCache.flag, targetCache.list = frameTick, includeNpc, list
	return list
end

-- Aimbot -------------------------------------------------------------------------

local fovFrame = create("Frame", {
	Name = "FovCircle",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Size = UDim2.fromOffset(0, 0),
	BackgroundTransparency = 1,
	Visible = false,
	ZIndex = 7,
}, espGui)
local fovDots = {}
for index = 1, 40 do
	local dot = create("Frame", {
		Size = UDim2.fromOffset(3, 3),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = ACCENT,
		BackgroundTransparency = 0.25,
		BorderSizePixel = 0,
	}, fovFrame)
	corner(dot, 999)
	fovDots[index] = dot
end
local fovDrawn = -1
local function drawFovCircle(radius)
	if math.abs(radius - fovDrawn) < 1 then
		return
	end
	fovDrawn = radius
	local count = #fovDots
	for index, dot in ipairs(fovDots) do
		local angle = (index / count) * math.pi * 2
		dot.Position = UDim2.fromOffset(math.cos(angle) * radius, math.sin(angle) * radius)
	end
end

local crossDot = create("Frame", {
	Name = "CrossDot",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Size = UDim2.fromOffset(4, 4),
	BackgroundColor3 = Color3.fromRGB(255, 255, 255),
	BorderSizePixel = 0,
	Visible = false,
	ZIndex = 8,
}, espGui)
corner(crossDot, 999)
stroke(crossDot, Color3.fromRGB(0, 0, 0), 1, 0.35)

local aimRayParams = RaycastParams.new()
aimRayParams.FilterType = Enum.RaycastFilterType.Exclude

local function hasLineOfSight(camPos, targetPos, targetChar)
	local ignore = {}
	if lp.Character then
		table.insert(ignore, lp.Character)
	end
	if targetChar then
		table.insert(ignore, targetChar)
	end
	aimRayParams.FilterDescendantsInstances = ignore
	local hit = Workspace:Raycast(camPos, targetPos - camPos, aimRayParams)
	return hit == nil
end

local function aimPointFor(char, root, head)
	if State.aimPart == "Kopf" then
		if head then
			return head.Position
		end
		return root.Position + Vector3.new(0, 2, 0)
	elseif State.aimPart == "Brust" then
		local torso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
		if torso and torso:IsA("BasePart") then
			return torso.Position
		end
		return root.Position + Vector3.new(0, 1.4, 0)
	end
	return root.Position + Vector3.new(0, 0.4, 0)
end

-- Aktuelles Aimbot-Ziel (Hysterese, Marker, Live-Status)
local aimState = { model = nil, name = nil, point = nil, px = nil }

local function clearAimState()
	aimState.model, aimState.name, aimState.point, aimState.px = nil, nil, nil, nil
end

local function findAimTarget(cam, viewport)
	local centerX, centerY = viewport.X * 0.5, viewport.Y * 0.5
	local fovPx = State.aimFov * (viewport.Y / 720)
	local camPos = cam.CFrame.Position
	local bestTarget, bestPoint, bestPx, bestScore = nil, nil, nil, math.huge
	for _, target in ipairs(getTargets(State.aimNpc)) do
		if not (State.aimTeam and target.player and isTeammate(target.player)) then
			local char, root, head = target.model, target.root, target.head
			local dist = (root.Position - camPos).Magnitude
			if dist <= State.aimRange then
				local point = aimPointFor(char, root, head)
				local sp = cam:WorldToViewportPoint(point)
				if sp.Z and sp.Z > 0.1 then
					local dx, dy = sp.X - centerX, sp.Y - centerY
					local px = math.sqrt(dx * dx + dy * dy)
					if px <= fovPx then
						-- Naehe zum Fadenkreuz + leichter Distanz-Bonus
						local score = px + dist * 0.02
						if target.model == aimState.model then
							score = score * 0.72 -- Hysterese: aktuelles Ziel halten
						end
						if score < bestScore then
							if (not State.aimWall) or hasLineOfSight(camPos, point, char) then
								bestScore = score
								bestTarget, bestPoint, bestPx = target, point, px
							end
						end
					end
				end
			end
		end
	end
	return bestTarget, bestPoint, bestPx
end

local AIM_STEP = "AstroHubAimbot"
local ESP_STEP = "AstroHubEsp"
local AIM_DEADZONE = 2

local function stepAimbot(dt)
	frameTick += 1
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local viewport = cam.ViewportSize
	local showCircle = State.aimOn and State.aimCircle
	fovFrame.Visible = showCircle and true or false
	if showCircle then
		local cx, cy = math.floor(viewport.X * 0.5), math.floor(viewport.Y * 0.5)
		fovFrame.Position = UDim2.fromOffset(cx, cy)
		drawFovCircle(State.aimFov * (viewport.Y / 720))
	end
	local showCross = State.aimOn and State.aimCross
	crossDot.Visible = showCross and true or false
	if showCross then
		crossDot.Position = UDim2.fromOffset(math.floor(viewport.X * 0.5), math.floor(viewport.Y * 0.5))
	end

	local holdOk = true
	if State.aimHold then
		holdOk = UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
	end
	if not State.aimOn or not holdOk then
		clearAimState()
		return
	end

	local target, point, px = findAimTarget(cam, viewport)
	if not target or not point then
		clearAimState()
		return
	end
	aimState.model = target.model
	aimState.name = target.player and target.player.Name or target.model.Name
	aimState.point = point
	aimState.px = px

	if px <= AIM_DEADZONE then
		return -- bereits eingerastet: kein Mikro-Wackeln
	end

	local camPos = cam.CFrame.Position
	local toPoint = point - camPos
	if toPoint.Magnitude < 0.5 then
		return
	end
	local smooth = math.clamp(State.aimSmooth, 0.05, 0.98)
	local speed = 1 - smooth
	local frames = math.clamp(dt, 0.001, 0.1) * 60
	local alpha = 1 - (1 - speed) ^ frames
	local newLook = cam.CFrame.LookVector:Lerp(toPoint.Unit, alpha)
	if newLook.Magnitude < 0.001 then
		return
	end
	cam.CFrame = CFrame.lookAt(camPos, camPos + newLook.Unit)
end

local function onAimStep(dt)
	local ok, err = xpcall(stepAimbot, debug.traceback, dt)
	if not ok then
		noteError("Aimbot", err)
	end
end

-- ESP ----------------------------------------------------------------------------

local espCache = {}
local seenModels = {}
local frameCount = 0
local fps = 60
local visibleEnemies = 0
local playerTargets = 0

local function newEspObjects()
	local objects = {}
	objects.tracer = create("Frame", {
		Name = "Tracer",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = ENEMY,
		BackgroundTransparency = 0.4,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 1,
	}, espGui)
	objects.fill = create("Frame", {
		Name = "Fill",
		BackgroundColor3 = ENEMY,
		BackgroundTransparency = 0.9,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 2,
	}, espGui)
	corner(objects.fill, 2)
	objects.box = create("Frame", {
		Name = "Box",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 3,
	}, espGui)
	corner(objects.box, 2)
	objects.boxStroke = stroke(objects.box, ENEMY, 1.5, 0.05)
	objects.healthBg = create("Frame", {
		Name = "HealthBg",
		BackgroundColor3 = Color3.fromRGB(10, 12, 18),
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 4,
	}, espGui)
	corner(objects.healthBg, 2)
	objects.healthFill = create("Frame", {
		Name = "HealthFill",
		Size = UDim2.new(1, 0, 1, 0),
		Position = UDim2.new(0, 0, 1, 0),
		AnchorPoint = Vector2.new(0, 1),
		BackgroundColor3 = GOOD,
		BorderSizePixel = 0,
	}, objects.healthBg)
	corner(objects.healthFill, 2)
	objects.name = label(espGui, {
		Name = "Name",
		Size = UDim2.fromOffset(200, 16),
		TextSize = 13,
		Font = Enum.Font.GothamBold,
		TextColor3 = Color3.fromRGB(255, 255, 255),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextStrokeTransparency = 0.35,
		TextStrokeColor3 = Color3.fromRGB(0, 0, 0),
		Visible = false,
		ZIndex = 5,
	})
	objects.highlight = nil
	objects.highlightFailed = false
	objects.lastText = nil
	objects.lastBucket = -1
	return objects
end

local function hideEspObjects(objects)
	if not objects then
		return
	end
	for _, key in ipairs({ "box", "fill", "healthBg", "name", "tracer" }) do
		local item = objects[key]
		if item then
			item.Visible = false
		end
	end
	if objects.highlight then
		pcall(function()
			objects.highlight.Enabled = false
		end)
	end
end

local function destroyEspObjects(objects)
	if not objects then
		return
	end
	for _, key in ipairs({ "box", "fill", "healthBg", "name", "tracer" }) do
		local item = objects[key]
		if item then
			pcall(function()
				item:Destroy()
			end)
		end
	end
	if objects.highlight then
		pcall(function()
			objects.highlight:Destroy()
		end)
	end
end

local function syncHighlight(objects, model, color)
	if not objects.highlight or objects.highlight.Parent ~= model then
		if objects.highlight then
			objects.highlight:Destroy()
		end
		local highlight = Instance.new("Highlight")
		highlight.FillTransparency = 0.72
		highlight.OutlineTransparency = 0.05
		highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		highlight.Parent = model
		objects.highlight = highlight
	end
	objects.highlight.Enabled = true
	objects.highlight.FillColor = color
	objects.highlight.OutlineColor = color
end

local function updateTargetEsp(target, cam, viewport, seen)
	local model = target.model
	seen[model] = true

	local teammate = false
	if target.player then
		teammate = isTeammate(target.player)
	end
	local isEnemy = true
	local color = ENEMY
	if target.player and teammate then
		isEnemy = false
		color = ALLY
	elseif target.isNpc then
		color = NPC_COLOR
	end

	local objects = espCache[model]
	local box = nil
	local hum, root, head = target.hum, target.root, target.head
	local allowed = (not teammate) or (not State.espTeam)
	if allowed and root then
		local rootPos = root.Position
		local camPos = cam.CFrame.Position
		local dist = (rootPos - camPos).Magnitude
		if dist <= State.espDist then
			local topY = rootPos.Y + 2.5
			if head then
				topY = head.Position.Y + 0.5
			end
			local topSp = cam:WorldToViewportPoint(Vector3.new(rootPos.X, topY, rootPos.Z))
			local botSp = cam:WorldToViewportPoint(Vector3.new(rootPos.X, rootPos.Y - 2.8, rootPos.Z))
			if topSp.Z > 0 and botSp.Z > 0 then
				local y1 = math.clamp(topSp.Y, 0, viewport.Y)
				local y2 = math.clamp(botSp.Y, 0, viewport.Y)
				local h = y2 - y1
				local w = h * 0.48
				local midX = (topSp.X + botSp.X) * 0.5
				local left = midX - w * 0.5
				if h >= 8 and w >= 6 and left < viewport.X and left + w > 0 then
					box = { x = left, y = y1, w = w, h = h, midX = midX, bottom = y2, dist = dist }
				end
			end
		end
	end

	if not box then
		if objects then
			hideEspObjects(objects)
		end
		return false, false
	end

	if not objects then
		objects = newEspObjects()
		espCache[model] = objects
	end

	-- Leuchten (Highlight): Fehler hier duerfen das ESP nicht stoppen
	if State.espGlow and not objects.highlightFailed then
		local okH = pcall(syncHighlight, objects, model, color)
		if not okH and not objects.highlight then
			objects.highlightFailed = true
		end
	elseif objects.highlight then
		objects.highlight.Enabled = false
	end

	-- Box + Fuellung
	local showBox = State.espBox and true or false
	objects.box.Position = UDim2.fromOffset(box.x, box.y)
	objects.box.Size = UDim2.fromOffset(box.w, box.h)
	objects.box.Visible = showBox
	objects.boxStroke.Color = color
	objects.boxStroke.Enabled = showBox
	objects.fill.Position = UDim2.fromOffset(box.x, box.y)
	objects.fill.Size = UDim2.fromOffset(box.w, box.h)
	objects.fill.BackgroundColor3 = color
	objects.fill.Visible = showBox and (State.espFill and true or false)

	-- Lebensbalken
	local health = tonumber(hum and hum.Health) or 1
	local maxHealth = tonumber(hum and hum.MaxHealth) or 1
	if maxHealth <= 0 then
		maxHealth = 1
	end
	local pct = math.clamp(health / maxHealth, 0, 1)
	objects.healthBg.Position = UDim2.fromOffset(box.x - 7, box.y)
	objects.healthBg.Size = UDim2.fromOffset(3, box.h)
	objects.healthBg.Visible = State.espHealth and true or false
	objects.healthFill.Size = UDim2.new(1, 0, pct, 0)
	local bucket = math.floor(pct * 20 + 0.5)
	if bucket ~= objects.lastBucket then
		objects.lastBucket = bucket
		objects.healthFill.BackgroundColor3 = BAD:Lerp(GOOD, pct)
	end

	-- Name + Distanz (Text nur bei Aenderung schreiben)
	local displayName = model.Name
	if target.player then
		displayName = target.player.Name
	end
	local text = string.format("%s  ·  %dm", displayName, math.floor(box.dist * 0.28 + 0.5))
	if text ~= objects.lastText then
		objects.lastText = text
		objects.name.Text = text
	end
	objects.name.Position = UDim2.fromOffset(box.midX - 100, box.y - 19)
	objects.name.Visible = State.espName and true or false

	-- Tracer
	if State.espTracer then
		local ax, ay = viewport.X * 0.5, viewport.Y
		local bx, by = box.midX, box.bottom
		local dx, dy = bx - ax, by - ay
		local length = math.sqrt(dx * dx + dy * dy)
		if length > 1 then
			objects.tracer.Position = UDim2.fromOffset((ax + bx) * 0.5, (ay + by) * 0.5)
			objects.tracer.Size = UDim2.fromOffset(length, 1.5)
			objects.tracer.Rotation = math.deg(math.atan2(dy, dx))
			objects.tracer.BackgroundColor3 = color
			objects.tracer.Visible = true
		else
			objects.tracer.Visible = false
		end
	else
		objects.tracer.Visible = false
	end

	return true, isEnemy
end

-- Marker am aktuellen Aimbot-Ziel -------------------------------------------------

local aimMarker = create("Frame", {
	Name = "AimMarker",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Size = UDim2.fromOffset(11, 11),
	BackgroundTransparency = 1,
	Rotation = 45,
	Visible = false,
	ZIndex = 6,
}, espGui)
corner(aimMarker, 2)
local aimMarkerStroke = stroke(aimMarker, ACCENT, 1.5, 0.05)

local function updateAimMarker(cam)
	local model = aimState.model
	local point = aimState.point
	if not State.aimOn or not model or not point or model.Parent == nil then
		aimMarker.Visible = false
		return
	end
	local sp = cam:WorldToViewportPoint(point)
	if sp.Z and sp.Z > 0 then
		aimMarker.Position = UDim2.fromOffset(sp.X, sp.Y)
		aimMarkerStroke.Color = ENEMY
		aimMarker.Visible = true
	else
		aimMarker.Visible = false
	end
end

local function stepEsp(dt)
	frameCount += 1
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	if espGui.Enabled ~= true then
		espGui.Enabled = true
	end
	local viewport = cam.ViewportSize
	pcall(updateAimMarker, cam)

	local enemies = 0
	seenModels = {}
	if State.espOn then
		for _, target in ipairs(getTargets(State.espNpc)) do
			local ok, shown, isEnemy = pcall(updateTargetEsp, target, cam, viewport, seenModels)
			if ok then
				if shown and isEnemy then
					enemies += 1
				end
			else
				noteError("ESP-Ziel", shown)
			end
		end
		for model, objects in pairs(espCache) do
			if not seenModels[model] then
				pcall(hideEspObjects, objects)
				if model.Parent == nil then
					pcall(destroyEspObjects, objects)
					espCache[model] = nil
				end
			end
		end
	else
		for _, objects in pairs(espCache) do
			pcall(hideEspObjects, objects)
		end
	end
	visibleEnemies = enemies
	playerTargets = countPlayerTargets()
end

local function onEspStep(dt)
	local ok, err = xpcall(stepEsp, debug.traceback, dt)
	if not ok then
		noteError("ESP", err)
	end
end

-- Start, Status & Beenden ----------------------------------------------------------

local alive = true
local playerRemovingConn = Players.PlayerRemoving:Connect(function(player)
	local char = player.Character
	local objects = char and espCache[char]
	if objects then
		pcall(destroyEspObjects, objects)
		espCache[char] = nil
	end
end)

if State.aimNpc or State.espNpc then
	pcall(refreshNpcList)
end

RunService:BindToRenderStep(AIM_STEP, Enum.RenderPriority.Last.Value, onAimStep)
RunService:BindToRenderStep(ESP_STEP, Enum.RenderPriority.Last.Value - 1, onEspStep)

task.spawn(function()
	while alive do
		if State.aimNpc or State.espNpc then
			pcall(refreshNpcList)
		end
		task.wait(2)
	end
end)

task.spawn(function()
	local lastAt = os.clock()
	local lastFrames = 0
	while alive do
		task.wait(0.5)
		local now = os.clock()
		local elapsed = now - lastAt
		if elapsed > 0.1 then
			fps = math.floor((frameCount - lastFrames) / elapsed + 0.5)
			lastAt = now
			lastFrames = frameCount
			Astro.setFps(fps)
		end
		local hasAim = aimState.model ~= nil and aimState.model.Parent ~= nil
		local parts = {
			"v" .. Astro.CONFIG.Version,
			"Spieler: " .. tostring(playerTargets),
			"Bots: " .. tostring(npcCount),
			"ESP-Ziele: " .. tostring(visibleEnemies),
			"Aimbot: " .. (if State.aimOn then "AN" else "AUS"),
			"ESP: " .. (if State.espOn then "AN" else "AUS"),
			"FPS: " .. tostring(fps),
		}
		if hasAim and aimState.name then
			table.insert(parts, "Ziel: " .. aimState.name)
		end
		table.insert(parts, "Fehler: " .. tostring(lastError or "keiner"))
		Astro.setDiag(table.concat(parts, "  ·  "))
		Astro.pushStats({
			players = playerTargets,
			bots = npcCount,
			targets = visibleEnemies,
			aimTarget = if hasAim then aimState.name else nil,
			aimPx = if hasAim then aimState.px else nil,
			fps = fps,
			aimOn = State.aimOn,
			espOn = State.espOn,
		})
	end
end)

local mountOk, mountErr = pcall(Astro.mount)
if not mountOk then
	noteError("UI", mountErr)
end

local function unload()
	alive = false
	pcall(function()
		RunService:UnbindFromRenderStep(AIM_STEP)
	end)
	pcall(function()
		RunService:UnbindFromRenderStep(ESP_STEP)
	end)
	pcall(function()
		playerRemovingConn:Disconnect()
	end)
	for model, objects in pairs(espCache) do
		pcall(destroyEspObjects, objects)
		espCache[model] = nil
	end
	pcall(function()
		Astro.uiGui:Destroy()
	end)
	pcall(function()
		Astro.espGui:Destroy()
	end)
	pcall(function()
		Astro.overlayGui:Destroy()
	end)
end

if type(getgenv) == "function" then
	getgenv().AstroHubUnload = unload
end
