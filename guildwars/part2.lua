-- ============================================================================
--  ASTRO HUB · Teil 2/3 · UI-Bausteine & Tabs (Main, Aimbot, ESP, Einstellungen)
-- ============================================================================

local T = Astro.T
local State = Astro.State
local DEFAULTS = Astro.DEFAULTS
local create = Astro.create
local corner = Astro.corner
local stroke = Astro.stroke
local gradient = Astro.gradient
local label = Astro.label
local tween = Astro.tween

local refreshers = {}

local function nextOrder(parent)
	local order = (parent:GetAttribute("AstroOrder") or 0) + 1
	parent:SetAttribute("AstroOrder", order)
	return order
end

-- Bausteine ----------------------------------------------------------------------

local function section(page, title, desc)
	local holder = create("Frame", {
		Size = UDim2.new(1, -6, 0, if desc then 50 else 32),
		BackgroundTransparency = 1,
		LayoutOrder = nextOrder(page),
	}, page)
	local bar = create("Frame", {
		Size = UDim2.fromOffset(4, 18),
		Position = UDim2.fromOffset(2, 7),
		BackgroundColor3 = T.accent,
		BorderSizePixel = 0,
	}, holder)
	corner(bar, 2)
	gradient(bar, T.accent, T.accent2, 90)
	label(holder, {
		Position = UDim2.fromOffset(14, 3),
		Size = UDim2.new(1, -16, 0, 26),
		Text = string.upper(title),
		Font = Enum.Font.GothamBold,
		TextSize = 12,
		TextColor3 = T.text,
	})
	if desc then
		label(holder, {
			Position = UDim2.fromOffset(14, 27),
			Size = UDim2.new(1, -16, 0, 18),
			Text = desc,
			TextSize = 12,
			TextColor3 = T.muted,
		})
	end
	return holder
end

local function panel(page, height)
	local p = create("Frame", {
		Size = UDim2.new(1, -6, 0, height),
		BackgroundColor3 = T.card,
		BackgroundTransparency = 0.06,
		BorderSizePixel = 0,
		LayoutOrder = nextOrder(page),
		ClipsDescendants = true,
	}, page)
	corner(p, 18)
	stroke(p, T.line, 1, 0.5)
	return p
end

local function card(page)
	local c = create("Frame", {
		Size = UDim2.new(1, -6, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = T.card,
		BackgroundTransparency = 0.08,
		BorderSizePixel = 0,
		LayoutOrder = nextOrder(page),
	}, page)
	corner(c, 16)
	stroke(c, T.line, 1, 0.55)
	create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 8) }, c)
	create("UIPadding", {
		PaddingTop = UDim.new(0, 12),
		PaddingBottom = UDim.new(0, 12),
		PaddingLeft = UDim.new(0, 12),
		PaddingRight = UDim.new(0, 12),
	}, c)
	return c
end

local function textCard(page, text, height)
	local c = panel(page, height or 80)
	label(c, {
		Position = UDim2.fromOffset(14, 12),
		Size = UDim2.new(1, -28, 1, -24),
		Text = text,
		TextWrapped = true,
		TextSize = 13,
		TextColor3 = Color3.fromRGB(200, 209, 226),
		TextYAlignment = Enum.TextYAlignment.Top,
	})
	return c
end

local function toggle(parent, text, key, onChange)
	local row = create("TextButton", {
		Size = UDim2.new(1, 0, 0, 44),
		BackgroundColor3 = T.cardHi,
		BackgroundTransparency = 0.55,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		LayoutOrder = nextOrder(parent),
	}, parent)
	corner(row, 12)
	label(row, {
		Position = UDim2.fromOffset(12, 0),
		Size = UDim2.new(1, -72, 1, 0),
		Text = text,
		TextSize = 14,
	})
	local pill = create("Frame", {
		Size = UDim2.fromOffset(44, 24),
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		BackgroundColor3 = T.off,
		BorderSizePixel = 0,
	}, row)
	corner(pill, 12)
	local knob = create("Frame", {
		Size = UDim2.fromOffset(18, 18),
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 3, 0.5, 0),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderSizePixel = 0,
		ZIndex = 2,
	}, pill)
	corner(knob, 9)
	local function apply(animate)
		local on = State[key] and true or false
		local goal = UDim2.new(if on then 1 else 0, if on then -21 else 3, 0.5, 0)
		local color = if on then T.accent else T.off
		if animate then
			tween(knob, 0.15, { Position = goal })
			tween(pill, 0.15, { BackgroundColor3 = color })
		else
			knob.Position = goal
			pill.BackgroundColor3 = color
		end
	end
	row.Activated:Connect(function()
		State[key] = not State[key]
		apply(true)
		if onChange then
			onChange(State[key])
		end
	end)
	apply(false)
	table.insert(refreshers, function()
		apply(false)
	end)
	return row
end

local function slider(parent, text, key, minValue, maxValue, suffix, decimals)
	local row = create("Frame", {
		Size = UDim2.new(1, 0, 0, 58),
		BackgroundColor3 = T.cardHi,
		BackgroundTransparency = 0.55,
		BorderSizePixel = 0,
		LayoutOrder = nextOrder(parent),
	}, parent)
	corner(row, 12)
	label(row, {
		Position = UDim2.fromOffset(12, 6),
		Size = UDim2.new(1, -110, 0, 20),
		Text = text,
		TextSize = 14,
	})
	local valueLabel = label(row, {
		Position = UDim2.new(1, -98, 0, 6),
		Size = UDim2.fromOffset(86, 20),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextSize = 13,
		TextColor3 = T.accent,
		Font = Enum.Font.GothamBold,
	})
	local track = create("Frame", {
		Size = UDim2.new(1, -24, 0, 6),
		Position = UDim2.fromOffset(12, 40),
		BackgroundColor3 = Color3.fromRGB(44, 52, 78),
		BorderSizePixel = 0,
	}, row)
	corner(track, 3)
	local fill = create("Frame", {
		Size = UDim2.new(0, 0, 1, 0),
		BackgroundColor3 = T.accent,
		BorderSizePixel = 0,
	}, track)
	corner(fill, 3)
	gradient(fill, T.accent, T.accent2, 0)
	local knob = create("Frame", {
		Size = UDim2.fromOffset(14, 14),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderSizePixel = 0,
		ZIndex = 2,
	}, track)
	corner(knob, 7)
	local hit = create("TextButton", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Text = "",
	}, row)

	local function formatValue(value)
		if decimals and decimals > 0 then
			return string.format("%." .. decimals .. "f", value) .. (suffix or "")
		end
		return tostring(math.floor(value + 0.5)) .. (suffix or "")
	end

	local function apply()
		local alpha = math.clamp((State[key] - minValue) / (maxValue - minValue), 0, 1)
		fill.Size = UDim2.new(alpha, 0, 1, 0)
		knob.Position = UDim2.new(alpha, 0, 0.5, 0)
		valueLabel.Text = formatValue(State[key])
	end

	local dragging = false
	local function setFromX(x)
		local width = track.AbsoluteSize.X
		if width <= 0 then
			return
		end
		local alpha = math.clamp((x - track.AbsolutePosition.X) / width, 0, 1)
		local raw = minValue + alpha * (maxValue - minValue)
		if not decimals or decimals == 0 then
			raw = math.floor(raw + 0.5)
		else
			raw = math.floor(raw * 100 + 0.5) / 100
		end
		State[key] = raw
		apply()
	end

	hit.InputBegan:Connect(function(input)
		local kind = input.UserInputType
		if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
			dragging = true
			setFromX(input.Position.X)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if not dragging then
			return
		end
		local kind = input.UserInputType
		if kind == Enum.UserInputType.MouseMovement or kind == Enum.UserInputType.Touch then
			setFromX(input.Position.X)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		local kind = input.UserInputType
		if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
			dragging = false
		end
	end)

	apply()
	table.insert(refreshers, apply)
	return row
end

local function option(parent, text, key, choices)
	local row = create("Frame", {
		Size = UDim2.new(1, 0, 0, 44),
		BackgroundColor3 = T.cardHi,
		BackgroundTransparency = 0.55,
		BorderSizePixel = 0,
		LayoutOrder = nextOrder(parent),
	}, parent)
	corner(row, 12)
	label(row, {
		Position = UDim2.fromOffset(12, 0),
		Size = UDim2.new(1, -140, 1, 0),
		Text = text,
		TextSize = 14,
	})
	local btn = create("TextButton", {
		Size = UDim2.fromOffset(118, 28),
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8, 0.5, 0),
		BackgroundColor3 = T.card,
		BorderSizePixel = 0,
		Font = Enum.Font.GothamBold,
		TextSize = 12,
		TextColor3 = T.accent,
		Text = State[key] .. "  ›",
		AutoButtonColor = true,
	}, row)
	corner(btn, 9)
	stroke(btn, T.accent, 1, 0.72)
	btn.Activated:Connect(function()
		local found = 1
		for index, choice in ipairs(choices) do
			if choice == State[key] then
				found = index
				break
			end
		end
		State[key] = choices[(found % #choices) + 1]
		btn.Text = State[key] .. "  ›"
	end)
	table.insert(refreshers, function()
		btn.Text = State[key] .. "  ›"
	end)
	return row
end

local function button(parent, text, style, onClick)
	local primary = style ~= "ghost"
	local btn = create("TextButton", {
		Size = UDim2.new(1, 0, 0, 42),
		BackgroundColor3 = if primary then T.accent else T.cardHi,
		BackgroundTransparency = if primary then 0 else 0.35,
		BorderSizePixel = 0,
		Font = Enum.Font.GothamBold,
		TextSize = 14,
		TextColor3 = if primary then Color3.fromRGB(8, 14, 26) else T.text,
		Text = text,
		AutoButtonColor = false,
		LayoutOrder = nextOrder(parent),
	}, parent)
	corner(btn, 12)
	if primary then
		gradient(btn, T.accent, T.accent2, 0)
	end
	btn.MouseEnter:Connect(function()
		tween(btn, 0.12, { BackgroundTransparency = if primary then 0.12 else 0.15 })
	end)
	btn.MouseLeave:Connect(function()
		tween(btn, 0.12, { BackgroundTransparency = if primary then 0 else 0.35 })
	end)
	btn.Activated:Connect(function()
		if onClick then
			local ok, err = pcall(onClick)
			if not ok then
				Astro.setDiag("Button-Fehler: " .. tostring(err))
			end
		end
	end)
	return btn
end

local function badge(parent, text, color)
	local b = create("TextLabel", {
		Size = UDim2.new(0, 0, 0, 22),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = color,
		BackgroundTransparency = 0.84,
		BorderSizePixel = 0,
		Font = Enum.Font.GothamBold,
		TextSize = 11,
		TextColor3 = color,
		Text = "  " .. text .. "  ",
		TextXAlignment = Enum.TextXAlignment.Center,
	}, parent)
	corner(b, 999)
	stroke(b, color, 1, 0.55)
	return b
end

-- Tab: Main ------------------------------------------------------------------------

local function buildMain(page)
	local profile = panel(page, 172)
	profile.BackgroundColor3 = T.card
	gradient(profile, T.card, Color3.fromRGB(31, 27, 62), 25)

	-- Avatar
	local avatarFrame = create("Frame", {
		Size = UDim2.fromOffset(84, 84),
		Position = UDim2.fromOffset(18, 18),
		BackgroundColor3 = T.accent,
		BorderSizePixel = 0,
	}, profile)
	corner(avatarFrame, 20)
	gradient(avatarFrame, T.accent, T.accent2, 45)
	local avatar = create("ImageLabel", {
		Size = UDim2.new(1, -4, 1, -4),
		Position = UDim2.fromOffset(2, 2),
		BackgroundColor3 = T.cardHi,
		BorderSizePixel = 0,
		Image = "",
		ScaleType = Enum.ScaleType.Crop,
	}, avatarFrame)
	corner(avatar, 18)
	local initials = label(avatar, {
		Size = UDim2.fromScale(1, 1),
		Text = string.upper(string.sub(lp.DisplayName ~= "" and lp.DisplayName or lp.Name, 1, 1)),
		Font = Enum.Font.GothamBlack,
		TextSize = 30,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	task.spawn(function()
		local ok, thumb = pcall(function()
			return Players:GetUserThumbnailAsync(lp.UserId, Enum.ThumbnailType.AvatarBust, Enum.ThumbnailSize.Size150x150)
		end)
		if ok and type(thumb) == "string" and avatar.Parent then
			avatar.Image = thumb
			initials.Visible = false
		end
	end)

	label(profile, {
		Position = UDim2.fromOffset(118, 18),
		Size = UDim2.new(1, -262, 0, 26),
		Text = lp.DisplayName,
		Font = Enum.Font.GothamBold,
		TextSize = 20,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	label(profile, {
		Position = UDim2.fromOffset(118, 44),
		Size = UDim2.new(1, -262, 0, 18),
		Text = "@" .. lp.Name,
		TextSize = 13,
		TextColor3 = T.muted,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	local idChip = create("TextLabel", {
		Position = UDim2.fromOffset(118, 68),
		Size = UDim2.new(0, 0, 0, 24),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = T.cardHi,
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		Font = Enum.Font.GothamBold,
		TextSize = 12,
		TextColor3 = T.text,
		Text = "  ID  " .. tostring(lp.UserId) .. "  ",
	}, profile)
	corner(idChip, 8)

	-- Plan- und Status-Badge
	local isPremium = lp.MembershipType == Enum.MembershipType.Premium or lp.MembershipType == Enum.MembershipType.Lifetime
	local planText = "Free"
	if lp.MembershipType == Enum.MembershipType.Lifetime then
		planText = "Premium · Lifetime"
	elseif isPremium then
		planText = "Premium"
	end
	local planColor = if isPremium then Color3.fromRGB(255, 205, 110) else T.accent
	local planBadge = badge(profile, planText, planColor)
	planBadge.AnchorPoint = Vector2.new(1, 0)
	planBadge.Position = UDim2.new(1, -16, 0, 18)
	local statusBadge = badge(profile, "Online", T.good)
	statusBadge.AnchorPoint = Vector2.new(1, 0)
	statusBadge.Position = UDim2.new(1, -16, 0, 46)

	-- Trennlinie + Statistiken
	create("Frame", {
		Size = UDim2.new(1, -36, 0, 1),
		Position = UDim2.fromOffset(18, 118),
		BackgroundColor3 = T.line,
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
	}, profile)
	local stats = {
		{ "ACCOUNT-ALTER", tostring(lp.AccountAge) .. " Tage" },
		{ "SPIELER IM SERVER", tostring(#Players:GetPlayers()) },
		{ "SPIEL", string.sub(game.Name ~= "" and game.Name or "Roblox", 1, 18) },
	}
	for index, info in ipairs(stats) do
		local colX = (index - 1) / 3
		label(profile, {
			Position = UDim2.new(colX, 18, 0, 126),
			Size = UDim2.new(1 / 3, -18, 0, 14),
			Text = info[1],
			TextSize = 10,
			Font = Enum.Font.GothamBold,
			TextColor3 = T.muted,
		})
		label(profile, {
			Position = UDim2.new(colX, 18, 0, 141),
			Size = UDim2.new(1 / 3, -18, 0, 20),
			Text = info[2],
			TextSize = 15,
			Font = Enum.Font.GothamBold,
			TextTruncate = Enum.TextTruncate.AtEnd,
		})
	end

	section(page, "Schnellzugriff", "Steuerung direkt vom Dashboard")
	local quick = card(page)
	toggle(quick, "Aimbot an/aus", "aimOn")
	toggle(quick, "ESP an/aus", "espOn")

	section(page, "Über Astro Hub")
	textCard(page, "Astro Hub ist das Dashboard für GUILD WARS. Das runde Toggle-Symbol bleibt immer sichtbar: Antippen öffnet und schließt das Fenster, Ziehen verschiebt es. Die FPS-Anzeige oben bleibt ebenfalls immer sichtbar.", 86)
end

-- Tab: Aimbot ----------------------------------------------------------------------

local function buildAimbot(page)
	section(page, "Zielhilfe", "Die Kamera zieht zum nächsten Gegner im Kreis.")
	local c1 = card(page)
	toggle(c1, "Aimbot an", "aimOn")
	toggle(c1, "Nur bei Rechtsklick halten (PC)", "aimHold")
	toggle(c1, "Fadenkreuz-Kreis zeigen", "aimCircle")
	section(page, "Ziel-Suche")
	local c2 = card(page)
	slider(c2, "Sichtfeld (FOV)", "aimFov", 30, 500, " px", 0)
	slider(c2, "Glättung (1 = sofort)", "aimSmooth", 0.05, 1, "", 2)
	slider(c2, "Reichweite", "aimRange", 50, 1500, " studs", 0)
	option(c2, "Zielpunkt", "aimPart", { "Kopf", "Brust", "Körper" })
	section(page, "Filter")
	local c3 = card(page)
	toggle(c3, "Nur Gegner (Team-Prüfung)", "aimTeam")
	toggle(c3, "Sichtlinie prüfen (Wand-Check)", "aimWall")
end

-- Tab: ESP -------------------------------------------------------------------------

local function buildEsp(page)
	section(page, "Spieler-Ansicht", "Gegner rot, eigenes Team blau.")
	local c1 = card(page)
	toggle(c1, "ESP an", "espOn")
	toggle(c1, "Nur Gegner (Team-Prüfung)", "espTeam")
	toggle(c1, "Leuchten (Highlight)", "espGlow")
	slider(c1, "Max. Distanz", "espDist", 100, 1500, " studs", 0)
	section(page, "Anzeige")
	local c2 = card(page)
	toggle(c2, "Kiste (Box)", "espBox")
	toggle(c2, "Lebensbalken", "espHealth")
	toggle(c2, "Name & Distanz", "espName")
	toggle(c2, "Linie zur Mitte (Tracer)", "espTracer")
end

-- Tab: Einstellungen ---------------------------------------------------------------

local function buildSettings(page)
	section(page, "Allgemein")
	local c1 = card(page)
	button(c1, "Fenster zentrieren", "ghost", function()
		window.Position = UDim2.new(0.5, 0, 0.5, 0)
		Astro.refreshLayout()
	end)
	button(c1, "Toggle zurücksetzen", "ghost", function()
		Astro.resetToggle()
	end)
	button(c1, "Einstellungen zurücksetzen", "primary", function()
		for key, value in pairs(DEFAULTS) do
			State[key] = value
		end
		for _, refresh in ipairs(refreshers) do
			refresh()
		end
	end)
	section(page, "Toggle-Bild")
	textCard(page, "Eigenes Bild: oben im Skript in CONFIG.ToggleImage eine rbxassetid://… oder https://… eintragen. Leer = eingebautes Astro-Symbol. Das Toggle-Symbol bleibt immer sichtbar und lässt sich mit Finger oder Maus verschieben.", 88)
	section(page, "Diagnose")
	local c2 = card(page)
	local diag = label(c2, {
		Size = UDim2.new(1, 0, 0, 44),
		Text = Astro.status.diag,
		TextWrapped = true,
		TextSize = 12,
		TextColor3 = T.muted,
		LayoutOrder = nextOrder(c2),
		TextYAlignment = Enum.TextYAlignment.Top,
	})
	Astro.diagLabel = diag
	section(page, "Version")
	textCard(page, "Astro Hub v" .. CONFIG.Version .. " · Profil, Aimbot und ESP. Silent Aim folgt im nächsten Update.", 58)
end

Astro.registerTab({ id = "main", title = "Main", glyph = "★", build = buildMain })
Astro.registerTab({ id = "aimbot", title = "Aimbot", glyph = "◎", build = buildAimbot })
Astro.registerTab({ id = "esp", title = "ESP", glyph = "◉", build = buildEsp })
Astro.registerTab({ id = "settings", title = "Einstellungen", short = "Optionen", glyph = "⚙", build = buildSettings })
