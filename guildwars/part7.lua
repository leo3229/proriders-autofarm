-- ============================================================================
--  ASTRO HUB · v8.0 · Teil 7/7 · Spieler-Events, Status, Start, Beenden
-- ============================================================================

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
			targetsDirty = true
		end)
	end)
	pcall(function()
		player.CharacterRemoving:Connect(function()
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

-- Status & Diagnose -------------------------------------------------------------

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
			"Spieler: " .. tostring(playerTargets) .. "/" .. tostring(targetStats.total),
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
		local missing = {}
		if targetStats.dead > 0 then
			missing[#missing + 1] = "tot " .. targetStats.dead
		end
		if targetStats.nochar > 0 then
			missing[#missing + 1] = "kein Char " .. targetStats.nochar
		end
		if #missing > 0 then
			table.insert(parts, "Fehlt: " .. table.concat(missing, ", "))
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
