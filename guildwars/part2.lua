-- ============================================================================
--  ASTRO HUB · v7.0 · Teil 2/5 · UI-Bausteine (Elemente)
-- ============================================================================

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local lp = Players.LocalPlayer
local P = Astro.PALETTE
local create = Astro.create
local corner = Astro.corner
local stroke = Astro.stroke
local gradient = Astro.gradient
local label = Astro.label
local tween = Astro.tween
local TOUCH = Astro.isTouch == true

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

local ui = { tabs = {}, built = false, baseScale = 1 }
Astro.ui = ui

-- Zahlen formatieren -------------------------------------------------------------

local function formatNumber(v)
	if math.abs(v - math.floor(v + 0.5)) < 0.001 then
		return tostring(math.floor(v + 0.5))
	end
	return string.format("%.2f", v)
end

-- Schalter -----------------------------------------------------------------------

local function makeToggle(parent, cfg)
	local hasDesc = cfg.Desc ~= nil and cfg.Desc ~= ""
	local height = hasDesc and (TOUCH and 52 or 46) or (TOUCH and 46 or 40)
	local row = create("Frame", {
		Name = "Toggle_" .. tostring(cfg.Key or cfg.Title),
		Size = UDim2.new(1, 0, 0, height),
		BackgroundColor3 = P.row,
		BorderSizePixel = 0,
	}, parent)
	corner(row, 10)
	stroke(row, P.rowLine, 1, 0.5)
	local title = label(row, {
		Position = UDim2.fromOffset(12, hasDesc and (TOUCH and 6 or 5) or 0),
		Size = UDim2.new(1, -(TOUCH and 72 or 64), 0, hasDesc and 18 or height),
		Text = cfg.Title or "",
		TextSize = 13,
		Font = Enum.Font.GothamMedium,
	})
	if hasDesc then
		label(row, {
			Position = UDim2.fromOffset(12, TOUCH and 26 or 22),
			Size = UDim2.new(1, -(TOUCH and 72 or 64), 0, 15),
			Text = cfg.Desc,
			TextSize = 11,
			TextColor3 = P.dim,
		})
	end
	local switch = create("Frame", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(TOUCH and 44 or 38, TOUCH and 26 or 22),
		BackgroundColor3 = P.track,
		BorderSizePixel = 0,
	}, row)
	corner(switch, 999)
	local swStroke = stroke(switch, P.rowLine, 1, 0.5)
	local swGrad = gradient(switch, P.cyan, P.violet, 0)
	swGrad.Enabled = false
	local knob = create("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 2, 0.5, 0),
		Size = UDim2.fromOffset(TOUCH and 20 or 18, TOUCH and 20 or 18),
		BackgroundColor3 = Color3.fromRGB(190, 200, 225),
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
		swGrad.Enabled = value
		swStroke.Color = value and P.cyan or P.rowLine
		swStroke.Transparency = value and 0.45 or 0.5
		knob.BackgroundColor3 = value and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(190, 200, 225)
		local goal = value and UDim2.new(0, TOUCH and 22 or 18, 0.5, 0) or UDim2.new(0, 2, 0.5, 0)
		if animate and tween(knob, 0.13, { Position = goal }) then
			return
		end
		knob.Position = goal
	end
	visual(false)

	local element = { value = value, row = row, title = title }
	hit.Activated:Connect(function()
		value = not value
		element.value = value
		visual(true)
		if cfg.Callback then
			cfg.Callback(value)
		end
	end)
	hit.MouseEnter:Connect(function()
		row.BackgroundColor3 = P.rowHover
	end)
	hit.MouseLeave:Connect(function()
		row.BackgroundColor3 = P.row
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
		Size = UDim2.new(1, 0, 0, TOUCH and 56 or 48),
		BackgroundColor3 = P.row,
		BorderSizePixel = 0,
	}, parent)
	corner(row, 10)
	stroke(row, P.rowLine, 1, 0.5)
	label(row, {
		Position = UDim2.fromOffset(12, TOUCH and 7 or 6),
		Size = UDim2.new(1, -92, 0, 16),
		Text = cfg.Title or "",
		TextSize = 13,
		Font = Enum.Font.GothamMedium,
	})
	local chip = create("Frame", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 5),
		Size = UDim2.fromOffset(62, 18),
		BackgroundColor3 = P.cyan,
		BackgroundTransparency = 0.86,
		BorderSizePixel = 0,
	}, row)
	corner(chip, 999)
	local valueLabel = label(chip, {
		Size = UDim2.fromScale(1, 1),
		Text = "",
		TextSize = 11,
		TextColor3 = P.cyan,
		TextXAlignment = Enum.TextXAlignment.Center,
		Font = Enum.Font.GothamBold,
	})
	local track = create("Frame", {
		Name = "Track",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 12, 0, TOUCH and 42 or 36),
		Size = UDim2.new(1, -24, 0, 5),
		BackgroundColor3 = P.track,
		BorderSizePixel = 0,
	}, row)
	corner(track, 999)
	local fill = create("Frame", {
		Size = UDim2.new(0, 0, 1, 0),
		BackgroundColor3 = P.cyan,
		BorderSizePixel = 0,
	}, track)
	corner(fill, 999)
	gradient(fill, P.cyan, P.violet, 0)
	local knob = create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0, 0, 0.5, 0),
		Size = UDim2.fromOffset(TOUCH and 18 or 14, TOUCH and 18 or 14),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderSizePixel = 0,
	}, track)
	corner(knob, 999)
	stroke(knob, P.cyan, 1.5, 0.25)
	local hit = create("TextButton", {
		Name = "SliderHit_" .. tostring(cfg.Key or cfg.Title),
		Position = UDim2.new(0, 0, 0, 24),
		Size = UDim2.new(1, 0, 0, TOUCH and 32 or 24),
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
		Size = UDim2.new(1, 0, 0, TOUCH and 46 or 42),
		BackgroundColor3 = P.row,
		BorderSizePixel = 0,
	}, parent)
	corner(row, 10)
	stroke(row, P.rowLine, 1, 0.5)
	local btnW = TOUCH and 136 or 128
	local btnH = TOUCH and 32 or 26
	label(row, {
		Position = UDim2.fromOffset(12, 0),
		Size = UDim2.new(1, -(btnW + 28), 1, 0),
		Text = cfg.Title or "",
		TextSize = 13,
		Font = Enum.Font.GothamMedium,
	})
	local btn = create("TextButton", {
		Name = "DropdownBtn_" .. tostring(cfg.Key or cfg.Title),
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8, 0.5, 0),
		Size = UDim2.fromOffset(btnW, btnH),
		BackgroundColor3 = P.card,
		Text = "",
		AutoButtonColor = false,
	}, row)
	corner(btn, 8)
	stroke(btn, P.cyan, 1, 0.65)
	local btnText = label(btn, {
		Position = UDim2.fromOffset(10, 0),
		Size = UDim2.new(1, -28, 1, 0),
		Text = tostring(value),
		TextSize = 12,
		Font = Enum.Font.GothamMedium,
		TextColor3 = P.cyan,
	})
	label(btn, {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8, 0.5, 0),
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
		local absPos = btn.AbsolutePosition
		local absSize = btn.AbsoluteSize
		local itemH = TOUCH and 34 or 28
		local listW = math.max(absSize.X, 128)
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
			BackgroundColor3 = P.card,
			BorderSizePixel = 0,
		}, layer)
		corner(frame, 10)
		stroke(frame, P.cyan, 1, 0.45)
		for index, option in ipairs(values) do
			local isSel = (option == value)
			local item = create("TextButton", {
				Position = UDim2.fromOffset(4, 4 + (index - 1) * itemH),
				Size = UDim2.new(1, -8, 0, itemH - 2),
				BackgroundColor3 = P.row,
				BackgroundTransparency = 1,
				Text = "",
				AutoButtonColor = false,
			}, frame)
			corner(item, 7)
			label(item, {
				Position = UDim2.fromOffset(8, 0),
				Size = UDim2.new(1, -16, 1, 0),
				Text = (isSel and "✓  " or "") .. tostring(option),
				TextSize = 12,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextColor3 = isSel and P.cyan or P.text,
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
	local accent = cfg.Color or P.cyan
	local btn = create("TextButton", {
		Name = "Btn_" .. tostring(cfg.Id or cfg.Title or "action"),
		Size = UDim2.new(1, 0, 0, TOUCH and 42 or 36),
		BackgroundColor3 = accent,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
	}, parent)
	corner(btn, 10)
	gradient(btn, accent, P.violet, 0)
	stroke(btn, Color3.fromRGB(255, 255, 255), 1, 0.78)
	label(btn, {
		Size = UDim2.new(1, 0, 1, 0),
		Text = cfg.Title or "OK",
		TextSize = 13,
		Font = Enum.Font.GothamBold,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = P.ink,
	})
	btn.Activated:Connect(function()
		if cfg.Callback then
			pcall(cfg.Callback)
		end
	end)
	return btn
end

-- Textkarte ----------------------------------------------------------------------

local function makeParagraph(parent, cfg)
	local row = create("Frame", {
		Name = "Paragraph",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = P.row,
		BorderSizePixel = 0,
	}, parent)
	corner(row, 10)
	stroke(row, P.rowLine, 1, 0.6)
	create("UIPadding", {
		PaddingTop = UDim.new(0, 8),
		PaddingBottom = UDim.new(0, 8),
		PaddingLeft = UDim.new(0, 12),
		PaddingRight = UDim.new(0, 12),
	}, row)

	local title, desc
	local reserve = cfg.Badge and 74 or 0
	if cfg.Image then
		local imageSize = cfg.ImageSize or 40
		create("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			SortOrder = Enum.SortOrder.LayoutOrder,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 10),
		}, row)
		local image = create("ImageLabel", {
			Size = UDim2.fromOffset(imageSize, imageSize),
			BackgroundTransparency = 1,
			Image = cfg.Image,
			ScaleType = Enum.ScaleType.Crop,
			LayoutOrder = 1,
		}, row)
		corner(image, 10)
		stroke(image, P.cyan, 1, 0.6)
		local col = create("Frame", {
			Size = UDim2.new(1, -(imageSize + 10), 0, 0),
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
			Padding = UDim.new(0, 2),
		}, row)
		title = label(row, { Size = UDim2.new(1, -reserve, 0, 18), Text = cfg.Title or "", TextSize = 13, Font = Enum.Font.GothamBold, LayoutOrder = 1 })
		desc = label(row, { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Text = cfg.Desc or "", TextSize = 11, TextColor3 = P.dim, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, LayoutOrder = 2 })
	end
	if cfg.Badge then
		local badgeColor = cfg.BadgeColor or P.cyan
		local badge = create("Frame", {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, 0, 0, 1),
			Size = UDim2.fromOffset(64, 18),
			BackgroundColor3 = badgeColor,
			BackgroundTransparency = 0.84,
			BorderSizePixel = 0,
			ZIndex = 3,
		}, row)
		corner(badge, 999)
		label(badge, {
			Size = UDim2.fromScale(1, 1),
			Text = tostring(cfg.Badge),
			TextSize = 9,
			Font = Enum.Font.GothamBold,
			TextColor3 = badgeColor,
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 4,
		})
	end

	local element = { row = row }
	function element:SetDesc(text)
		desc.Text = tostring(text or "")
	end
	function element:SetTitle(text)
		title.Text = tostring(text or "")
	end
	return element
end

-- Kachel-Reihe (Dashboard) -------------------------------------------------------

local function makeTiles(parent, cfg)
	local items = cfg.Items or {}
	local n = math.max(1, #items)
	local row = create("Frame", {
		Name = "Tiles",
		Size = UDim2.new(1, 0, 0, 66),
		BackgroundTransparency = 1,
	}, parent)
	create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 6),
	}, row)
	local vals = {}
	for i, item in ipairs(items) do
		local card = create("Frame", {
			Name = "Tile_" .. tostring(item.Title),
			Size = UDim2.new(1 / n, -6 * (n - 1) / n, 1, 0),
			BackgroundColor3 = P.row,
			BorderSizePixel = 0,
			LayoutOrder = i,
		}, row)
		corner(card, 10)
		stroke(card, item.Color or P.rowLine, 1, 0.5)
		local bar = create("Frame", {
			Size = UDim2.fromOffset(3, 14),
			Position = UDim2.fromOffset(9, 11),
			BackgroundColor3 = item.Color or P.cyan,
			BorderSizePixel = 0,
		}, card)
		corner(bar, 999)
		label(card, {
			Position = UDim2.fromOffset(18, 9),
			Size = UDim2.new(1, -24, 0, 13),
			Text = tostring(item.Title or ""),
			TextSize = 10,
			TextColor3 = P.dim,
			Font = Enum.Font.GothamMedium,
		})
		vals[i] = label(card, {
			Position = UDim2.fromOffset(18, 24),
			Size = UDim2.new(1, -24, 0, 28),
			Text = tostring(item.Value or "–"),
			TextSize = 21,
			Font = Enum.Font.GothamBold,
			TextColor3 = P.text,
		})
	end
	local element = { row = row }
	function element:SetValue(index, text)
		local val = vals[index]
		text = tostring(text)
		if val and val.Text ~= text then
			val.Text = text
		end
	end
	return element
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

	local header = create("Frame", {
		Size = UDim2.new(1, 0, 0, cfg.Desc and 38 or 24),
		BackgroundTransparency = 1,
		LayoutOrder = 1,
	}, section)
	local bar = create("Frame", {
		Size = UDim2.fromOffset(3, 16),
		Position = UDim2.fromOffset(1, cfg.Desc and 2 or 4),
		BackgroundColor3 = P.cyan,
		BorderSizePixel = 0,
	}, header)
	corner(bar, 999)
	gradient(bar, P.cyan, P.violet, 90)
	label(header, {
		Position = UDim2.fromOffset(12, 0),
		Size = UDim2.new(1, -16, 0, 19),
		Text = cfg.Title or "",
		TextSize = 14,
		Font = Enum.Font.GothamBold,
	})
	if cfg.Desc then
		label(header, {
			Position = UDim2.fromOffset(12, 19),
			Size = UDim2.new(1, -16, 0, 15),
			Text = cfg.Desc,
			TextSize = 11,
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
	corner(body, 12)
	stroke(body, P.cardLine, 1, 0.55)
	create("UIPadding", {
		PaddingTop = UDim.new(0, 7),
		PaddingBottom = UDim.new(0, 7),
		PaddingLeft = UDim.new(0, 7),
		PaddingRight = UDim.new(0, 7),
	}, body)
	create("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 5),
	}, body)
	create("Frame", { Size = UDim2.new(1, 0, 0, 4), BackgroundTransparency = 1, LayoutOrder = 0 }, section)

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
		return makeParagraph(body, c or {})
	end
	function sectionObj:Tiles(c)
		return makeTiles(body, c or {})
	end
	return sectionObj
end
