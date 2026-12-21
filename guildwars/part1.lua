-- ============================================================================
--  ASTRO HUB · v8.4 · GUILD WARS
--  Teil 1/7 · Kern, Designs, Kamera-Scan, Overlay (FPS + Toggle)
-- ============================================================================

if type(getgenv) == "function" then
	local old = getgenv().AstroHubUnload
	if type(old) == "function" then
		pcall(old)
	end
end

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")
local lp = Players.LocalPlayer

local touchOK, touchOn, keyboardOn = pcall(function()
	return UserInputService.TouchEnabled, UserInputService.KeyboardEnabled
end)
local isTouch = touchOK and touchOn == true
local isMobile = isTouch and keyboardOn ~= true

-- Eigenes Logo hier eintragen: "rbxassetid://1234567890" oder "https://…"
--   LogoImage   = Banner/Icon im Header
--   ToggleImage = rundes, immer sichtbares Toggle-Symbol (leer = LogoImage)
-- Leer lassen = eingebautes Astro-Symbol.
local CONFIG = {
	LogoImage = "",
	ToggleImage = "",
	ToggleSize = 56,
	Version = "8.4",
}

local DEFAULTS = {
	theme = "Mono",
	aimOn = true,
	aimHold = false,
	aimSticky = true,
	aimCircle = true,
	aimCross = true,
	aimFov = 600,
	aimSmooth = 0.18,
	aimRange = 5000,
	aimPart = "Kopf",
	aimTeam = false,
	aimWall = true,
	aimPredict = 0.06,
	espOn = true,
	espTeam = false,
	espBox = true,
	espFill = true,
	espHealth = true,
	espName = true,
	espTracer = true,
	espHead = true,
	espGlow = false,
	espDist = 5000,
}

local State = {}
for key, value in pairs(DEFAULTS) do
	State[key] = value
end

local Astro = {
	State = State,
	DEFAULTS = DEFAULTS,
	CONFIG = CONFIG,
	status = { diag = "Status: OK" },
	tabs = {},
	statListeners = {},
	themeListeners = {},
	uiRefs = {},
	open = false,
	isTouch = isTouch,
	isMobile = isMobile,
}

local rgb = Color3.fromRGB

-- Designs (umschaltbar) ---------------------------------------------------------

local THEME_LIST = {
	{
		id = "mono",
		name = "Mono",
		tag = "Schwarz-Weiß · Minimal",
		dark = true,
		colors = {
			bg0 = rgb(5, 5, 5), bg1 = rgb(10, 10, 10), bg2 = rgb(4, 4, 4),
			card = rgb(13, 13, 13), cardLine = rgb(38, 38, 38),
			row = rgb(19, 19, 19), rowHover = rgb(27, 27, 27), rowLine = rgb(38, 38, 38), track = rgb(28, 28, 28),
			text = rgb(244, 244, 244), dim = rgb(134, 134, 134), ink = rgb(5, 5, 5),
			cyan = rgb(255, 255, 255), cyanHi = rgb(255, 255, 255), violet = rgb(170, 170, 170), violetHi = rgb(212, 212, 212),
			green = rgb(255, 255, 255), amber = rgb(180, 180, 180), red = rgb(120, 120, 120), pink = rgb(205, 205, 205),
			enemy = rgb(255, 255, 255), ally = rgb(168, 168, 168), espGood = rgb(255, 255, 255), espBad = rgb(128, 128, 128),
			knob = rgb(255, 255, 255), knobLine = rgb(0, 0, 0), shadow = rgb(0, 0, 0), decor = rgb(255, 255, 255),
		},
		radii = { win = 8, card = 5, row = 4, small = 4, pill = 999 },
	},
	{
		id = "astro",
		name = "Astro",
		tag = "Weltraum · Cyan & Violett",
		dark = true,
		colors = {
			bg0 = rgb(6, 9, 24), bg1 = rgb(10, 15, 38), bg2 = rgb(18, 12, 48),
			card = rgb(15, 22, 48), cardLine = rgb(52, 68, 124),
			row = rgb(22, 30, 62), rowHover = rgb(31, 41, 82), rowLine = rgb(40, 52, 96), track = rgb(27, 37, 74),
			text = rgb(240, 244, 255), dim = rgb(146, 158, 194), ink = rgb(5, 10, 24),
			cyan = rgb(104, 214, 255), cyanHi = rgb(170, 234, 255), violet = rgb(154, 134, 255), violetHi = rgb(194, 176, 255),
			green = rgb(84, 232, 164), amber = rgb(255, 198, 96), red = rgb(255, 98, 120), pink = rgb(255, 128, 224),
			enemy = rgb(255, 92, 120), ally = rgb(104, 214, 255), espGood = rgb(84, 232, 164), espBad = rgb(255, 92, 120),
			knob = rgb(255, 255, 255), knobLine = rgb(104, 214, 255), shadow = rgb(0, 0, 0), decor = rgb(104, 214, 255),
		},
		radii = { win = 18, card = 12, row = 8, small = 6, pill = 999 },
	},
	{
		id = "neon",
		name = "Neon",
		tag = "Cyber · Limette & Magenta",
		dark = true,
		colors = {
			bg0 = rgb(4, 5, 7), bg1 = rgb(8, 10, 12), bg2 = rgb(9, 6, 14),
			card = rgb(11, 13, 16), cardLine = rgb(40, 50, 26),
			row = rgb(16, 19, 20), rowHover = rgb(23, 28, 26), rowLine = rgb(38, 48, 38), track = rgb(26, 30, 24),
			text = rgb(240, 248, 232), dim = rgb(130, 146, 120), ink = rgb(4, 6, 4),
			cyan = rgb(190, 255, 60), cyanHi = rgb(224, 255, 160), violet = rgb(255, 64, 182), violetHi = rgb(255, 150, 220),
			green = rgb(190, 255, 60), amber = rgb(255, 214, 80), red = rgb(255, 80, 110), pink = rgb(255, 64, 182),
			enemy = rgb(190, 255, 60), ally = rgb(255, 64, 182), espGood = rgb(190, 255, 60), espBad = rgb(255, 80, 110),
			knob = rgb(8, 10, 8), knobLine = rgb(190, 255, 60), shadow = rgb(0, 0, 0), decor = rgb(190, 255, 60),
		},
		radii = { win = 3, card = 2, row = 2, small = 2, pill = 3 },
	},
	{
		id = "frost",
		name = "Frost",
		tag = "Hell · Weiß & Tiefschwarz",
		dark = false,
		colors = {
			bg0 = rgb(236, 238, 242), bg1 = rgb(250, 251, 253), bg2 = rgb(232, 236, 242),
			card = rgb(255, 255, 255), cardLine = rgb(208, 213, 222),
			row = rgb(244, 246, 249), rowHover = rgb(236, 239, 244), rowLine = rgb(222, 226, 233), track = rgb(224, 228, 235),
			text = rgb(17, 19, 24), dim = rgb(104, 112, 128), ink = rgb(255, 255, 255),
			cyan = rgb(20, 22, 28), cyanHi = rgb(60, 64, 76), violet = rgb(86, 94, 110), violetHi = rgb(120, 128, 146),
			green = rgb(12, 150, 80), amber = rgb(196, 120, 0), red = rgb(224, 68, 76), pink = rgb(180, 60, 140),
			enemy = rgb(224, 60, 72), ally = rgb(36, 110, 220), espGood = rgb(24, 170, 90), espBad = rgb(228, 64, 74),
			knob = rgb(255, 255, 255), knobLine = rgb(20, 22, 28), shadow = rgb(20, 24, 32), decor = rgb(20, 22, 28),
		},
		radii = { win = 20, card = 14, row = 10, small = 8, pill = 999 },
	},
}

local THEMES = {}
local THEME_ORDER = {}
for _, theme in ipairs(THEME_LIST) do
	THEMES[theme.name] = theme
	THEME_ORDER[#THEME_ORDER + 1] = theme.name
end
Astro.THEMES = THEME_LIST
Astro.THEME_ORDER = THEME_ORDER

local PALETTE = { radii = {} }
Astro.PALETTE = PALETTE
Astro.activeTheme = nil

function Astro.themeBind(fn)
	table.insert(Astro.themeListeners, fn)
	pcall(fn)
end

function Astro.applyTheme(name)
	local theme = THEMES[name]
	if not theme then
		theme = THEMES[DEFAULTS.theme]
	end
	State.theme = theme.name
	Astro.activeTheme = theme
	for key, value in pairs(theme.colors) do
		PALETTE[key] = value
	end
	for key, value in pairs(theme.radii) do
		PALETTE.radii[key] = value
	end
	PALETTE.id = theme.id
	PALETTE.dark = theme.dark
	for _, fn in ipairs(Astro.themeListeners) do
		pcall(fn)
	end
end

Astro.applyTheme(State.theme)

function Astro.setState(key, value)
	if key == "theme" then
		Astro.applyTheme(value)
	else
		State[key] = value
	end
	for _, ref in ipairs(Astro.uiRefs) do
		if ref.key == key then
			pcall(function()
				ref.el:Set(State[key])
			end)
		end
	end
end

-- Basis-Helfer ------------------------------------------------------------------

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
	local co = create("UICorner", nil, parent)
	if type(radius) == "string" then
		local function apply()
			co.CornerRadius = UDim.new(0, PALETTE.radii[radius] or 8)
		end
		apply()
		Astro.themeBind(apply)
	else
		co.CornerRadius = UDim.new(0, tonumber(radius) or 12)
	end
	return co
end

local function stroke(parent, color, thickness, transparency)
	return create("UIStroke", {
		Color = color or PALETTE.cardLine,
		Thickness = thickness or 1,
		Transparency = transparency or 0.4,
	}, parent)
end

local function gradient(parent, colorA, colorB, rotation)
	return create("UIGradient", {
		Color = ColorSequence.new(colorA, colorB),
		Rotation = rotation or 90,
	}, parent)
end

local function label(parent, props)
	local merged = {
		BackgroundTransparency = 1,
		Font = Enum.Font.Gotham,
		TextSize = 14,
		TextColor3 = PALETTE.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		Text = "",
	}
	for key, value in pairs(props or {}) do
		merged[key] = value
	end
	return create("TextLabel", merged, parent)
end

local function newScreenGui(name, order)
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	pcall(function()
		gui.ScreenInsets = Enum.ScreenInsets.None
	end)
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

function Astro.tween(obj, time, props, style, dir)
	if not TweenService then
		return false
	end
	local ok, tw = pcall(function()
		return TweenService:Create(obj, TweenInfo.new(time or 0.15, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	end)
	if ok and tw then
		tw:Play()
		return true
	end
	return false
end

Astro.create = create
Astro.corner = corner
Astro.stroke = stroke
Astro.gradient = gradient
Astro.label = label

local espGui = newScreenGui("AstroEsp", 5000)
local overlayGui = newScreenGui("AstroOverlay", 6000)
Astro.espGui = espGui
Astro.overlayGui = overlayGui

-- Kamera-Scan: erkennt jede Kamera, jede Groesse, jedes Sichtfeld ----------------
-- Neu pro Kamera gebunden. WorldToViewportPoint mit Ersatz-Projektion ueber die
-- Kamera-Matrix, falls eine Kamera die Funktion nicht liefert.

local camera = { cam = nil, type = "?", fov = 70, vp = Vector2.new(1280, 720), generation = 0 }
Astro.camera = camera
Astro.cameraListeners = {}
local camConn = nil

function Astro.onCamera(fn)
	table.insert(Astro.cameraListeners, fn)
end

local function bindCameraObject(cam)
	if camConn then
		pcall(function()
			camConn:Disconnect()
		end)
		camConn = nil
	end
	if cam then
		pcall(function()
			camConn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(function()
				Astro.scanCamera()
				Astro.refreshOverlay()
			end)
		end)
	end
end

function Astro.scanCamera()
	local cam = Workspace.CurrentCamera
	if cam ~= camera.cam then
		camera.cam = cam
		camera.generation += 1
		bindCameraObject(cam)
		for _, fn in ipairs(Astro.cameraListeners) do
			pcall(fn, cam)
		end
	end
	if cam then
		local okV, vp = pcall(function()
			return cam.ViewportSize
		end)
		if okV and vp then
			camera.vp = vp
		end
		local okF, fov = pcall(function()
			return cam.FieldOfView
		end)
		if okF and type(fov) == "number" and fov > 1 and fov < 179 then
			camera.fov = fov
		end
		local okT, ctype = pcall(function()
			return cam.CameraType
		end)
		local cname = nil
		if okT and ctype ~= nil then
			local okN, name = pcall(function()
				return ctype.Name
			end)
			cname = (okN and type(name) == "string") and name or tostring(ctype)
		end
		camera.type = cname or "?"
	else
		camera.type = "?"
	end
	return camera
end

-- Projiziert einen Weltpunkt auf den Bildschirm: x, y, tiefe (Z)
function Astro.cameraProject(pos)
	local cam = camera.cam or Workspace.CurrentCamera
	if cam then
		local ok, sp = pcall(cam.WorldToViewportPoint, cam, pos)
		if ok and typeof(sp) == "Vector3" then
			return sp.X, sp.Y, sp.Z
		end
		local ok2, x, y, z = pcall(function()
			local cf = cam.CFrame
			local rel = cf:PointToObjectSpace(pos)
			local depth = -rel.Z
			if depth <= 0.01 then
				return -99999, -99999, depth
			end
			local vp = cam.ViewportSize
			if type(vp) ~= "Vector2" or vp.Y <= 0 then
				vp = camera.vp
			end
			local fov = tonumber(cam.FieldOfView) or camera.fov or 70
			if fov < 1 or fov > 179 then
				fov = 70
			end
			local cx, cy, fullH = vp.X * 0.5, vp.Y * 0.5, vp.Y
			if type(Astro.aimCenter) == "function" then
				local okC, ax, ay = pcall(Astro.aimCenter, vp)
				if okC and type(ax) == "number" and type(ay) == "number" then
					cx, cy = ax, ay
				end
				local okS, sw, sh = pcall(Astro.screenSize, vp)
				if okS and type(sh) == "number" and sh > 0 then
					fullH = sh
				end
			end
			local focal = (fullH * 0.5) / math.tan(math.rad(fov * 0.5))
			return cx + (rel.X / depth) * focal, cy - (rel.Y / depth) * focal, depth
		end)
		if ok2 and type(x) == "number" and type(y) == "number" and type(z) == "number" then
			return x, y, z
		end
	end
	return -99999, -99999, -1
end

-- FPS-Anzeige (immer sichtbar) -------------------------------------------------

local fpsPill = create("Frame", {
	Name = "FpsPill",
	AnchorPoint = Vector2.new(0.5, 0),
	Size = UDim2.fromOffset(138, 28),
	Position = UDim2.new(0.5, 0, 0, 10),
	BackgroundColor3 = PALETTE.card,
	BackgroundTransparency = 0.06,
	BorderSizePixel = 0,
}, overlayGui)
corner(fpsPill, "pill")
local fpsScale = create("UIScale", { Scale = 1 }, fpsPill)
local fpsStroke = stroke(fpsPill, PALETTE.cardLine, 1, 0.35)
local fpsGlow = create("Frame", {
	Size = UDim2.fromOffset(14, 14),
	Position = UDim2.new(0, 9, 0.5, -7),
	BackgroundColor3 = PALETTE.green,
	BackgroundTransparency = 0.82,
	BorderSizePixel = 0,
}, fpsPill)
corner(fpsGlow, 999)
local fpsDot = create("Frame", {
	Size = UDim2.fromOffset(5, 5),
	Position = UDim2.new(0, 13.5, 0.5, -2.5),
	BackgroundColor3 = PALETTE.green,
	BorderSizePixel = 0,
}, fpsPill)
corner(fpsDot, 999)
local fpsLabel = label(fpsPill, {
	Position = UDim2.fromOffset(28, 0),
	Size = UDim2.new(1, -86, 1, 0),
	Text = "60 FPS",
	Font = Enum.Font.Code,
	TextSize = 13,
})
local fpsBrand = label(fpsPill, {
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -12, 0.5, 0),
	Size = UDim2.fromOffset(48, 12),
	Text = "ASTRO",
	Font = Enum.Font.Code,
	TextSize = 10,
	TextColor3 = PALETTE.cyan,
	TextXAlignment = Enum.TextXAlignment.Right,
})

local lastFpsValue, lastFpsShown, lastFpsColor = 60, -1, nil

function Astro.setFps(value)
	lastFpsValue = value
	local n = math.floor(value + 0.5)
	local P = Astro.PALETTE
	local color = P.green
	if n < 45 then
		color = P.amber
	end
	if n < 25 then
		color = P.red
	end
	if n == lastFpsShown and color == lastFpsColor then
		return
	end
	lastFpsShown = n
	lastFpsColor = color
	pcall(function()
		fpsLabel.Text = tostring(n) .. " FPS"
		fpsDot.BackgroundColor3 = color
		fpsGlow.BackgroundColor3 = color
	end)
end

Astro.themeBind(function()
	local P = Astro.PALETTE
	fpsPill.BackgroundColor3 = P.card
	fpsPill.BackgroundTransparency = P.dark and 0.06 or 0.1
	fpsStroke.Color = P.cardLine
	fpsLabel.TextColor3 = P.text
	fpsBrand.TextColor3 = P.cyan
	fpsGlow.BackgroundTransparency = P.dark and 0.82 or 0.78
	lastFpsShown = -1
	lastFpsColor = nil
	Astro.setFps(lastFpsValue)
end)

-- Toggle (immer sichtbar, frei verschiebbar) -----------------------------------

local toggle = create("Frame", {
	Name = "AstroToggle",
	Size = UDim2.fromOffset(CONFIG.ToggleSize, CONFIG.ToggleSize),
	BackgroundColor3 = PALETTE.cyan,
	BorderSizePixel = 0,
	ClipsDescendants = true,
}, overlayGui)
corner(toggle, 999)
local toggleScale = create("UIScale", { Scale = 1 }, toggle)
local toggleStroke = stroke(toggle, PALETTE.ink, 1, 0.5)
local toggleInner = create("Frame", {
	Name = "Inner",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromScale(0.8, 0.8),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
}, toggle)
corner(toggleInner, 999)
local toggleInnerStroke = stroke(toggleInner, PALETTE.ink, 1, 0.8)
local toggleGlyph = label(toggle, {
	Size = UDim2.fromScale(1, 1),
	Text = "A",
	Font = Enum.Font.GothamBlack,
	TextSize = 24,
	TextColor3 = PALETTE.ink,
	TextXAlignment = Enum.TextXAlignment.Center,
})
local toggleImage = create("ImageLabel", {
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Image = "",
	ScaleType = Enum.ScaleType.Crop,
	Visible = false,
}, toggle)
local toggleHit = create("TextButton", {
	Name = "ToggleHit",
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Text = "",
	AutoButtonColor = false,
}, toggle)

Astro.themeBind(function()
	local P = Astro.PALETTE
	toggle.BackgroundColor3 = P.cyan
	toggleStroke.Color = P.dark and Color3.fromRGB(255, 255, 255) or P.ink
	toggleStroke.Transparency = P.dark and 0.55 or 0.72
	toggleGlyph.TextColor3 = P.ink
	toggleInnerStroke.Color = P.ink
	toggleInnerStroke.Transparency = P.dark and 0.8 or 0.86
end)

local function applyToggleImage()
	local src = CONFIG.ToggleImage
	if type(src) ~= "string" or src == "" then
		src = CONFIG.LogoImage
	end
	local resolved = Astro.resolveImage(src, "toggle")
	if not resolved then
		return
	end
	toggleImage.Image = resolved
	toggleImage.Visible = true
	toggleGlyph.Visible = false
	toggleInner.Visible = false
end

-- Position, Skalierung & Ziehen des Toggles -------------------------------------

local layoutScale = 1
local togglePos = nil

local function viewport()
	local cam = Workspace.CurrentCamera
	local ok, vp = pcall(function()
		return cam.ViewportSize
	end)
	if ok and vp then
		return vp
	end
	return Vector2.new(1280, 720)
end

local function clampToggle()
	local vp = viewport()
	local size = CONFIG.ToggleSize * layoutScale
	if togglePos == nil then
		togglePos = Vector2.new(vp.X - size - 16, math.floor(vp.Y * 0.28))
	end
	local x = math.clamp(togglePos.X, 4, math.max(4, vp.X - size - 4))
	local y = math.clamp(togglePos.Y, 4, math.max(4, vp.Y - size - 4))
	togglePos = Vector2.new(x, y)
	toggle.Position = UDim2.fromOffset(math.floor(x), math.floor(y))
end

function Astro.refreshOverlay()
	local vp = viewport()
	layoutScale = math.clamp(vp.Y / 760, isTouch and 0.8 or 0.75, 1.2)
	toggleScale.Scale = layoutScale
	fpsScale.Scale = layoutScale
	fpsPill.Position = UDim2.new(0.5, 0, 0, (isTouch and vp.X < vp.Y) and 44 or 10)
	clampToggle()
end

Astro.resetToggle = function()
	togglePos = nil
	clampToggle()
end

do
	local dragging, moved = false, false
	local startPos, startInput, activeInput = nil, nil, nil
	toggleHit.InputBegan:Connect(function(input)
		local kind = input.UserInputType
		if dragging then
			return
		end
		if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
			dragging = true
			moved = false
			activeInput = input
			startPos = togglePos or Vector2.new(0, 0)
			startInput = input.Position
			pcall(Astro.tween, toggleScale, 0.1, { Scale = layoutScale * 0.92 })
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if not dragging or input ~= activeInput then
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
		if not dragging or input ~= activeInput then
			return
		end
		local kind = input.UserInputType
		if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
			dragging = false
			activeInput = nil
			pcall(Astro.tween, toggleScale, 0.14, { Scale = layoutScale }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
			if not moved and Astro.toggleWindow then
				pcall(Astro.toggleWindow)
			end
		end
	end)
end

Astro.onCamera(function()
	Astro.refreshOverlay()
end)
Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
	Astro.scanCamera()
end)
Astro.scanCamera()
Astro.refreshOverlay()

-- Status, Tabs, Statistik --------------------------------------------------------

function Astro.setDiag(text)
	Astro.status.diag = tostring(text)
	if Astro.diagUpdater then
		pcall(Astro.diagUpdater, Astro.status.diag)
	end
end

function Astro.registerTab(def)
	table.insert(Astro.tabs, def)
end

function Astro.onStats(fn)
	table.insert(Astro.statListeners, fn)
end

function Astro.pushStats(stats)
	for _, fn in ipairs(Astro.statListeners) do
		pcall(fn, stats)
	end
end
