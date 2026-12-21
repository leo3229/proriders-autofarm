-- ============================================================================
--  ASTRO HUB · v8.0 · Teil 6/7 · ESP (8-Punkt-Box) und Frame-Loop
-- ============================================================================

local espGui = Astro.espGui

local espCache = {}
local seenModels = {}
local frameCount = 0
local fps = 60
local visibleEnemies = 0
local playerTargets = 0
local alive = true

local CORNER_SPEC = {
	{ anchor = Vector2.new(0, 0), pos = UDim2.fromScale(0, 0) },
	{ anchor = Vector2.new(1, 0), pos = UDim2.fromScale(1, 0) },
	{ anchor = Vector2.new(0, 1), pos = UDim2.fromScale(0, 1) },
	{ anchor = Vector2.new(1, 1), pos = UDim2.fromScale(1, 1) },
}

local function newEspObjects()
	local pal = Astro.PALETTE
	local objects = { last = {}, hidden = false, bars = {} }
	objects.tracer = create("Frame", { Name = "Tracer", AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = pal.enemy, BackgroundTransparency = 0.35, BorderSizePixel = 0, Visible = false, ZIndex = 1 }, espGui)
	objects.fill = create("Frame", { Name = "Fill", BackgroundColor3 = pal.enemy, BackgroundTransparency = 0.93, BorderSizePixel = 0, Visible = false, ZIndex = 2 }, espGui)
	corner(objects.fill, 2)
	objects.box = create("Frame", { Name = "Box", BackgroundTransparency = 1, BorderSizePixel = 0, Visible = false, ZIndex = 3 }, espGui)
	objects.boxStroke = stroke(objects.box, pal.enemy, 1, 0.65)
	for index, spec in ipairs(CORNER_SPEC) do
		local h = create("Frame", {
			Name = "CornerH" .. index,
			AnchorPoint = spec.anchor,
			Position = spec.pos,
			Size = UDim2.fromOffset(8, 2),
			BackgroundColor3 = pal.enemy,
			BorderSizePixel = 0,
			ZIndex = 4,
		}, objects.box)
		local v = create("Frame", {
			Name = "CornerV" .. index,
			AnchorPoint = spec.anchor,
			Position = spec.pos,
			Size = UDim2.fromOffset(2, 8),
			BackgroundColor3 = pal.enemy,
			BorderSizePixel = 0,
			ZIndex = 4,
		}, objects.box)
		objects.bars[#objects.bars + 1] = { el = h, horizontal = true }
		objects.bars[#objects.bars + 1] = { el = v, horizontal = false }
	end
	objects.healthBg = create("Frame", { Name = "HealthBg", BackgroundColor3 = Color3.fromRGB(0, 0, 0), BackgroundTransparency = 0.4, BorderSizePixel = 0, Visible = false, ZIndex = 4 }, espGui)
	corner(objects.healthBg, 999)
	objects.healthFill = create("Frame", {
		Name = "HealthFill",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, 0),
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundColor3 = pal.espGood,
		BorderSizePixel = 0,
	}, objects.healthBg)
	corner(objects.healthFill, 999)
	objects.headDot = create("Frame", { Name = "HeadDot", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(4, 4), BackgroundColor3 = pal.enemy, BorderSizePixel = 0, Visible = false, ZIndex = 5 }, espGui)
	corner(objects.headDot, 999)
	objects.headStroke = stroke(objects.headDot, Color3.fromRGB(0, 0, 0), 1, 0.35)
	objects.name = label(espGui, {
		Name = "Name",
		Size = UDim2.fromOffset(260, 15),
		TextSize = 12,
		Font = Enum.Font.GothamBold,
		TextColor3 = pal.enemy,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextStrokeTransparency = 0.3,
		TextStrokeColor3 = Color3.fromRGB(0, 0, 0),
		Visible = false,
		ZIndex = 6,
	})
	objects.dist = label(espGui, {
		Name = "Dist",
		Size = UDim2.fromOffset(260, 13),
		TextSize = 10,
		Font = Enum.Font.Code,
		TextColor3 = pal.enemy,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextStrokeTransparency = 0.35,
		TextStrokeColor3 = Color3.fromRGB(0, 0, 0),
		Visible = false,
		ZIndex = 6,
	})
	objects.highlight = nil
	objects.highlightFailed = false
	objects.lastBucket = -1
	return objects
end

local function hideEspObjects(objects)
	if not objects or objects.hidden then
		return
	end
	objects.hidden = true
	objects.last = {}
	for _, key in ipairs({ "box", "fill", "healthBg", "headDot", "name", "dist", "tracer" }) do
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
	for _, key in ipairs({ "box", "fill", "healthBg", "headDot", "name", "dist", "tracer" }) do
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
		pcall(function()
			highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		end)
		highlight.Parent = model
		objects.highlight = highlight
	end
	objects.highlight.Enabled = true
	objects.highlight.FillColor = color
	objects.highlight.OutlineColor = color
end

-- 8-Punkt-Box: Hülle des Spielers auf den Bildschirm projizieren ----------------

local function projectCorner(x, y, z, acc)
	local px, py, pz = Astro.cameraProject(Vector3.new(x, y, z))
	if type(pz) == "number" and pz > 0.05 and type(px) == "number" and type(py) == "number" then
		acc.front = true
		if px < acc.minX then
			acc.minX = px
		end
		if px > acc.maxX then
			acc.maxX = px
		end
		if py < acc.minY then
			acc.minY = py
		end
		if py > acc.maxY then
			acc.maxY = py
		end
	else
		acc.back = true
	end
end

local function computeScreenBox(model, root, head, viewport)
	local acc = { front = false, back = false, minX = math.huge, maxX = -math.huge, minY = math.huge, maxY = -math.huge }
	local ok, bbCF, bbSize = pcall(function()
		return model:GetBoundingBox()
	end)
	local center, half
	if ok and bbCF and bbSize then
		center = bbCF.Position
		half = bbSize * 0.5
	else
		local top = root.Position.Y + 2.7
		if head then
			top = head.Position.Y + 0.7
		end
		local bottom = root.Position.Y - 2.9
		center = Vector3.new(root.Position.X, (top + bottom) * 0.5, root.Position.Z)
		half = Vector3.new(2.1, (top - bottom) * 0.5, 2.1)
	end
	for _, sx in ipairs({ -1, 1 }) do
		for _, sy in ipairs({ -1, 1 }) do
			for _, sz in ipairs({ -1, 1 }) do
				projectCorner(center.X + sx * half.X, center.Y + sy * half.Y, center.Z + sz * half.Z, acc)
			end
		end
	end
	if not acc.front then
		return nil
	end
	if acc.back then
		local top = root.Position.Y + 2.7
		if head then
			top = head.Position.Y + 0.7
		end
		local tx, ty, tz = Astro.cameraProject(Vector3.new(root.Position.X, top, root.Position.Z))
		local bx, by, bz = Astro.cameraProject(root.Position)
		if not (tz and tz > 0.05 and bz and bz > 0.05) then
			return nil
		end
		local h = math.abs(by - ty)
		local halfW = math.max(6, h * 0.3)
		local midX = (tx + bx) * 0.5
		acc.minX, acc.maxX = midX - halfW, midX + halfW
		acc.minY, acc.maxY = math.min(ty, by), math.max(ty, by)
	end
	if acc.maxX < 0 or acc.minX > viewport.X or acc.maxY < 0 or acc.minY > viewport.Y then
		return nil
	end
	local midX = (acc.minX + acc.maxX) * 0.5
	local midY = (acc.minY + acc.maxY) * 0.5
	local w = acc.maxX - acc.minX
	local h = acc.maxY - acc.minY
	if h < 12 then
		h = 12
		w = math.max(w, 6)
	end
	if w < 4 then
		w = 4
	end
	local left = math.floor(midX - w * 0.5 + 0.5)
	local top = math.floor(midY - h * 0.5 + 0.5)
	local wi = math.max(4, math.floor(w + 0.5))
	local hi = math.max(12, math.floor(h + 0.5))
	return { x = left, y = top, w = wi, h = hi, midX = midX, bottom = top + hi }
end

local function displayNameOf(player)
	local ok, dn = pcall(function()
		return player.DisplayName
	end)
	if ok and type(dn) == "string" and dn ~= "" then
		return dn
	end
	return player and player.Name or "?"
end

local function updateTargetEsp(target, cam, viewport, seen, lockedModel)
	local model = target.model
	seen[model] = true

	local teammate = isTeammate(target.player)
	local isEnemy = not teammate
	local pal = Astro.PALETTE
	local color = teammate and pal.ally or pal.enemy
	local allowed = (not teammate) or (not State.espTeam)

	local objects = espCache[model]
	local box = nil
	local hum, root, head = target.hum, target.root, target.head
	if allowed and root then
		local rootPos = root.Position
		local camPos = cam.CFrame.Position
		local dist = (rootPos - camPos).Magnitude
		if dist <= State.espDist then
			box = computeScreenBox(model, root, head, viewport)
			if box then
				box.dist = dist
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

	local locked = lockedModel ~= nil and lockedModel == model
	local showBox = State.espBox and true or false
	local limit = math.max(3, math.floor(math.min(box.w * 0.5, box.h * 0.4)))
	local cornerLen = math.clamp(math.floor(math.min(box.w, box.h) * 0.28 + 0.5), 4, 12)
	if locked then
		cornerLen = math.min(cornerLen + 4, limit + 2)
	end
	cornerLen = math.max(2, math.min(cornerLen, limit))
	local cornerThick = locked and 3 or 2

	put("bpos", objects.box, "Position", UDim2.fromOffset(box.x, box.y))
	put("bsize", objects.box, "Size", UDim2.fromOffset(box.w, box.h))
	put("bvis", objects.box, "Visible", showBox)
	put("bcol", objects.boxStroke, "Color", color)
	put("ben", objects.boxStroke, "Enabled", showBox)
	put("bthick", objects.boxStroke, "Thickness", locked and 1.5 or 1)
	put("btrans", objects.boxStroke, "Transparency", locked and 0.25 or 0.65)
	for index, bar in ipairs(objects.bars) do
		local key = "bar" .. index
		if bar.horizontal then
			put(key .. "s", bar.el, "Size", UDim2.fromOffset(cornerLen, cornerThick))
		else
			put(key .. "s", bar.el, "Size", UDim2.fromOffset(cornerThick, cornerLen))
		end
		put(key .. "c", bar.el, "BackgroundColor3", color)
		put(key .. "v", bar.el, "Visible", showBox)
	end

	put("fpos", objects.fill, "Position", UDim2.fromOffset(box.x, box.y))
	put("fsize", objects.fill, "Size", UDim2.fromOffset(box.w, box.h))
	put("fcol", objects.fill, "BackgroundColor3", color)
	put("ftrans", objects.fill, "BackgroundTransparency", locked and 0.86 or 0.93)
	put("fvis", objects.fill, "Visible", showBox and (State.espFill and true or false))

	local health = tonumber(hum and hum.Health) or 1
	local maxHealth = tonumber(hum and hum.MaxHealth) or 1
	if maxHealth <= 0 then
		maxHealth = 1
	end
	local pct = math.clamp(health / maxHealth, 0, 1)
	put("hpos", objects.healthBg, "Position", UDim2.fromOffset(box.x - 8, box.y))
	put("hsize", objects.healthBg, "Size", UDim2.fromOffset(4, box.h))
	put("hvis", objects.healthBg, "Visible", State.espHealth and true or false)
	put("hfill", objects.healthFill, "Size", UDim2.new(1, 0, pct, 0))
	local bucket = math.floor(pct * 20 + 0.5)
	if bucket ~= objects.lastBucket then
		objects.lastBucket = bucket
		objects.healthFill.BackgroundColor3 = pal.espBad:Lerp(pal.espGood, pct)
	end

	local labelTop = box.y - 32
	if labelTop < 0 then
		labelTop = box.bottom + 4
	end
	put("npos", objects.name, "Position", UDim2.fromOffset(math.floor(box.midX - 130 + 0.5), labelTop))
	put("ntext", objects.name, "Text", displayNameOf(target.player))
	put("ncol", objects.name, "TextColor3", color)
	put("nvis", objects.name, "Visible", State.espName and true or false)
	put("dpos", objects.dist, "Position", UDim2.fromOffset(math.floor(box.midX - 130 + 0.5), labelTop + 14))
	put("dtext", objects.dist, "Text", string.format("%dm", math.floor(box.dist * 0.28 + 0.5)))
	put("dcol", objects.dist, "TextColor3", color)
	put("dvis", objects.dist, "Visible", State.espName and true or false)

	if head and State.espHead then
		local hx, hy, hz = Astro.cameraProject(head.Position)
		if hz and hz > 0.05 then
			put("hdpos", objects.headDot, "Position", UDim2.fromOffset(math.floor(hx + 0.5), math.floor(hy + 0.5)))
			put("hdcol", objects.headDot, "BackgroundColor3", color)
			put("hdvis", objects.headDot, "Visible", true)
		else
			put("hdvis", objects.headDot, "Visible", false)
		end
	else
		put("hdvis", objects.headDot, "Visible", false)
	end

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

-- Ziel-Markierung (Aimbot) -----------------------------------------------------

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
local aimMarkerStroke = stroke(aimMarker, Astro.PALETTE.enemy, 1.5, 0.05)

local function updateAimMarker(cam)
	local model = aimState.model
	local point = aimState.point
	if not State.aimOn or not model or not point or model.Parent == nil then
		if aimMarker.Visible then
			aimMarker.Visible = false
		end
		return
	end
	local sx, sy, sz = Astro.cameraProject(point)
	if sz and sz > 0.05 then
		aimMarker.Position = UDim2.fromOffset(math.floor(sx + 0.5), math.floor(sy + 0.5))
		aimMarkerStroke.Color = Astro.PALETTE.cyan
		aimMarker.Visible = true
	elseif aimMarker.Visible then
		aimMarker.Visible = false
	end
end

local function stepEsp(dt)
	frameCount += 1
	local camState = Astro.scanCamera()
	local cam = camState.cam
	if not cam then
		return
	end
	if espGui.Enabled ~= true then
		espGui.Enabled = true
	end
	local okVP, viewport = pcall(function()
		return cam.ViewportSize
	end)
	if not okVP or type(viewport) ~= "Vector2" then
		viewport = camState.vp
	end
	local okM, errM = pcall(updateAimMarker, cam)
	if not okM then
		noteError("Marker", errM)
	end

	local enemies = 0
	seenModels = {}
	if State.espOn then
		local lockedModel = aimState.model
		for _, target in ipairs(getTargets()) do
			local ok, shown, isEnemy = pcall(updateTargetEsp, target, cam, viewport, seenModels, lockedModel)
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

local function onFrame(dt)
	local okA, errA = xpcall(stepAimbot, debug.traceback, dt)
	if not okA then
		noteError("Aimbot", errA)
	end
	local okE, errE = xpcall(stepEsp, debug.traceback, dt)
	if not okE then
		noteError("ESP", errE)
	end
end

themeBind(function()
	for _, objects in pairs(espCache) do
		objects.last = {}
		objects.lastBucket = -1
	end
end)

local FRAME_STEP = "AstroHubFrame"

RunService:BindToRenderStep(FRAME_STEP, Enum.RenderPriority.Last.Value, onFrame)
