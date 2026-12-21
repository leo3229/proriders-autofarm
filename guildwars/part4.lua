-- ============================================================================
--  ASTRO HUB · v8.4 · Teil 4/7 · Tabs (Main, Aimbot, ESP, Design, Optionen)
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
		Opened = true,
	})
	local tiles = dash:Tiles({
		Items = {
			{ Title = "FPS", Value = "–", Role = "green", Sub = "Bilder pro Sekunde", Glyph = "◈" },
			{ Title = "Spieler", Value = "–", Role = "cyan", Sub = "erfasst / andere", Glyph = "◎" },
			{ Title = "ESP-Ziele", Value = "–", Role = "violet", Sub = "auf dem Schirm", Glyph = "◉" },
		},
	})
	Astro.onStats(function(stats)
		tiles:SetValue(1, tostring(stats.fps or "–"))
		tiles:SetValue(2, tostring(stats.tracked or stats.players or "–") .. "/" .. tostring(stats.total or "–"))
		tiles:SetValue(3, tostring(stats.targets or "–"))
		if Astro.serverPara and Astro.serverText then
			Astro.serverPara:SetDesc(Astro.serverText(stats))
		end
	end)

	local quick = tab:Section({
		Title = "Schnellzugriff",
		Opened = true,
	})
	addToggle(quick, "Aimbot", "Kamera zieht weich zum Ziel", "aimOn")
	addToggle(quick, "ESP", "Rahmen, Namen und Linien auf dem Schirm", "espOn")
end

-- Tab: Aimbot ----------------------------------------------------------------------

local function buildAimbot(tab)
	local s1 = tab:Section({
		Title = "Zielhilfe",
		Opened = true,
	})
	addToggle(s1, "Aimbot an", nil, "aimOn")
	if not Astro.isTouch then
		addToggle(s1, "Nur beim Halten zielen", "Rechtsklick halten (PC)", "aimHold")
	end
	addToggle(s1, "Ziel stabil halten", "Hält das gewählte Ziel fest", "aimSticky")
	addToggle(s1, "Fadenkreuz-Kreis zeigen", nil, "aimCircle")
	addToggle(s1, "Fadenkreuz-Punkt zeigen", nil, "aimCross")

	local s2 = tab:Section({
		Title = "Ziel-Suche",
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
	addToggle(s3, "Nur Gegner (Team-Prüfung)", nil, "aimTeam")
	addToggle(s3, "Sichtlinie prüfen (Wand-Check)", "Glas, Fahrzeuge und Deko blockieren nicht", "aimWall")
end

-- Tab: ESP -------------------------------------------------------------------------

local function buildEsp(tab)
	local s1 = tab:Section({
		Title = "Spieler-Ansicht",
		Opened = true,
	})
	addToggle(s1, "ESP an", "Zeichnet Spieler auf dem Bildschirm", "espOn")
	addToggle(s1, "Nur Gegner (Team-Prüfung)", nil, "espTeam")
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
end

-- Tab: Design ----------------------------------------------------------------------

local function buildDesign(tab)
	local s1 = tab:Section({
		Title = "Design",
		Opened = true,
	})

	local cards = create("Frame", {
		Name = "ThemeCards",
		Size = UDim2.new(1, 0, 0, 112),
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
			Size = UDim2.new(0.25, -6, 0, 112),
			BackgroundColor3 = theme.colors.bg1,
			Text = "",
			AutoButtonColor = false,
			LayoutOrder = index,
		}, cards)
		corner(card, 8)
		local cardStroke = stroke(card, theme.colors.cardLine, 1, 0.75)

		-- Vorschau: Mini-Fenster im Design
		local preview = create("Frame", {
			Size = UDim2.new(1, -20, 0, 46),
			Position = UDim2.fromOffset(10, 10),
			BackgroundColor3 = theme.colors.card,
			BorderSizePixel = 0,
			ClipsDescendants = true,
		}, card)
		corner(preview, 5)
		stroke(preview, theme.colors.cardLine, 1, 0.35)
		local dot = create("Frame", {
			Size = UDim2.fromOffset(8, 8),
			Position = UDim2.fromOffset(9, 9),
			BackgroundColor3 = theme.colors.cyan,
			BorderSizePixel = 0,
		}, preview)
		corner(dot, 999)
		local barA = create("Frame", {
			Size = UDim2.fromOffset(38, 4),
			Position = UDim2.fromOffset(23, 11),
			BackgroundColor3 = theme.colors.text,
			BackgroundTransparency = 0.25,
			BorderSizePixel = 0,
		}, preview)
		corner(barA, 999)
		local barB = create("Frame", {
			Size = UDim2.new(1, -18, 0, 14),
			Position = UDim2.fromOffset(9, 23),
			BackgroundColor3 = theme.colors.row,
			BorderSizePixel = 0,
		}, preview)
		corner(barB, 4)
		local miniFill = create("Frame", {
			Size = UDim2.new(0.55, 0, 0, 4),
			Position = UDim2.fromOffset(6, 5),
			BackgroundColor3 = theme.colors.cyan,
			BorderSizePixel = 0,
		}, barB)
		corner(miniFill, 999)
		local activeDot = create("Frame", {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -9, 0, 9),
			Size = UDim2.fromOffset(8, 8),
			BackgroundColor3 = theme.colors.cyan,
			BorderSizePixel = 0,
			Visible = false,
		}, preview)
		corner(activeDot, 999)

		label(card, {
			Position = UDim2.fromOffset(12, 63),
			Size = UDim2.new(1, -24, 0, 16),
			Text = theme.name,
			Font = Enum.Font.GothamBold,
			TextSize = 13,
			TextColor3 = theme.colors.text,
		})
		label(card, {
			Position = UDim2.fromOffset(12, 80),
			Size = UDim2.new(1, -24, 0, 24),
			Text = theme.tag,
			TextSize = 9,
			TextColor3 = theme.colors.dim,
			TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Top,
		})

		local hovered = false
		local function apply()
			local active = Astro.activeTheme ~= nil and Astro.activeTheme.id == theme.id
			card.BackgroundColor3 = theme.colors.bg1
			cardStroke.Color = active and theme.colors.cyan or theme.colors.cardLine
			cardStroke.Transparency = active and 0.05 or (hovered and 0.25 or 0.75)
			cardStroke.Thickness = active and 2 or 1
			activeDot.Visible = active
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
		Title = "Diagnose",
		Opened = true,
	})
	local diagEl = s2:Paragraph({
		Title = "Status",
		Desc = Astro.status.diag,
	})
	Astro.diagUpdater = function(text)
		if diagEl and diagEl.SetDesc then
			diagEl:SetDesc(text)
		end
	end
	Astro.setDiag(Astro.status.diag)
	s2:Button({
		Title = "Diagnose kopieren",
		Id = "diagCopy",
		Callback = function()
			if type(setclipboard) == "function" then
				pcall(setclipboard, Astro.status.diag)
				Astro.notify("Diagnose", "In die Zwischenablage kopiert – einfach einfügen und schicken.", Astro.PALETTE.green)
			else
				Astro.notify("Diagnose", "Zwischenablage fehlt.", Astro.PALETTE.amber)
			end
		end,
	})
	s2:Button({
		Title = "Diagnose anzeigen",
		Id = "diag",
		Callback = function()
			Astro.notify("Diagnose", Astro.status.diag, Astro.PALETTE.cyan)
		end,
	})
end

Astro.registerTab({ id = "main", title = "Main", glyph = "◈", build = buildMain })
Astro.registerTab({ id = "aimbot", title = "Aimbot", glyph = "◎", build = buildAimbot })
Astro.registerTab({ id = "esp", title = "ESP", glyph = "◉", build = buildEsp })
Astro.registerTab({ id = "design", title = "Design", glyph = "◐", build = buildDesign })
Astro.registerTab({ id = "settings", title = "Optionen", glyph = "⚙", build = buildSettings })
