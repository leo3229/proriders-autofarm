-- ============================================================================
--  ASTRO HUB · v8.4 · Teil 7/7 · Char-Suche, Textkarten, Spieler-Events, Status, Start, Ende
-- ============================================================================

-- Charakter-Modelle im Workspace finden, auch wenn player.Character (noch) leer
-- ist oder das Modell in einem Ordner liegt. Zuordnung über Besitzer, Name,
-- DisplayName oder Attribute (UserId / Spielername).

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
-- einer für den Kopf (8 Ecken je Kasten). Die ESP-Box projiziert pro Frame
-- nur diese Ecken.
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

Astro.bodyParts = bodyParts
Astro.charBox = charBox

local CHAR_ATTRS = { "Player", "Joueur", "Owner", "Proprietaire", "Propriétaire", "User", "Utilisateur", "UserId", "PlayerId", "UtilisateurId", "JoueurId", "OwnerId", "OwnerUserId", "Account", "Compte" }
local CHAR_FOLDERS = { "Players", "Joueurs", "Characters", "Personnages", "Avatars" }
local charCache, scanModels, scanAt = {}, nil, 0

local function attrOwnedBy(inst, player)
	local uid = tostring(player.UserId)
	local pname = player.Name
	local dname = player.DisplayName
	for _, key in ipairs(CHAR_ATTRS) do
		local ok, v = pcall(inst.GetAttribute, inst, key)
		if ok and v ~= nil and v ~= "" then
			local text = tostring(v)
			if text == uid or text == pname or (type(dname) == "string" and dname ~= "" and text == dname) then
				return true
			end
		end
	end
	return false
end

local function modelIsPlayer(model, player)
	local ok, owner = pcall(Players.GetPlayerFromCharacter, Players, model)
	if ok and owner ~= nil then
		return owner == player
	end
	if model.Name == player.Name then
		return true
	end
	local dname = player.DisplayName
	if type(dname) == "string" and dname ~= "" and model.Name == dname then
		return true
	end
	if attrOwnedBy(model, player) then
		return true
	end
	local hum = model:FindFirstChildOfClass("Humanoid")
	return hum ~= nil and attrOwnedBy(hum, player)
end

-- Alle Humanoid-Modelle (Workspace-Kinder + bis zu 2 Ordner-Ebenen), max. 4x pro Sekunde
local function collectHumanoids(parent, depth, list)
	for _, inst in ipairs(parent:GetChildren()) do
		if inst:IsA("Model") then
			if inst:FindFirstChildOfClass("Humanoid") then
				list[#list + 1] = inst
			end
		elseif depth > 0 and (inst:IsA("Folder") or inst:IsA("Model")) then
			collectHumanoids(inst, depth - 1, list)
		end
	end
end

local function humanoidModels()
	local now = os.clock()
	if scanModels ~= nil and now - scanAt < 0.25 then
		return scanModels
	end
	scanAt = now
	local list = {}
	collectHumanoids(Workspace, 2, list)
	scanModels = list
	return list
end

function Astro.findNamedCharacter(player)
	if not player then
		return nil
	end
	local cached = charCache[player]
	if cached ~= nil and cached.Parent ~= nil and cached:FindFirstChildOfClass("Humanoid") then
		return cached
	end
	local direct = Workspace:FindFirstChild(player.Name)
	if direct and direct:IsA("Model") and direct:FindFirstChildOfClass("Humanoid") and modelIsPlayer(direct, player) then
		charCache[player] = direct
		return direct
	end
	for _, folderName in ipairs(CHAR_FOLDERS) do
		local folder = Workspace:FindFirstChild(folderName)
		local child = folder and folder:FindFirstChild(player.Name)
		if child and child:IsA("Model") and child:FindFirstChildOfClass("Humanoid") and modelIsPlayer(child, player) then
			charCache[player] = child
			return child
		end
	end
	local best, bestAlive = nil, false
	for _, model in ipairs(humanoidModels()) do
		if model.Parent ~= nil and modelIsPlayer(model, player) then
			local hum = model:FindFirstChildOfClass("Humanoid")
			local alive = hum ~= nil and (tonumber(hum.Health) or 0) > 0
			if best == nil or (alive and not bestAlive) then
				best, bestAlive = model, alive
				if alive then
					break
				end
			end
		end
	end
	if best then
		charCache[player] = best
	end
	return best
end

-- Löst den Charakter eines Spielers auf: player.Character, dann Cache, dann Scan.
function Astro.resolveCharacter(player)
	local okC, char, hum, root, head, why = pcall(Astro.characterInfo, player)
	if okC and char then
		charCache[player] = char
		return char, hum, root, head, nil
	end
	if okC and why == "tot" then
		return nil, nil, nil, nil, "tot"
	end
	local cached = charCache[player]
	if cached ~= nil and cached.Parent ~= nil then
		local ok2, c2, h2, r2, hd2, w2 = pcall(Astro.characterInfo, cached)
		if ok2 and c2 then
			return c2, h2, r2, hd2, nil
		end
		if ok2 and w2 == "tot" then
			return nil, nil, nil, nil, "tot"
		end
		charCache[player] = nil
	end
	local model = Astro.findNamedCharacter(player)
	if model ~= nil then
		local ok3, c3, h3, r3, hd3, w3 = pcall(Astro.characterInfo, model)
		if ok3 and c3 then
			return c3, h3, r3, hd3, nil
		end
		if ok3 and w3 == "tot" then
			return nil, nil, nil, nil, "tot"
		end
		return nil, nil, nil, nil, w3 or "kein Root"
	end
	return nil, nil, nil, nil, (okC and why) or "kein Char"
end

local function cameraDescription()
	local c = Astro.camera
	local fov = tonumber(c.fov) or 70
	return string.format("%s %.1f°", tostring(c.type or "?"), fov)
end

local function watchPlayer(player)
	if player == lp then
		return
	end
	pcall(function()
		player.CharacterAdded:Connect(function()
			charCache[player] = nil
			scanModels = nil
			targetsDirty = true
		end)
	end)
	pcall(function()
		player.CharacterRemoving:Connect(function()
			charCache[player] = nil
			targetsDirty = true
		end)
	end)
end
for _, player in ipairs(Players:GetPlayers()) do
	watchPlayer(player)
end
pcall(function()
	Players.PlayerAdded:Connect(function(player)
		targetsDirty = true
		scanModels = nil
		watchPlayer(player)
	end)
end)
local playerRemovingConn = Players.PlayerRemoving:Connect(function(player)
	targetsDirty = true
	charCache[player] = nil
	scanModels = nil
	local char = player.Character
	local objects = char and espCache[char]
	if objects then
		pcall(destroyEspObjects, objects)
		espCache[char] = nil
	end
end)

-- Textkarte (hier registriert, haelt Teil 4 klein) -------------------------------

local function makeParagraph(parent, cfg)
	local row = create("Frame", {
		Name = "Paragraph",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = P.row,
		BorderSizePixel = 0,
	}, parent)
	corner(row, "row")
	local rowStroke = stroke(row, P.rowLine, 1, 0.6)
	create("UIPadding", {
		PaddingTop = UDim.new(0, 9),
		PaddingBottom = UDim.new(0, 9),
		PaddingLeft = UDim.new(0, 13),
		PaddingRight = UDim.new(0, 13),
	}, row)

	local title, desc, image, imageStroke = nil, nil, nil, nil
	local reserve = cfg.Badge and 74 or 0
	if cfg.Image then
		local imageSize = cfg.ImageSize or 42
		create("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			SortOrder = Enum.SortOrder.LayoutOrder,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 11),
		}, row)
		image = create("ImageLabel", {
			Size = UDim2.fromOffset(imageSize, imageSize),
			BackgroundTransparency = 1,
			Image = cfg.Image,
			ScaleType = Enum.ScaleType.Crop,
			LayoutOrder = 1,
		}, row)
		corner(image, "small")
		imageStroke = stroke(image, P.cyan, 1, 0.6)
		local col = create("Frame", {
			Size = UDim2.new(1, -(imageSize + 11), 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			LayoutOrder = 2,
		}, row)
		create("UIListLayout", {
			FillDirection = Enum.FillDirection.Vertical,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 2),
		}, col)
		title = label(col, { Size = UDim2.new(1, -reserve, 0, 18), Text = cfg.Title or "", TextSize = 13, Font = Enum.Font.GothamBold, LayoutOrder = 1 })
		desc = label(col, { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Text = cfg.Desc or "", TextSize = 11, TextColor3 = P.dim, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, LayoutOrder = 2 })
	else
		create("UIListLayout", {
			FillDirection = Enum.FillDirection.Vertical,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 3),
		}, row)
		title = label(row, { Size = UDim2.new(1, -reserve, 0, 18), Text = cfg.Title or "", TextSize = 13, Font = Enum.Font.GothamBold, LayoutOrder = 1 })
		desc = label(row, { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Text = cfg.Desc or "", TextSize = 11, TextColor3 = P.dim, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, LayoutOrder = 2 })
	end
	local badge, badgeLabel = nil, nil
	if cfg.Badge then
		badge = create("Frame", {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, 0, 0, 1),
			Size = UDim2.fromOffset(64, 18),
			BackgroundColor3 = P.cyan,
			BackgroundTransparency = 0.86,
			BorderSizePixel = 0,
			ZIndex = 3,
		}, row)
		corner(badge, "pill")
		badgeLabel = label(badge, {
			Size = UDim2.fromScale(1, 1),
			Text = tostring(cfg.Badge),
			TextSize = 9,
			Font = Enum.Font.GothamBold,
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 4,
		})
	end

	themeBind(function()
		local pal = Astro.PALETTE
		row.BackgroundColor3 = pal.row
		rowStroke.Color = pal.rowLine
		title.TextColor3 = pal.text
		desc.TextColor3 = pal.dim
		if imageStroke then
			imageStroke.Color = pal.cyan
		end
		if badge then
			local c = pal[cfg.BadgeRole or "cyan"] or pal.cyan
			badge.BackgroundColor3 = c
			badgeLabel.TextColor3 = c
		end
	end)

	local element = { row = row }
	function element:SetDesc(text)
		desc.Text = tostring(text or "")
	end
	function element:SetTitle(text)
		title.Text = tostring(text or "")
	end
	return element
end

-- Kachel-Reihe (Dashboard) – hier registriert, haelt Teil 5 klein --------------

local function makeTiles(parent, cfg)
	local items = cfg.Items or {}
	local n = math.max(1, #items)
	local row = create("Frame", {
		Name = "Tiles",
		Size = UDim2.new(1, 0, 0, 76),
		BackgroundTransparency = 1,
	}, parent)
	create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 8),
	}, row)
	local vals = {}
	for i, item in ipairs(items) do
		local card = create("Frame", {
			Name = "Tile_" .. tostring(item.Title),
			Size = UDim2.new(1 / n, -8 * (n - 1) / n, 1, 0),
			BackgroundColor3 = P.row,
			BorderSizePixel = 0,
			LayoutOrder = i,
		}, row)
		corner(card, "row")
		local cardStroke = stroke(card, P.rowLine, 1, 0.6)
		local accentRole = item.Role or "cyan"
		local accent = create("Frame", {
			Name = "Accent",
			Position = UDim2.fromOffset(0, 12),
			Size = UDim2.fromOffset(3, 52),
			BackgroundColor3 = P[accentRole] or P.cyan,
			BorderSizePixel = 0,
		}, card)
		corner(accent, 999)
		local cap = label(card, {
			Position = UDim2.fromOffset(14, 10),
			Size = UDim2.new(1, -44, 0, 12),
			Text = string.upper(tostring(item.Title or "")),
			TextSize = 9,
			TextColor3 = P.dim,
			Font = Enum.Font.Code,
		})
		vals[i] = label(card, {
			Position = UDim2.fromOffset(14, 23),
			Size = UDim2.new(1, -24, 0, 30),
			Text = tostring(item.Value or "–"),
			TextSize = 24,
			Font = Enum.Font.GothamBold,
			TextColor3 = P.text,
		})
		local sub = label(card, {
			Position = UDim2.fromOffset(14, 54),
			Size = UDim2.new(1, -22, 0, 12),
			Text = tostring(item.Sub or ""),
			TextSize = 9,
			TextColor3 = P.dim,
		})
		local glyph = label(card, {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -12, 0, 7),
			Size = UDim2.fromOffset(24, 18),
			Text = tostring(item.Glyph or ""),
			TextSize = 14,
			TextColor3 = P[accentRole] or P.cyan,
			TextXAlignment = Enum.TextXAlignment.Right,
			TextTransparency = 0.3,
		})
		themeBind(function()
			local pal = Astro.PALETTE
			card.BackgroundColor3 = pal.row
			cardStroke.Color = pal.rowLine
			accent.BackgroundColor3 = pal[accentRole] or pal.cyan
			cap.TextColor3 = pal.dim
			vals[i].TextColor3 = pal.text
			sub.TextColor3 = pal.dim
			glyph.TextColor3 = pal[accentRole] or pal.cyan
		end)
	end
	local element = { row = row }
	function element:SetValue(index, text)
		local val = vals[index]
		text = tostring(text)
		if val and val.Text ~= text then
			val.Text = text
		end
	end
	return element
end

ui.atoms.tiles = makeTiles

ui.atoms.paragraph = makeParagraph

-- Status & Diagnose -------------------------------------------------------------

-- Text für die "Server"-Karte im Main-Tab: alle Zahlen live aus derselben Quelle
function Astro.serverText(stats)
	stats = stats or targetStats
	local bits = {
		tostring(stats.server or 0) .. " Spieler im Server",
		tostring(stats.total or 0) .. " andere",
		tostring(stats.tracked or 0) .. " erfasst",
	}
	if (stats.dead or 0) > 0 then
		bits[#bits + 1] = tostring(stats.dead) .. " tot"
	end
	if (stats.nochar or 0) > 0 then
		bits[#bits + 1] = tostring(stats.nochar) .. " ohne Char"
	end
	bits[#bits + 1] = "FFA ohne Teams"
	return table.concat(bits, "  ·  ")
end

local function missingText()
	local miss = targetStats.missing or {}
	local bits = {}
	local deadNames = table.concat(miss.dead or {}, ", ")
	local noNames = table.concat(miss.nochar or {}, ", ")
	if targetStats.dead > 0 then
		bits[#bits + 1] = "tot " .. targetStats.dead .. (deadNames ~= "" and (" [" .. deadNames .. "]") or "")
	end
	if targetStats.nochar > 0 then
		bits[#bits + 1] = "kein Char " .. targetStats.nochar .. (noNames ~= "" and (" [" .. noNames .. "]") or "")
	end
	return #bits > 0 and table.concat(bits, ", ") or nil
end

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
		local aimText = "AUS"
		if State.aimOn then
			if aimScan.hold then
				aimText = "AN (" .. aimScan.seen .. " geprüft, " .. aimScan.field .. " Feld, " .. aimScan.wall .. " Wand)"
			else
				aimText = "AN · halten"
			end
		end
		local parts = {
			"v" .. Astro.CONFIG.Version,
			"Design: " .. tostring(State.theme),
			"Spieler: " .. tostring(targetStats.tracked) .. "/" .. tostring(targetStats.total) .. "  ·  Server: " .. tostring(targetStats.server),
			"ESP-Ziele: " .. tostring(visibleEnemies),
			"Aimbot: " .. aimText,
			"ESP: " .. (if State.espOn then "AN" else "AUS"),
			"Kamera: " .. cameraDescription(),
			"FPS: " .. tostring(fps),
		}
		if Astro.isTouch then
			table.insert(parts, "Mobil")
		end
		if targetStats.force > 0 then
			table.insert(parts, "ForceField: " .. targetStats.force)
		end
		local missing = missingText()
		if missing then
			table.insert(parts, "Fehlt: " .. missing)
		end
		if hasAim and aimState.name then
			table.insert(parts, "Ziel: " .. aimState.name)
		end
		table.insert(parts, "Fehler: " .. tostring(lastError or "keiner"))
		Astro.setDiag(table.concat(parts, "  ·  "))
		Astro.pushStats({
			players = targetStats.tracked,
			tracked = targetStats.tracked,
			total = targetStats.total,
			server = targetStats.server,
			dead = targetStats.dead,
			nochar = targetStats.nochar,
			targets = visibleEnemies,
			scanned = aimScan.seen,
			field = aimScan.field,
			blocked = aimScan.wall,
			aimWall = State.aimWall and true or false,
			aimTarget = if hasAim then aimState.name else nil,
			aimPx = if hasAim then aimState.px else nil,
			fps = fps,
			aimOn = State.aimOn,
			espOn = State.espOn,
			camera = Astro.camera.type,
			theme = State.theme,
		})
	end
end)

-- Start & Beenden ---------------------------------------------------------------

local function mount()
	if Astro.mounted then
		return
	end
	Astro.mounted = true
	Astro.ui.build()
	for index, def in ipairs(Astro.tabs) do
		local ok, err = pcall(Astro.ui.addTab, def, index)
		if not ok then
			warn("[Astro Hub] Tab-Fehler " .. def.id .. ": " .. tostring(err))
			Astro.setDiag("Tab-Fehler " .. def.id .. ": " .. tostring(err))
		end
	end
	Astro.ui.selectTab("main")
	Astro.setOpen(true)
	local hint = "Toggle antippen für das Menü"
	if Astro.isTouch then
		hint = "Toggle antippen für das Menü · Aimbot läuft ohne Extra-Knopf"
	end
	Astro.notify("Astro Hub geladen", "v" .. CONFIG.Version .. " · " .. hint, Astro.PALETTE.cyan)
end
local mountOk, mountErr = pcall(mount)
if not mountOk then
	noteError("UI", mountErr)
end

local function unload()
	alive = false
	pcall(function()
		RunService:UnbindFromRenderStep(FRAME_STEP)
	end)
	pcall(function()
		playerRemovingConn:Disconnect()
	end)
	pcall(releaseAimCamera)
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
