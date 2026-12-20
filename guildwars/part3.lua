-- ============================================================================
--  ASTRO HUB · v4.0 · Teil 3/5 · Fenster, Tabs, Layout
-- ============================================================================

function ui.refreshLayout()
	local cam = Workspace.CurrentCamera
	local vp = (cam and cam.ViewportSize) or Vector2.new(1280, 720)
	local s = math.clamp(math.min(vp.X / 720, vp.Y / 500), 0.55, 1.02)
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
		t.btnStroke.Transparency = active and 0.25 or 1
		t.text.TextColor3 = active and P.text or P.dim
		t.glyph.TextColor3 = active and P.cyan or P.dim
	end
end

function ui.addTab(def, index)
	local btn = create("TextButton", {
		Name = "TabBtn_" .. def.id,
		Size = UDim2.new(1, 0, 0, 34),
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
		Position = UDim2.fromOffset(0, 9),
		BackgroundColor3 = P.cyan,
		BorderSizePixel = 0,
		Visible = false,
	}, btn)
	corner(accent, 999)
	gradient(accent, P.cyan, P.violet, 90)
	local glyph = label(btn, {
		Position = UDim2.fromOffset(10, 0),
		Size = UDim2.fromOffset(20, 34),
		Text = def.glyph or "•",
		TextSize = 13,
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
		ScrollBarThickness = 3,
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
		Size = UDim2.fromOffset(664, 452),
		BackgroundTransparency = 1,
		Visible = false,
	}, uiGui)
	ui.root = root
	ui.scale = create("UIScale", { Scale = 1 }, root)

	local shadow = create("Frame", {
		Name = "Shadow",
		Position = UDim2.new(0, -5, 0, 5),
		Size = UDim2.new(1, 10, 1, 10),
		BackgroundColor3 = Color3.fromRGB(0, 0, 0),
		BackgroundTransparency = 0.45,
		BorderSizePixel = 0,
	}, root)
	corner(shadow, 24)

	local win = create("Frame", {
		Name = "Main",
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderSizePixel = 0,
		ClipsDescendants = true,
	}, root)
	corner(win, 18)
	gradient(win, P.bg1, P.bg2, 115)
	stroke(win, P.cardLine, 1, 0.25)

	-- Kopfzeile
	local header = create("Frame", { Name = "Header", Size = UDim2.new(1, 0, 0, 48), BackgroundTransparency = 1 }, win)
	local logoBox = create("Frame", {
		Position = UDim2.fromOffset(12, 10),
		Size = UDim2.fromOffset(28, 28),
		BackgroundColor3 = P.cyan,
		BorderSizePixel = 0,
		ClipsDescendants = true,
	}, header)
	corner(logoBox, 9)
	gradient(logoBox, P.cyan, P.violet, 45)
	stroke(logoBox, Color3.fromRGB(255, 255, 255), 1, 0.6)
	local iconSrc = CONFIG.LogoImage
	if type(iconSrc) ~= "string" or iconSrc == "" then
		iconSrc = CONFIG.ToggleImage
	end
	local iconResolved = Astro.resolveImage(iconSrc, "icon")
	if iconResolved then
		create("ImageLabel", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Image = iconResolved,
			ScaleType = Enum.ScaleType.Crop,
		}, logoBox)
	else
		label(logoBox, {
			Size = UDim2.fromScale(1, 1),
			Text = "A",
			Font = Enum.Font.GothamBlack,
			TextSize = 16,
			TextColor3 = P.ink,
			TextXAlignment = Enum.TextXAlignment.Center,
		})
	end
	label(header, {
		Position = UDim2.fromOffset(48, 7),
		Size = UDim2.fromOffset(220, 18),
		Text = "Astro Hub",
		Font = Enum.Font.GothamBold,
		TextSize = 16,
	})
	label(header, {
		Position = UDim2.fromOffset(48, 24),
		Size = UDim2.fromOffset(220, 14),
		Text = "Made with Love",
		TextSize = 11,
		TextColor3 = P.dim,
	})
	local pill = create("Frame", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -46, 0.5, 0),
		Size = UDim2.fromOffset(86, 20),
		BackgroundColor3 = P.row,
		BorderSizePixel = 0,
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
	})
	local minBtn = create("TextButton", {
		Name = "Minimize",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8, 0.5, 0),
		Size = UDim2.fromOffset(28, 28),
		BackgroundColor3 = P.row,
		Text = "",
		AutoButtonColor = false,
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
		Position = UDim2.new(0, 0, 0, 48),
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundColor3 = P.cardLine,
		BackgroundTransparency = 0.5,
		BorderSizePixel = 0,
	}, win)

	-- Seitenleiste
	ui.sidebar = create("Frame", {
		Name = "Sidebar",
		Position = UDim2.fromOffset(0, 49),
		Size = UDim2.new(0, 150, 1, -57),
		BackgroundTransparency = 1,
	}, win)
	create("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 4),
	}, ui.sidebar)
	create("UIPadding", {
		PaddingTop = UDim.new(0, 10),
		PaddingLeft = UDim.new(0, 10),
		PaddingRight = UDim.new(0, 4),
	}, ui.sidebar)
	label(win, {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 15, 1, -9),
		Size = UDim2.fromOffset(132, 14),
		Text = "GUILD WARS · v" .. CONFIG.Version,
		TextSize = 10,
		TextColor3 = P.dim,
	})

	-- Inhalt
	ui.content = create("Frame", {
		Name = "Content",
		Position = UDim2.fromOffset(156, 56),
		Size = UDim2.new(1, -168, 1, -68),
		BackgroundTransparency = 1,
	}, win)

	-- Popup-Ebene (über dem Fenster) + Hinweis-Ebene
	ui.popupLayer = create("Frame", {
		Name = "Popups",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
	}, uiGui)
	ui.toastLayer = create("Frame", {
		Name = "Toasts",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 44),
		Size = UDim2.fromOffset(270, 0),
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
		local dragging, startOffset, startInput = false, nil, nil
		header.InputBegan:Connect(function(input)
			local t = input.UserInputType
			if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
				local pos = root.Position
				dragging = true
				startOffset = Vector2.new(pos.X.Offset, pos.Y.Offset)
				startInput = input.Position
			end
		end)
		UserInputService.InputChanged:Connect(function(input)
			if not dragging then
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
			if not dragging then
				return
			end
			local t = input.UserInputType
			if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
				dragging = false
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
			if TweenService then
				ui.scale.Scale = base * 0.96
				local tw = TweenService:Create(ui.scale, TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = base })
				if tw then
					tw:Play()
				else
					ui.scale.Scale = base
				end
			else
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
	local toast = create("Frame", {
		Name = "Toast",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = P.card,
		BorderSizePixel = 0,
		LayoutOrder = -toastIndex,
	}, layer)
	corner(toast, 10)
	stroke(toast, accent or P.cyan, 1, 0.35)
	create("UIPadding", {
		PaddingTop = UDim.new(0, 8),
		PaddingBottom = UDim.new(0, 8),
		PaddingLeft = UDim.new(0, 12),
		PaddingRight = UDim.new(0, 12),
	}, toast)
	create("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 2),
	}, toast)
	label(toast, {
		Size = UDim2.new(1, 0, 0, 16),
		Text = tostring(title or "Astro Hub"),
		TextSize = 13,
		Font = Enum.Font.GothamBold,
		LayoutOrder = 1,
	})
	label(toast, {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Text = tostring(content or ""),
		TextSize = 11,
		TextColor3 = P.dim,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		LayoutOrder = 2,
	})
	if task and task.delay then
		task.delay(4, function()
			if toast and toast.Parent then
				toast:Destroy()
			end
		end)
	end
end
