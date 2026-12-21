-- ============================================================================
--  ASTRO HUB · v8.1 · Teil 2/7 · UI-Bausteine (Design-fähig)
-- ============================================================================

local P = Astro.PALETTE
local create = Astro.create
local corner = Astro.corner
local stroke = Astro.stroke
local gradient = Astro.gradient
local label = Astro.label
local tween = Astro.tween
local themeBind = Astro.themeBind
local TOUCH = Astro.isTouch == true

-- Bild-Helfer: URL -> Custom-Asset, rbxassetid/rbxthumb bleibt direkt -----------

local imageCache = {}

function Astro.resolveImage(src, hint)
	if type(src) ~= "string" or src == "" then
		return nil
	end
	if string.find(src, "rbxasset", 1, true) or string.find(src, "rbxthumb", 1, true) then
		return src
	end
	if not string.find(src, "http", 1, true) then
		return src
	end
	local cached = imageCache[src]
	if cached ~= nil then
		return cached or nil
	end
	imageCache[src] = false
	local ok, path = pcall(function()
		if type(getcustomasset) ~= "function" then
			error("getcustomasset fehlt")
		end
		local fileName = "astro_" .. tostring(hint or "image") .. ".png"
		if type(writefile) == "function" then
			local body = game:HttpGet(src, true)
			if type(body) ~= "string" or #body < 100 then
				error("leere Antwort")
			end
			writefile(fileName, body)
		end
		return getcustomasset(fileName)
	end)
	if ok and type(path) == "string" and path ~= "" then
		imageCache[src] = path
		return path
	end
	warn("[Astro Hub] Bild konnte nicht geladen werden: " .. tostring(path))
	return nil
end

pcall(applyToggleImage)

local uiGui = Instance.new("ScreenGui")
uiGui.Name = "AstroHubUI"
uiGui.ResetOnSpawn = false
uiGui.IgnoreGuiInset = true
uiGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
uiGui.DisplayOrder = 5500
do
	local ok = pcall(function()
		uiGui.Parent = (gethui and gethui()) or game:GetService("CoreGui")
	end)
	if not ok then
		uiGui.Parent = lp:WaitForChild("PlayerGui")
	end
end
Astro.uiGui = uiGui

local ui = { tabs = {}, built = false, baseScale = 1, active = nil, atoms = {} }
Astro.ui = ui

-- Zahlen formatieren -------------------------------------------------------------

local function formatNumber(v)
	if math.abs(v - math.floor(v + 0.5)) < 0.001 then
		return tostring(math.floor(v + 0.5))
	end
	return string.format("%.2f", v)
end

local function seq(a, b)
	return ColorSequence.new(a, b)
end

-- Schalter -----------------------------------------------------------------------

local function makeToggle(parent, cfg)
	local hasDesc = cfg.Desc ~= nil and cfg.Desc ~= ""
	local height = hasDesc and (TOUCH and 54 or 48) or (TOUCH and 48 or 42)
	local row = create("Frame", {
		Name = "Toggle_" .. tostring(cfg.Key or cfg.Title),
		Size = UDim2.new(1, 0, 0, height),
		BackgroundColor3 = P.row,
		BorderSizePixel = 0,
	}, parent)
	corner(row, "row")
	local rowStroke = stroke(row, P.rowLine, 1, 0.55)
	local title = label(row, {
		Position = UDim2.fromOffset(14, hasDesc and (TOUCH and 7 or 6) or 0),
		Size = UDim2.new(1, -(TOUCH and 84 or 72), 0, hasDesc and 18 or height),
		Text = cfg.Title or "",
		TextSize = 13,
		Font = Enum.Font.GothamMedium,
	})
	local desc = nil
	if hasDesc then
		desc = label(row, {
			Position = UDim2.fromOffset(14, TOUCH and 28 or 24),
			Size = UDim2.new(1, -(TOUCH and 84 or 72), 0, 14),
			Text = cfg.Desc,
			TextSize = 10,
			TextColor3 = P.dim,
		})
	end
	local swW, swH = TOUCH and 46 or 42, TOUCH and 26 or 24
	local knobSize = TOUCH and 20 or 18
	local switch = create("Frame", {
		Name = "Switch",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0),
		Size = UDim2.fromOffset(swW, swH),
		BackgroundColor3 = P.track,
		BorderSizePixel = 0,
	}, row)
	corner(switch, "pill")
	local swStroke = stroke(switch, P.rowLine, 1, 0.55)
	local swGrad = gradient(switch, P.cyan, P.violet, 0)
	swGrad.Enabled = false
	local knob = create("Frame", {
		Name = "Knob",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 3, 0.5, 0),
		Size = UDim2.fromOffset(knobSize, knobSize),
		BackgroundColor3 = P.dim,
		BorderSizePixel = 0,
	}, switch)
	corner(knob, 999)
	local hit = create("TextButton", {
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
	}, row)

	local value = cfg.Value and true or false
	local function visual(animate)
		local pal = Astro.PALETTE
		swGrad.Color = seq(pal.cyan, pal.violet)
		swGrad.Enabled = value
		switch.BackgroundColor3 = value and pal.cyan or pal.track
		swStroke.Color = value and pal.cyan or pal.rowLine
		swStroke.Transparency = value and 0.45 or 0.55
		knob.BackgroundColor3 = value and pal.knob or pal.dim
		local goal = UDim2.new(0, value and (swW - knobSize - 3) or 3, 0.5, 0)
		if animate and tween(knob, 0.13, { Position = goal }) then
			return
		end
		knob.Position = goal
	end
	visual(false)

	local element = { value = value, row = row, title = title }
	themeBind(function()
		local pal = Astro.PALETTE
		row.BackgroundColor3 = pal.row
		rowStroke.Color = pal.rowLine
		title.TextColor3 = pal.text
		if desc then
			desc.TextColor3 = pal.dim
		end
		visual(false)
	end)
	hit.Activated:Connect(function()
		value = not value
		element.value = value
		visual(true)
		if cfg.Callback then
			cfg.Callback(value)
		end
	end)
	hit.MouseEnter:Connect(function()
		row.BackgroundColor3 = Astro.PALETTE.rowHover
	end)
	hit.MouseLeave:Connect(function()
		row.BackgroundColor3 = Astro.PALETTE.row
	end)

	function element:Set(v)
		value = v and true or false
		element.value = value
		visual(false)
	end
	return element
end

-- Schieberegler ------------------------------------------------------------------

local function makeSlider(parent, cfg)
	local minV = tonumber(cfg.Min) or 0
	local maxV = tonumber(cfg.Max) or 100
	local step = tonumber(cfg.Step) or 1
	local row = create("Frame", {
		Name = "Slider_" .. tostring(cfg.Key or cfg.Title),
		Size = UDim2.new(1, 0, 0, TOUCH and 60 or 54),
		BackgroundColor3 = P.row,
		BorderSizePixel = 0,
	}, parent)
	corner(row, "row")
	local rowStroke = stroke(row, P.rowLine, 1, 0.55)
	local title = label(row, {
		Position = UDim2.fromOffset(14, TOUCH and 8 or 7),
		Size = UDim2.new(1, -100, 0, 16),
		Text = cfg.Title or "",
		TextSize = 13,
		Font = Enum.Font.GothamMedium,
	})
	local chip = create("Frame", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, TOUCH and 6 or 5),
		Size = UDim2.fromOffset(64, 18),
		BackgroundColor3 = P.cyan,
		BackgroundTransparency = 0.88,
		BorderSizePixel = 0,
	}, row)
	corner(chip, "pill")
	local valueLabel = label(chip, {
		Size = UDim2.fromScale(1, 1),
		Text = "",
		TextSize = 11,
		TextColor3 = P.cyan,
		TextXAlignment = Enum.TextXAlignment.Center,
		Font = Enum.Font.Code,
	})
	local track = create("Frame", {
		Name = "Track",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 14, 0, TOUCH and 46 or 40),
		Size = UDim2.new(1, -28, 0, 4),
		BackgroundColor3 = P.track,
		BorderSizePixel = 0,
	}, row)
	corner(track, "pill")
	local fill = create("Frame", {
		Size = UDim2.new(0, 0, 1, 0),
		BackgroundColor3 = P.cyan,
		BorderSizePixel = 0,
	}, track)
	corner(fill, "pill")
	local fillGrad = gradient(fill, P.cyan, P.violet, 0)
	local knobSize = TOUCH and 16 or 14
	local knob = create("Frame", {
		Name = "Knob",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0, 0, 0.5, 0),
		Size = UDim2.fromOffset(knobSize, knobSize),
		BackgroundColor3 = P.knob,
		BorderSizePixel = 0,
	}, track)
	corner(knob, 999)
	local knobStroke = stroke(knob, P.knobLine, 2, 0.05)
	local hit = create("TextButton", {
		Name = "SliderHit_" .. tostring(cfg.Key or cfg.Title),
		Position = UDim2.new(0, 0, 0, 26),
		Size = UDim2.new(1, 0, 0, TOUCH and 34 or 26),
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
	}, row)

	local value = tonumber(cfg.Default) or minV
	local function visual()
		local frac = 0
		if maxV > minV then
			frac = math.clamp((value - minV) / (maxV - minV), 0, 1)
		end
		fill.Size = UDim2.new(frac, 0, 1, 0)
		knob.Position = UDim2.new(frac, 0, 0.5, 0)
		if cfg.Format then
			valueLabel.Text = cfg.Format(value)
		else
			valueLabel.Text = formatNumber(value)
		end
	end

	local dragging = false
	local activeInput = nil
	local element = { value = value, row = row }
	local function fromInput(input)
		local trackX = track.AbsolutePosition.X
		local trackW = track.AbsoluteSize.X
		if trackW <= 0 then
			return
		end
		local frac = math.clamp((input.Position.X - trackX) / trackW, 0, 1)
		local raw = minV + frac * (maxV - minV)
		if step > 0 then
			raw = math.floor(raw / step + 0.5) * step
		end
		raw = math.clamp(raw, minV, maxV)
		raw = math.floor(raw * 100 + 0.5) / 100
		if raw ~= value then
			value = raw
			element.value = value
			visual()
			if cfg.Callback then
				cfg.Callback(value)
			end
		end
	end
	hit.InputBegan:Connect(function(input)
		local t = input.UserInputType
		if dragging then
			return
		end
		if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
			dragging = true
			activeInput = input
			fromInput(input)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if not dragging or input ~= activeInput then
			return
		end
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseMovement or t == Enum.UserInputType.Touch then
			fromInput(input)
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
	visual()

	themeBind(function()
		local pal = Astro.PALETTE
		row.BackgroundColor3 = pal.row
		rowStroke.Color = pal.rowLine
		title.TextColor3 = pal.text
		chip.BackgroundColor3 = pal.cyan
		valueLabel.TextColor3 = pal.cyan
		track.BackgroundColor3 = pal.track
		fill.BackgroundColor3 = pal.cyan
		fillGrad.Color = seq(pal.cyan, pal.violet)
		knob.BackgroundColor3 = pal.knob
		knobStroke.Color = pal.knobLine
		visual()
	end)

	function element:Set(v)
		value = tonumber(v) or minV
		element.value = value
		visual()
	end
	return element
end

-- Auswahl-Menue ------------------------------------------------------------------

local function makeDropdown(parent, cfg)
	local values = cfg.Values or {}
	local value = cfg.Value or values[1] or ""
	local row = create("Frame", {
		Name = "Dropdown_" .. tostring(cfg.Key or cfg.Title),
		Size = UDim2.new(1, 0, 0, TOUCH and 48 or 44),
		BackgroundColor3 = P.row,
		BorderSizePixel = 0,
	}, parent)
	corner(row, "row")
	local rowStroke = stroke(row, P.rowLine, 1, 0.55)
	local btnW = TOUCH and 150 or 140
	local btnH = TOUCH and 32 or 28
	local title = label(row, {
		Position = UDim2.fromOffset(14, 0),
		Size = UDim2.new(1, -(btnW + 32), 1, 0),
		Text = cfg.Title or "",
		TextSize = 13,
		Font = Enum.Font.GothamMedium,
	})
	local btn = create("TextButton", {
		Name = "DropdownBtn_" .. tostring(cfg.Key or cfg.Title),
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(btnW, btnH),
		BackgroundColor3 = P.card,
		Text = "",
		AutoButtonColor = false,
	}, row)
	corner(btn, "small")
	local btnStroke = stroke(btn, P.cyan, 1, 0.6)
	local btnText = label(btn, {
		Position = UDim2.fromOffset(11, 0),
		Size = UDim2.new(1, -30, 1, 0),
		Text = tostring(value),
		TextSize = 12,
		Font = Enum.Font.GothamMedium,
		TextColor3 = P.cyan,
	})
	local arrow = label(btn, {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -9, 0.5, 0),
		Size = UDim2.fromOffset(14, 14),
		Text = "▾",
		TextSize = 12,
		TextColor3 = P.cyan,
		TextXAlignment = Enum.TextXAlignment.Right,
	})

	local popup = nil
	local element = { value = value, row = row }
	local function closePopup()
		if popup then
			pcall(function()
				popup.closer:Destroy()
				popup.frame:Destroy()
			end)
			popup = nil
		end
	end
	local function openPopup()
		closePopup()
		local layer = ui.popupLayer
		if not layer then
			return
		end
		local pal = Astro.PALETTE
		local absPos = btn.AbsolutePosition
		local absSize = btn.AbsoluteSize
		local itemH = TOUCH and 36 or 30
		local listW = math.max(absSize.X, 136)
		local listH = #values * itemH + 8
		local cam = Workspace.CurrentCamera
		local vp = (cam and cam.ViewportSize) or Vector2.new(1280, 720)
		local px = math.floor(absPos.X)
		local py = math.floor(absPos.Y + absSize.Y + 4)
		if py + listH > vp.Y - 6 then
			py = math.max(6, math.floor(absPos.Y - listH - 4))
		end
		if px + listW > vp.X - 6 then
			px = math.max(6, math.floor(vp.X - listW - 6))
		end
		local closer = create("TextButton", {
			Name = "PopupCloser",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Text = "",
			AutoButtonColor = false,
		}, layer)
		closer.Activated:Connect(closePopup)
		local frame = create("Frame", {
			Size = UDim2.fromOffset(listW, listH),
			Position = UDim2.fromOffset(px, py),
			BackgroundColor3 = pal.card,
			BorderSizePixel = 0,
		}, layer)
		corner(frame, "small")
		stroke(frame, pal.cyan, 1, 0.45)
		for index, option in ipairs(values) do
			local isSel = (option == value)
			local item = create("TextButton", {
				Position = UDim2.fromOffset(4, 4 + (index - 1) * itemH),
				Size = UDim2.new(1, -8, 0, itemH - 2),
				BackgroundColor3 = pal.row,
				BackgroundTransparency = 1,
				Text = "",
				AutoButtonColor = false,
			}, frame)
			corner(item, "small")
			label(item, {
				Position = UDim2.fromOffset(9, 0),
				Size = UDim2.new(1, -18, 1, 0),
				Text = (isSel and "✓  " or "") .. tostring(option),
				TextSize = 12,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextColor3 = isSel and pal.cyan or pal.text,
			})
			item.MouseEnter:Connect(function()
				item.BackgroundTransparency = 0.4
			end)
			item.MouseLeave:Connect(function()
				item.BackgroundTransparency = 1
			end)
			item.Activated:Connect(function()
				value = option
				element.value = option
				btnText.Text = tostring(option)
				closePopup()
				if cfg.Callback then
					cfg.Callback(option)
				end
			end)
		end
		popup = { closer = closer, frame = frame }
	end
	btn.Activated:Connect(function()
		if popup then
			closePopup()
		else
			openPopup()
		end
	end)

	themeBind(function()
		local pal = Astro.PALETTE
		closePopup()
		row.BackgroundColor3 = pal.row
		rowStroke.Color = pal.rowLine
		title.TextColor3 = pal.text
		btn.BackgroundColor3 = pal.card
		btnStroke.Color = pal.cyan
		btnText.TextColor3 = pal.cyan
		arrow.TextColor3 = pal.cyan
	end)

	function element:Set(v)
		value = v
		element.value = value
		btnText.Text = tostring(v)
	end
	function element:Close()
		closePopup()
	end
	return element
end

-- Knopf --------------------------------------------------------------------------

local function makeButton(parent, cfg)
	local role = cfg.Role or "cyan"
	local fixed = cfg.Color
	local function accent()
		if fixed then
			return fixed
		end
		return Astro.PALETTE[role] or Astro.PALETTE.cyan
	end
	local btn = create("TextButton", {
		Name = "Btn_" .. tostring(cfg.Id or cfg.Title or "action"),
		Size = UDim2.new(1, 0, 0, TOUCH and 44 or 40),
		BackgroundColor3 = accent(),
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
	}, parent)
	corner(btn, "row")
	local btnGrad = gradient(btn, accent(), P.violet, 0)
	local btnStroke = stroke(btn, P.ink, 1, 0.65)
	local btnLabel = label(btn, {
		Size = UDim2.fromScale(1, 1),
		Text = cfg.Title or "OK",
		TextSize = 13,
		Font = Enum.Font.GothamBold,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = P.ink,
	})
	themeBind(function()
		local pal = Astro.PALETTE
		local c = accent()
		btn.BackgroundColor3 = c
		btnGrad.Color = seq(c, pal.violet)
		btnStroke.Color = pal.ink
		btnLabel.TextColor3 = pal.ink
	end)
	btn.Activated:Connect(function()
		if cfg.Callback then
			pcall(cfg.Callback)
		end
	end)
	return btn
end

-- Sektion in einem Tab -----------------------------------------------------------

local function makeSection(tabObj, cfg, order)
	local section = create("Frame", {
		Name = "Section_" .. tostring(cfg.Title or "section"),
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		LayoutOrder = order,
	}, tabObj.frame)

	create("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 0),
	}, section)

	local hasDesc = cfg.Desc ~= nil and cfg.Desc ~= ""
	local headH = hasDesc and 40 or 28
	local header = create("Frame", {
		Size = UDim2.new(1, 0, 0, headH),
		BackgroundTransparency = 1,
		LayoutOrder = 1,
	}, section)
	local num = label(header, {
		Position = UDim2.fromOffset(2, 0),
		Size = UDim2.fromOffset(28, 22),
		Text = string.format("%02d", order),
		TextSize = 11,
		Font = Enum.Font.Code,
		TextColor3 = P.cyan,
	})
	local title = label(header, {
		Position = UDim2.fromOffset(32, 0),
		Size = UDim2.new(1, -32, 0, 22),
		Text = string.upper(cfg.Title or ""),
		TextSize = 13,
		Font = Enum.Font.GothamBold,
	})
	local desc = nil
	if hasDesc then
		desc = label(header, {
			Position = UDim2.fromOffset(32, 21),
			Size = UDim2.new(1, -32, 0, 15),
			Text = cfg.Desc,
			TextSize = 10,
			TextColor3 = P.dim,
		})
	end

	local body = create("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = P.card,
		BorderSizePixel = 0,
		LayoutOrder = 2,
		Visible = cfg.Opened ~= false,
	}, section)
	corner(body, "card")
	local bodyStroke = stroke(body, P.cardLine, 1, 0.45)
	create("UIPadding", {
		PaddingTop = UDim.new(0, 8),
		PaddingBottom = UDim.new(0, 8),
		PaddingLeft = UDim.new(0, 8),
		PaddingRight = UDim.new(0, 8),
	}, body)
	create("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 6),
	}, body)
	create("Frame", { Size = UDim2.new(1, 0, 0, 4), BackgroundTransparency = 1, LayoutOrder = 0 }, section)

	themeBind(function()
		local pal = Astro.PALETTE
		num.TextColor3 = pal.cyan
		title.TextColor3 = pal.text
		if desc then
			desc.TextColor3 = pal.dim
		end
		body.BackgroundColor3 = pal.card
		bodyStroke.Color = pal.cardLine
	end)

	local sectionObj = { body = body, elements = body }
	function sectionObj:Toggle(c)
		return makeToggle(body, c or {})
	end
	function sectionObj:Slider(c)
		return makeSlider(body, c or {})
	end
	function sectionObj:Dropdown(c)
		return makeDropdown(body, c or {})
	end
	function sectionObj:Button(c)
		return makeButton(body, c or {})
	end
	function sectionObj:Paragraph(c)
		return ui.atoms.paragraph(body, c or {})
	end
	function sectionObj:Tiles(c)
		return ui.atoms.tiles(body, c or {})
	end
	return sectionObj
end
