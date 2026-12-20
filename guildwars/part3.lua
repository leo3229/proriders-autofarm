-- ============================================================================
--  ASTRO HUB · Teil 3/3 · Logik: ESP, Aimbot, FPS/Status, Beenden
-- ============================================================================

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local lp = Players.LocalPlayer

local State = Astro.State
local espGui = Astro.espGui
local create = Astro.create
local corner = Astro.corner
local label = Astro.label

local ACCENT = Color3.fromRGB(92, 200, 255)
local GOOD = Color3.fromRGB(84, 230, 160)
local BAD = Color3.fromRGB(255, 96, 116)
local ENEMY = Color3.fromRGB(255, 92, 116)
local ALLY = Color3.fromRGB(92, 200, 255)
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
	local text = tostring(err)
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

-- Team & Charaktere ---------------------------------------------------------------

local function isTeammate(player)
	if player == lp then
		return false
	end
	if lp.Team and player.Team then
		return lp.Team == player.Team
	end
	if lp.TeamColor and player.TeamColor and lp.TeamColor ~= Enum.TeamColor.White then
		return lp.TeamColor == player.TeamColor
	end
	return false
end

-- Liefert Charakter, Humanoid (optional), Wurzelteil und Kopf (optional).
local function characterInfo(player)
	local char = player.Character
	if not char then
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

-- Aimbot -------------------------------------------------------------------------

local fovFrame = create("Frame", {
	Name = "FovCircle",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Size = UDim2.fromOffset(0, 0),
	BackgroundTransparency = 1,
	Visible = false,
}, espGui)
local fovDots = {}
for index = 1, 36 do
	local dot = create("Frame", {
		Size = UDim2.fromOffset(4, 4),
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

local aimRayParams = RaycastParams.new()
aimRayParams.FilterType = Enum.RaycastFilterType.Exclude
local aimIgnore = {}

local function hasLineOfSight(camPos, targetPos, targetChar)
	table.clear(aimIgnore)
	if lp.Character then
		table.insert(aimIgnore, lp.Character)
	end
	table.insert(aimIgnore, targetChar)
	aimRayParams.FilterDescendantsInstances = aimIgnore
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

local function findAimTarget(cam, viewport)
	local centerX, centerY = viewport.X * 0.5, viewport.Y * 0.5
	local fovPx = State.aimFov * (viewport.Y / 720)
	local camPos = cam.CFrame.Position
	local bestPlayer, bestPoint, bestScore = nil, nil, math.huge
	for _, player in ipairs(Players:GetPlayers()) do
		if player ~= lp and not (State.aimTeam and isTeammate(player)) then
			local char, _, root, head = characterInfo(player)
			if char then
				local dist = (root.Position - camPos).Magnitude
				if dist <= State.aimRange then
					local point = aimPointFor(char, root, head)
					local screenPos = cam:WorldToViewportPoint(point)
					if screenPos.Z > 0 then
						local dx, dy = screenPos.X - centerX, screenPos.Y - centerY
						local screenDist = math.sqrt(dx * dx + dy * dy)
						if screenDist <= fovPx and screenDist < bestScore then
							if not State.aimWall or hasLineOfSight(camPos, point, char) then
								bestScore = screenDist
								bestPlayer = player
								bestPoint = point
							end
						end
					end
				end
			end
		end
	end
	return bestPlayer, bestPoint
end

local lastTarget = nil
local AIM_STEP = "AstroHubAimbot"
local ESP_STEP = "AstroHubEsp"

local function stepAimbot(dt)
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local viewport = cam.ViewportSize
	local showCircle = State.aimOn and State.aimCircle
	fovFrame.Visible = showCircle
	if showCircle then
		fovFrame.Position = UDim2.fromOffset(viewport.X * 0.5, viewport.Y * 0.5)
		drawFovCircle(State.aimFov * (viewport.Y / 720))
	end

	local holdOk = true
	if State.aimHold then
		holdOk = UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
	end
	if not State.aimOn or not holdOk then
		lastTarget = nil
		return
	end

	local target, point = findAimTarget(cam, viewport)
	lastTarget = target
	if not point then
		return
	end
	local camPos = cam.CFrame.Position
	local toPoint = point - camPos
	if toPoint.Magnitude < 0.5 then
		return
	end
	local step = 1 - (1 - State.aimSmooth) ^ (math.clamp(dt, 0.001, 0.1) * 60)
	local newLook = cam.CFrame.LookVector:Lerp(toPoint.Unit, step)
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
local frameCount = 0
local fps = 60
local visibleEnemies = 0

local function newEspObjects()
	local objects = {}
	objects.box = create("Frame", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Visible = false,
	}, espGui)
	corner(objects.box, 2)
	objects.boxStroke = stroke(objects.box, ENEMY, 1.5, 0.05)
	objects.fill = create("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = ENEMY,
		BackgroundTransparency = 0.9,
		BorderSizePixel = 0,
		Visible = false,
	}, espGui)
	corner(objects.fill, 2)
	objects.healthBg = create("Frame", {
		BackgroundColor3 = Color3.fromRGB(10, 12, 18),
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		Visible = false,
	}, espGui)
	corner(objects.healthBg, 2)
	objects.healthFill = create("Frame", {
		Size = UDim2.new(1, 0, 1, 0),
		Position = UDim2.new(0, 0, 1, 0),
		AnchorPoint = Vector2.new(0, 1),
		BackgroundColor3 = GOOD,
		BorderSizePixel = 0,
	}, objects.healthBg)
	corner(objects.healthFill, 2)
	objects.name = label(espGui, {
		Size = UDim2.fromOffset(180, 16),
		TextSize = 13,
		Font = Enum.Font.GothamBold,
		TextColor3 = Color3.fromRGB(255, 255, 255),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextStrokeTransparency = 0.35,
		TextStrokeColor3 = Color3.fromRGB(0, 0, 0),
		Visible = false,
	})
	objects.tracer = create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = ENEMY,
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
		Visible = false,
	}, espGui)
	objects.highlight = nil
	return objects
end

local function hideEspObjects(objects)
	objects.box.Visible = false
	objects.fill.Visible = false
	objects.healthBg.Visible = false
	objects.name.Visible = false
	objects.tracer.Visible = false
	if objects.highlight then
		objects.highlight.Enabled = false
	end
end

local function destroyEspObjects(objects)
	for _, key in ipairs({ "box", "fill", "healthBg", "name", "tracer" }) do
		local item = objects[key]
		if item then
			item:Destroy()
		end
	end
	if objects.highlight then
		objects.highlight:Destroy()
	end
end

local function updatePlayerEsp(player, cam, viewport)
	local objects = espCache[player]
	local box = nil
	local color = ENEMY
	local isEnemy = true
	local char = player.Character

	if player ~= lp and char then
		isEnemy = not isTeammate(player)
		if not isEnemy then
			color = ALLY
		end
		local allowed = isEnemy or not State.espTeam
		local found, hum, root, head = characterInfo(player)
		if allowed and found then
			local rootPos = root.Position
			local dist = (rootPos - cam.CFrame.Position).Magnitude
			if dist <= State.espDist then
				local headY = rootPos.Y + 2.6
				if head then
					headY = head.Position.Y + head.Size.Y * 0.5 + 0.4
				end
				local topSp = cam:WorldToViewportPoint(Vector3.new(rootPos.X, headY, rootPos.Z))
				local botSp = cam:WorldToViewportPoint(Vector3.new(rootPos.X, rootPos.Y - 2.9, rootPos.Z))
				if topSp.Z > 0 and botSp.Z > 0 then
					local y1 = math.clamp(topSp.Y, 0, viewport.Y)
					local y2 = math.clamp(botSp.Y, 0, viewport.Y)
					local h = y2 - y1
					local w = h * 0.48
					local midX = (topSp.X + botSp.X) * 0.5
					local left = midX - w * 0.5
					if h >= 8 and w >= 6 and left < viewport.X and left + w > 0 then
						box = {
							x = left,
							y = y1,
							w = w,
							h = h,
							midX = midX,
							bottom = y2,
							dist = dist,
							health = hum and hum.Health or 1,
							maxHealth = hum and hum.MaxHealth or 1,
						}
					end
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
		espCache[player] = objects
	end

	-- Leuchten
	if State.espGlow then
		if not objects.highlight or objects.highlight.Parent ~= char then
			if objects.highlight then
				objects.highlight:Destroy()
			end
			local highlight = Instance.new("Highlight")
			highlight.FillTransparency = 0.72
			highlight.OutlineTransparency = 0.05
			highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
			highlight.Parent = char
			objects.highlight = highlight
		end
		objects.highlight.Enabled = true
		objects.highlight.FillColor = color
		objects.highlight.OutlineColor = color
	elseif objects.highlight then
		objects.highlight.Enabled = false
	end

	-- Box + Füllung
	objects.box.Position = UDim2.fromOffset(box.x, box.y)
	objects.box.Size = UDim2.fromOffset(box.w, box.h)
	objects.box.Visible = State.espBox
	objects.boxStroke.Color = color
	objects.boxStroke.Enabled = State.espBox
	objects.fill.Position = UDim2.fromOffset(box.x, box.y)
	objects.fill.Size = UDim2.fromOffset(box.w, box.h)
	objects.fill.BackgroundColor3 = color
	objects.fill.Visible = State.espBox

	-- Lebensbalken
	local pct = math.clamp(box.health / math.max(box.maxHealth, 1), 0, 1)
	objects.healthBg.Position = UDim2.fromOffset(box.x - 7, box.y)
	objects.healthBg.Size = UDim2.fromOffset(3, box.h)
	objects.healthBg.Visible = State.espHealth
	objects.healthFill.Size = UDim2.new(1, 0, pct, 0)
	objects.healthFill.BackgroundColor3 = BAD:Lerp(GOOD, pct)

	-- Name + Distanz
	objects.name.Position = UDim2.fromOffset(box.midX - 90, box.y - 19)
	objects.name.Text = string.format("%s  ·  %dm", player.Name, math.floor(box.dist * 0.28 + 0.5))
	objects.name.Visible = State.espName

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

local function stepEsp(dt)
	frameCount += 1
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local enabled = State.espOn
	local enemies = 0
	if enabled then
		local viewport = cam.ViewportSize
		for _, player in ipairs(Players:GetPlayers()) do
			local shown, isEnemy = updatePlayerEsp(player, cam, viewport)
			if shown and isEnemy then
				enemies += 1
			end
		end
	else
		for _, objects in pairs(espCache) do
			hideEspObjects(objects)
		end
	end
	visibleEnemies = enemies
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
	local objects = espCache[player]
	if objects then
		pcall(destroyEspObjects, objects)
		espCache[player] = nil
	end
end)

RunService:BindToRenderStep(AIM_STEP, Enum.RenderPriority.Camera.Value + 1, onAimStep)
RunService:BindToRenderStep(ESP_STEP, Enum.RenderPriority.Camera.Value + 2, onEspStep)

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
		local parts = {
			"Ziele: " .. tostring(visibleEnemies),
			"Aimbot: " .. (if State.aimOn then "AN" else "AUS"),
			"ESP: " .. (if State.espOn then "AN" else "AUS"),
			"FPS: " .. tostring(fps),
		}
		if lastTarget then
			table.insert(parts, "Ziel: " .. lastTarget.Name)
		end
		table.insert(parts, "Fehler: " .. tostring(lastError or "keiner"))
		Astro.setDiag(table.concat(parts, "  ·  "))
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
	for player, objects in pairs(espCache) do
		pcall(destroyEspObjects, objects)
		espCache[player] = nil
	end
	pcall(function()
		if Astro.window then
			Astro.window:Destroy()
		end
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
