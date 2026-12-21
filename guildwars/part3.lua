-- ============================================================================
--  ASTRO HUB · v7.0 · Teil 3/5 · Fenster, Tabs, Layout, Hinweise
-- ============================================================================

local TOUCH = Astro.isTouch == true

function ui.refreshLayout()
	local cam = Workspace.CurrentCamera
	local vp = (cam and cam.ViewportSize) or Vector2.new(1280, 720)
	local s = math.clamp(math.min(vp.X / 700, vp.Y / 490), 0.5, 1.02)
	ui.baseScale = s
	if ui.scale then
		ui.scale.Scale = s
	end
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
		t.accent.Visible = active
		t.btn.BackgroundColor3 = P.rowHover
		t.btn.BackgroundTransparency = active and 0 or 1
		t.btnStroke.Transparency = active and 0.3 or 1
		t.text.TextColor3 = active and P.text or P.dim
		t.glyph.TextColor3 = active and P.cyan or P.dim
	end
end

function ui.addTab(def, index)
	local tabH = TOUCH and 42 or 36
	local btn = create("TextButton", {
		Name = "TabBtn_" .. def.id,
		Size = UDim2.new(1, 0, 0, tabH),
		BackgroundColor3 = P.rowHover,
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		LayoutOrder = index,
	}, ui.sidebar)
	corner(btn, 10)
	local btnStroke = stroke(btn, P.cyan, 1, 1)
	local accent = create("Frame", {
		Size = UDim2.fromOffset(3, 16),
		Position = UDim2.fromOffset(0, TOUCH and 13 or 10),
		BackgroundColor3 = P.cyan,
		BorderSizePixel = 0,
		Visible = false,
	}, btn)
	corner(accent, 999)
	gradient(accent, P.cyan, P.violet, 90)
	local glyph = label(btn, {
		Position = UDim2.fromOffset(11, 0),
		Size = UDim2.fromOffset(20, tabH),
		Text = def.glyph or "•",
		TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = P.dim,
	})
	local text = label(btn, {
		Position = UDim2.fromOffset(36, 0),
		Size = UDim2.new(1, -42, 1, 0),
		Text = def.title or def.id,
		TextSize = 13,
		Font = Enum.Font.GothamMedium,
		TextColor3 = P.dim,
	})
	local entry = { id = def.id, btn = btn, btnStroke = btnStroke, accent = accent, glyph = glyph, text = text }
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
		PaddingBottom = UDim.new(0, 10),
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
		corner(banner, 14)
		stroke(banner, P.cardLine, 1, 0.5)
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
		Size = UDim2.fromOffset(676, 472),
		BackgroundTransparency = 1,
		Visible = false,
	}, uiGui)
	ui.root = root
	ui.scale = create("UIScale", { Scale = 1 }, root)

	local shadow = create("Frame", {
		Name = "Shadow",
		Position = UDim2.new(0, -6, 0, 8),
		Size = UDim2.new(1, 12, 1, 12),
		BackgroundColor3 = Color3.fromRGB(0, 0, 0),
		BackgroundTransparency = 0.45,
		BorderSizePixel = 0,
	}, root)
	corner(shadow, 26)

	local win = create("Frame", {
		Name = "Main",
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderSizePixel = 0,
		ClipsDescendants = true,
	}, root)
	corner(win, 20)
	gradient(win, P.bg1, P.bg2, 118)
	stroke(win, P.cardLine, 1, 0.25)

	-- Dekorative Lichtflecken (werden vom Fenster beschnitten)
	local orbA = create("Frame", {
		Name = "OrbA",
		Size = UDim2.fromOffset(230, 230),
		Position = UDim2.fromOffset(-80, -100),
		BackgroundColor3 = P.cyan,
		BackgroundTransparency = 0.93,
		BorderSizePixel = 0,
	}, win)
	corner(orbA, 999)
	local orbB = create("Frame", {
		Name = "OrbB",
		Size = UDim2.fromOffset(290, 290),
		Position = UDim2.new(1, -150, 1, -170),
		BackgroundColor3 = P.violet,
		BackgroundTransparency = 0.92,
		BorderSizePixel = 0,
	}, win)
	corner(orbB, 999)

	-- Kopfzeile
	local HEADER_H = 58
	local header = create("Frame", { Name = "Header", Size = UDim2.new(1, 0, 0, HEADER_H), BackgroundTransparency = 1, ZIndex = 3 }, win)
	local logoBox = create("Frame", {
		Position = UDim2.fromOffset(14, 13),
		Size = UDim2.fromOffset(32, 32),
		BackgroundColor3 = P.cyan,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		ZIndex = 4,
	}, header)
	corner(logoBox, 10)
	gradient(logoBox, P.cyan, P.violet, 45)
	stroke(logoBox, Color3.fromRGB(255, 255, 255), 1, 0.55)
	local iconSrc = CONFIG.LogoImage
	if type(iconSrc) ~= "string" or iconSrc == "" then
		iconSrc = CONFIG.ToggleImage
	end
	local iconResolved = Astro.resolveImage(iconSrc, "icon")
	if iconResolved then
		create("ImageLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = iconResolved, ScaleType = Enum.ScaleType.Crop, ZIndex = 5 }, logoBox)
	else
		label(logoBox, { Size = UDim2.fromScale(1, 1), Text = "A", Font = Enum.Font.GothamBlack, TextSize = 17, TextColor3 = P.ink, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 5 })
	end
	label(header, {
		Position = UDim2.fromOffset(56, 11),
		Size = UDim2.fromOffset(240, 19),
		Text = "Astro Hub",
		Font = Enum.Font.GothamBold,
		TextSize = 17,
		ZIndex = 4,
	})
	label(header, {
		Position = UDim2.fromOffset(56, 30),
		Size = UDim2.fromOffset(280, 14),
		Text = "Made with Love  ·  GUILD WARS",
		TextSize = 11,
		TextColor3 = P.dim,
		ZIndex = 4,
	})
	local pill = create("Frame", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -48, 0.5, 0),
		Size = UDim2.fromOffset(88, 22),
		BackgroundColor3 = P.row,
		BorderSizePixel = 0,
		ZIndex = 4,
	}, header)
	corner(pill, 999)
	stroke(pill, P.cyan, 1, 0.55)
	label(pill, {
		Size = UDim2.fromScale(1, 1),
		Text = "v" .. CONFIG.Version .. " · PRO",
		TextSize = 10,
		TextColor3 = P.cyan,
		Font = Enum.Font.GothamBold,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 5,
	})
	local minBtn = create("TextButton", {
		Name = "Minimize",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(28, 28),
		BackgroundColor3 = P.row,
		Text = "",
		AutoButtonColor = false,
		ZIndex = 4,
	}, header)
	corner(minBtn, 8)
	stroke(minBtn, P.rowLine, 1, 0.5)
	label(minBtn, {
		Size = UDim2.fromScale(1, 1),
		Text = "–",
		TextSize = 16,
		Font = Enum.Font.GothamBold,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	minBtn.Activated:Connect(function()
		Astro.setOpen(false)
	end)
	create("Frame", {
		Position = UDim2.new(0, 0, 0, HEADER_H),
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundColor3 = P.cardLine,
		BackgroundTransparency = 0.5,
		BorderSizePixel = 0,
	}, win)

	-- Seitenleiste
	ui.sidebar = create("Frame", {
		Name = "Sidebar",
		Position = UDim2.fromOffset(0, HEADER_H + 8),
		Size = UDim2.new(0, 154, 1, -(HEADER_H + 36)),
		BackgroundTransparency = 1,
		ZIndex = 3,
	}, win)
	create("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 5),
	}, ui.sidebar)
	create("UIPadding", {
		PaddingTop = UDim.new(0, 4),
		PaddingLeft = UDim.new(0, 10),
		PaddingRight = UDim.new(0, 4),
	}, ui.sidebar)
	label(win, {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 16, 1, -8),
		Size = UDim2.fromOffset(132, 14),
		Text = "GUILD WARS  ·  FFA",
		TextSize = 10,
		TextColor3 = P.dim,
		ZIndex = 3,
	})

	-- Inhalt + Statusleiste
	ui.content = create("Frame", {
		Name = "Content",
		Position = UDim2.fromOffset(160, HEADER_H + 10),
		Size = UDim2.new(1, -172, 1, -(HEADER_H + 42)),
		BackgroundTransparency = 1,
		ZIndex = 3,
	}, win)
	local statusBar = create("Frame", {
		Name = "StatusBar",
		Position = UDim2.new(0, 160, 1, -22),
		Size = UDim2.new(1, -172, 0, 14),
		BackgroundTransparency = 1,
		ZIndex = 3,
	}, win)
	label(statusBar, {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 0, 0.5, 0),
		Size = UDim2.fromOffset(120, 14),
		Text = "●  Online",
		TextSize = 10,
		TextColor3 = P.green,
		Font = Enum.Font.GothamMedium,
	})
	local sbRight = label(statusBar, {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.fromOffset(300, 14),
		Text = "FPS –  ·  Spieler –  ·  Ziele –",
		TextSize = 10,
		TextColor3 = P.dim,
		TextXAlignment = Enum.TextXAlignment.Right,
		Font = Enum.Font.GothamMedium,
	})
	Astro.onStats(function(stats)
		local right = string.format("FPS %s  ·  Spieler %s  ·  Ziele %s", tostring(stats.fps or "–"), tostring(stats.players or "–"), tostring(stats.targets or "–"))
		if sbRight.Text ~= right then
			sbRight.Text = right
		end
	end)

	-- Popup-Ebene (über dem Fenster) + Hinweis-Ebene
	ui.popupLayer = create("Frame", { Name = "Popups", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, uiGui)
	ui.toastLayer = create("Frame", {
		Name = "Toasts",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 52),
		Size = UDim2.fromOffset(284, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
	}, uiGui)
	create("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 6),
	}, ui.toastLayer)

	-- Ziehen am Kopf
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
			camConn:Disconnect()
			camConn = nil
		end
		local cam = Workspace.CurrentCamera
		if cam then
			camConn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(ui.refreshLayout)
		end
		ui.refreshLayout()
	end
	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(bindCam)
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
	accent = accent or P.cyan
	local toast = create("Frame", {
		Name = "Toast",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = P.card,
		BorderSizePixel = 0,
		LayoutOrder = -toastIndex,
	}, layer)
	corner(toast, 10)
	stroke(toast, accent, 1, 0.35)
	local scale = create("UIScale", { Scale = 0.92 }, toast)
	create("UIPadding", {
		PaddingTop = UDim.new(0, 8),
		PaddingBottom = UDim.new(0, 8),
		PaddingLeft = UDim.new(0, 15),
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
		TextSize = 13,
		Font = Enum.Font.GothamBold,
		LayoutOrder = 1,
	})
	label(col, {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Text = tostring(content or ""),
		TextSize = 11,
		TextColor3 = P.dim,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		LayoutOrder = 2,
	})
	local bar = create("Frame", {
		Size = UDim2.new(0, 3, 1, -12),
		Position = UDim2.fromOffset(6, 6),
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
