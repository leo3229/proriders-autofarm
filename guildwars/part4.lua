-- ============================================================================
--  ASTRO HUB · v6.0 · Teil 4/6 · Tabs (Main, Aimbot, Silent, ESP, Optionen)
-- ============================================================================

local Players = game:GetService("Players")
local lp = Players.LocalPlayer
local State = Astro.State
local DEFAULTS = Astro.DEFAULTS
local CONFIG = Astro.CONFIG
local P = Astro.PALETTE
local uiRefs = Astro.uiRefs

local function syncKey(key, value)
	for _, ref in ipairs(uiRefs) do
		if ref.key == key then
			pcall(function()
				ref.el:Set(value)
			end)
		end
	end
end

local function addToggle(parent, title, desc, key)
	local el = parent:Toggle({
		Title = title,
		Desc = desc,
		Key = key,
		Value = State[key] and true or false,
		Callback = function(value)
			local v = value and true or false
			State[key] = v
			syncKey(key, v)
		end,
	})
	table.insert(uiRefs, { kind = "toggle", key = key, el = el })
	return el
end

local function addSlider(parent, title, key, minValue, maxValue, step)
	local el = parent:Slider({
		Title = title,
		Key = key,
		Min = minValue,
		Max = maxValue,
		Step = step or 1,
		Default = State[key],
		Callback = function(value)
			State[key] = value
			syncKey(key, value)
		end,
	})
	table.insert(uiRefs, { kind = "slider", key = key, el = el })
	return el
end

local function addDropdown(parent, title, key, values)
	local el = parent:Dropdown({
		Title = title,
		Key = key,
		Values = values,
		Value = State[key],
		Callback = function(value)
			if value ~= nil then
				State[key] = value
				syncKey(key, value)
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
				ref.el:Set(value)
			end)
		end
	end
end

-- Tab: Main ------------------------------------------------------------------------

local function buildMain(tab)
	local logoSrc = CONFIG.LogoImage
	if type(logoSrc) ~= "string" or logoSrc == "" then
		logoSrc = CONFIG.ToggleImage
	end
	local logo = Astro.resolveImage(logoSrc, "logo")
	if logo then
		pcall(function()
			tab:Banner(logo)
		end)
	end

	local displayName = lp.DisplayName
	if type(displayName) ~= "string" or displayName == "" then
		displayName = lp.Name
	end
	local isPremium = lp.MembershipType == Enum.MembershipType.Premium
	local planText = isPremium and "Premium" or "Free"
	local userId = tostring(lp.UserId)
	local titleName = displayName
	if lp.Name ~= displayName then
		titleName = displayName .. "  (@" .. lp.Name .. ")"
	end

	local profile = tab:Section({
		Title = "Profil",
		Desc = "Dein Spieler auf einen Blick",
		Opened = true,
	})
	profile:Paragraph({
		Title = titleName,
		Desc = "User-ID: " .. userId .. "  ·  Account: " .. tostring(lp.AccountAge) .. " Tage",
		Image = "rbxthumb://type=AvatarHeadShot&id=" .. userId .. "&w=150&h=150",
		ImageSize = 42,
		Badge = planText,
		BadgeColor = isPremium and P.amber or P.cyan,
	})
	profile:Paragraph({
		Title = "Server",
		Desc = tostring(#Players:GetPlayers()) .. " Spieler im Server  ·  FFA ohne Teams  ·  " .. ((game.Name ~= "" and game.Name) or "Roblox"),
	})

	local dash = tab:Section({
		Title = "Dashboard",
		Desc = "Live-Werte, aktualisieren sich automatisch",
		Opened = true,
	})
	local tiles = dash:Tiles({
		Items = {
			{ Title = "FPS", Value = "–", Color = P.green },
			{ Title = "Spieler", Value = "–", Color = P.cyan },
			{ Title = "ESP-Ziele", Value = "–", Color = P.violet },
			{ Title = "Silent", Value = "AN", Color = P.amber },
		},
	})

	local live = tab:Section({
		Title = "Live-Status",
		Desc = "Ziel, Leistung und Silent Aim",
		Opened = true,
	})
	local liveAim = live:Paragraph({
		Title = "Aktives Ziel",
		Desc = "Kein Ziel im Sichtfeld",
	})
	local livePerf = live:Paragraph({
		Title = "Leistung",
		Desc = "FPS: –",
	})
	local liveSilent = live:Paragraph({
		Title = "Silent Aim",
		Desc = "–",
	})
	Astro.onStats(function(stats)
		tiles:SetValue(1, tostring(stats.fps or "–"))
		tiles:SetValue(2, tostring(stats.players or "–"))
		tiles:SetValue(3, tostring(stats.targets or "–"))
		tiles:SetValue(4, stats.silentOn and "AN" or "AUS")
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
			livePerf:SetDesc("FPS: " .. tostring(stats.fps or "–") .. "  ·  Aimbot: " .. (stats.aimOn and "AN" or "AUS") .. "  ·  ESP: " .. (stats.espOn and "AN" or "AUS"))
		end
		if liveSilent.SetDesc and stats.silentStatus and stats.silentStatus ~= "" then
			liveSilent:SetDesc(stats.silentStatus)
		end
	end)

	local quick = tab:Section({
		Title = "Schnellzugriff",
		Desc = "Steuerung direkt vom Dashboard",
		Opened = true,
	})
	addToggle(quick, "Aimbot an/aus", "Kamera zieht zum nächsten Ziel", "aimOn")
	addToggle(quick, "Silent Aim an/aus", "Schüsse werden aufs Ziel im Silent-Feld umgelenkt", "silentOn")
	addToggle(quick, "ESP an/aus", "Kisten, Balken, Namen, Linien & Leuchten", "espOn")

	local about = tab:Section({
		Title = "Über Astro Hub",
		Desc = "Version " .. CONFIG.Version .. " · eigenes, leichtes UI",
		Opened = true,
	})
	about:Paragraph({
		Title = "So funktioniert's",
		Desc = "Das runde Toggle-Symbol bleibt immer sichtbar: Antippen öffnet und schließt das Fenster, Ziehen verschiebt es. Die FPS-Anzeige oben bleibt ebenfalls immer sichtbar. Auch der Kopf des Fensters lässt sich ziehen.",
	})
end

-- Tab: Aimbot ----------------------------------------------------------------------

local function buildAimbot(tab)
	local s1 = tab:Section({
		Title = "Zielhilfe",
		Desc = "Kamera zieht zum Ziel im Kreis · Hysterese hält das Ziel · Deadzone stoppt Wackeln",
		Opened = true,
	})
	addToggle(s1, "Aimbot an", nil, "aimOn")
	addToggle(s1, "Nur bei Rechtsklick halten (PC)", "Mobil: aus lassen", "aimHold")
	addToggle(s1, "Fadenkreuz-Kreis zeigen", nil, "aimCircle")
	addToggle(s1, "Fadenkreuz-Punkt zeigen", nil, "aimCross")

	local s2 = tab:Section({
		Title = "Ziel-Suche",
		Desc = "FOV in Pixeln bei 720p · Glättung 0.05 = sehr schnell, 1 = langsam · Vorhalt = Vorhersage",
		Opened = true,
	})
	addSlider(s2, "Sichtfeld (FOV)", "aimFov", 30, 600, 5)
	addSlider(s2, "Glättung", "aimSmooth", 0.05, 1, 0.05)
	addSlider(s2, "Reichweite", "aimRange", 50, 1500, 25)
	addDropdown(s2, "Zielpunkt", "aimPart", { "Kopf", "Brust", "Körper" })
	addSlider(s2, "Vorhalt (Sekunden)", "aimPredict", 0, 0.25, 0.01)

	local s3 = tab:Section({
		Title = "Filter",
		Opened = true,
	})
	addToggle(s3, "Nur Gegner (Team-Prüfung)", "Standardmäßig aus", "aimTeam")
	addToggle(s3, "Sichtlinie prüfen (Wand-Check)", nil, "aimWall")

	local s4 = tab:Section({
		Title = "Info",
		Opened = true,
	})
	s4:Paragraph({
		Title = "So zielt der Aimbot",
		Desc = "Er sucht den Spieler, der dem Fadenkreuz am nächsten ist (im Kreis), und zieht die Kamera weich dorthin. Vorhalt rechnet die Bewegung des Ziels ein. Der Aimbot ändert nur die Kamera.",
	})
end

-- Tab: Silent Aim ------------------------------------------------------------------

local function buildSilent(tab)
	local s1 = tab:Section({
		Title = "Silent Aim",
		Desc = "Lenkt Schüsse aufs Ziel um · die Kamera muss nicht zielen",
		Opened = true,
	})
	addToggle(s1, "Silent Aim an", "Jeder Schuss bekommt das Ziel im Silent-Feld", "silentOn")
	addSlider(s1, "Silent-Feld (FOV)", "silentFov", 30, 600, 10)
	addSlider(s1, "Silent-Reichweite", "silentRange", 50, 1500, 25)
	addDropdown(s1, "Silent-Zielpunkt", "silentPart", { "Kopf", "Brust", "Körper" })
	addToggle(s1, "Sichtlinie prüfen (Wand-Check)", nil, "silentWall")
	addToggle(s1, "Nur Gegner (Team-Prüfung)", "Standardmäßig aus", "silentTeam")

	local s2 = tab:Section({
		Title = "Status",
		Desc = "Was der Hook zuletzt gemacht hat",
		Opened = true,
	})
	local silentLive = s2:Paragraph({
		Title = "Letzter Schuss",
		Desc = "wartet auf Schuss",
	})
	Astro.onStats(function(stats)
		if silentLive.SetDesc and stats.silentStatus and stats.silentStatus ~= "" then
			silentLive:SetDesc(stats.silentStatus)
		end
	end)

	local s3 = tab:Section({
		Title = "So funktioniert's",
		Opened = true,
	})
	s3:Paragraph({
		Title = "Drei Wege gleichzeitig",
		Desc = "Der Hook hängt sich an die Schuss- und Treffer-Remotes (TirArme, ToucheArme, Roquette, CouteauLancer, CoupPoing, StandTirHit) und an den Raycast des Spiels. Er erkennt selbst, ob ein Vektor Ursprung, Richtung oder Zielpunkt ist, und schreibt ihn auf das Ziel im Silent-Feld um.",
	})
	s3:Paragraph({
		Title = "Wenn nichts passiert",
		Desc = "Schau auf 'Letzter Schuss': 'kein Ziel im Silent-Feld' = FOV größer stellen. 'Format? …' = das Spiel nutzt ein anderes Argument-Format – dann unter Optionen → Diagnose auf 'Diagnose kopieren' tippen und die Zeile schicken.",
	})
end

-- Tab: ESP -------------------------------------------------------------------------

local function buildEsp(tab)
	local s1 = tab:Section({
		Title = "Spieler-Ansicht",
		Desc = "Gegner rot · eigenes Team blau",
		Opened = true,
	})
	addToggle(s1, "ESP an", "Zeichnet Spieler auf dem Bildschirm", "espOn")
	addToggle(s1, "Nur Gegner (Team-Prüfung)", "Standardmäßig aus", "espTeam")
	addToggle(s1, "Leuchten (Highlight)", "Kostet auf Handys Leistung – Standard: aus", "espGlow")
	addSlider(s1, "Max. Distanz", "espDist", 100, 1500, 25)

	local s2 = tab:Section({
		Title = "Anzeige",
		Opened = true,
	})
	addToggle(s2, "Kiste (Box)", nil, "espBox")
	addToggle(s2, "Füllung", "Leichte Farbfläche in der Box", "espFill")
	addToggle(s2, "Lebensbalken", nil, "espHealth")
	addToggle(s2, "Name & Distanz", nil, "espName")
	addToggle(s2, "Linie zur Mitte (Tracer)", nil, "espTracer")
end

-- Tab: Optionen --------------------------------------------------------------------

local function buildSettings(tab)
	local s1 = tab:Section({
		Title = "Allgemein",
		Opened = true,
	})
	s1:Button({
		Title = "Fenster zentrieren",
		Id = "center",
		Callback = function()
			Astro.centerWindow()
		end,
	})
	s1:Button({
		Title = "Toggle zurücksetzen",
		Id = "toggleReset",
		Callback = function()
			Astro.resetToggle()
		end,
	})
	s1:Button({
		Title = "Einstellungen zurücksetzen",
		Id = "reset",
		Callback = function()
			resetSettings()
			Astro.notify("Zurückgesetzt", "Alle Einstellungen sind wieder auf Standard.", P.green)
		end,
	})

	local s2 = tab:Section({
		Title = "Eigenes Bild",
		Desc = "Logo & Toggle-Bild",
		Opened = true,
	})
	s2:Paragraph({
		Title = "CONFIG.LogoImage / CONFIG.ToggleImage",
		Desc = "In Teil 1 eine rbxassetid://…, rbxthumb://… oder https://… eintragen. LogoImage erscheint als Banner im Main-Tab und als Icon im Header, ToggleImage als rundes Toggle-Symbol. Leer = eingebautes Astro-Symbol.",
	})

	local s3 = tab:Section({
		Title = "Diagnose",
		Opened = true,
	})
	local diagEl = s3:Paragraph({
		Title = "Status",
		Desc = Astro.status.diag,
	})
	Astro.diagUpdater = function(text)
		if diagEl and diagEl.SetDesc then
			diagEl:SetDesc(text)
		end
	end
	Astro.setDiag(Astro.status.diag)
	s3:Button({
		Title = "Diagnose kopieren",
		Id = "diagCopy",
		Callback = function()
			if type(setclipboard) == "function" then
				pcall(setclipboard, Astro.status.diag)
				Astro.notify("Diagnose", "In die Zwischenablage kopiert – einfach einfügen und schicken.", P.green)
			else
				Astro.notify("Diagnose", "setclipboard fehlt – 'Als Meldung anzeigen' nutzen.", P.amber)
			end
		end,
	})
	s3:Button({
		Title = "Diagnose als Meldung anzeigen",
		Id = "diag",
		Callback = function()
			Astro.notify("Diagnose", Astro.status.diag, P.cyan)
		end,
	})

	local s4 = tab:Section({
		Title = "Version",
		Opened = true,
	})
	s4:Paragraph({
		Title = "Astro Hub v" .. CONFIG.Version,
		Desc = "Eigenes UI ohne externe Bibliothek · Dashboard, Aimbot mit Vorhalt, Silent Aim mit drei Hook-Ebenen und ESP.",
	})
end

Astro.registerTab({ id = "main", title = "Main", glyph = "◈", build = buildMain })
Astro.registerTab({ id = "aimbot", title = "Aimbot", glyph = "◎", build = buildAimbot })
Astro.registerTab({ id = "silent", title = "Silent Aim", glyph = "✦", build = buildSilent })
Astro.registerTab({ id = "esp", title = "ESP", glyph = "◉", build = buildEsp })
Astro.registerTab({ id = "settings", title = "Optionen", glyph = "⚙", build = buildSettings })

function Astro.mount()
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
	Astro.notify("Astro Hub geladen", "v" .. CONFIG.Version .. " · Toggle antippen für das Menü", P.cyan)
end
