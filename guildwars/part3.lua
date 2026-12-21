-- ============================================================================
--  ASTRO HUB · v8.2 · Teil 3/7 · Fenster, Design-Deko, Tabs, Hinweise
-- ============================================================================

local WIN_W, WIN_H = 720, 486
local HEADER_H = 62
local TABS_H = TOUCH and 46 or 38

function ui.refreshLayout()
	local cam = Workspace.CurrentCamera
	local ok, vp = pcall(function()
		return cam.ViewportSize
	end)
	if not ok or not vp then
		vp = Vector2.new(1280, 720)
	end
	local s = math.clamp(math.min(vp.X / (WIN_W + 24), vp.Y / (WIN_H + 18)), 0.45, 1.0)
	ui.baseScale = s
	if ui.scale then
		ui.scale.Scale = s
	end
end

local function styleTab(t, active)
	local pal = Astro.PALETTE
	t.btn.BackgroundColor3 = active and pal.cyan or pal.rowHover
	t.btn.BackgroundTransparency = active and 0.88 or 1
	t.btnStroke.Color = pal.cyan
	t.btnStroke.Transparency = active and 0.3 or 1
	t.text.TextColor3 = active and pal.text or pal.dim
	t.glyph.TextColor3 = active and pal.cyan or pal.dim
	t.underline.Visible = active
	t.underline.BackgroundColor3 = pal.cyan
end

function ui.selectTab(id)
	ui.active = id
	for _, t in ipairs(ui.tabs) do
		local active = (t.id == id)
		if t.frame then
			t.frame.Visible = active
			if active then
				t.frame.CanvasPosition = Vector2.new(0, 0)
			end
		end
		styleTab(t, active)
	end
end

function ui.addTab(def, index)
	local total = math.max(1, #Astro.tabs)
	local gap = 4
	local btn = create("TextButton", {
		Name = "TabBtn_" .. def.id,
		Size = UDim2.new(1 / total, -(gap * (total - 1)) / total, 1, 0),
		BackgroundColor3 = P.rowHover,
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		LayoutOrder = index,
	}, ui.tabBar)
	corner(btn, "small")
	local btnStroke = stroke(btn, P.cyan, 1, 1)
	local glyph = label(btn, {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 12, 0.5, 0),
		Size = UDim2.fromOffset(18, 18),
		Text = def.glyph or "•",
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = P.dim,
	})
	local text = label(btn, {
		Position = UDim2.fromOffset(34, 0),
		Size = UDim2.new(1, -40, 1, 0),
		Text = string.upper(def.title or def.id),
		TextSize = 12,
		Font = Enum.Font.GothamBold,
		TextColor3 = P.dim,
	})
	local underline = create("Frame", {
		Name = "Underline",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -1),
		Size = UDim2.fromOffset(30, 2),
		BackgroundColor3 = P.cyan,
		BorderSizePixel = 0,
		Visible = false,
	}, btn)
	corner(underline, 999)
	local entry = { id = def.id, btn = btn, btnStroke = btnStroke, glyph = glyph, text = text, underline = underline }
	table.insert(ui.tabs, entry)
	btn.Activated:Connect(function()
		ui.selectTab(def.id)
	end)
	btn.MouseEnter:Connect(function()
		if ui.active ~= def.id then
			btn.BackgroundTransparency = 0.6
		end
	end)
	btn.MouseLeave:Connect(function()
		if ui.active ~= def.id then
			btn.BackgroundTransparency = 1
		end
	end)

	local frame = create("ScrollingFrame", {
		Name = "Tab_" .. def.id,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(0, 0, 0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = TOUCH and 4 or 3,
		ScrollBarImageColor3 = P.cyan,
		ScrollBarImageTransparency = 0.35,
		Visible = false,
	}, ui.content)
	create("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 10),
	}, frame)
	create("UIPadding", {
		PaddingRight = UDim.new(0, 6),
		PaddingBottom = UDim.new(0, 8),
	}, frame)

	local order = 0
	local tabObj = { id = def.id, frame = frame }
	function tabObj:Section(cfg)
		order += 1
		return makeSection(self, cfg or {}, order)
	end
	function tabObj:Banner(image)
		local banner = create("Frame", {
			Name = "Banner",
			Size = UDim2.new(1, 0, 0, 126),
			BackgroundColor3 = P.card,
			BorderSizePixel = 0,
			ClipsDescendants = true,
			LayoutOrder = -1,
		}, frame)
		corner(banner, "card")
		stroke(banner, P.cardLine, 1, 0.45)
		create("ImageLabel", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Image = image,
			ScaleType = Enum.ScaleType.Crop,
		}, banner)
		return banner
	end
	entry.frame = frame
	def.build(tabObj)
	themeBind(function()
		styleTab(entry, ui.active == def.id)
		frame.ScrollBarImageColor3 = Astro.PALETTE.cyan
	end)
	return entry
end

function ui.build()
	if ui.built then
		return
	end
	ui.built = true

	local root = create("Frame", {
		Name = "Window",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		Size = UDim2.fromOffset(WIN_W, WIN_H),
		BackgroundTransparency = 1,
		Visible = false,
	}, uiGui)
	ui.root = root
	ui.scale = create("UIScale", { Scale = 1 }, root)

	local shadow = create("Frame", {
		Name = "Shadow",
		Position = UDim2.new(0, -8, 0, 10),
		Size = UDim2.new(1, 16, 1, 20),
		BackgroundColor3 = P.shadow,
		BackgroundTransparency = 0.55,
		BorderSizePixel = 0,
	}, root)
	corner(shadow, "win")

	local win = create("Frame", {
		Name = "Main",
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundColor3 = P.bg1,
		BorderSizePixel = 0,
		ClipsDescendants = true,
	}, root)
	corner(win, "win")
	local winGrad = gradient(win, P.bg1, P.bg2, 112)
	local winStroke = stroke(win, P.cardLine, 1, 0.3)

	-- Design-Deko (wird vom Fenster beschnitten, liegt hinter dem Inhalt)
	local decorMono = create("Frame", { Name = "DecorMono", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 1 }, win)
	local monoMark = label(decorMono, {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, 14, 1, 50),
		Size = UDim2.fromOffset(540, 180),
		Text = "ASTRO",
		Font = Enum.Font.GothamBlack,
		TextSize = 152,
		TextColor3 = Color3.fromRGB(255, 255, 255),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextTransparency = 0.955,
		ZIndex = 1,
	})
	local decorAstro = create("Frame", { Name = "DecorAstro", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 1 }, win)
	local orbA = create("Frame", { Size = UDim2.fromOffset(300, 300), Position = UDim2.fromOffset(-100, -130), BackgroundColor3 = Color3.fromRGB(104, 214, 255), BackgroundTransparency = 0.93, BorderSizePixel = 0, ZIndex = 1 }, decorAstro)
	corner(orbA, 999)
	local orbB = create("Frame", { Size = UDim2.fromOffset(340, 340), Position = UDim2.new(1, -150, 1, -190), BackgroundColor3 = Color3.fromRGB(154, 134, 255), BackgroundTransparency = 0.92, BorderSizePixel = 0, ZIndex = 1 }, decorAstro)
	corner(orbB, 999)
	local decorNeon = create("Frame", { Name = "DecorNeon", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 1 }, win)
	local neonLines = {}
	for i = 1, 9 do
		neonLines[i] = create("Frame", {
			Position = UDim2.new(0, 0, 0, 58 + i * 42),
			Size = UDim2.new(1, 0, 0, 1),
			BackgroundColor3 = Color3.fromRGB(190, 255, 60),
			BackgroundTransparency = 0.94,
			BorderSizePixel = 0,
			ZIndex = 1,
		}, decorNeon)
	end
	local neonBar = create("Frame", { Position = UDim2.new(1, -4, 0, HEADER_H + 8), Size = UDim2.fromOffset(4, 130), BackgroundColor3 = Color3.fromRGB(190, 255, 60), BackgroundTransparency = 0.2, BorderSizePixel = 0, ZIndex = 1 }, decorNeon)
	local decorFrost = create("Frame", { Name = "DecorFrost", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 1 }, win)
	local frostOrb = create("Frame", { Size = UDim2.fromOffset(320, 320), Position = UDim2.new(1, -150, 0, -160), BackgroundColor3 = Color3.fromRGB(206, 214, 228), BackgroundTransparency = 0.62, BorderSizePixel = 0, ZIndex = 1 }, decorFrost)
	corner(frostOrb, 999)
	-- Kopfzeile
	local header = create("Frame", { Name = "Header", Size = UDim2.new(1, 0, 0, HEADER_H), BackgroundTransparency = 1, ZIndex = 5 }, win)
	local logoBox = create("Frame", {
		Name = "Logo",
		Position = UDim2.fromOffset(16, 14),
		Size = UDim2.fromOffset(34, 34),
		BackgroundColor3 = P.cyan,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		ZIndex = 6,
	}, header)
	corner(logoBox, "small")
	local logoGrad = gradient(logoBox, P.cyan, P.violet, 45)
	local logoStroke = stroke(logoBox, P.ink, 1, 0.5)
	local iconSrc = CONFIG.LogoImage
	if type(iconSrc) ~= "string" or iconSrc == "" then
		iconSrc = CONFIG.ToggleImage
	end
	local iconResolved = Astro.resolveImage(iconSrc, "icon")
	local logoGlyph = nil
	if iconResolved then
		create("ImageLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = iconResolved, ScaleType = Enum.ScaleType.Crop, ZIndex = 7 }, logoBox)
	else
		logoGlyph = label(logoBox, { Size = UDim2.fromScale(1, 1), Text = "A", Font = Enum.Font.GothamBlack, TextSize = 18, TextColor3 = P.ink, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 7 })
	end
	local title = label(header, { Position = UDim2.fromOffset(60, 12), Size = UDim2.fromOffset(260, 20), Text = "Astro Hub", Font = Enum.Font.GothamBlack, TextSize = 17, ZIndex = 6 })
	local sub = label(header, { Position = UDim2.fromOffset(60, 32), Size = UDim2.fromOffset(340, 13), Text = "Made with Love  ·  GUILD WARS", TextSize = 10, TextColor3 = P.dim, ZIndex = 6 })
	local verPill = create("Frame", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -84, 0.5, 0),
		Size = UDim2.fromOffset(60, 22),
		BackgroundColor3 = P.row,
		BorderSizePixel = 0,
		ZIndex = 6,
	}, header)
	corner(verPill, "pill")
	local verStroke = stroke(verPill, P.rowLine, 1, 0.5)
	local verLabel = label(verPill, { Size = UDim2.fromScale(1, 1), Text = "v" .. CONFIG.Version, Font = Enum.Font.Code, TextSize = 10, TextColor3 = P.cyan, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 7 })
	local themeBtn = create("TextButton", {
		Name = "ThemeCycle",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -48, 0.5, 0),
		Size = UDim2.fromOffset(28, 28),
		BackgroundColor3 = P.row,
		Text = "",
		AutoButtonColor = false,
		ZIndex = 6,
	}, header)
	corner(themeBtn, "small")
	local themeStroke = stroke(themeBtn, P.rowLine, 1, 0.5)
	local themeGlyph = label(themeBtn, { Size = UDim2.fromScale(1, 1), Text = "◐", TextSize = 15, TextColor3 = P.cyan, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 7 })
	local minBtn = create("TextButton", {
		Name = "Minimize",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0),
		Size = UDim2.fromOffset(28, 28),
		BackgroundColor3 = P.row,
		Text = "",
		AutoButtonColor = false,
		ZIndex = 6,
	}, header)
	corner(minBtn, "small")
	local minStroke = stroke(minBtn, P.rowLine, 1, 0.5)
	local minGlyph = label(minBtn, { Size = UDim2.fromScale(1, 1), Text = "–", TextSize = 16, Font = Enum.Font.GothamBold, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 7 })
	themeBtn.Activated:Connect(function()
		local names = Astro.THEME_ORDER
		local cur = 1
		for i, n in ipairs(names) do
			if n == State.theme then
				cur = i
			end
		end
		local nextName = names[(cur % #names) + 1]
		Astro.setState("theme", nextName)
		local th = Astro.activeTheme
		Astro.notify("Design: " .. nextName, (th and th.tag) or "", Astro.PALETTE.cyan)
	end)
	minBtn.Activated:Connect(function()
		Astro.setOpen(false)
	end)

	local tabLineTop = create("Frame", { Position = UDim2.new(0, 0, 0, HEADER_H), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = P.cardLine, BackgroundTransparency = 0.45, BorderSizePixel = 0, ZIndex = 3 }, win)
	ui.tabBar = create("Frame", { Name = "TabBar", Position = UDim2.new(0, 0, 0, HEADER_H + 1), Size = UDim2.new(1, 0, 0, TABS_H - 2), BackgroundTransparency = 1, ZIndex = 4 }, win)
	create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 4),
		VerticalAlignment = Enum.VerticalAlignment.Center,
	}, ui.tabBar)
	create("UIPadding", {
		PaddingLeft = UDim.new(0, 14),
		PaddingRight = UDim.new(0, 14),
		PaddingTop = UDim.new(0, 4),
		PaddingBottom = UDim.new(0, 6),
	}, ui.tabBar)
	local tabLineBot = create("Frame", { Position = UDim2.new(0, 0, 0, HEADER_H + TABS_H), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = P.cardLine, BackgroundTransparency = 0.45, BorderSizePixel = 0, ZIndex = 3 }, win)

	ui.content = create("Frame", {
		Name = "Content",
		Position = UDim2.fromOffset(16, HEADER_H + TABS_H + 12),
		Size = UDim2.new(1, -32, 1, -(HEADER_H + TABS_H + 44)),
		BackgroundTransparency = 1,
		ZIndex = 4,
	}, win)

	local footLine = create("Frame", { Position = UDim2.new(0, 16, 1, -27), Size = UDim2.new(1, -32, 0, 1), BackgroundColor3 = P.cardLine, BackgroundTransparency = 0.55, BorderSizePixel = 0, ZIndex = 3 }, win)
	local footer = create("Frame", { Name = "Footer", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 16, 1, -7), Size = UDim2.new(1, -32, 0, 14), BackgroundTransparency = 1, ZIndex = 4 }, win)
	local online = label(footer, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.fromOffset(150, 14), Text = "●  ONLINE", TextSize = 10, TextColor3 = P.green, Font = Enum.Font.Code })
	local sbRight = label(footer, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(430, 14), Text = "FPS –  ·  Spieler –  ·  Ziele –", TextSize = 10, TextColor3 = P.dim, TextXAlignment = Enum.TextXAlignment.Right, Font = Enum.Font.Code })
	Astro.onStats(function(stats)
		local right = string.format("FPS %s  ·  Spieler %s/%s  ·  Ziele %s", tostring(stats.fps or "–"), tostring(stats.tracked or stats.players or "–"), tostring(stats.total or "–"), tostring(stats.targets or "–"))
		if sbRight.Text ~= right then
			sbRight.Text = right
		end
	end)

	-- Popup-Ebene (über dem Fenster) + Hinweis-Ebene
	ui.popupLayer = create("Frame", { Name = "Popups", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, uiGui)
	ui.toastLayer = create("Frame", {
		Name = "Toasts",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 56),
		Size = UDim2.fromOffset(296, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
	}, uiGui)
	create("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 6),
	}, ui.toastLayer)

	themeBind(function()
		local pal = Astro.PALETTE
		shadow.BackgroundColor3 = pal.shadow
		shadow.BackgroundTransparency = pal.dark and 0.5 or 0.8
		win.BackgroundColor3 = pal.bg1
		winGrad.Color = seq(pal.bg1, pal.bg2)
		winStroke.Color = pal.cardLine
		winStroke.Transparency = pal.dark and 0.3 or 0.12
		decorMono.Visible = pal.id == "mono"
		decorAstro.Visible = pal.id == "astro"
		decorNeon.Visible = pal.id == "neon"
		decorFrost.Visible = pal.id == "frost"
		monoMark.TextColor3 = pal.decor
		orbA.BackgroundColor3 = pal.cyan
		orbB.BackgroundColor3 = pal.violet
		frostOrb.BackgroundColor3 = pal.cardLine
		neonBar.BackgroundColor3 = pal.cyan
		for _, line in ipairs(neonLines) do
			line.BackgroundColor3 = pal.cyan
		end
		logoBox.BackgroundColor3 = pal.cyan
		logoGrad.Color = seq(pal.cyan, pal.violet)
		logoStroke.Color = pal.ink
		if logoGlyph then
			logoGlyph.TextColor3 = pal.ink
		end
		title.TextColor3 = pal.text
		sub.TextColor3 = pal.dim
		verPill.BackgroundColor3 = pal.row
		verStroke.Color = pal.rowLine
		verLabel.TextColor3 = pal.cyan
		themeBtn.BackgroundColor3 = pal.row
		themeStroke.Color = pal.rowLine
		themeGlyph.TextColor3 = pal.cyan
		minBtn.BackgroundColor3 = pal.row
		minStroke.Color = pal.rowLine
		minGlyph.TextColor3 = pal.text
		tabLineTop.BackgroundColor3 = pal.cardLine
		tabLineBot.BackgroundColor3 = pal.cardLine
		footLine.BackgroundColor3 = pal.cardLine
		online.TextColor3 = pal.green
		sbRight.TextColor3 = pal.dim
	end)

	-- Ziehen am Kopf (Mehrfinger-Schutz)
	do
		local dragging, startOffset, startInput, activeInput = false, nil, nil, nil
		header.InputBegan:Connect(function(input)
			local t = input.UserInputType
			if dragging then
				return
			end
			if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
				local pos = root.Position
				dragging = true
				activeInput = input
				startOffset = Vector2.new(pos.X.Offset, pos.Y.Offset)
				startInput = input.Position
			end
		end)
		UserInputService.InputChanged:Connect(function(input)
			if not dragging or input ~= activeInput then
				return
			end
			local t = input.UserInputType
			if t == Enum.UserInputType.MouseMovement or t == Enum.UserInputType.Touch then
				local s = ui.baseScale or 1
				local delta = input.Position - startInput
				root.Position = UDim2.new(0.5, startOffset.X + delta.X / s, 0.5, startOffset.Y + delta.Y / s)
			end
		end)
		UserInputService.InputEnded:Connect(function(input)
			if not dragging or input ~= activeInput then
				return
			end
			local t = input.UserInputType
			if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
				dragging = false
				activeInput = nil
			end
		end)
	end

	local camConn = nil
	local function bindCam()
		if camConn then
			pcall(function()
				camConn:Disconnect()
			end)
			camConn = nil
		end
		local cam = Workspace.CurrentCamera
		if cam then
			pcall(function()
				camConn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(ui.refreshLayout)
			end)
		end
		ui.refreshLayout()
	end
	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(bindCam)
	Astro.onCamera(function()
		bindCam()
	end)
	bindCam()
end

-- Öffnen / Schließen, Zentrieren, Hinweise --------------------------------------

function Astro.setOpen(open)
	open = open and true or false
	Astro.open = open
	if not ui.root then
		return
	end
	ui.root.Visible = open
	if open then
		ui.refreshLayout()
		local base = ui.baseScale or 1
		if ui.scale then
			ui.scale.Scale = base * 0.94
			if not Astro.tween(ui.scale, 0.18, { Scale = base }, Enum.EasingStyle.Back, Enum.EasingDirection.Out) then
				ui.scale.Scale = base
			end
		end
	end
end

Astro.toggleWindow = function()
	Astro.setOpen(not Astro.open)
end

Astro.centerWindow = function()
	if ui.root then
		ui.root.Position = UDim2.new(0.5, 0, 0.5, 0)
	end
end

local toastIndex = 0

function Astro.notify(title, content, accent)
	local layer = ui.toastLayer
	if not layer then
		return
	end
	toastIndex += 1
	local pal = Astro.PALETTE
	accent = accent or pal.cyan
	local toast = create("Frame", {
		Name = "Toast",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = pal.card,
		BorderSizePixel = 0,
		LayoutOrder = -toastIndex,
	}, layer)
	corner(toast, "small")
	stroke(toast, accent, 1, 0.35)
	local scale = create("UIScale", { Scale = 0.92 }, toast)
	create("UIPadding", {
		PaddingTop = UDim.new(0, 9),
		PaddingBottom = UDim.new(0, 9),
		PaddingLeft = UDim.new(0, 16),
		PaddingRight = UDim.new(0, 12),
	}, toast)
	local col = create("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
	}, toast)
	create("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 2),
	}, col)
	label(col, {
		Size = UDim2.new(1, 0, 0, 16),
		Text = tostring(title or "Astro Hub"),
		TextSize = 12,
		Font = Enum.Font.GothamBold,
		TextColor3 = pal.text,
		LayoutOrder = 1,
	})
	label(col, {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Text = tostring(content or ""),
		TextSize = 10,
		TextColor3 = pal.dim,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		LayoutOrder = 2,
	})
	local bar = create("Frame", {
		Size = UDim2.new(0, 3, 1, -14),
		Position = UDim2.fromOffset(6, 7),
		BackgroundColor3 = accent,
		BorderSizePixel = 0,
	}, toast)
	corner(bar, 999)
	Astro.tween(scale, 0.18, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	if task and task.delay then
		task.delay(4.5, function()
			if toast and toast.Parent then
				toast:Destroy()
			end
		end)
	end
end
