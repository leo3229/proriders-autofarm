-- ============================================================================
--  ASTRO HUB · v3.2 · Teil 2/3 · WindUI-Fenster & Tabs (Main, Aimbot, ESP, Optionen)
-- ============================================================================

local Players = game:GetService("Players")
local lp = Players.LocalPlayer
local State = Astro.State
local DEFAULTS = Astro.DEFAULTS
local CONFIG = Astro.CONFIG

-- Elemente für "Einstellungen zurücksetzen" merken ------------------------------

local uiRefs = {}

local function addToggle(parent, title, desc, key)
	local el = parent:Toggle({
		Title = title,
		Desc = desc,
		Value = State[key] and true or false,
		Callback = function(value)
			State[key] = value and true or false
		end,
	})
	table.insert(uiRefs, { kind = "toggle", key = key, el = el })
	return el
end

local function addSlider(parent, title, desc, key, minValue, maxValue, step)
	local el = parent:Slider({
		Title = title,
		Desc = desc,
		Step = step or 1,
		Value = { Min = minValue, Max = maxValue, Default = State[key] },
		Callback = function(value)
			State[key] = value
		end,
	})
	table.insert(uiRefs, { kind = "slider", key = key, el = el })
	return el
end

local function addDropdown(parent, title, desc, key, values)
	local el = parent:Dropdown({
		Title = title,
		Desc = desc,
		Values = values,
		Value = State[key],
		Callback = function(value)
			if type(value) == "table" then
				value = value[1] or value.Title or State[key]
			end
			if value ~= nil then
				State[key] = value
			end
		end,
	})
	table.insert(uiRefs, { kind = "dropdown", key = key, el = el })
	return el
end

local function resetSettings()
	for key, value in pairs(DEFAULTS) do
		State[key] = value
	end
	for _, ref in ipairs(uiRefs) do
		local value = DEFAULTS[ref.key]
		if ref.kind == "toggle" then
			pcall(function()
				ref.el:Set(value and true or false)
			end)
		elseif ref.kind == "slider" then
			pcall(function()
				ref.el:Set(value)
			end)
		elseif ref.kind == "dropdown" then
			pcall(function()
				ref.el:Select({ value })
			end)
		end
	end
end

-- Tab: Main ------------------------------------------------------------------------

local function buildMain(tab, ctx)
	local displayName = lp.DisplayName
	if type(displayName) ~= "string" or displayName == "" then
		displayName = lp.Name
	end
	local planText = "Free"
	local isPremium = lp.MembershipType == Enum.MembershipType.Premium
	if isPremium then
		planText = "Premium"
	end

	local profile = tab:Section({
		Title = "Profil",
		Desc = "Dein Spieler auf einen Blick",
		Icon = "user",
		Box = true,
		BoxBorder = true,
		Opened = true,
	})
	local userId = tostring(lp.UserId)
	local titleName = displayName
	if lp.Name ~= displayName then
		titleName = displayName .. "  (@" .. lp.Name .. ")"
	end
	profile:Paragraph({
		Title = titleName,
		Desc = "User-ID: " .. userId .. "  ·  Plan: " .. planText,
		Image = "rbxthumb://type=AvatarHeadShot&id=" .. userId .. "&w=150&h=150",
		ImageSize = 40,
	})
	profile:Paragraph({
		Title = "Plan / Mitgliedschaft",
		Desc = planText .. "   ·   Status: Online",
	})
	profile:Paragraph({
		Title = "User-ID",
		Desc = userId,
	})
	profile:Paragraph({
		Title = "Account-Alter",
		Desc = tostring(lp.AccountAge) .. " Tage",
	})
	profile:Paragraph({
		Title = "Spieler im Server",
		Desc = tostring(#Players:GetPlayers()),
	})
	profile:Paragraph({
		Title = "Spiel",
		Desc = (game.Name ~= "" and game.Name) or "Roblox",
	})

	local live = tab:Section({
		Title = "Live-Status",
		Desc = "Aktualisiert sich automatisch",
		Icon = "activity",
		Box = true,
		BoxBorder = true,
		Opened = true,
	})
	local liveServer = live:Paragraph({
		Title = "Server & Ziele",
		Desc = "Spieler: –  ·  Bots: –  ·  ESP-Ziele: –",
	})
	local liveAim = live:Paragraph({
		Title = "Aktives Ziel",
		Desc = "Kein Ziel im Sichtfeld",
	})
	local livePerf = live:Paragraph({
		Title = "Leistung",
		Desc = "FPS: –",
	})
	Astro.onStats(function(stats)
		if liveServer.SetDesc then
			liveServer:SetDesc("Spieler: " .. tostring(stats.players) .. "  ·  Bots: " .. tostring(stats.bots) .. "  ·  ESP-Ziele: " .. tostring(stats.targets))
		end
		if liveAim.SetDesc then
			local aimText = "Kein Ziel im Sichtfeld"
			if stats.aimTarget and stats.aimTarget ~= "" then
				aimText = stats.aimTarget
				if stats.aimPx then
					aimText = aimText .. string.format("  ·  %.0f px vom Fadenkreuz", stats.aimPx)
				end
			end
			liveAim:SetDesc(aimText)
		end
		if livePerf.SetDesc then
			livePerf:SetDesc("FPS: " .. tostring(stats.fps) .. "  ·  Aimbot: " .. (stats.aimOn and "AN" or "AUS") .. "  ·  ESP: " .. (stats.espOn and "AN" or "AUS"))
		end
	end)

	local quick = tab:Section({
		Title = "Schnellzugriff",
		Desc = "Steuerung direkt vom Dashboard",
		Icon = "zap",
		Box = true,
		BoxBorder = true,
		Opened = true,
	})
	addToggle(quick, "Aimbot an/aus", "Kamera zieht zum nächsten Ziel", "aimOn")
	addToggle(quick, "ESP an/aus", "Kisten, Namen, Linien & Leuchten", "espOn")
	addToggle(quick, "Bots/NPCs einbeziehen", "Zombies und Trainings-Bots", "aimNpc")

	tab:Section({
		Title = "Über Astro Hub",
		Desc = "Astro Hub v"
			.. CONFIG.Version
			.. " ist das Dashboard für GUILD WARS. Das runde Toggle-Symbol bleibt immer sichtbar: Antippen öffnet und schließt das Fenster, Ziehen verschiebt es. Die FPS-Anzeige oben bleibt ebenfalls immer sichtbar.",
		Icon = "sparkles",
		TextSize = 16,
	})
end

-- Tab: Aimbot ----------------------------------------------------------------------

local function buildAimbot(tab)
	local s1 = tab:Section({
		Title = "Zielhilfe",
		Desc = "Die Kamera zieht zum Ziel im Kreis, bleibt am Ziel (Hysterese) und rastet nahe der Mitte ein.",
		Icon = "crosshair",
		Box = true,
		BoxBorder = true,
		Opened = true,
	})
	addToggle(s1, "Aimbot an", nil, "aimOn")
	addToggle(s1, "Nur bei Rechtsklick halten (PC)", "Mobil: aus lassen", "aimHold")
	addToggle(s1, "Fadenkreuz-Kreis zeigen", nil, "aimCircle")

	local s2 = tab:Section({
		Title = "Ziel-Suche",
		Icon = "search",
		Box = true,
		BoxBorder = true,
		Opened = true,
	})
	addSlider(s2, "Sichtfeld (FOV)", "Kreisradius in Pixeln bei 720p", "aimFov", 30, 500, 5)
	addSlider(s2, "Glättung", "0.05 = sehr schnell, 1 = langsam", "aimSmooth", 0.05, 1, 0.05)
	addSlider(s2, "Reichweite", "Max. Entfernung in Studs", "aimRange", 50, 1500, 25)
	addDropdown(s2, "Zielpunkt", "Wohin die Kamera zielt", "aimPart", { "Kopf", "Brust", "Körper" })

	local s3 = tab:Section({
		Title = "Filter",
		Icon = "filter",
		Box = true,
		BoxBorder = true,
		Opened = true,
	})
	addToggle(s3, "Nur Gegner (Team-Prüfung)", "Standardmäßig aus", "aimTeam")
	addToggle(s3, "Sichtlinie prüfen (Wand-Check)", nil, "aimWall")
	addToggle(s3, "Bots/NPCs einbeziehen", "Zombies und Trainings-Bots", "aimNpc")
end

-- Tab: ESP -------------------------------------------------------------------------

local function buildEsp(tab)
	local s1 = tab:Section({
		Title = "Spieler-Ansicht",
		Desc = "Gegner rot, eigenes Team blau, Bots orange.",
		Icon = "eye",
		Box = true,
		BoxBorder = true,
		Opened = true,
	})
	addToggle(s1, "ESP an", "Zeichnet Spieler und Bots auf dem Bildschirm", "espOn")
	addToggle(s1, "Nur Gegner (Team-Prüfung)", "Standardmäßig aus", "espTeam")
	addToggle(s1, "Bots/NPCs einbeziehen", "Zombies und Trainings-Bots", "espNpc")
	addToggle(s1, "Leuchten (Highlight)", nil, "espGlow")
	addSlider(s1, "Max. Distanz", "In Studs", "espDist", 100, 1500, 25)

	local s2 = tab:Section({
		Title = "Anzeige",
		Icon = "monitor",
		Box = true,
		BoxBorder = true,
		Opened = true,
	})
	addToggle(s2, "Kiste (Box)", nil, "espBox")
	addToggle(s2, "Lebensbalken", nil, "espHealth")
	addToggle(s2, "Name & Distanz", nil, "espName")
	addToggle(s2, "Linie zur Mitte (Tracer)", nil, "espTracer")
end

-- Tab: Optionen --------------------------------------------------------------------

local function buildSettings(tab, ctx)
	local window = ctx.window
	local WindUI = ctx.windui

	local s1 = tab:Section({
		Title = "Allgemein",
		Icon = "settings",
		Box = true,
		BoxBorder = true,
		Opened = true,
	})
	s1:Button({
		Title = "Fenster zentrieren",
		Icon = "focus",
		Callback = function()
			if window.SetToTheCenter then
				pcall(function()
					window:SetToTheCenter()
				end)
			end
		end,
	})
	s1:Button({
		Title = "Toggle zurücksetzen",
		Icon = "move",
		Callback = function()
			Astro.resetToggle()
		end,
	})
	s1:Button({
		Title = "Einstellungen zurücksetzen",
		Icon = "rotate-ccw",
		Color = Color3.fromRGB(92, 200, 255),
		Callback = function()
			resetSettings()
			WindUI:Notify({
				Title = "Zurückgesetzt",
				Content = "Alle Einstellungen sind wieder auf Standard.",
				Icon = "solar:refresh-bold",
				Duration = 4,
			})
		end,
	})

	tab:Section({
		Title = "Toggle-Bild",
		Desc = "Eigenes Bild: in Teil 1 bei CONFIG.ToggleImage eine rbxassetid://… oder https://… eintragen. Leer = eingebautes Astro-Symbol. Das Toggle-Symbol bleibt immer sichtbar und lässt sich mit Finger oder Maus verschieben.",
		Icon = "image",
		TextSize = 16,
	})

	local s3 = tab:Section({
		Title = "Diagnose",
		Icon = "activity",
		Box = true,
		BoxBorder = true,
		Opened = true,
	})
	local diagEl = s3:Paragraph({
		Title = "Status",
		Desc = Astro.status.diag,
	})
	s3:Button({
		Title = "Diagnose als Meldung anzeigen",
		Icon = "bell",
		Callback = function()
			WindUI:Notify({
				Title = "Diagnose",
				Content = Astro.status.diag,
				Icon = "solar:info-circle-bold",
				Duration = 8,
			})
		end,
	})
	ctx.setDiag(diagEl)

	tab:Section({
		Title = "Version",
		Desc = "Astro Hub v"
			.. CONFIG.Version
			.. " · WindUI · Profil, Aimbot und ESP. Silent Aim folgt, sobald die Dumper-Daten da sind.",
		Icon = "info",
		TextSize = 16,
	})
end

Astro.registerTab({ id = "main", title = "Main", icon = "user", build = buildMain })
Astro.registerTab({ id = "aimbot", title = "Aimbot", icon = "crosshair", build = buildAimbot })
Astro.registerTab({ id = "esp", title = "ESP", icon = "eye", build = buildEsp })
Astro.registerTab({ id = "settings", title = "Optionen", icon = "settings", build = buildSettings })

-- Fenster erstellen ----------------------------------------------------------------

function Astro.mount()
	if Astro.mounted then
		return
	end
	Astro.mounted = true
	local WindUI = Astro.WindUI or Astro.loadWindUI()
	if not WindUI then
		Astro.setDiag("WindUI konnte nicht geladen werden")
		return
	end
	Astro.WindUI = WindUI
	local themeOk = Astro.applyTheme(WindUI)
	local themeName = if themeOk then "Astro" else "Dark"

	local windowConfig = {
		Title = "Astro Hub – Made with Love",
		Author = "Premium Dashboard · v" .. CONFIG.Version,
		Icon = "sparkles",
		Theme = themeName,
		Folder = "AstroHub",
		Size = UDim2.fromOffset(700, 470),
		MinSize = Vector2.new(320, 280),
		MaxSize = Vector2.new(920, 620),
		Resizable = true,
		AutoScale = true,
		NewElements = true,
		HideSearchBar = true,
		SideBarWidth = 180,
		Topbar = { Height = 48, ButtonsType = "Mac" },
		ToggleKey = Enum.KeyCode.RightShift,
		OpenButton = { Enabled = false },
		User = { Enabled = true },
	}
	local okCreate, window = pcall(function()
		return WindUI:CreateWindow(windowConfig)
	end)
	if (not okCreate or not window) and themeName ~= "Dark" then
		warn("[Astro Hub] Astro-Theme fehlgeschlagen: " .. tostring(window) .. " – nutze Dark")
		windowConfig.Theme = "Dark"
		okCreate, window = pcall(function()
			return WindUI:CreateWindow(windowConfig)
		end)
	end
	if not okCreate or not window then
		warn("[Astro Hub] Fenster konnte nicht erstellt werden: " .. tostring(window))
		Astro.setDiag("Fenster konnte nicht erstellt werden: " .. tostring(window))
		return
	end
	Astro.window = window
	Astro.toggleWindow = function()
		window:Toggle()
	end

	local ctx = {
		window = window,
		windui = WindUI,
		setDiag = function(el)
			Astro.diagElement = el
			Astro.diagUpdater = function(text)
				if el and el.SetDesc then
					el:SetDesc(text)
				end
			end
			Astro.diagUpdater(Astro.status.diag)
		end,
	}

	for _, def in ipairs(Astro.tabs) do
		local ok, tab = pcall(function()
			return window:Tab({ Title = def.title, Icon = def.icon })
		end)
		if ok and tab then
			local built, err = pcall(def.build, tab, ctx)
			if not built then
				warn("[Astro Hub] Tab-Fehler " .. def.id .. ": " .. tostring(err))
				Astro.setDiag("Tab-Fehler " .. def.id .. ": " .. tostring(err))
			end
		else
			warn("[Astro Hub] Tab konnte nicht erstellt werden: " .. def.id .. " " .. tostring(tab))
		end
	end

	pcall(function()
		window:Tag({
			Title = "v" .. CONFIG.Version,
			Icon = "sparkles",
			Color = Color3.fromRGB(27, 36, 64),
			Border = true,
		})
	end)

	pcall(function()
		WindUI:Notify({
			Title = "Astro Hub geladen",
			Content = "v" .. CONFIG.Version .. " · Toggle antippen für das Menü · FPS oben",
			Icon = "solar:bell-bold",
			Duration = 5,
		})
	end)
end
