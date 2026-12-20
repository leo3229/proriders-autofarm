-- ============================================================================
--  ASTRO HUB · v2.0 · GUILD WARS
--  Teil 1/3 · Design-System, Fenster, Toggle, FPS, Navigation (responsiv)
-- ============================================================================

-- Alte Instanz sauber entfernen, falls das Skript schon einmal lief
if type(getgenv) == "function" then
	local old = getgenv().AstroHubUnload
	if type(old) == "function" then
		pcall(old)
	end
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local lp = Players.LocalPlayer

-- Eigenes Toggle-Bild hier eintragen: "rbxassetid://1234567890" oder "https://…"
-- Leer lassen = eingebautes Astro-Symbol.
local CONFIG = {
	ToggleImage = "",
	ToggleSize = 56,
	Version = "2.0",
}

local T = {
	bg = Color3.fromRGB(9, 11, 19),
	panel = Color3.fromRGB(15, 18, 30),
	card = Color3.fromRGB(21, 25, 41),
	cardHi = Color3.fromRGB(31, 37, 60),
	line = Color3.fromRGB(46, 54, 82),
	text = Color3.fromRGB(237, 242, 252),
	muted = Color3.fromRGB(140, 150, 174),
	accent = Color3.fromRGB(92, 200, 255),
	accent2 = Color3.fromRGB(139, 124, 255),
	good = Color3.fromRGB(84, 230, 160),
	warn = Color3.fromRGB(255, 196, 92),
	bad = Color3.fromRGB(255, 96, 116),
	enemy = Color3.fromRGB(255, 92, 116),
	ally = Color3.fromRGB(92, 200, 255),
	off = Color3.fromRGB(52, 60, 86),
}

local DEFAULTS = {
	aimOn = true,
	aimHold = false,
	aimCircle = true,
	aimFov = 150,
	aimSmooth = 0.35,
	aimRange = 600,
	aimPart = "Kopf",
	aimTeam = false,
	aimWall = false,
	espOn = true,
	espTeam = false,
	espBox = true,
	espHealth = true,
	espName = true,
	espTracer = true,
	espGlow = true,
	espDist = 900,
}

local State = {}
for key, value in pairs(DEFAULTS) do
	State[key] = value
end

local Astro = {}
Astro.T = T
Astro.State = State
Astro.DEFAULTS = DEFAULTS
Astro.CONFIG = CONFIG
Astro.status = { diag = "Status: OK" }

-- Basis-Helfer -----------------------------------------------------------------

local function create(className, props, parent)
	local inst = Instance.new(className)
	for key, value in pairs(props or {}) do
		inst[key] = value
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end

local function corner(parent, radius)
	return create("UICorner", { CornerRadius = UDim.new(0, radius or 12) }, parent)
end

local function stroke(parent, color, thickness, transparency)
	return create("UIStroke", {
		Color = color or T.line,
		Thickness = thickness or 1,
		Transparency = transparency or 0.2,
	}, parent)
end

local function gradient(parent, colorA, colorB, rotation)
	return create("UIGradient", {
		Color = ColorSequence.new(colorA, colorB),
		Rotation = rotation or 0,
	}, parent)
end

local function label(parent, props)
	local merged = {
		BackgroundTransparency = 1,
		Font = Enum.Font.Gotham,
		TextSize = 14,
		TextColor3 = T.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		Text = "",
	}
	for key, value in pairs(props or {}) do
		merged[key] = value
	end
	return create("TextLabel", merged, parent)
end

local function tween(inst, time, props, style)
	local info = TweenInfo.new(time or 0.18, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local tw = TweenService:Create(inst, info, props)
	tw:Play()
	return tw
end

local function newScreenGui(name, order)
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = order
	local ok = pcall(function()
		gui.Parent = (gethui and gethui()) or game:GetService("CoreGui")
	end)
	if not ok then
		gui.Parent = lp:WaitForChild("PlayerGui")
	end
	return gui
end

local espGui = newScreenGui("AstroEsp", 410)
local uiGui = newScreenGui("AstroHub", 430)

Astro.create = create
Astro.corner = corner
Astro.stroke = stroke
Astro.gradient = gradient
Astro.label = label
Astro.tween = tween
Astro.espGui = espGui
Astro.uiGui = uiGui

Astro.setDiag = function(text)
	Astro.status.diag = tostring(text)
	if Astro.diagLabel then
		pcall(function()
			Astro.diagLabel.Text = Astro.status.diag
		end)
	end
end

-- FPS-Anzeige (immer sichtbar) ---------------------------------------------------

local fpsPill = create("Frame", {
	Name = "FpsPill",
	AnchorPoint = Vector2.new(0.5, 0),
	Size = UDim2.fromOffset(96, 26),
	Position = UDim2.new(0.5, 0, 0, 10),
	BackgroundColor3 = Color3.fromRGB(11, 14, 24),
	BackgroundTransparency = 0.18,
	BorderSizePixel = 0,
	ZIndex = 30,
}, uiGui)
corner(fpsPill, 999)
stroke(fpsPill, T.accent, 1, 0.7)
local fpsScale = create("UIScale", { Scale = 1 }, fpsPill)
local fpsDot = create("Frame", {
	Size = UDim2.fromOffset(6, 6),
	Position = UDim2.new(0, 13, 0.5, -3),
	BackgroundColor3 = T.good,
	BorderSizePixel = 0,
	ZIndex = 31,
}, fpsPill)
corner(fpsDot, 999)
local fpsLabel = label(fpsPill, {
	Position = UDim2.fromOffset(25, 0),
	Size = UDim2.new(1, -32, 1, 0),
	Text = "60 FPS",
	Font = Enum.Font.GothamBold,
	TextSize = 12,
	ZIndex = 31,
})

-- Toggle (immer sichtbar, frei verschiebbar) -------------------------------------

local toggle = create("Frame", {
	Name = "AstroToggle",
	Size = UDim2.fromOffset(CONFIG.ToggleSize, CONFIG.ToggleSize),
	BackgroundColor3 = T.card,
	BackgroundTransparency = 0.04,
	BorderSizePixel = 0,
	ZIndex = 34,
	ClipsDescendants = true,
}, uiGui)
corner(toggle, 18)
stroke(toggle, T.accent, 1.5, 0.35)
local toggleScale = create("UIScale", { Scale = 1 }, toggle)
local toggleBg = create("Frame", {
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = T.accent,
	BorderSizePixel = 0,
	ZIndex = 34,
}, toggle)
corner(toggleBg, 18)
gradient(toggleBg, T.accent, T.accent2, 45)
local toggleGlyph = label(toggle, {
	Size = UDim2.fromScale(1, 1),
	Text = "A",
	Font = Enum.Font.GothamBlack,
	TextSize = 24,
	TextColor3 = Color3.fromRGB(255, 255, 255),
	TextXAlignment = Enum.TextXAlignment.Center,
	ZIndex = 36,
})
local toggleImage = create("ImageLabel", {
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Image = "",
	ScaleType = Enum.ScaleType.Fit,
	Visible = false,
	ZIndex = 36,
}, toggle)
local toggleHit = create("TextButton", {
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Text = "",
	ZIndex = 37,
}, toggle)

local function applyToggleImage()
	local src = CONFIG.ToggleImage
	if type(src) ~= "string" or src == "" then
		return
	end
	local resolved = src
	if string.find(src, "http", 1, true) and type(getcustomasset) == "function" then
		local ok, path = pcall(function()
			local fileName = "astro_toggle.png"
			if type(writefile) == "function" then
				writefile(fileName, game:HttpGet(src, true))
			end
			return getcustomasset(fileName)
		end)
		if ok and type(path) == "string" then
			resolved = path
		end
	end
	toggleImage.Image = resolved
	toggleImage.Visible = true
	toggleBg.Visible = false
	toggleGlyph.Visible = false
end
applyToggleImage()

-- Fenster ------------------------------------------------------------------------

local layout = { vp = Vector2.new(1280, 720), w = 900, h = 560, compact = false, scale = 1 }

local window = create("Frame", {
	Name = "Window",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0.5, 0),
	Size = UDim2.fromOffset(layout.w, layout.h),
	BackgroundColor3 = T.panel,
	BackgroundTransparency = 0.03,
	BorderSizePixel = 0,
	ClipsDescendants = true,
	Visible = false,
	ZIndex = 10,
}, uiGui)
corner(window, 20)
stroke(window, T.accent, 1, 0.72)
local windowScale = create("UIScale", { Scale = 1 }, window)

local header = create("Frame", {
	Name = "Header",
	Size = UDim2.new(1, 0, 0, 58),
	BackgroundTransparency = 1,
	Active = true,
	ZIndex = 12,
}, window)

local logo = create("Frame", {
	Size = UDim2.fromOffset(32, 32),
	Position = UDim2.fromOffset(16, 13),
	BackgroundColor3 = T.accent,
	BorderSizePixel = 0,
	ZIndex = 13,
}, header)
corner(logo, 10)
gradient(logo, T.accent, T.accent2, 45)
label(logo, {
	Size = UDim2.fromScale(1, 1),
	Text = "A",
	Font = Enum.Font.GothamBlack,
	TextSize = 17,
	TextColor3 = Color3.fromRGB(255, 255, 255),
	TextXAlignment = Enum.TextXAlignment.Center,
	ZIndex = 14,
})
label(header, {
	Position = UDim2.fromOffset(58, 9),
	Size = UDim2.new(1, -240, 0, 24),
	Text = "Astro Hub – Made with Love",
	Font = Enum.Font.GothamBold,
	TextSize = 17,
	ZIndex = 13,
})
label(header, {
	Position = UDim2.fromOffset(58, 32),
	Size = UDim2.new(1, -240, 0, 14),
	Text = "Premium Dashboard · v" .. CONFIG.Version,
	TextSize = 11,
	TextColor3 = T.muted,
	ZIndex = 13,
})

local headerChip = create("Frame", {
	Size = UDim2.fromOffset(66, 24),
	Position = UDim2.new(1, -124, 0, 17),
	BackgroundColor3 = T.cardHi,
	BackgroundTransparency = 0.25,
	BorderSizePixel = 0,
	ZIndex = 13,
}, header)
corner(headerChip, 999)
local chipDot = create("Frame", {
	Size = UDim2.fromOffset(6, 6),
	Position = UDim2.new(0, 10, 0.5, -3),
	BackgroundColor3 = T.good,
	BorderSizePixel = 0,
	ZIndex = 14,
}, headerChip)
corner(chipDot, 999)
label(headerChip, {
	Position = UDim2.fromOffset(22, 0),
	Size = UDim2.new(1, -26, 1, 0),
	Text = "Aktiv",
	Font = Enum.Font.GothamBold,
	TextSize = 11,
	TextColor3 = T.good,
	ZIndex = 14,
})

local closeBtn = create("TextButton", {
	Size = UDim2.fromOffset(30, 30),
	Position = UDim2.new(1, -44, 0, 14),
	BackgroundColor3 = T.cardHi,
	BorderSizePixel = 0,
	Font = Enum.Font.GothamBold,
	TextSize = 15,
	TextColor3 = T.text,
	Text = "×",
	AutoButtonColor = true,
	ZIndex = 14,
}, header)
corner(closeBtn, 9)

local sidebar = create("Frame", {
	Name = "Sidebar",
	BackgroundTransparency = 1,
	ZIndex = 12,
}, window)
local content = create("Frame", {
	Name = "Content",
	BackgroundTransparency = 1,
	ClipsDescendants = true,
	ZIndex = 11,
}, window)
local bottomNav = create("Frame", {
	Name = "BottomNav",
	BackgroundColor3 = T.bg,
	BackgroundTransparency = 0.12,
	BorderSizePixel = 0,
	Visible = false,
	ZIndex = 13,
}, window)
corner(bottomNav, 16)
stroke(bottomNav, T.line, 1, 0.4)

local sideFoot = label(sidebar, {
	Position = UDim2.new(0, 4, 1, -42),
	Size = UDim2.new(1, -8, 0, 16),
	Text = "Astro Hub v" .. CONFIG.Version,
	TextSize = 11,
	Font = Enum.Font.GothamBold,
	TextColor3 = T.muted,
})
local sideFoot2 = label(sidebar, {
	Position = UDim2.new(0, 4, 1, -26),
	Size = UDim2.new(1, -8, 0, 16),
	Text = "Made with Love",
	TextSize = 10,
	TextColor3 = T.line,
})

-- Positionen, Größen & responsives Layout ----------------------------------------

local togglePos = nil
local windowOpen = false

local function clampToggle()
	local vp = layout.vp
	local size = CONFIG.ToggleSize * layout.scale
	if togglePos == nil then
		togglePos = Vector2.new(vp.X - size - 16, math.floor(vp.Y * 0.28))
	end
	local x = math.clamp(togglePos.X, 4, math.max(4, vp.X - size - 4))
	local y = math.clamp(togglePos.Y, 4, math.max(4, vp.Y - size - 4))
	togglePos = Vector2.new(x, y)
	toggle.Position = UDim2.fromOffset(math.floor(x), math.floor(y))
end

local function clampWindow()
	local vp = layout.vp
	local w = layout.w * layout.scale
	local h = layout.h * layout.scale
	local pos = window.Position
	local cx = vp.X * 0.5 + pos.X.Offset
	local cy = vp.Y * 0.5 + pos.Y.Offset
	cx = math.clamp(cx, w * 0.5 + 2, math.max(w * 0.5 + 2, vp.X - w * 0.5 - 2))
	cy = math.clamp(cy, h * 0.5 + 2, math.max(h * 0.5 + 2, vp.Y - h * 0.5 - 2))
	window.Position = UDim2.new(0.5, math.floor(cx - vp.X * 0.5), 0.5, math.floor(cy - vp.Y * 0.5))
end

local function applyLayout()
	local vp = layout.vp
	local scale = math.clamp(vp.Y / 780, 0.7, 1.3)
	local winW = math.clamp(math.floor(vp.X * 0.64), 480, 900)
	local winH = math.clamp(math.floor(vp.Y * 0.76), 320, 580)
	winW = math.max(300, math.min(winW, vp.X - 28))
	winH = math.max(260, math.min(winH, vp.Y - 28))
	local compact = winW < 640 or (vp.X / math.max(vp.Y, 1)) < 1.1
	layout.w, layout.h, layout.compact, layout.scale = winW, winH, compact, scale
	window.Size = UDim2.fromOffset(winW, winH)
	windowScale.Scale = scale
	toggleScale.Scale = scale
	fpsScale.Scale = scale
	sidebar.Visible = not compact
	bottomNav.Visible = compact
	if compact then
		content.Position = UDim2.fromOffset(12, 62)
		content.Size = UDim2.new(1, -24, 1, -62 - 72)
		bottomNav.Position = UDim2.new(0, 10, 1, -64)
		bottomNav.Size = UDim2.new(1, -20, 0, 54)
	else
		sidebar.Position = UDim2.fromOffset(14, 62)
		sidebar.Size = UDim2.new(0, 176, 1, -76)
		content.Position = UDim2.fromOffset(202, 62)
		content.Size = UDim2.new(1, -216, 1, -76)
		bottomNav.Position = UDim2.new(0, 0, 1, -300)
		bottomNav.Size = UDim2.fromOffset(0, 0)
	end
	fpsPill.Position = UDim2.new(0.5, 0, 0, 10)
	clampToggle()
	clampWindow()
end

local function refreshLayout()
	local cam = Workspace.CurrentCamera
	layout.vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
	applyLayout()
end

Astro.refreshLayout = refreshLayout
Astro.resetToggle = function()
	togglePos = nil
	clampToggle()
end

local function setWindowOpen(open, instant)
	windowOpen = open and true or false
	if windowOpen then
		window.Visible = true
		if instant then
			window.Size = UDim2.fromOffset(layout.w, layout.h)
			window.BackgroundTransparency = 0.03
		else
			window.Size = UDim2.fromOffset(math.floor(layout.w * 0.92), math.floor(layout.h * 0.92))
			window.BackgroundTransparency = 0.3
			tween(window, 0.24, {
				Size = UDim2.fromOffset(layout.w, layout.h),
				BackgroundTransparency = 0.03,
			}, Enum.EasingStyle.Back)
		end
	else
		window.Visible = false
	end
end
Astro.setWindowOpen = setWindowOpen

closeBtn.Activated:Connect(function()
	setWindowOpen(false)
end)

-- Fenster ziehen
do
	local dragging, moved = false, false
	local startPos, startInput = nil, nil
	header.InputBegan:Connect(function(input)
		local kind = input.UserInputType
		if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
			dragging = true
			moved = false
			startPos = window.Position
			startInput = input.Position
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if not dragging then
			return
		end
		local kind = input.UserInputType
		if kind == Enum.UserInputType.MouseMovement or kind == Enum.UserInputType.Touch then
			local delta = input.Position - startInput
			if not moved and (math.abs(delta.X) > 5 or math.abs(delta.Y) > 5) then
				moved = true
			end
			if moved then
				window.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
			end
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if not dragging then
			return
		end
		local kind = input.UserInputType
		if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
			dragging = false
			if moved then
				clampWindow()
			end
		end
	end)
end

-- Toggle ziehen und klicken
do
	local dragging, moved = false, false
	local startPos, startInput = nil, nil
	toggleHit.InputBegan:Connect(function(input)
		local kind = input.UserInputType
		if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
			dragging = true
			moved = false
			startPos = togglePos or Vector2.new(0, 0)
			startInput = input.Position
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if not dragging then
			return
		end
		local kind = input.UserInputType
		if kind == Enum.UserInputType.MouseMovement or kind == Enum.UserInputType.Touch then
			local delta = input.Position - startInput
			if not moved and (math.abs(delta.X) > 6 or math.abs(delta.Y) > 6) then
				moved = true
			end
			if moved then
				togglePos = startPos + delta
				clampToggle()
			end
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if not dragging then
			return
		end
		local kind = input.UserInputType
		if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
			dragging = false
			if not moved then
				setWindowOpen(not windowOpen)
			end
		end
	end)
end

-- Kamera-Ansicht beobachten (Rotation / Auflösung) --------------------------------

local cameraConn = nil
local function bindCamera()
	if cameraConn then
		cameraConn:Disconnect()
		cameraConn = nil
	end
	local cam = Workspace.CurrentCamera
	if cam then
		cameraConn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(refreshLayout)
	end
	refreshLayout()
end
Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(bindCamera)
bindCamera()

-- Tabs & Navigation (modular) -----------------------------------------------------

local tabs = {}
local pages = {}
local navItems = {}
local activeTabId = nil

local function registerTab(def)
	table.insert(tabs, def)
end
Astro.registerTab = registerTab

local function setNavActive(defId)
	for _, entry in ipairs(navItems) do
		local active = entry.id == defId
		entry.bg.BackgroundColor3 = if active then Color3.fromRGB(31, 41, 68) else T.card
		entry.bg.BackgroundTransparency = if active then 0 else 0.45
		entry.title.TextColor3 = if active then T.text else T.muted
		entry.title.Font = if active then Enum.Font.GothamBold else Enum.Font.GothamMedium
		if entry.icon then
			entry.icon.BackgroundColor3 = if active then T.accent else T.cardHi
			entry.icon.BackgroundTransparency = if active then 0 else 0.25
			entry.iconLabel.TextColor3 = if active then Color3.fromRGB(255, 255, 255) else T.muted
		end
		if entry.indicator then
			entry.indicator.Visible = active
		end
	end
end

local function ensurePage(def)
	local page = pages[def.id]
	if page then
		return page
	end
	page = create("ScrollingFrame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = T.accent,
		CanvasSize = UDim2.new(0, 0, 0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Visible = false,
		ZIndex = 12,
	}, content)
	create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 10) }, page)
	pages[def.id] = page
	if def.build then
		local ok, err = pcall(def.build, page)
		if not ok then
			Astro.setDiag("Tab-Fehler " .. def.id .. ": " .. tostring(err))
			warn("[Astro Hub] Tab-Fehler " .. def.id .. ": " .. tostring(err))
		end
	end
	return page
end

local function showTab(id)
	local def = nil
	for _, entry in ipairs(tabs) do
		if entry.id == id then
			def = entry
			break
		end
	end
	if not def then
		return
	end
	local page = ensurePage(def)
	activeTabId = id
	for pageId, other in ipairs(pages) do
		other.Visible = pageId == id
	end
	page.CanvasPosition = Vector2.new(0, 0)
	setNavActive(id)
end
Astro.showTab = showTab

local function mount()
	if Astro.mounted then
		return
	end
	Astro.mounted = true
	local count = math.max(#tabs, 1)
	for index, def in ipairs(tabs) do
		-- Seitenleiste (breite Bildschirme)
		local item = create("TextButton", {
			Size = UDim2.new(1, 0, 0, 44),
			Position = UDim2.fromOffset(0, (index - 1) * 50),
			BackgroundTransparency = 1,
			Text = "",
			AutoButtonColor = false,
			ZIndex = 13,
		}, sidebar)
		local bg = create("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = T.card,
			BackgroundTransparency = 0.45,
			BorderSizePixel = 0,
			ZIndex = 13,
		}, item)
		corner(bg, 12)
		local indicator = create("Frame", {
			Size = UDim2.fromOffset(3, 20),
			Position = UDim2.new(0, 0, 0.5, -10),
			BackgroundColor3 = T.accent,
			BorderSizePixel = 0,
			Visible = false,
			ZIndex = 14,
		}, bg)
		corner(indicator, 2)
		local icon = create("Frame", {
			Size = UDim2.fromOffset(26, 26),
			Position = UDim2.fromOffset(12, 9),
			BackgroundColor3 = T.cardHi,
			BorderSizePixel = 0,
			ZIndex = 14,
		}, bg)
		corner(icon, 8)
		local iconLabel = label(icon, {
			Size = UDim2.fromScale(1, 1),
			Text = def.glyph,
			Font = Enum.Font.GothamBold,
			TextSize = 13,
			TextColor3 = T.muted,
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 15,
		})
		local title = label(bg, {
			Position = UDim2.fromOffset(48, 0),
			Size = UDim2.new(1, -56, 1, 0),
			Text = def.title,
			TextSize = 14,
			Font = Enum.Font.GothamMedium,
			TextColor3 = T.muted,
			ZIndex = 14,
		})
		item.Activated:Connect(function()
			showTab(def.id)
		end)
		table.insert(navItems, {
			id = def.id,
			bg = bg,
			icon = icon,
			iconLabel = iconLabel,
			title = title,
			indicator = indicator,
		})

		-- Untere Leiste (schmale Bildschirme)
		local cItem = create("TextButton", {
			Size = UDim2.new(1 / count, -6, 1, -8),
			Position = UDim2.new((index - 1) / count, 3, 0, 4),
			BackgroundTransparency = 1,
			Text = "",
			AutoButtonColor = false,
			ZIndex = 14,
		}, bottomNav)
		local cBg = create("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = T.card,
			BackgroundTransparency = 0.45,
			BorderSizePixel = 0,
			ZIndex = 14,
		}, cItem)
		corner(cBg, 12)
		local cTitle = label(cBg, {
			Size = UDim2.fromScale(1, 1),
			Text = def.glyph .. "  " .. (def.short or def.title),
			TextSize = 11,
			Font = Enum.Font.GothamMedium,
			TextColor3 = T.muted,
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 15,
		})
		cItem.Activated:Connect(function()
			showTab(def.id)
		end)
		table.insert(navItems, {
			id = def.id,
			bg = cBg,
			title = cTitle,
		})
	end
	refreshLayout()
	if tabs[1] then
		showTab(tabs[1].id)
	end
	setWindowOpen(true, true)
end
Astro.mount = mount
