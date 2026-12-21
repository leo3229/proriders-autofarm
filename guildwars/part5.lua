-- ============================================================================
--  ASTRO HUB · v6.1 · Teil 5/6 · Logik: Ziele, Aimbot, ESP, Status, Beenden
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


local TEAM_ATTRS = { "Team", "TeamName", "Clan", "Guild" }

local function readTeamValue(player)
	for _, name in ipairs(TEAM_ATTRS) do
		local ok, v = pcall(player.GetAttribute, player, name)
		if ok and v ~= nil and v ~= false and v ~= 0 and v ~= "" and v ~= "None" then
			return tostring(v)
		end
	end
	local stats = player:FindFirstChild("leaderstats")
	for _, name in ipairs(stats and TEAM_ATTRS or {}) do
		local item = stats:FindFirstChild(name)
		if item and item:IsA("ValueBase") then
			local text = tostring(item.Value)
			if text ~= "" and text ~= "0" and text ~= "None" then
				return text
			end
		end
	end
	return nil
end

local function isTeammate(player)
	if player == nil or player == lp then
		return false
	end
	local ok, result = pcall(function()
		if lp.Team ~= nil and player.Team ~= nil and lp.Team == player.Team then
			return true
		end
		if lp.TeamColor ~= nil and player.TeamColor ~= nil and lp.TeamColor ~= Enum.TeamColor.White and lp.TeamColor == player.TeamColor then
			return true
		end
		local mine = readTeamValue(lp)
		if mine ~= nil then
			local theirs = readTeamValue(player)
			return theirs ~= nil and theirs == mine
		end
		return false
	end)
	return ok and result == true
end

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


local targets = {}
local targetsAt = 0
local targetsDirty = true
local targetStats = { total = 0, force = 0 }

local function refreshTargets()
	targetsDirty = false
	targetsAt = os.clock()
	local list = {}
	local total, force = 0, 0
	for _, player in ipairs(Players:GetPlayers()) do
		if player ~= lp then
			total += 1
			local okC, char, hum, root, head = pcall(characterInfo, player)
			if okC and char then
				if char:FindFirstChildOfClass("ForceField") then
					force += 1
				else
					list[#list + 1] = { model = char, player = player, hum = hum, root = root, head = head }
				end
			end
		end
	end
	targets = list
	targetStats.total = total
	targetStats.force = force
end

local function getTargets(force)
	if force or targetsDirty or os.clock() - targetsAt > 0.1 then
		local okR, err = pcall(refreshTargets)
		if not okR then
			noteError("Ziele", err)
			targets = {}
			targetsAt = os.clock()
		end
	end
	return targets
end


local fovRing = create("Frame", { Name = "FovRing", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(0, 0), BackgroundTransparency = 1, Visible = false, ZIndex = 7 }, espGui)
corner(fovRing, 999)
local fovRingStroke = stroke(fovRing, ACCENT, 1.5, 0.45)
local fovDrawn = -1

local crossDot = create("Frame", { Name = "CrossDot", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(4, 4), BackgroundColor3 = Color3.fromRGB(255, 255, 255), BorderSizePixel = 0, Visible = false, ZIndex = 8 }, espGui)
corner(crossDot, 999)
stroke(crossDot, Color3.fromRGB(0, 0, 0), 1, 0.35)

-- Wand-Check aus Teil 1 (Strahl vom Kopf, ueberspringt Spieler/NPCs, Glas, Deko)
local hasLineOfSight = Astro.hasLineOfSight

local function aimPointFor(char, root, head, partName)
	if partName == "Kopf" then
		if head then
			return head.Position
		end
		return root.Position + Vector3.new(0, 2, 0)
	elseif partName == "Brust" then
		local torso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
		if torso and torso:IsA("BasePart") then
			return torso.Position
		end
		return root.Position + Vector3.new(0, 1.4, 0)
	end
	return root.Position + Vector3.new(0, 0.4, 0)
end

local aimState = { model = nil, name = nil, point = nil, px = nil }

local function clearAimState()
	aimState.model, aimState.name, aimState.point, aimState.px = nil, nil, nil, nil
end

local aimScan = { field = 0, wall = 0 }

local function findAimTarget(cam, viewport)
	local centerX, centerY = viewport.X * 0.5, viewport.Y * 0.5
	local fovPx = State.aimFov * (viewport.Y / 720)
	local camPos = cam.CFrame.Position
	local lead = tonumber(State.aimPredict) or 0
	local bestTarget, bestPoint, bestPx, bestScore = nil, nil, nil, math.huge
	local inField, blocked = 0, 0
	for _, target in ipairs(getTargets()) do
		local okT, errT = pcall(function()
			if State.aimTeam and isTeammate(target.player) then
				return
			end
			local char, root, head = target.model, target.root, target.head
			local dist = (root.Position - camPos).Magnitude
			if dist > State.aimRange then
				return
			end
			local point = aimPointFor(char, root, head, State.aimPart)
			if lead > 0 then
				local okV, vel = pcall(function()
					return root.AssemblyLinearVelocity
				end)
				if okV and vel then
					point = point + vel * lead
				end
			end
			local sp = cam:WorldToViewportPoint(point)
			if not (sp.Z and sp.Z > 0.1) then
				return
			end
			local dx, dy = sp.X - centerX, sp.Y - centerY
			local px = math.sqrt(dx * dx + dy * dy)
			if px > fovPx then
				return
			end
			inField += 1
			local score = px + dist * 0.015
			if target.model == aimState.model then
				score = score * 0.65 -- Hysterese: aktuelles Ziel halten
			end
			if score >= bestScore then
				return
			end
			if State.aimWall and not hasLineOfSight(camPos, point, char) then
				blocked += 1
				return
			end
			bestScore, bestTarget, bestPoint, bestPx = score, target, point, px
		end)
		if not okT then
			noteError("Ziel", errT)
		end
	end
	aimScan.field, aimScan.wall = inField, blocked
	return bestTarget, bestPoint, bestPx
end

local AIM_STEP = "AstroHubAimbot"
local ESP_STEP = "AstroHubEsp"
local AIM_DEADZONE = 1.5

local function stepAimbot(dt)
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local viewport = cam.ViewportSize
	local cx, cy = math.floor(viewport.X * 0.5), math.floor(viewport.Y * 0.5)

	local showCircle = State.aimOn and State.aimCircle
	fovRing.Visible = showCircle and true or false
	if showCircle then
		fovRing.Position = UDim2.fromOffset(cx, cy)
		local r = math.floor(State.aimFov * (viewport.Y / 720) + 0.5)
		if r ~= fovDrawn then
			fovDrawn = r
			fovRing.Size = UDim2.fromOffset(r * 2, r * 2)
		end
	end
	local showCross = State.aimOn and State.aimCross
	crossDot.Visible = showCross and true or false
	if showCross then
		crossDot.Position = UDim2.fromOffset(cx, cy)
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
	local okCam, errCam = pcall(function()
		cam.CFrame = CFrame.lookAt(camPos, camPos + newLook.Unit)
	end)
	if not okCam then
		noteError("Kamera", errCam)
	end
end

local function onAimStep(dt)
	local ok, err = xpcall(stepAimbot, debug.traceback, dt)
	if not ok then
		noteError("Aimbot", err)
	end
end

Astro.api = {
	getTargets = getTargets,
	isTeammate = isTeammate,
	hasLineOfSight = hasLineOfSight,
	aimPointFor = aimPointFor,
}


local espCache = {}
local seenModels = {}
local frameCount = 0
local fps = 60
local visibleEnemies = 0
local playerTargets = 0

local function newEspObjects()
	local objects = { last = {}, hidden = false }
	objects.tracer = create("Frame", { Name = "Tracer", AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = ENEMY, BackgroundTransparency = 0.4, BorderSizePixel = 0, Visible = false, ZIndex = 1 }, espGui)
	objects.fill = create("Frame", { Name = "Fill", BackgroundColor3 = ENEMY, BackgroundTransparency = 0.9, BorderSizePixel = 0, Visible = false, ZIndex = 2 }, espGui)
	corner(objects.fill, 2)
	objects.box = create("Frame", { Name = "Box", BackgroundTransparency = 1, BorderSizePixel = 0, Visible = false, ZIndex = 3 }, espGui)
	corner(objects.box, 2)
	objects.boxStroke = stroke(objects.box, ENEMY, 1.5, 0.05)
	objects.healthBg = create("Frame", { Name = "HealthBg", BackgroundColor3 = Color3.fromRGB(10, 12, 18), BackgroundTransparency = 0.2, BorderSizePixel = 0, Visible = false, ZIndex = 4 }, espGui)
	corner(objects.healthBg, 2)
	objects.healthFill = create("Frame", { Name = "HealthFill", Size = UDim2.new(1, 0, 1, 0), Position = UDim2.new(0, 0, 1, 0), AnchorPoint = Vector2.new(0, 1), BackgroundColor3 = GOOD, BorderSizePixel = 0 }, objects.healthBg)
	corner(objects.healthFill, 2)
	objects.name = label(espGui, { Name = "Name", Size = UDim2.fromOffset(220, 16), TextSize = 13, Font = Enum.Font.GothamBold, TextColor3 = Color3.fromRGB(255, 255, 255), TextXAlignment = Enum.TextXAlignment.Center, TextStrokeTransparency = 0.35, TextStrokeColor3 = Color3.fromRGB(0, 0, 0), Visible = false, ZIndex = 5 })
	objects.highlight = nil
	objects.highlightFailed = false
	objects.lastText = nil
	objects.lastBucket = -1
	return objects
end

local function hideEspObjects(objects)
	if not objects or objects.hidden then
		return
	end
	objects.hidden = true
	objects.last = {}
	for _, key in ipairs({ "box", "fill", "healthBg", "name", "tracer" }) do
		local item = objects[key]
		if item then
			item.Visible = false
		end
	end
	if objects.highlight and objects.highlight.Enabled then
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

	local teammate = isTeammate(target.player)
	local isEnemy = not teammate
	local color = teammate and ALLY or ENEMY
	local allowed = (not teammate) or (not State.espTeam)

	local objects = espCache[model]
	local box = nil
	local hum, root, head = target.hum, target.root, target.head
	if allowed and root then
		local rootPos = root.Position
		local camPos = cam.CFrame.Position
		local dist = (rootPos - camPos).Magnitude
		if dist <= State.espDist then
			local topY = rootPos.Y + 2.6
			if head then
				topY = head.Position.Y + 0.6
			end
			local topSp = cam:WorldToViewportPoint(Vector3.new(rootPos.X, topY, rootPos.Z))
			local botSp = cam:WorldToViewportPoint(Vector3.new(rootPos.X, rootPos.Y - 2.8, rootPos.Z))
			if topSp.Z > 0 and botSp.Z > 0 then
				local y1 = math.clamp(topSp.Y, 0, viewport.Y)
				local y2 = math.clamp(botSp.Y, 0, viewport.Y)
				local h = y2 - y1
				local w = h * 0.5
				local midX = (topSp.X + botSp.X) * 0.5
				local left = midX - w * 0.5
				if h >= 8 and w >= 6 and left < viewport.X and left + w > 0 then
					box = { x = math.floor(left + 0.5), y = math.floor(y1 + 0.5), w = math.floor(w + 0.5), h = math.floor(h + 0.5), midX = midX, bottom = y2, dist = dist }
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
	objects.hidden = false
	local last = objects.last
	local function put(key, el, prop, value)
		if last[key] ~= value then
			last[key] = value
			el[prop] = value
		end
	end

	if State.espGlow and not objects.highlightFailed then
		local okH = pcall(syncHighlight, objects, model, color)
		if not okH and not objects.highlight then
			objects.highlightFailed = true
		end
	elseif objects.highlight and objects.highlight.Enabled then
		pcall(function()
			objects.highlight.Enabled = false
		end)
	end

	local bpos = UDim2.fromOffset(box.x, box.y)
	local bsize = UDim2.fromOffset(box.w, box.h)
	local showBox = State.espBox and true or false
	put("bpos", objects.box, "Position", bpos)
	put("bsize", objects.box, "Size", bsize)
	put("bvis", objects.box, "Visible", showBox)
	put("bcol", objects.boxStroke, "Color", color)
	put("ben", objects.boxStroke, "Enabled", showBox)
	put("fpos", objects.fill, "Position", bpos)
	put("fsize", objects.fill, "Size", bsize)
	put("fcol", objects.fill, "BackgroundColor3", color)
	put("fvis", objects.fill, "Visible", showBox and (State.espFill and true or false))

	local health = tonumber(hum and hum.Health) or 1
	local maxHealth = tonumber(hum and hum.MaxHealth) or 1
	if maxHealth <= 0 then
		maxHealth = 1
	end
	local pct = math.clamp(health / maxHealth, 0, 1)
	put("hpos", objects.healthBg, "Position", UDim2.fromOffset(box.x - 7, box.y))
	put("hsize", objects.healthBg, "Size", UDim2.fromOffset(3, box.h))
	put("hvis", objects.healthBg, "Visible", State.espHealth and true or false)
	put("hfill", objects.healthFill, "Size", UDim2.new(1, 0, pct, 0))
	local bucket = math.floor(pct * 20 + 0.5)
	if bucket ~= objects.lastBucket then
		objects.lastBucket = bucket
		put("hcol", objects.healthFill, "BackgroundColor3", BAD:Lerp(GOOD, pct))
	end

	local text = string.format("%s  ·  %dm", target.player.Name, math.floor(box.dist * 0.28 + 0.5))
	put("npos", objects.name, "Position", UDim2.fromOffset(math.floor(box.midX - 110 + 0.5), box.y - 19))
	put("ntext", objects.name, "Text", text)
	put("nvis", objects.name, "Visible", State.espName and true or false)

	if State.espTracer then
		local ax, ay = viewport.X * 0.5, viewport.Y
		local bx, by = box.midX, box.bottom
		local dx, dy = bx - ax, by - ay
		local length = math.sqrt(dx * dx + dy * dy)
		if length > 1 then
			put("tpos", objects.tracer, "Position", UDim2.fromOffset(math.floor((ax + bx) * 0.5 + 0.5), math.floor((ay + by) * 0.5 + 0.5)))
			put("tsize", objects.tracer, "Size", UDim2.fromOffset(math.floor(length + 0.5), 1.5))
			put("trot", objects.tracer, "Rotation", math.deg(math.atan2(dy, dx)))
			put("tcol", objects.tracer, "BackgroundColor3", color)
			put("tvis", objects.tracer, "Visible", true)
		else
			put("tvis", objects.tracer, "Visible", false)
		end
	else
		put("tvis", objects.tracer, "Visible", false)
	end

	return true, isEnemy
end

local aimMarker = create("Frame", { Name = "AimMarker", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(11, 11), BackgroundTransparency = 1, Rotation = 45, Visible = false, ZIndex = 6 }, espGui)
corner(aimMarker, 2)
local aimMarkerStroke = stroke(aimMarker, ACCENT, 1.5, 0.05)

local function updateAimMarker(cam)
	local model = aimState.model
	local point = aimState.point
	if not State.aimOn or not model or not point or model.Parent == nil then
		if aimMarker.Visible then
			aimMarker.Visible = false
		end
		return
	end
	local sp = cam:WorldToViewportPoint(point)
	if sp.Z and sp.Z > 0 then
		aimMarker.Position = UDim2.fromOffset(math.floor(sp.X + 0.5), math.floor(sp.Y + 0.5))
		aimMarkerStroke.Color = ENEMY
		aimMarker.Visible = true
	elseif aimMarker.Visible then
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
	local okM, errM = pcall(updateAimMarker, cam)
	if not okM then
		noteError("Marker", errM)
	end

	local enemies = 0
	seenModels = {}
	if State.espOn then
		for _, target in ipairs(getTargets()) do
			local ok, shown, isEnemy = pcall(updateTargetEsp, target, cam, viewport, seenModels)
			if ok then
				if shown and isEnemy then
					enemies += 1
				end
			else
				noteError("ESP-Ziel", shown)
				local objects = target.model and espCache[target.model]
				if objects then
					pcall(hideEspObjects, objects)
				end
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
	playerTargets = #getTargets()
end

local function onEspStep(dt)
	local ok, err = xpcall(stepEsp, debug.traceback, dt)
	if not ok then
		noteError("ESP", err)
	end
end


local alive = true

local function watchPlayer(player)
	if player == lp then
		return
	end
	pcall(function()
		player.CharacterAdded:Connect(function() targetsDirty = true end)
	end)
	pcall(function()
		player.CharacterRemoving:Connect(function() targetsDirty = true end)
	end)
end
for _, player in ipairs(Players:GetPlayers()) do
	watchPlayer(player)
end
pcall(function()
	Players.PlayerAdded:Connect(function(player)
		targetsDirty = true
		watchPlayer(player)
	end)
end)
local playerRemovingConn = Players.PlayerRemoving:Connect(function(player)
	targetsDirty = true
	local char = player.Character
	local objects = char and espCache[char]
	if objects then
		pcall(destroyEspObjects, objects)
		espCache[char] = nil
	end
end)

RunService:BindToRenderStep(AIM_STEP, Enum.RenderPriority.Last.Value, onAimStep)
RunService:BindToRenderStep(ESP_STEP, Enum.RenderPriority.Last.Value - 1, onEspStep)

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
			"Spieler: " .. tostring(playerTargets) .. "/" .. tostring(targetStats.total),
			"ESP-Ziele: " .. tostring(visibleEnemies),
			"Aimbot: " .. (if State.aimOn then "AN" else "AUS") .. (if State.aimOn then " (" .. aimScan.field .. " Feld, " .. aimScan.wall .. " Wand)" else ""),
			"ESP: " .. (if State.espOn then "AN" else "AUS"),
			"FPS: " .. tostring(fps),
		}
		if targetStats.force > 0 then
			table.insert(parts, "ForceField: " .. targetStats.force)
		end
		if Astro.silentStatus then
			table.insert(parts, Astro.silentStatus())
		end
		if hasAim and aimState.name then
			table.insert(parts, "Ziel: " .. aimState.name)
		end
		table.insert(parts, "Fehler: " .. tostring(lastError or "keiner"))
		Astro.setDiag(table.concat(parts, "  ·  "))
		Astro.pushStats({
			players = playerTargets,
			targets = visibleEnemies,
			aimTarget = if hasAim then aimState.name else nil,
			aimPx = if hasAim then aimState.px else nil,
			fps = fps,
			aimOn = State.aimOn,
			espOn = State.espOn,
			silentOn = State.silentOn,
			silentStatus = (Astro.silentStatus and Astro.silentStatus()) or "",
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
		if Astro.uninstallSilent then
			Astro.uninstallSilent()
		end
	end)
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
