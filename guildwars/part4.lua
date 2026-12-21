-- ============================================================================
--  ASTRO HUB · v8.3 · Teil 4/7 · Tabs (Main, Aimbot, ESP, Design, Optionen)
-- ============================================================================

local refs = Astro.uiRefs

local function addToggle(parent, title, desc, key)
	local el = parent:Toggle({
		Title = title,
		Desc = desc,
		Key = key,
		Value = State[key] and true or false,
		Callback = function(value)
			Astro.setState(key, value and true or false)
		end,
	})
	table.insert(refs, { kind = "toggle", key = key, el = el })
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
			Astro.setState(key, value)
		end,
	})
	table.insert(refs, { kind = "slider", key = key, el = el })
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
				Astro.setState(key, value)
			end
		end,
	})
	table.insert(refs, { kind = "dropdown", key = key, el = el })
	return el
end

local function resetSettings()
	for key, value in pairs(DEFAULTS) do
		State[key] = value
	end
	for _, ref in ipairs(refs) do
		local value = DEFAULTS[ref.key]
		if value ~= nil then
			pcall(function()
				ref.el:Set(value)
			end)
		end
	end
	Astro.applyTheme(DEFAULTS.theme)
end

-- Live-Spielerzahl im Kopf (einmal gebaut, aktualisiert sich mit jedem Status)
local function ensureLivePill()
	if Astro.livePill then
		return Astro.livePill
	end
	local mainWin = Astro.ui.root and Astro.ui.root:FindFirstChild("Main")
	local header = mainWin and mainWin:FindFirstChild("Header")
	if not header then
		return nil
	end
	local pill = create("Frame", {
		Name = "LivePill",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -152, 0.5, 0),
		Size = UDim2.fromOffset(86, 22),
		BackgroundColor3 = P.row,
		BorderSizePixel = 0,
		ZIndex = 6,
	}, header)
	corner(pill, "pill")
	local pillStroke = stroke(pill, P.rowLine, 1, 0.5)
	local dot = create("Frame", {
		Name = "Dot",
		Size = UDim2.fromOffset(6, 6),
		Position = UDim2.new(0, 9, 0.5, -3),
		BackgroundColor3 = P.green,
		BorderSizePixel = 0,
		ZIndex = 7,
	}, pill)
	corner(dot, 999)
	local text = label(pill, {
		Position = UDim2.fromOffset(20, 0),
		Size = UDim2.new(1, -26, 1, 0),
		Text = "–/– LIVE",
		Font = Enum.Font.Code,
		TextSize = 9,
		TextColor3 = P.text,
		ZIndex = 7,
	})
	themeBind(function()
		local pal = Astro.PALETTE
		pill.BackgroundColor3 = pal.row
		pillStroke.Color = pal.rowLine
		dot.BackgroundColor3 = pal.green
		text.TextColor3 = pal.text
	end)
	Astro.livePill = { pill = pill, text = text }
	return Astro.livePill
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
	local livePill = ensureLivePill()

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
		ImageSize = 44,
		Badge = planText,
		BadgeRole = isPremium and "amber" or "cyan",
	})
	Astro.serverPara = profile:Paragraph({
		Title = "Server",
		Desc = tostring(#Players:GetPlayers()) .. " Spieler im Server  ·  FFA ohne Teams  ·  " .. ((game.Name ~= "" and game.Name) or "Roblox"),
	})

	local dash = tab:Section({
		Title = "Dashboard",
		Desc = "Live-Werte, aktualisieren sich automatisch · Spieler = erfasste/andere",
		Opened = true,
	})
	local tiles = dash:Tiles({
		Items = {
			{ Title = "FPS", Value = "–", Role = "green", Sub = "Bilder pro Sekunde", Glyph = "◈" },
			{ Title = "Spieler", Value = "–", Role = "cyan", Sub = "erfasst / andere", Glyph = "◎" },
			{ Title = "ESP-Ziele", Value = "–", Role = "violet", Sub = "auf dem Schirm", Glyph = "◉" },
		},
	})

	local live = tab:Section({
		Title = "Live-Status",
		Desc = "Aimbot-Scan, Ziel und Leistung",
		Opened = true,
	})
	local liveAim = live:Paragraph({
		Title = "Aktives Ziel",
		Desc = "Kein Ziel im Sichtfeld",
	})
	local liveScan = live:Paragraph({
		Title = "Aimbot-Scan",
		Desc = "Alle erfassten Spieler werden jede Frame geprüft · FOV 600 = ganzer Bildschirm · Sichtlinie AN",
	})
	local livePerf = live:Paragraph({
		Title = "Leistung",
		Desc = "FPS: –",
	})
	Astro.onStats(function(stats)
		tiles:SetValue(1, tostring(stats.fps or "–"))
		tiles:SetValue(2, tostring(stats.tracked or stats.players or "–") .. "/" .. tostring(stats.total or "–"))
		tiles:SetValue(3, tostring(stats.targets or "–"))
		if Astro.serverPara and Astro.serverText then
			Astro.serverPara:SetDesc(Astro.serverText(stats))
		end
		if livePill then
			local liveText = tostring(stats.tracked or "–") .. "/" .. tostring(stats.total or "–") .. " LIVE"
			if livePill.text.Text ~= liveText then
				livePill.text.Text = liveText
			end
		end
		local aimText = "Kein Ziel im Sichtfeld"
		if stats.aimTarget and stats.aimTarget ~= "" then
			aimText = stats.aimTarget
			if stats.aimPx then
				aimText = aimText .. string.format("  ·  %.0f px vom Fadenkreuz", stats.aimPx)
			end
		end
		liveAim:SetDesc(aimText)
		liveScan:SetDesc(string.format(
			"%s/%s Spieler geprüft  ·  %s im Feld  ·  %s an Wand  ·  Sichtlinie %s",
			tostring(stats.scanned or "–"),
			tostring(stats.tracked or "–"),
			tostring(stats.field or "–"),
			tostring(stats.blocked or "–"),
			stats.aimWall and "AN" or "AUS"
		))
		livePerf:SetDesc("FPS: " .. tostring(stats.fps or "–") .. "  ·  Kamera: " .. tostring(stats.camera or "–") .. "  ·  Aimbot: " .. (stats.aimOn and "AN" or "AUS") .. "  ·  ESP: " .. (stats.espOn and "AN" or "AUS"))
	end)

	local quick = tab:Section({
		Title = "Schnellzugriff",
		Desc = "Steuerung direkt vom Dashboard",
		Opened = true,
	})
	addToggle(quick, "Aimbot an/aus", "Kamera zieht zum nächsten Ziel", "aimOn")
	addToggle(quick, "ESP an/aus", "Ecken, Rahmen, Kopf-Punkt, Namen, Linien", "espOn")

	local about = tab:Section({
		Title = "Über Astro Hub",
		Desc = "Version " .. CONFIG.Version .. " · eigenes, leichtes UI mit 4 Designs",
		Opened = true,
	})
	about:Paragraph({
		Title = "So funktioniert's",
		Desc = "Das runde Toggle-Symbol bleibt immer sichtbar: Antippen öffnet und schließt das Fenster, Ziehen verschiebt es. Die FPS-Anzeige oben bleibt ebenfalls immer sichtbar. Das Design wechselst du über ◐ oben rechts oder im Tab Design. Der Aimbot läuft auf PC und Handy ohne Extra-Knopf; die Kamera wird jede Frame gescannt.",
	})
end

-- Tab: Aimbot ----------------------------------------------------------------------

local function buildAimbot(tab)
	local s1 = tab:Section({
		Title = "Zielhilfe",
		Desc = "Zieht weich zum Ziel · hält das Ziel stabil · für jede Kamera",
		Opened = true,
	})
	addToggle(s1, "Aimbot an", nil, "aimOn")
	if not Astro.isTouch then
		addToggle(s1, "Nur beim Halten zielen", "Rechtsklick halten (PC)", "aimHold")
	end
	addToggle(s1, "Ziel stabil halten", "Hält das gewählte Ziel fest, statt zu springen", "aimSticky")
	addToggle(s1, "Fadenkreuz-Kreis zeigen", nil, "aimCircle")
	addToggle(s1, "Fadenkreuz-Punkt zeigen", nil, "aimCross")

	local s2 = tab:Section({
		Title = "Ziel-Suche",
		Desc = "Sichtfeld: 600 = ganzer Bildschirm, 300 = halb · Glättung 0.05 = sehr schnell, 1 = langsam · Vorhalt = Vorhersage",
		Opened = true,
	})
	addSlider(s2, "Sichtfeld (FOV)", "aimFov", 30, 600, 5)
	addSlider(s2, "Glättung", "aimSmooth", 0.05, 1, 0.05)
	addSlider(s2, "Reichweite", "aimRange", 50, 5000, 50)
	addDropdown(s2, "Zielpunkt", "aimPart", { "Kopf", "Brust", "Körper" })
	addSlider(s2, "Vorhalt (Sekunden)", "aimPredict", 0, 0.25, 0.01)

	local s3 = tab:Section({
		Title = "Filter",
		Opened = true,
	})
	addToggle(s3, "Nur Gegner (Team-Prüfung)", "Standardmäßig aus", "aimTeam")
	addToggle(s3, "Sichtlinie prüfen (Wand-Check)", "Glas, Fahrzeuge und Deko blockieren nicht", "aimWall")

	local s4 = tab:Section({
		Title = "Info",
		Opened = true,
	})
	s4:Paragraph({
		Title = "So zielt der Aimbot",
		Desc = "Er prüft jede Frame alle erfassten Spieler (auch ohne player.Character) und sucht den, der dem Fadenkreuz am nächsten ist. Die Sichtlinie startet am eigenen Kopf und ignoriert Glas, Deko, Fahrzeuge und nicht kollidierende Teile. Bewegung wird gemessen und per Vorhalt eingerechnet. Das gewählte Ziel bleibt stabil, die Kamera zieht weich dorthin – mit erhaltenem Roll. Der Aimbot ändert nur die Kamera.",
	})
end

-- Tab: ESP -------------------------------------------------------------------------

local function buildEsp(tab)
	local s1 = tab:Section({
		Title = "Spieler-Ansicht",
		Desc = "Gegner in Akzentfarbe · eigenes Team blau",
		Opened = true,
	})
	addToggle(s1, "ESP an", "Zeichnet Spieler auf dem Bildschirm", "espOn")
	addToggle(s1, "Nur Gegner (Team-Prüfung)", "Standardmäßig aus", "espTeam")
	addToggle(s1, "Leuchten (Highlight)", "Kostet auf Handys Leistung – Standard: aus", "espGlow")
	addSlider(s1, "Max. Distanz", "espDist", 100, 5000, 50)

	local s2 = tab:Section({
		Title = "Anzeige",
		Opened = true,
	})
	addToggle(s2, "Ecken & Rahmen", "Abgerundete Ecken plus feiner Rahmen", "espBox")
	addToggle(s2, "Füllung", "Leichte Farbfläche in der Box", "espFill")
	addToggle(s2, "Lebensbalken", nil, "espHealth")
	addToggle(s2, "Name & Distanz", nil, "espName")
	addToggle(s2, "Linie zur Mitte (Tracer)", nil, "espTracer")
	addToggle(s2, "Kopf-Punkt", "Kleiner Punkt genau auf dem Kopf", "espHead")

	local s3 = tab:Section({
		Title = "Info",
		Opened = true,
	})
	s3:Paragraph({
		Title = "Körperteil-Box",
		Desc = "Die Box entsteht aus allen Körperteilen des Spielers (ohne Accessoires und Waffen): Körper und Kopf bilden je einen Kasten, dessen Ecken jede Frame auf den Bildschirm projiziert werden. Dadurch sitzt die Box bei jeder Drehung, Kamera-Roll und jedem Zoom exakt auf dem Spieler. Ecken, Rahmen, Kopf-Punkt, Lebensbalken, Name, Distanz und Linie folgen direkt.",
	})
end

-- Tab: Design ----------------------------------------------------------------------

local function buildDesign(tab)
	local s1 = tab:Section({
		Title = "Design",
		Desc = "4 Designs – sofort umschalten, wird direkt angewendet",
		Opened = true,
	})
	s1:Paragraph({
		Title = "Ausprobieren",
		Desc = "Tippe eine Karte an. Das Design wechselt sofort für Fenster, Toggle, FPS-Pill und ESP. Das ◐-Symbol oben rechts im Fenster wechselt ebenfalls durch.",
	})

	local cards = create("Frame", {
		Name = "ThemeCards",
		Size = UDim2.new(1, 0, 0, 158),
		BackgroundTransparency = 1,
	}, s1.body)
	create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 8),
	}, cards)

	for index, theme in ipairs(Astro.THEMES) do
		local card = create("TextButton", {
			Name = "ThemeCard_" .. theme.name,
			Size = UDim2.new(0.25, -6, 0, 158),
			BackgroundColor3 = theme.colors.bg1,
			Text = "",
			AutoButtonColor = false,
			LayoutOrder = index,
		}, cards)
		corner(card, 8)
		local cardStroke = stroke(card, theme.colors.cardLine, 1, 0.75)

		local band = create("Frame", {
			Size = UDim2.new(1, -20, 0, 54),
			Position = UDim2.fromOffset(10, 10),
			BackgroundColor3 = theme.colors.card,
			BorderSizePixel = 0,
		}, card)
		corner(band, 5)
		stroke(band, theme.colors.cardLine, 1, 0.3)
		label(band, {
			Position = UDim2.fromOffset(9, 7),
			Size = UDim2.fromOffset(90, 16),
			Text = theme.name,
			Font = Enum.Font.GothamBold,
			TextSize = 12,
			TextColor3 = theme.colors.text,
		})
		label(band, {
			Position = UDim2.fromOffset(9, 23),
			Size = UDim2.fromOffset(90, 12),
			Text = theme.id,
			Font = Enum.Font.Code,
			TextSize = 8,
			TextColor3 = theme.colors.dim,
		})
		local miniSw = create("Frame", {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -9, 0, 11),
			Size = UDim2.fromOffset(26, 14),
			BackgroundColor3 = theme.colors.cyan,
			BorderSizePixel = 0,
		}, band)
		corner(miniSw, 999)
		local miniKnob = create("Frame", {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -2, 0.5, 0),
			Size = UDim2.fromOffset(10, 10),
			BackgroundColor3 = theme.colors.ink,
			BorderSizePixel = 0,
		}, miniSw)
		corner(miniKnob, 999)
		local dots = { theme.colors.cyan, theme.colors.violet, theme.colors.text, theme.colors.dim }
		for di = 1, 4 do
			local dot = create("Frame", {
				Position = UDim2.fromOffset(9 + (di - 1) * 13, 40),
				Size = UDim2.fromOffset(9, 5),
				BackgroundColor3 = dots[di],
				BorderSizePixel = 0,
			}, band)
			corner(dot, 999)
		end

		label(card, {
			Position = UDim2.fromOffset(12, 72),
			Size = UDim2.new(1, -24, 0, 18),
			Text = theme.name,
			Font = Enum.Font.GothamBold,
			TextSize = 14,
			TextColor3 = theme.colors.text,
		})
		label(card, {
			Position = UDim2.fromOffset(12, 92),
			Size = UDim2.new(1, -24, 0, 28),
			Text = theme.tag,
			TextSize = 9,
			TextColor3 = theme.colors.dim,
			TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Top,
		})
		local activeLabel = label(card, {
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -11, 1, -9),
			Size = UDim2.fromOffset(60, 12),
			Text = "● AKTIV",
			Font = Enum.Font.Code,
			TextSize = 8,
			TextColor3 = theme.colors.cyan,
			TextXAlignment = Enum.TextXAlignment.Right,
			Visible = false,
		})

		local hovered = false
		local function apply()
			local active = Astro.activeTheme ~= nil and Astro.activeTheme.id == theme.id
			local pal = Astro.PALETTE
			card.BackgroundColor3 = theme.colors.bg1
			cardStroke.Color = active and pal.cyan or theme.colors.cardLine
			cardStroke.Transparency = active and 0.05 or (hovered and 0.2 or 0.75)
			cardStroke.Thickness = active and 2 or 1
			activeLabel.Visible = active
		end
		themeBind(apply)
		card.Activated:Connect(function()
			Astro.setState("theme", theme.name)
		end)
		card.MouseEnter:Connect(function()
			hovered = true
			apply()
		end)
		card.MouseLeave:Connect(function()
			hovered = false
			apply()
		end)
	end

	local s2 = tab:Section({
		Title = "Aktiv",
		Opened = true,
	})
	local info = s2:Paragraph({
		Title = "Aktiv: " .. State.theme,
		Desc = "",
	})
	themeBind(function()
		local th = Astro.activeTheme
		local pal = Astro.PALETTE
		if not th then
			return
		end
		info:SetTitle("Aktiv: " .. th.name)
		info:SetDesc(string.format("%s  ·  Karten-Ecken %d px  ·  Akzent RGB %d/%d/%d", th.tag, pal.radii.card, math.floor(pal.cyan.R * 255 + 0.5), math.floor(pal.cyan.G * 255 + 0.5), math.floor(pal.cyan.B * 255 + 0.5)))
	end)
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
		Title = "Overlay zurücksetzen",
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
			Astro.notify("Zurückgesetzt", "Alle Einstellungen und das Design sind wieder auf Standard (Mono).", Astro.PALETTE.green)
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
				Astro.notify("Diagnose", "In die Zwischenablage kopiert – einfach einfügen und schicken.", Astro.PALETTE.green)
			else
				Astro.notify("Diagnose", "setclipboard fehlt – 'Als Meldung anzeigen' nutzen.", Astro.PALETTE.amber)
			end
		end,
	})
	s3:Button({
		Title = "Diagnose als Meldung anzeigen",
		Id = "diag",
		Callback = function()
			Astro.notify("Diagnose", Astro.status.diag, Astro.PALETTE.cyan)
		end,
	})

	local s4 = tab:Section({
		Title = "Version",
		Opened = true,
	})
	s4:Paragraph({
		Title = "Astro Hub v" .. CONFIG.Version,
		Desc = "Eigenes UI ohne externe Bibliothek · 4 Designs · Kamera-Scan · Aimbot für jede Kamera und jedes Gerät · Körperteil-ESP mit Ecken, Kopf-Punkt und Lebensbalken.",
	})
end

Astro.registerTab({ id = "main", title = "Main", glyph = "◈", build = buildMain })
Astro.registerTab({ id = "aimbot", title = "Aimbot", glyph = "◎", build = buildAimbot })
Astro.registerTab({ id = "esp", title = "ESP", glyph = "◉", build = buildEsp })
Astro.registerTab({ id = "design", title = "Design", glyph = "◐", build = buildDesign })
Astro.registerTab({ id = "settings", title = "Optionen", glyph = "⚙", build = buildSettings })
