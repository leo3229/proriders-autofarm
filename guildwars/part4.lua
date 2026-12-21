-- ============================================================================
--  ASTRO HUB · v8.1 · Teil 4/7 · Tabs (Main, Aimbot, ESP, Design, Optionen)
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

-- Textkarte (hier registriert, haelt Teil 2 klein) -------------------------------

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

ui.atoms.paragraph = makeParagraph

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
			{ Title = "FPS", Value = "–", Role = "green" },
			{ Title = "Spieler", Value = "–", Role = "cyan" },
			{ Title = "ESP-Ziele", Value = "–", Role = "violet" },
		},
	})

	local live = tab:Section({
		Title = "Live-Status",
		Desc = "Ziel, Kamera und Leistung",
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
	Astro.onStats(function(stats)
		tiles:SetValue(1, tostring(stats.fps or "–"))
		tiles:SetValue(2, tostring(stats.tracked or stats.players or "–") .. "/" .. tostring(stats.total or "–"))
		tiles:SetValue(3, tostring(stats.targets or "–"))
		if Astro.serverPara and Astro.serverText then
			Astro.serverPara:SetDesc(Astro.serverText(stats))
		end
		local aimText = "Kein Ziel im Sichtfeld"
		if stats.aimTarget and stats.aimTarget ~= "" then
			aimText = stats.aimTarget
			if stats.aimPx then
				aimText = aimText .. string.format("  ·  %.0f px vom Fadenkreuz", stats.aimPx)
			end
		end
		liveAim:SetDesc(aimText)
		livePerf:SetDesc("FPS: " .. tostring(stats.fps or "–") .. "  ·  Aimbot: " .. (stats.aimOn and "AN" or "AUS") .. "  ·  ESP: " .. (stats.espOn and "AN" or "AUS") .. "  ·  Kamera: " .. tostring(stats.camera or "–"))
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
		Desc = "FOV in Pixeln bei 720p · Glättung 0.05 = sehr schnell, 1 = langsam · Vorhalt = Vorhersage",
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
	addToggle(s3, "Sichtlinie prüfen (Wand-Check)", nil, "aimWall")

	local s4 = tab:Section({
		Title = "Info",
		Opened = true,
	})
	s4:Paragraph({
		Title = "So zielt der Aimbot",
		Desc = "Er scannt jede Frame die aktuelle Kamera (Custom, Scriptable, Fixed oder Track) und sucht den Spieler, der dem Fadenkreuz am nächsten ist. Bewegung wird gemessen und per Vorhalt eingerechnet. Das gewählte Ziel bleibt stabil, die Kamera zieht weich dorthin – mit erhaltenem Roll. Der Aimbot ändert nur die Kamera.",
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
		Title = "Kamera-Scan & 8-Punkt-Box",
		Desc = "Das ESP scannt die Kamera jede Frame und projiziert 8 Punkte der Spieler-Hülle. Dadurch sitzt die Box auch bei Kamera-Roll, Zoom und jeder Kamera-Art genau auf dem Spieler – ohne Verzögerung. Ecken, Rahmen, Kopf-Punkt, Lebensbalken, Name, Distanz und Linie folgen direkt.",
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
		Desc = "Eigenes UI ohne externe Bibliothek · 4 Designs · Kamera-Scan · Aimbot für jede Kamera und jedes Gerät · 8-Punkt-ESP mit Ecken, Kopf-Punkt und Lebensbalken.",
	})
end

Astro.registerTab({ id = "main", title = "Main", glyph = "◈", build = buildMain })
Astro.registerTab({ id = "aimbot", title = "Aimbot", glyph = "◎", build = buildAimbot })
Astro.registerTab({ id = "esp", title = "ESP", glyph = "◉", build = buildEsp })
Astro.registerTab({ id = "design", title = "Design", glyph = "◐", build = buildDesign })
Astro.registerTab({ id = "settings", title = "Optionen", glyph = "⚙", build = buildSettings })
