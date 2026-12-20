-- ============================================================================
--  ASTRO HUB · v3.2 · GUILD WARS
--  Teil 1/3 · Kern, WindUI-Loader, Astro-Theme, Overlay (Toggle + FPS)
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
local lp = Players.LocalPlayer

-- Eigenes Toggle-Bild hier eintragen: "rbxassetid://1234567890" oder "https://…"
-- Leer lassen = eingebautes Astro-Symbol.
local CONFIG = {
	ToggleImage = "",
	ToggleSize = 56,
	Version = "3.2",
}

local DEFAULTS = {
	aimOn = true,
	aimHold = false,
	aimCircle = true,
	aimFov = 180,
	aimSmooth = 0.3,
	aimRange = 800,
	aimPart = "Kopf",
	aimTeam = false,
	aimWall = false,
	aimNpc = true,
	espOn = true,
	espTeam = false,
	espNpc = true,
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

local Astro = {
	State = State,
	DEFAULTS = DEFAULTS,
	CONFIG = CONFIG,
	status = { diag = "Status: OK" },
	tabs = {},
}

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
	return create("UICorner", { CornerRadius = UDim.new(0, radius or 12) }, parent)
end

local function label(parent, props)
	local merged = {
		BackgroundTransparency = 1,
		Font = Enum.Font.Gotham,
		TextSize = 14,
		TextColor3 = Color3.fromRGB(237, 242, 252),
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
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Global
	gui.DisplayOrder = order
	local ok = pcall(function()
		gui.Parent = (gethui and gethui()) or game:GetService("CoreGui")
	end)
	if not ok then
		gui.Parent = lp:WaitForChild("PlayerGui")
	end
	return gui
end

Astro.create = create
Astro.corner = corner
Astro.label = label

local espGui = newScreenGui("AstroEsp", 410)
local overlayGui = newScreenGui("AstroOverlay", 500)
Astro.espGui = espGui
Astro.overlayGui = overlayGui

-- FPS-Anzeige (immer sichtbar) -------------------------------------------------

local fpsPill = create("Frame", {
	Name = "FpsPill",
	AnchorPoint = Vector2.new(0.5, 0),
	Size = UDim2.fromOffset(96, 26),
	Position = UDim2.new(0.5, 0, 0, 10),
	BackgroundColor3 = Color3.fromRGB(11, 14, 24),
	BackgroundTransparency = 0.15,
	BorderSizePixel = 0,
}, overlayGui)
corner(fpsPill, 999)
local fpsScale = create("UIScale", { Scale = 1 }, fpsPill)
local fpsStroke = create("UIStroke", {
	Color = Color3.fromRGB(92, 200, 255),
	Thickness = 1,
	Transparency = 0.65,
}, fpsPill)
local fpsDot = create("Frame", {
	Size = UDim2.fromOffset(6, 6),
	Position = UDim2.new(0, 13, 0.5, -3),
	BackgroundColor3 = Color3.fromRGB(84, 230, 160),
	BorderSizePixel = 0,
}, fpsPill)
corner(fpsDot, 999)
local fpsLabel = label(fpsPill, {
	Position = UDim2.fromOffset(25, 0),
	Size = UDim2.new(1, -32, 1, 0),
	Text = "60 FPS",
	Font = Enum.Font.GothamBold,
	TextSize = 12,
})

local FPS_GOOD = Color3.fromRGB(84, 230, 160)
local FPS_WARN = Color3.fromRGB(255, 196, 92)
local FPS_BAD = Color3.fromRGB(255, 96, 116)
local lastFpsShown = -1
local lastFpsColor = nil

function Astro.setFps(value)
	local n = math.floor(value + 0.5)
	if n == lastFpsShown then
		return
	end
	lastFpsShown = n
	local color = FPS_GOOD
	if n < 45 then
		color = FPS_WARN
	end
	if n < 25 then
		color = FPS_BAD
	end
	pcall(function()
		fpsLabel.Text = tostring(n) .. " FPS"
		if color ~= lastFpsColor then
			lastFpsColor = color
			fpsDot.BackgroundColor3 = color
			fpsStroke.Color = color
		end
	end)
end

-- Toggle (immer sichtbar, frei verschiebbar) -----------------------------------

local toggle = create("Frame", {
	Name = "AstroToggle",
	Size = UDim2.fromOffset(CONFIG.ToggleSize, CONFIG.ToggleSize),
	BackgroundColor3 = Color3.fromRGB(92, 200, 255),
	BorderSizePixel = 0,
	ClipsDescendants = true,
}, overlayGui)
corner(toggle, 999)
local toggleScale = create("UIScale", { Scale = 1 }, toggle)
create("UIGradient", {
	Color = ColorSequence.new(Color3.fromRGB(92, 200, 255), Color3.fromRGB(139, 124, 255)),
	Rotation = 45,
}, toggle)
create("UIStroke", {
	Color = Color3.fromRGB(255, 255, 255),
	Thickness = 1.5,
	Transparency = 0.55,
}, toggle)
local toggleGlyph = label(toggle, {
	Size = UDim2.fromScale(1, 1),
	Text = "A",
	Font = Enum.Font.GothamBlack,
	TextSize = 24,
	TextColor3 = Color3.fromRGB(255, 255, 255),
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
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Text = "",
	AutoButtonColor = false,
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
	toggleGlyph.Visible = false
end
pcall(applyToggleImage)

-- Position, Skalierung & Ziehen des Toggles -------------------------------------

local layoutScale = 1
local togglePos = nil

local function viewport()
	local cam = Workspace.CurrentCamera
	return (cam and cam.ViewportSize) or Vector2.new(1280, 720)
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

local function refreshOverlay()
	local vp = viewport()
	layoutScale = math.clamp(vp.Y / 780, 0.75, 1.25)
	toggleScale.Scale = layoutScale
	fpsScale.Scale = layoutScale
	fpsPill.Position = UDim2.new(0.5, 0, 0, 10)
	clampToggle()
end

Astro.resetToggle = function()
	togglePos = nil
	clampToggle()
end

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
			if not moved and Astro.toggleWindow then
				pcall(Astro.toggleWindow)
			end
		end
	end)
end

local cameraConn = nil
local function bindCamera()
	if cameraConn then
		cameraConn:Disconnect()
		cameraConn = nil
	end
	local cam = Workspace.CurrentCamera
	if cam then
		cameraConn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(refreshOverlay)
	end
	refreshOverlay()
end
Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(bindCamera)
bindCamera()

-- Status, Tabs & WindUI ----------------------------------------------------------

function Astro.setDiag(text)
	Astro.status.diag = tostring(text)
	if Astro.diagUpdater then
		pcall(Astro.diagUpdater, Astro.status.diag)
	end
end

function Astro.registerTab(def)
	table.insert(Astro.tabs, def)
end

Astro.statListeners = {}

function Astro.onStats(fn)
	table.insert(Astro.statListeners, fn)
end

function Astro.pushStats(stats)
	for _, fn in ipairs(Astro.statListeners) do
		pcall(fn, stats)
	end
end

local WINDUI_URLS = {
	"https://raw.githubusercontent.com/Footagesus/WindUI/main/dist/main.lua",
	"https://cdn.jsdelivr.net/gh/Footagesus/WindUI@main/dist/main.lua",
	"https://rawcdn.githack.com/Footagesus/WindUI/main/dist/main.lua",
}

function Astro.loadWindUI()
	local lastErr = nil
	for _, url in ipairs(WINDUI_URLS) do
		local ok, res = pcall(function()
			local src = game:HttpGet(url, true)
			if type(src) ~= "string" or #src < 5000 then
				error("leere Antwort")
			end
			local chunk, err = loadstring(src)
			if not chunk then
				error("Compiler: " .. tostring(err))
			end
			return chunk()
		end)
		if ok and type(res) == "table" then
			return res
		end
		lastErr = res
	end
	warn("[Astro Hub] WindUI konnte nicht geladen werden: " .. tostring(lastErr))
	return nil
end

function Astro.applyTheme(WindUI)
	local ok = pcall(function()
		local function makeGradient(stops, rotation)
			if type(WindUI.Gradient) ~= "function" then
				return nil
			end
			local list = {}
			for _, stop in ipairs(stops) do
				list[tostring(stop[1])] = { Color = stop[2], Transparency = stop[3] or 0 }
			end
			return WindUI:Gradient(list, { Rotation = rotation or 0 })
		end
		local cyan = Color3.fromRGB(92, 200, 255)
		local violet = Color3.fromRGB(139, 124, 255)
		local toggleGrad = makeGradient({ { 0, cyan }, { 100, violet } }, 45)
		local buttonGrad = makeGradient({ { 0, cyan }, { 100, violet } }, 45)
		local bgGrad = makeGradient({
			{ 0, Color3.fromRGB(7, 10, 22) },
			{ 55, Color3.fromRGB(13, 17, 38) },
			{ 100, Color3.fromRGB(26, 17, 58) },
		}, 135)
		local accentGrad = makeGradient({
			{ 0, Color3.fromRGB(14, 19, 40) },
			{ 100, Color3.fromRGB(21, 26, 56) },
		}, 90)
		local tabGrad = makeGradient({ { 0, cyan }, { 100, violet } }, 45)
		WindUI:AddTheme({
			Name = "Astro",
			Background = bgGrad or Color3.fromRGB(10, 13, 26),
			Accent = accentGrad or Color3.fromRGB(15, 20, 40),
			Dialog = Color3.fromRGB(20, 27, 52),
			Outline = Color3.fromRGB(58, 74, 130),
			Text = Color3.fromRGB(242, 245, 255),
			Placeholder = Color3.fromRGB(138, 149, 184),
			Button = buttonGrad or cyan,
			Icon = Color3.fromRGB(127, 216, 255),
			Toggle = toggleGrad or cyan,
			Slider = cyan,
			Checkbox = cyan,
			Primary = cyan,
			SliderIcon = Color3.fromRGB(154, 166, 200),
			PanelBackground = Color3.fromRGB(12, 17, 36),
			PanelBackgroundTransparency = 0.25,
			LabelBackground = Color3.fromRGB(10, 15, 32),
			LabelBackgroundTransparency = 0.4,
			ElementBackground = Color3.fromRGB(21, 28, 56),
			ElementBackgroundTransparency = 0,
			WindowTopbarTitle = Color3.fromRGB(255, 255, 255),
			WindowTopbarAuthor = Color3.fromRGB(154, 166, 200),
			WindowTopbarIcon = Color3.fromRGB(127, 216, 255),
			WindowTopbarButtonIcon = Color3.fromRGB(205, 216, 245),
			Hover = Color3.fromRGB(38, 50, 92),
			ElementBackgroundHover = Color3.fromRGB(28, 37, 72),
			ElementTitle = Color3.fromRGB(242, 245, 255),
			ElementDesc = Color3.fromRGB(156, 168, 202),
			ElementIcon = Color3.fromRGB(127, 216, 255),
			TabBackground = Color3.fromRGB(92, 200, 255),
			TabBackgroundHoverTransparency = 0.9,
			TabBackgroundActive = tabGrad or cyan,
			TabBackgroundActiveTransparency = 0.8,
			TabText = Color3.fromRGB(242, 245, 255),
			TabTextTransparency = 0.35,
			TabTextTransparencyActive = 0,
			TabIcon = Color3.fromRGB(127, 216, 255),
			TabIconTransparency = 0.45,
			TabIconTransparencyActive = 0,
			TabBorder = Color3.fromRGB(92, 200, 255),
			TabBorderTransparencyActive = 0.55,
			SectionBoxBackground = Color3.fromRGB(18, 25, 52),
			SectionBoxBackgroundTransparency = 0.35,
			SectionBoxBorder = Color3.fromRGB(58, 74, 130),
			SectionBoxBorderTransparency = 0.55,
			ToggleBar = Color3.fromRGB(255, 255, 255),
			SliderThumb = Color3.fromRGB(255, 255, 255),
			ProgressBar = cyan,
			ProgressBarTrack = Color3.fromRGB(242, 245, 255),
			ProgressBarTrackTransparency = 0.9,
			ProgressBarText = Color3.fromRGB(242, 245, 255),
			DropdownBackground = bgGrad or Color3.fromRGB(10, 13, 26),
			DropdownTabBackground = Color3.fromRGB(21, 28, 56),
			PopupBackground = bgGrad or Color3.fromRGB(10, 13, 26),
			PopupTitle = Color3.fromRGB(242, 245, 255),
			PopupContent = Color3.fromRGB(214, 222, 244),
			PopupIcon = Color3.fromRGB(127, 216, 255),
			Notification = bgGrad or Color3.fromRGB(10, 13, 26),
			NotificationTitle = Color3.fromRGB(242, 245, 255),
			NotificationContent = Color3.fromRGB(214, 222, 244),
			Tooltip = Color3.fromRGB(24, 32, 62),
			TooltipText = Color3.fromRGB(242, 245, 255),
		})
		local applied = WindUI:SetTheme("Astro")
		if applied == nil then
			error("Theme nicht gefunden")
		end
	end)
	return ok
end
