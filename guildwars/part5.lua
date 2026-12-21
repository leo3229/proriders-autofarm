-- ============================================================================
--  ASTRO HUB · v8.2 · Teil 5/7 · Charaktere, Ziele, Aimbot (jede Kamera)
-- ============================================================================

-- Spieler-Charakter finden ------------------------------------------------------

-- Liefert: char, hum, root, head · bei Fehlschlag nil, nil, nil, nil, Grund
function Astro.characterInfo(holder)
	if not holder then
		return nil, nil, nil, nil, "kein Char"
	end
	local char = holder
	if holder:IsA("Player") then
		char = holder.Character
	end
	if not char or not char:IsA("Model") or not char.Parent then
		return nil, nil, nil, nil, "kein Char"
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum and (tonumber(hum.Health) or 0) <= 0 then
		return nil, nil, nil, nil, "tot"
	end
	local root = char:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		root = char.PrimaryPart
	end
	if not (root and root:IsA("BasePart")) then
		root = char:FindFirstChildWhichIsA("BasePart")
	end
	if not root then
		return nil, nil, nil, nil, "kein Root"
	end
	local head = char:FindFirstChild("Head")
	if not (head and head:IsA("BasePart")) then
		head = nil
	end
	return char, hum, root, head
end

-- Charakter-Suche (Cache + Workspace-Scan) und resolveCharacter stehen in Teil 7.

-- Körperteile für die ESP-Box: alle BaseParts, aber keine Accessoires oder Tools.
local BOX_CORNERS = {
	{ -1, -1, -1 }, { -1, -1, 1 }, { -1, 1, -1 }, { -1, 1, 1 },
	{ 1, -1, -1 }, { 1, -1, 1 }, { 1, 1, -1 }, { 1, 1, 1 },
}

local function bodyParts(model)
	local list = {}
	local function visit(inst, depth)
		for _, child in ipairs(inst:GetChildren()) do
			if child:IsA("BasePart") then
				list[#list + 1] = child
			elseif depth < 3 and not (child:IsA("Accessory") or child:IsA("Accoutrement") or child:IsA("Tool")) then
				visit(child, depth + 1)
			end
		end
	end
	visit(model, 0)
	return list
end

-- Hülle aller Körperteile im Raum des Roots: ein Kasten für den Körper und
-- einer für den Kopf (8 Ecken je Kasten). Wird beim Ziel-Refresh berechnet;
-- die ESP-Box projiziert pro Frame nur diese Ecken.
local function charBox(root, parts, head)
	local okR, rcf = pcall(function()
		return root.CFrame
	end)
	local hasCF = okR and typeof(rcf) == "CFrame"
	local rp = root.Position
	local headGroup, bodyGroup = {}, {}
	local groups = head and { headGroup, bodyGroup } or { bodyGroup }
	local function add(group, x, y, z)
		if group.mnX == nil then
			group.mnX, group.mnY, group.mnZ = x, y, z
			group.mxX, group.mxY, group.mxZ = x, y, z
		else
			if x < group.mnX then group.mnX = x end
			if x > group.mxX then group.mxX = x end
			if y < group.mnY then group.mnY = y end
			if y > group.mxY then group.mxY = y end
			if z < group.mnZ then group.mnZ = z end
			if z > group.mxZ then group.mxZ = z end
		end
	end
	for _, part in ipairs(parts) do
		local okP, pos, size, cf = pcall(function()
			return part.Position, part.Size, part.CFrame
		end)
		if okP and pos and size then
			local group = (head ~= nil and part == head) and headGroup or bodyGroup
			local hx, hy, hz = size.X * 0.5, size.Y * 0.5, size.Z * 0.5
			local pHasCF = typeof(cf) == "CFrame"
			for _, c in ipairs(BOX_CORNERS) do
				local localPos = Vector3.new(c[1] * hx, c[2] * hy, c[3] * hz)
				local wp
				if pHasCF then
					wp = cf * localPos
				else
					wp = pos + localPos
				end
				local rel = wp
				if hasCF then
					rel = rcf:PointToObjectSpace(wp)
				else
					rel = wp - rp
				end
				add(group, rel.X, rel.Y, rel.Z)
			end
		end
	end
	local corners = {}
	for _, group in ipairs(groups) do
		if group.mnX ~= nil then
			for _, c in ipairs(BOX_CORNERS) do
				corners[#corners + 1] = Vector3.new(
					if c[1] < 0 then group.mnX else group.mxX,
					if c[2] < 0 then group.mnY else group.mxY,
					if c[3] < 0 then group.mnZ else group.mxZ
				)
			end
		end
	end
	if #corners == 0 then
		return nil
	end
	return { corners = corners }
end

-- Sichtlinie (Wand-Check) -------------------------------------------------------
-- Strahl vom eigenen Kopf zum Zielpunkt. Nur echte, undurchsichtige, kollidierende
-- Waende blockieren. Spieler-/NPC-Modelle, Fahrzeuge (auch vom Ziel), Glas, Deko,
-- nicht kollidierende Teile, unsichtbare Teile und Kamerateile werden uebersprungen.

local rayParams = RaycastParams.new()
pcall(function()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
end)
pcall(function()
	rayParams.IgnoreWater = true
end)

local function bodyModelOf(inst)
	local cur = inst
	for _ = 1, 8 do
		cur = cur.Parent
		if cur == nil then
			return nil
		end
		if cur:IsA("Model") and (Players:GetPlayerFromCharacter(cur) ~= nil or cur:FindFirstChildOfClass("Humanoid") ~= nil) then
			return cur
		end
	end
	return nil
end

-- "wall" = blockiert, "body" = Charakter/NPC, "skip" = Deko/Glas/Kamera
local function classifyHit(inst, cam)
	local ok, kind = pcall(function()
		if not inst:IsA("BasePart") then
			return "wall"
		end
		if cam and inst:IsDescendantOf(cam) then
			return "skip"
		end
		if inst.CanCollide == false then
			return "skip"
		end
		if (tonumber(inst.Transparency) or 0) >= 0.5 then
			return "skip"
		end
		if inst.Material == Enum.Material.Glass then
			return "skip"
		end
		if bodyModelOf(inst) then
			return "body"
		end
		return "wall"
	end)
	if ok then
		return kind
	end
	return "wall"
end

local function eyePosition(hint)
	local ok, pos = pcall(function()
		local char = lp.Character
		if not char then
			return nil
		end
		local head = char:FindFirstChild("Head")
		if head and head:IsA("BasePart") then
			return head.Position
		end
		local root = char:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			return root.Position
		end
		return nil
	end)
	if ok and pos then
		return pos
	end
	return hint
end

-- hintPos ist der Ersatz-Ursprung (z. B. Kamera), falls der Kopf fehlt.
function Astro.hasLineOfSight(hintPos, targetPos, targetChar)
	local origin = eyePosition(hintPos)
	local delta = targetPos - origin
	local dist = delta.Magnitude
	if dist < 0.05 then
		return true
	end
	local dir = delta / dist
	local cam = Workspace.CurrentCamera
	local ignore = {}
	local function addTree(char)
		if not char then
			return
		end
		table.insert(ignore, char)
		local outer = char.Parent -- z. B. Fahrzeug: blockiert nicht die Sicht
		for _ = 1, 3 do
			if outer == nil or outer == Workspace then
				break
			end
			table.insert(ignore, outer)
			outer = outer.Parent
		end
	end
	addTree(lp.Character)
	addTree(targetChar)
	for _ = 1, 10 do
		rayParams.FilterDescendantsInstances = ignore
		local ok, hit = pcall(Workspace.Raycast, Workspace, origin, dir * dist, rayParams)
		if not ok then
			return true
		end
		if hit == nil or hit.Instance == nil then
			return true
		end
		local inst = hit.Instance
		local kind = classifyHit(inst, cam)
		if kind == "wall" then
			return false
		end
		local skip = inst
		if kind == "body" then
			skip = bodyModelOf(inst) or inst
		end
		local already = false
		for _, v in ipairs(ignore) do
			if v == skip then
				already = true
				break
			end
		end
		if already then
			return true
		end
		table.insert(ignore, skip)
	end
	return true
end

local RunService = game:GetService("RunService")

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

local targets = {}
local targetsAt = 0
local targetsDirty = true
local targetStats = { server = 0, total = 0, tracked = 0, force = 0, dead = 0, nochar = 0, missing = { dead = {}, nochar = {} } }

local function refreshTargets()
	targetsDirty = false
	targetsAt = os.clock()
	local list = {}
	local total, force, dead, nochar = 0, 0, 0, 0
	local missDead, missNo = {}, {}
	local all = Players:GetPlayers()
	for _, player in ipairs(all) do
		if player ~= lp then
			total += 1
			local okP, char, hum, root, head, why = pcall(Astro.resolveCharacter, player)
			if not okP then
				char, why = nil, "Fehler"
			end
			if char then
				if char:FindFirstChildOfClass("ForceField") then
					force += 1
				end
				local parts = bodyParts(char)
				list[#list + 1] = { model = char, player = player, hum = hum, root = root, head = head, box = charBox(root, parts, head) }
			elseif why == "tot" then
				dead += 1
				if #missDead < 4 then
					missDead[#missDead + 1] = tostring(player.Name)
				end
			else
				nochar += 1
				if #missNo < 4 then
					missNo[#missNo + 1] = tostring(player.Name)
				end
			end
		end
	end
	targets = list
	targetStats.server = #all
	targetStats.total = total
	targetStats.tracked = #list
	targetStats.force = force
	targetStats.dead = dead
	targetStats.nochar = nochar
	targetStats.missing = { dead = missDead, nochar = missNo }
end

local function targetsValid()
	for _, target in ipairs(targets) do
		local ok, valid = pcall(function()
			if not target.model or target.model.Parent == nil then
				return false
			end
			if not target.root or target.root.Parent == nil then
				return false
			end
			if target.hum and (tonumber(target.hum.Health) or 0) <= 0 then
				return false
			end
			return true
		end)
		if not ok or not valid then
			return false
		end
	end
	return true
end

local function getTargets(force)
	local now = os.clock()
	if force or targetsDirty or now - targetsAt > 0.05 or not targetsValid() then
		local okR, err = pcall(refreshTargets)
		if not okR then
			noteError("Ziele", err)
			targets = {}
			targetsAt = os.clock()
		end
	end
	return targets
end

-- Fadenkreuz ----------------------------------------------------------------

-- FOV-Radius in Pixeln (Basis: 720p). Wird auch vom Fadenkreuz-Kreis genutzt.
function Astro.fovPixels(viewport)
	local size = viewport or camera.vp
	local h = tonumber(size and size.Y) or 720
	local fov = tonumber(State.aimFov) or 360
	return fov * (h / 720)
end

local fovRing = create("Frame", { Name = "FovRing", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(0, 0), BackgroundTransparency = 1, Visible = false, ZIndex = 7 }, Astro.espGui)
corner(fovRing, 999)
local fovRingStroke = stroke(fovRing, Astro.PALETTE.cyan, 1.5, 0.5)
local fovDrawn = -1

local crossDot = create("Frame", { Name = "CrossDot", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(4, 4), BackgroundColor3 = Astro.PALETTE.cyan, BorderSizePixel = 0, Visible = false, ZIndex = 8 }, Astro.espGui)
corner(crossDot, 999)
local crossStroke = stroke(crossDot, Astro.PALETTE.bg0, 1, 0.4)

local function paintAimUi()
	local pal = Astro.PALETTE
	fovRingStroke.Color = pal.cyan
	crossDot.BackgroundColor3 = pal.cyan
	crossStroke.Color = pal.bg0
end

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

local aimState = { model = nil, name = nil, point = nil, px = nil, look = nil }
local aimScan = { field = 0, wall = 0, hold = true, seen = 0 }

local function clearAimState()
	aimState.model, aimState.name, aimState.point, aimState.px, aimState.look = nil, nil, nil, nil, nil
end

-- Bewegungs-Schätzung pro Modell (bleibt über Ziel-Listen-Refresh erhalten)
local velTrack = {}

local function trackVelocity(target, point, dt)
	local key = target.model
	local state = velTrack[key]
	if not state then
		state = { lastPos = nil, measured = nil }
		velTrack[key] = state
	end
	local okV, av = pcall(function()
		return target.root.AssemblyLinearVelocity
	end)
	if okV and av and av.Magnitude > 0.2 then
		state.lastPos = point
		state.measured = av
		return av
	end
	local lastPos = state.lastPos
	state.lastPos = point
	if lastPos and dt and dt > 0.0005 then
		local step = math.min(dt, 0.25)
		local measured = (point - lastPos) / step
		local speed = measured.Magnitude
		if speed > 0.5 and speed < 200 then
			if state.measured then
				state.measured = state.measured:Lerp(measured, 0.35)
			else
				state.measured = measured
			end
		elseif speed <= 0.5 then
			state.measured = Vector3.new(0, 0, 0)
		end
	end
	return state.measured
end

local function findAimTarget(cam, viewport, dt)
	local centerX, centerY = viewport.X * 0.5, viewport.Y * 0.5
	local fovPx = Astro.fovPixels(viewport)
	local camPos = cam.CFrame.Position
	local lead = tonumber(State.aimPredict) or 0
	local sticky = State.aimSticky and true or false
	local bestTarget, bestPoint, bestPx, bestScore = nil, nil, nil, math.huge
	local inField, blocked = 0, 0
	local list = getTargets()
	for _, target in ipairs(list) do
		local okT, errT = pcall(function()
			if State.aimTeam and isTeammate(target.player) then
				return
			end
			local char, root, head = target.model, target.root, target.head
			local dist = (root.Position - camPos).Magnitude
			if dist > State.aimRange then
				return
			end
			local basePoint = aimPointFor(char, root, head, State.aimPart)
			local point = basePoint
			if lead > 0 then
				local vel = trackVelocity(target, basePoint, dt)
				if vel then
					point = basePoint + vel * lead
				end
			end
			local sx, sy, depth = Astro.cameraProject(point)
			if not (depth and depth > 0.1) then
				return
			end
			local dx, dy = sx - centerX, sy - centerY
			local px = math.sqrt(dx * dx + dy * dy)
			local isCurrent = (target.model == aimState.model)
			local limit = fovPx
			if isCurrent and sticky then
				limit = fovPx * 1.15
			end
			if px > limit then
				return
			end
			inField += 1
			if State.aimWall and not hasLineOfSight(camPos, basePoint, char) then
				blocked += 1
				return
			end
			local score = px + dist * 0.012
			if isCurrent and sticky then
				score = score * 0.72
			end
			if score >= bestScore then
				return
			end
			bestScore, bestTarget, bestPoint, bestPx = score, target, point, px
		end)
		if not okT then
			noteError("Ziel", errT)
		end
	end
	aimScan.seen, aimScan.field, aimScan.wall = #list, inField, blocked
	return bestTarget, bestPoint, bestPx
end

-- Kamera-Typ: Fixed/Attach/Watch/Track werden zum Zielen auf Scriptable
-- umgestellt und danach wieder zurückgesetzt. Custom/Scriptable bleiben.

local camOverride = nil

local function releaseAimCamera()
	if camOverride then
		local item = camOverride
		camOverride = nil
		if item.cam then
			pcall(function()
				item.cam.CameraType = item.original
			end)
		end
	end
end

Astro.releaseAimCamera = releaseAimCamera
Astro.getCameraOverride = function()
	return camOverride
end

local function ensureAimCamera(cam)
	local ok, ctype = pcall(function()
		return cam.CameraType
	end)
	if not ok then
		return
	end
	if camOverride and camOverride.cam == cam then
		if ctype ~= Enum.CameraType.Scriptable then
			camOverride.original = ctype
			pcall(function()
				cam.CameraType = Enum.CameraType.Scriptable
			end)
		end
		return
	end
	if ctype == Enum.CameraType.Scriptable or ctype == Enum.CameraType.Custom then
		return
	end
	local applied = pcall(function()
		cam.CameraType = Enum.CameraType.Scriptable
	end)
	if applied then
		camOverride = { cam = cam, original = ctype }
	end
end

local AIM_DEADZONE = 1.5

local function stepAimbot(dt)
	local camState = Astro.scanCamera()
	local cam = camState.cam
	if not cam then
		releaseAimCamera()
		clearAimState()
		return
	end
	local okVP, viewport = pcall(function()
		return cam.ViewportSize
	end)
	if not okVP or type(viewport) ~= "Vector2" then
		viewport = camState.vp
	end
	local cx, cy = math.floor(viewport.X * 0.5), math.floor(viewport.Y * 0.5)

	paintAimUi()
	local showCircle = State.aimOn and State.aimCircle
	fovRing.Visible = showCircle and true or false
	if showCircle then
		fovRing.Position = UDim2.fromOffset(cx, cy)
		local r = math.max(8, math.floor(Astro.fovPixels(viewport) + 0.5))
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
	if State.aimHold and not Astro.isTouch then
		holdOk = UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
	end
	aimScan.hold = holdOk
	if not State.aimOn or not holdOk then
		releaseAimCamera()
		clearAimState()
		return
	end

	if camOverride and camOverride.cam ~= cam then
		releaseAimCamera()
	end

	local target, point, px = findAimTarget(cam, viewport, dt)
	if not target or not point then
		releaseAimCamera()
		clearAimState()
		return
	end
	local switched = aimState.model ~= target.model
	aimState.model = target.model
	aimState.name = target.player and target.player.Name or target.model.Name
	aimState.point = point
	aimState.px = px
	if switched then
		aimState.look = nil
	end
	ensureAimCamera(cam)

	if px <= AIM_DEADZONE then
		return -- bereits eingerastet: kein Mikro-Wackeln
	end

	local camCF = cam.CFrame
	local camPos = camCF.Position
	local toPoint = point - camPos
	if toPoint.Magnitude < 0.5 then
		return
	end
	local smooth = math.clamp(State.aimSmooth, 0.05, 0.98)
	local speed = 1 - smooth
	local frames = math.clamp(dt, 0.001, 0.1) * 60
	local alpha = 1 - (1 - speed) ^ frames
	-- Eigener Blickverlauf: funktioniert auch, wenn das Spiel die Kamera
	-- jede Frame zuruecksetzt (Scriptable-Kameras).
	local curLook = aimState.look or camCF.LookVector
	local newLook = curLook:Lerp(toPoint.Unit, alpha)
	if newLook.Magnitude < 0.001 then
		return
	end
	newLook = newLook.Unit
	local up = camCF.UpVector
	local okCam, errCam = pcall(function()
		local cf = nil
		if up then
			local okL, res = pcall(CFrame.lookAt, camPos, camPos + newLook, up)
			if okL and res then
				cf = res
			end
		end
		if not cf then
			cf = CFrame.lookAt(camPos, camPos + newLook)
		end
		cam.CFrame = cf
	end)
	if okCam then
		aimState.look = newLook
	else
		noteError("Kamera", errCam)
	end
end

Astro.api = {
	getTargets = getTargets,
	isTeammate = isTeammate,
	hasLineOfSight = hasLineOfSight,
	aimPointFor = aimPointFor,
	cameraProject = Astro.cameraProject,
}
