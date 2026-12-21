-- ============================================================================
--  ASTRO HUB · v7.0 · GUILD WARS
--  Teil 1/5 · Kern, Konfiguration, Bild-Helfer, Overlay (FPS + Toggle + AIM-Knopf)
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
--   LogoImage   = Banner oben im Main-Tab + Icon im Header
--   ToggleImage = rundes, immer sichtbares Toggle-Symbol (leer = LogoImage)
-- Leer lassen = eingebautes Astro-Symbol.
local CONFIG = {
	LogoImage = "",
	ToggleImage = "",
	ToggleSize = 58,
	Version = "7.0",
}

local DEFAULTS = {
	aimOn = true,
	aimHold = isMobile,
	aimBtn = isTouch,
	aimCircle = true,
	aimCross = true,
	aimFov = 220,
	aimSmooth = 0.16,
	aimRange = 5000,
	aimPart = "Kopf",
	aimTeam = false,
	aimWall = true,
	aimPredict = 0.05,
	espOn = true,
	espTeam = false,
	espBox = true,
	espFill = true,
	espHealth = true,
	espName = true,
	espTracer = true,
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
	uiRefs = {},
	open = false,
	aimHeld = false,
	isTouch = isTouch,
	isMobile = isMobile,
}

function Astro.setState(key, value)
	State[key] = value
	for _, ref in ipairs(Astro.uiRefs) do
		if ref.key == key then
			pcall(function()
				ref.el:Set(value)
			end)
		end
	end
end

-- Farben ------------------------------------------------------------------------

local PALETTE = {
	cyan = Color3.fromRGB(92, 200, 255),
	cyanHi = Color3.fromRGB(164, 232, 255),
	violet = Color3.fromRGB(139, 124, 255),
	violetHi = Color3.fromRGB(184, 164, 255),
	green = Color3.fromRGB(84, 230, 160),
	amber = Color3.fromRGB(255, 196, 92),
	red = Color3.fromRGB(255, 96, 116),
	pink = Color3.fromRGB(255, 122, 222),
	text = Color3.fromRGB(240, 244, 255),
	dim = Color3.fromRGB(150, 162, 196),
	ink = Color3.fromRGB(8, 10, 22),
	bg0 = Color3.fromRGB(7, 10, 22),
	bg1 = Color3.fromRGB(13, 18, 40),
	bg2 = Color3.fromRGB(24, 17, 56),
	card = Color3.fromRGB(17, 24, 50),
	cardLine = Color3.fromRGB(56, 72, 126),
	row = Color3.fromRGB(24, 32, 64),
	rowHover = Color3.fromRGB(33, 43, 84),
	rowLine = Color3.fromRGB(42, 54, 98),
	track = Color3.fromRGB(28, 38, 74),
}
Astro.PALETTE = PALETTE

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

-- Spieler-Charakter finden ------------------------------------------------------

-- Liefert: char, hum, root, head · bei Fehlschlag nil, nil, nil, nil, Grund
function Astro.characterInfo(holder)
	if not holder then
		return nil, nil, nil, nil, "kein Char"
	end
	local char = holder.Character
	if char == nil then
		char = holder
	end
	if not char or not char:IsA("Model") or not char.Parent then
		return nil, nil, nil, nil, "kein Char"
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health <= 0 then
		return nil, nil, nil, nil, "tot"
	end
	local root = char:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		root = char.PrimaryPart
	end
	if not (root and root:IsA("BasePart")) then
		root = char:FindFirstChildWhichIsA("BasePart")
	end
	if not root then
		return nil, nil, nil, nil, "kein Root"
	end
	local head = char:FindFirstChild("Head")
	if not (head and head:IsA("BasePart")) then
		head = nil
	end
	return char, hum, root, head
end

-- Ersatz, falls player.Character (noch) leer ist: Modell mit Spielernamen suchen
function Astro.findNamedCharacter(player)
	local ok, model = pcall(function()
		local direct = Workspace:FindFirstChild(player.Name)
		if direct and direct:IsA("Model") then
			return direct
		end
		for _, folderName in ipairs({ "Players", "Joueurs", "Characters", "Personnages" }) do
			local folder = Workspace:FindFirstChild(folderName)
			local child = folder and folder:FindFirstChild(player.Name)
			if child and child:IsA("Model") then
				return child
			end
		end
		return nil
	end)
	return ok and model or nil
end

-- Sichtlinie (Wand-Check) -------------------------------------------------------
-- Strahl vom eigenen Kopf zum Zielpunkt. Nur echte, undurchsichtige Waende
-- blockieren. Spieler-/NPC-Modelle, Glas, Deko, unsichtbare Teile und
-- Kamerateile werden uebersprungen (sonst blockieren Zombies, Hitboxen oder
-- Zonen die Sicht und kaum ein Gegner waere anvisierbar).

local rayParams = RaycastParams.new()
pcall(function()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
end)
pcall(function()
	rayParams.IgnoreWater = true
end)

local function bodyModelOf(inst)
	local cur = inst
	for _ = 1, 8 do
		cur = cur.Parent
		if cur == nil then
			return nil
		end
		if cur:IsA("Model") and (Players:GetPlayerFromCharacter(cur) ~= nil or cur:FindFirstChildOfClass("Humanoid") ~= nil) then
			return cur
		end
	end
	return nil
end

-- "wall" = blockiert, "body" = Charakter/NPC, "skip" = Deko/Glas/Kamera
local function classifyHit(inst, cam)
	local ok, kind = pcall(function()
		if not inst:IsA("BasePart") then
			return "wall"
		end
		if cam and inst:IsDescendantOf(cam) then
			return "skip"
		end
		if (tonumber(inst.Transparency) or 0) >= 0.85 then
			return "skip"
		end
		if bodyModelOf(inst) then
			return "body"
		end
		return "wall"
	end)
	if ok then
		return kind
	end
	return "wall"
end

local function eyePosition(hint)
	local ok, pos = pcall(function()
		local char = lp.Character
		if not char then
			return nil
		end
		local head = char:FindFirstChild("Head")
		if head and head:IsA("BasePart") then
			return head.Position
		end
		local root = char:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			return root.Position
		end
		return nil
	end)
	if ok and pos then
		return pos
	end
	return hint
end

-- hintPos ist der Ersatz-Ursprung (z. B. Kamera), falls der Kopf fehlt.
function Astro.hasLineOfSight(hintPos, targetPos, targetChar)
	local origin = eyePosition(hintPos)
	local delta = targetPos - origin
	local dist = delta.Magnitude
	if dist < 0.05 then
		return true
	end
	local dir = delta / dist
	local cam = Workspace.CurrentCamera
	local ignore = {}
	if lp.Character then
		table.insert(ignore, lp.Character)
	end
	if targetChar then
		table.insert(ignore, targetChar)
	end
	for _ = 1, 8 do
		rayParams.FilterDescendantsInstances = ignore
		local ok, hit = pcall(Workspace.Raycast, Workspace, origin, dir * dist, rayParams)
		if not ok then
			return true
		end
		if hit == nil or hit.Instance == nil then
			return true
		end
		local inst = hit.Instance
		local kind = classifyHit(inst, cam)
		if kind == "wall" then
			return false
		end
		local skip = inst
		if kind == "body" then
			skip = bodyModelOf(inst) or inst
		end
		local already = false
		for _, v in ipairs(ignore) do
			if v == skip then
				already = true
				break
			end
		end
		if already then
			return true
		end
		table.insert(ignore, skip)
	end
	return true
end


-- FPS-Anzeige (immer sichtbar) -------------------------------------------------

local fpsPill = create("Frame", {
	Name = "FpsPill",
	AnchorPoint = Vector2.new(0.5, 0),
	Size = UDim2.fromOffset(128, 28),
	Position = UDim2.new(0.5, 0, 0, 10),
	BackgroundColor3 = PALETTE.bg0,
	BackgroundTransparency = 0.06,
	BorderSizePixel = 0,
}, overlayGui)
corner(fpsPill, 999)
gradient(fpsPill, PALETTE.bg1, PALETTE.bg0, 90)
local fpsScale = create("UIScale", { Scale = 1 }, fpsPill)
local fpsStroke = stroke(fpsPill, PALETTE.cyan, 1, 0.5)
local fpsGlow = create("Frame", {
	Size = UDim2.fromOffset(12, 12),
	Position = UDim2.new(0, 11, 0.5, -6),
	BackgroundColor3 = PALETTE.green,
	BackgroundTransparency = 0.82,
	BorderSizePixel = 0,
}, fpsPill)
corner(fpsGlow, 999)
local fpsDot = create("Frame", {
	Size = UDim2.fromOffset(6, 6),
	Position = UDim2.new(0, 14, 0.5, -3),
	BackgroundColor3 = PALETTE.green,
	BorderSizePixel = 0,
}, fpsPill)
corner(fpsDot, 999)
local fpsLabel = label(fpsPill, {
	Position = UDim2.fromOffset(27, 0),
	Size = UDim2.new(1, -74, 1, 0),
	Text = "60 FPS",
	Font = Enum.Font.GothamBold,
	TextSize = 12,
})
label(fpsPill, {
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -12, 0.5, 0),
	Size = UDim2.fromOffset(46, 12),
	Text = "ASTRO",
	Font = Enum.Font.GothamBlack,
	TextSize = 9,
	TextColor3 = PALETTE.violet,
	TextXAlignment = Enum.TextXAlignment.Right,
})

local FPS_GOOD = PALETTE.green
local FPS_WARN = PALETTE.amber
local FPS_BAD = PALETTE.red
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
			fpsGlow.BackgroundColor3 = color
			fpsStroke.Color = color
		end
	end)
end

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
gradient(toggle, PALETTE.cyan, PALETTE.violet, 45)
stroke(toggle, Color3.fromRGB(255, 255, 255), 1.5, 0.45)
local toggleShine = create("Frame", {
	Size = UDim2.new(0.56, 0, 0.2, 0),
	Position = UDim2.new(0.16, 0, 0.14, 0),
	Rotation = -18,
	BackgroundColor3 = Color3.fromRGB(255, 255, 255),
	BackgroundTransparency = 0.72,
	BorderSizePixel = 0,
}, toggle)
corner(toggleShine, 999)
local toggleGlyph = label(toggle, {
	Size = UDim2.fromScale(1, 1),
	Text = "A",
	Font = Enum.Font.GothamBlack,
	TextSize = 25,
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
	toggleShine.Visible = false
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

-- Mobil: AIM-Knopf (halten = zielen, ziehen = verschieben) ----------------------

local AIM_BTN_SIZE = 66
local aimBtn = create("Frame", {
	Name = "AstroAimBtn",
	Size = UDim2.fromOffset(AIM_BTN_SIZE, AIM_BTN_SIZE),
	BackgroundColor3 = PALETTE.cyan,
	BorderSizePixel = 0,
	ClipsDescendants = true,
	Visible = false,
}, overlayGui)
corner(aimBtn, 999)
local aimBtnScale = create("UIScale", { Scale = 1 }, aimBtn)
local aimBtnGrad = gradient(aimBtn, PALETTE.cyan, PALETTE.violet, 45)
local aimBtnStroke = stroke(aimBtn, Color3.fromRGB(255, 255, 255), 1.5, 0.35)
label(aimBtn, {
	Size = UDim2.fromScale(1, 1),
	Text = "AIM",
	Font = Enum.Font.GothamBlack,
	TextSize = 18,
	TextColor3 = PALETTE.ink,
	TextXAlignment = Enum.TextXAlignment.Center,
})
local aimBtnDot = create("Frame", {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -9, 0, 9),
	Size = UDim2.fromOffset(9, 9),
	BackgroundColor3 = PALETTE.ink,
	BackgroundTransparency = 0.65,
	BorderSizePixel = 0,
}, aimBtn)
corner(aimBtnDot, 999)
local aimBtnHit = create("TextButton", {
	Name = "AimBtnHit",
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Text = "",
	AutoButtonColor = false,
}, aimBtn)

local aimBtnPos = nil

local function clampAimBtn()
	local vp = viewport()
	local size = AIM_BTN_SIZE * layoutScale
	if aimBtnPos == nil then
		aimBtnPos = Vector2.new(vp.X - size - 24, math.floor(vp.Y * 0.62))
	end
	local x = math.clamp(aimBtnPos.X, 8, math.max(8, vp.X - size - 8))
	local y = math.clamp(aimBtnPos.Y, 8, math.max(8, vp.Y - size - 8))
	aimBtnPos = Vector2.new(x, y)
	aimBtn.Position = UDim2.fromOffset(math.floor(x), math.floor(y))
end

Astro.resetAimBtn = function()
	aimBtnPos = nil
	clampAimBtn()
end

local aimBtnActive = nil
function Astro.refreshAimButton()
	local show = State.aimBtn and true or false
	if aimBtn.Visible ~= show then
		aimBtn.Visible = show
	end
	if not show then
		return
	end
	aimBtnScale.Scale = layoutScale
	local active
	if State.aimHold then
		active = State.aimOn == true and Astro.aimHeld == true
	else
		active = State.aimOn == true
	end
	if active ~= aimBtnActive then
		aimBtnActive = active
		aimBtnGrad.Enabled = not active
		aimBtn.BackgroundColor3 = active and PALETTE.green or PALETTE.cyan
		aimBtnStroke.Transparency = active and 0.15 or 0.35
		aimBtnDot.BackgroundColor3 = active and Color3.fromRGB(255, 255, 255) or PALETTE.ink
		aimBtnDot.BackgroundTransparency = active and 0.05 or 0.65
	end
end

local function refreshOverlay()
	local vp = viewport()
	layoutScale = math.clamp(vp.Y / 780, isTouch and 0.8 or 0.75, 1.25)
	toggleScale.Scale = layoutScale
	fpsScale.Scale = layoutScale
	fpsPill.Position = UDim2.new(0.5, 0, 0, (isTouch and vp.X < vp.Y) and 44 or 10)
	clampToggle()
	clampAimBtn()
	Astro.refreshAimButton()
end

Astro.refreshOverlay = refreshOverlay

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

do
	local dragging, moved = false, false
	local startPos, startInput, activeInput = nil, nil, nil
	aimBtnHit.InputBegan:Connect(function(input)
		local kind = input.UserInputType
		if dragging then
			return
		end
		if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
			dragging, moved = true, false
			activeInput = input
			startPos = aimBtnPos or Vector2.new(0, 0)
			startInput = input.Position
			if State.aimHold then
				Astro.aimHeld = true
			end
			pcall(Astro.tween, aimBtnScale, 0.1, { Scale = layoutScale * 0.9 })
			Astro.refreshAimButton()
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if not dragging or input ~= activeInput then
			return
		end
		local kind = input.UserInputType
		if kind == Enum.UserInputType.MouseMovement or kind == Enum.UserInputType.Touch then
			local delta = input.Position - startInput
			if not moved and (math.abs(delta.X) > 8 or math.abs(delta.Y) > 8) then
				moved = true
			end
			if moved then
				aimBtnPos = startPos + delta
				clampAimBtn()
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
			if Astro.aimHeld then
				Astro.aimHeld = false
			end
			pcall(Astro.tween, aimBtnScale, 0.14, { Scale = layoutScale }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
			if not moved and not State.aimHold then
				Astro.setState("aimOn", not State.aimOn)
			end
			Astro.refreshAimButton()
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

Astro.onStats(function()
	Astro.refreshAimButton()
end)
