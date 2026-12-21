-- ============================================================================
--  ASTRO HUB · v8.1 · Teil 7/7 · Char-Suche, Spieler-Events, Status, Start, Ende
-- ============================================================================

-- Charakter-Modelle im Workspace finden, auch wenn player.Character (noch) leer
-- ist oder das Modell in einem Ordner liegt. Zuordnung über Besitzer, Name,
-- DisplayName oder Attribute (UserId / Spielername).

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

-- Alle Humanoid-Modelle (Workspace-Kinder + 1 Ordner-Ebene), max. 4x pro Sekunde
local function humanoidModels()
	local now = os.clock()
	if scanModels ~= nil and now - scanAt < 0.25 then
		return scanModels
	end
	scanAt = now
	local list = {}
	for _, inst in ipairs(Workspace:GetChildren()) do
		if inst:IsA("Model") then
			if inst:FindFirstChildOfClass("Humanoid") then
				list[#list + 1] = inst
			end
		elseif inst:IsA("Folder") then
			for _, child in ipairs(inst:GetChildren()) do
				if child:IsA("Model") and child:FindFirstChildOfClass("Humanoid") then
					list[#list + 1] = child
				end
			end
		end
	end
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
				aimText = "AN (" .. aimScan.field .. " Feld, " .. aimScan.wall .. " Wand)"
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
