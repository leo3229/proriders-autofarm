-- GUILD WARS · Aimbot & ESP (v1) · eigene UI, kein WindUI / Rayfield
-- Place 85144937817055 · Silent Aim folgt nach den Dumper-Daten

-- Alte Instanz sauber entfernen, falls das Skript schon einmal lief
if type(getgenv) == "function" then
	local previous = getgenv().GuildWarsUnload
	if type(previous) == "function" then
		pcall(previous)
	end
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local lp = Players.LocalPlayer

local ACCENT = Color3.fromRGB(96, 200, 255)
local BG = Color3.fromRGB(13, 15, 22)
local CARD = Color3.fromRGB(22, 25, 36)
local TEXT = Color3.fromRGB(236, 240, 248)
local MUTED = Color3.fromRGB(140, 150, 170)
local ENEMY_COLOR = Color3.fromRGB(255, 92, 108)
local ALLY_COLOR = Color3.fromRGB(96, 200, 255)
local SWITCH_OFF = Color3.fromRGB(50, 56, 76)

local DEFAULTS = {
	aimOn = true,
	aimHold = false,
	aimFov = 150,
	aimSmooth = 0.35,
	aimRange = 600,
	aimPart = "Kopf",
	aimTeam = true,
	aimWall = false,
	aimCircle = true,
	espOn = true,
	espTeam = true,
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

-- Helfer ----------------------------------------------------------------------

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

local function addCorner(parent, radius)
	return create("UICorner", { CornerRadius = UDim.new(0, radius or 10) }, parent)
end

local function addStroke(parent, color, thickness, transparency)
	return create("UIStroke", {
		Color = color or Color3.fromRGB(255, 255, 255),
		Thickness = thickness or 1,
		Transparency = transparency or 0.85,
	}, parent)
end

local function label(parent, props)
	local merged = {
		BackgroundTransparency = 1,
		Font = Enum.Font.Gotham,
		TextSize = 14,
		TextColor3 = TEXT,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		Text = "",
	}
	for key, value in pairs(props or {}) do
		merged[key] = value
	end
	return create("TextLabel", merged, parent)
end

local function makeGui(name, order)
	local screen = Instance.new("ScreenGui")
	screen.Name = name
	screen.ResetOnSpawn = false
	screen.IgnoreGuiInset = true
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screen.DisplayOrder = order
	local ok = pcall(function()
		screen.Parent = (gethui and gethui()) or game:GetService("CoreGui")
	end)
	if not ok then
		screen.Parent = lp:WaitForChild("PlayerGui")
	end
	return screen
end

local espGui = makeGui("GW_ESP", 420)
local uiGui = makeGui("GW_UI", 520)

-- Fadenkreuz-Kreis für das Aimbot-Sichtfeld -------------------------------------

local fovFrame = create("Frame", {
	Name = "FovCircle",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Size = UDim2.fromOffset(0, 0),
	BackgroundTransparency = 1,
	Visible = false,
}, espGui)

local fovDots = {}
for index = 1, 36 do
	local dot = create("Frame", {
		Size = UDim2.fromOffset(4, 4),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = ACCENT,
		BackgroundTransparency = 0.25,
		BorderSizePixel = 0,
	}, fovFrame)
	addCorner(dot, 999)
	fovDots[index] = dot
end

local fovDrawnRadius = -1
local function drawFovCircle(radius)
	if math.abs(radius - fovDrawnRadius) < 1 then
		return
	end
	fovDrawnRadius = radius
	local count = #fovDots
	for index, dot in ipairs(fovDots) do
		local angle = (index / count) * math.pi * 2
		dot.Position = UDim2.fromOffset(math.cos(angle) * radius, math.sin(angle) * radius)
	end
end

-- Eigene Oberfläche -------------------------------------------------------------

local panel = create("Frame", {
	Name = "Panel",
	Size = UDim2.fromOffset(540, 364),
	Position = UDim2.new(0.5, -270, 0.5, -182),
	BackgroundColor3 = BG,
	BackgroundTransparency = 0.04,
	BorderSizePixel = 0,
	ClipsDescendants = true,
}, uiGui)
addCorner(panel, 16)
addStroke(panel, ACCENT, 1, 0.78)

local header = create("Frame", {
	Name = "Header",
	Size = UDim2.new(1, 0, 0, 50),
	BackgroundTransparency = 1,
	Active = true,
}, panel)

local logo = create("Frame", {
	Size = UDim2.fromOffset(30, 30),
	Position = UDim2.fromOffset(16, 10),
	BackgroundColor3 = ACCENT,
	BorderSizePixel = 0,
}, header)
addCorner(logo, 9)
label(logo, {
	Size = UDim2.fromScale(1, 1),
	Text = "GW",
	Font = Enum.Font.GothamBold,
	TextSize = 13,
	TextColor3 = Color3.fromRGB(8, 12, 20),
	TextXAlignment = Enum.TextXAlignment.Center,
})
label(header, {
	Position = UDim2.fromOffset(56, 6),
	Size = UDim2.fromOffset(240, 20),
	Text = "GUILD WARS",
	Font = Enum.Font.GothamBold,
	TextSize = 16,
})
label(header, {
	Position = UDim2.fromOffset(56, 25),
	Size = UDim2.fromOffset(240, 16),
	Text = "Aimbot · ESP · eigene UI",
	TextSize = 11,
	TextColor3 = MUTED,
})

local function headerButton(text, xOffset)
	local btn = create("TextButton", {
		Size = UDim2.fromOffset(30, 28),
		Position = UDim2.new(1, xOffset, 0, 11),
		BackgroundColor3 = Color3.fromRGB(28, 32, 46),
		BorderSizePixel = 0,
		Font = Enum.Font.GothamBold,
		TextSize = 15,
		TextColor3 = TEXT,
		Text = text,
		AutoButtonColor = true,
	}, header)
	addCorner(btn, 8)
	return btn
end
local minBtn = headerButton("–", -76)
local closeBtn = headerButton("×", -42)

local floater = create("TextButton", {
	Name = "Floater",
	Size = UDim2.fromOffset(48, 48),
	Position = UDim2.fromOffset(18, 110),
	BackgroundColor3 = ACCENT,
	BorderSizePixel = 0,
	Font = Enum.Font.GothamBold,
	TextSize = 15,
	TextColor3 = Color3.fromRGB(8, 12, 20),
	Text = "GW",
	AutoButtonColor = false,
	Visible = false,
}, uiGui)
addCorner(floater, 24)
addStroke(floater, Color3.fromRGB(255, 255, 255), 1.5, 0.55)

local function setPanelOpen(open)
	State.uiOpen = open
	panel.Visible = open
	floater.Visible = not open
end

local function makeDraggable(target, handle, onClick)
	local dragging = false
	local moved = false
	local startPos = nil
	local startInput = nil
	handle.InputBegan:Connect(function(input)
		local kind = input.UserInputType
		if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
			dragging = true
			moved = false
			startPos = target.Position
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
				target.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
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
			if not moved and onClick then
				onClick()
			end
		end
	end)
end

makeDraggable(panel, header)
makeDraggable(floater, floater, function()
	setPanelOpen(true)
end)
minBtn.Activated:Connect(function()
	setPanelOpen(false)
end)
closeBtn.Activated:Connect(function()
	setPanelOpen(false)
end)

local sidebar = create("Frame", {
	Size = UDim2.fromOffset(128, 272),
	Position = UDim2.fromOffset(12, 54),
	BackgroundTransparency = 1,
}, panel)
local pageHolder = create("Frame", {
	Size = UDim2.new(1, -160, 0, 272),
	Position = UDim2.fromOffset(148, 54),
	BackgroundTransparency = 1,
}, panel)

local tabDefs = {
	{ key = "aim", title = "Aimbot" },
	{ key = "esp", title = "ESP" },
	{ key = "info", title = "Info" },
}
local tabs = {}
local pages = {}

local function showTab(key)
	for index, def in ipairs(tabDefs) do
		local active = def.key == key
		local tab = tabs[index]
		tab.bg.BackgroundColor3 = if active then Color3.fromRGB(30, 36, 54) else CARD
		tab.bg.BackgroundTransparency = if active then 0 else 0.35
		tab.dot.BackgroundTransparency = if active then 0 else 1
		tab.title.TextColor3 = if active then TEXT else MUTED
		tab.title.Font = if active then Enum.Font.GothamBold else Enum.Font.GothamMedium
		pages[def.key].Visible = active
	end
end

for index, def in ipairs(tabDefs) do
	local tab = create("TextButton", {
		Size = UDim2.new(1, 0, 0, 40),
		Position = UDim2.fromOffset(0, (index - 1) * 46),
		BackgroundTransparency = 1,
		Text = "",
	}, sidebar)
	local bg = create("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = CARD,
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
	}, tab)
	addCorner(bg, 10)
	local dot = create("Frame", {
		Size = UDim2.fromOffset(4, 18),
		Position = UDim2.new(0, 0, 0.5, -9),
		BackgroundColor3 = ACCENT,
		BorderSizePixel = 0,
		BackgroundTransparency = 1,
	}, bg)
	addCorner(dot, 2)
	local title = label(bg, {
		Position = UDim2.fromOffset(16, 0),
		Size = UDim2.new(1, -20, 1, 0),
		Text = def.title,
		TextSize = 14,
		Font = Enum.Font.GothamMedium,
		TextColor3 = MUTED,
	})
	tabs[index] = { btn = tab, bg = bg, dot = dot, title = title }
	tab.Activated:Connect(function()
		showTab(def.key)
	end)
end

local function newPage(key)
	local page = create("ScrollingFrame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = ACCENT,
		CanvasSize = UDim2.new(0, 0, 0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Visible = false,
	}, pageHolder)
	create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 6) }, page)
	pages[key] = page
	return page
end

-- Steuerelemente ---------------------------------------------------------------

local refreshers = {}

local function nextOrder(page)
	local order = (page:GetAttribute("Order") or 0) + 1
	page:SetAttribute("Order", order)
	return order
end

local function addSection(page, text)
	local holder = create("Frame", {
		Size = UDim2.new(1, -8, 0, 24),
		BackgroundTransparency = 1,
		LayoutOrder = nextOrder(page),
	}, page)
	label(holder, {
		Position = UDim2.fromOffset(2, 4),
		Size = UDim2.fromScale(1, 1),
		Text = string.upper(text),
		Font = Enum.Font.GothamBold,
		TextSize = 11,
		TextColor3 = ACCENT,
	})
	return holder
end

local function addTextCard(page, text, height)
	local card = create("Frame", {
		Size = UDim2.new(1, -8, 0, height or 96),
		BackgroundColor3 = CARD,
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		LayoutOrder = nextOrder(page),
	}, page)
	addCorner(card, 10)
	label(card, {
		Position = UDim2.fromOffset(12, 8),
		Size = UDim2.new(1, -24, 1, -16),
		Text = text,
		TextWrapped = true,
		TextSize = 13,
		TextColor3 = Color3.fromRGB(205, 213, 228),
		TextYAlignment = Enum.TextYAlignment.Top,
	})
	return card
end

local function addToggle(page, text, key)
	local row = create("TextButton", {
		Size = UDim2.new(1, -8, 0, 36),
		BackgroundColor3 = CARD,
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		LayoutOrder = nextOrder(page),
	}, page)
	addCorner(row, 10)
	label(row, {
		Position = UDim2.fromOffset(12, 0),
		Size = UDim2.new(1, -70, 1, 0),
		Text = text,
		TextSize = 14,
	})
	local pill = create("Frame", {
		Size = UDim2.fromOffset(42, 24),
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		BackgroundColor3 = SWITCH_OFF,
		BorderSizePixel = 0,
	}, row)
	addCorner(pill, 12)
	local knob = create("Frame", {
		Size = UDim2.fromOffset(18, 18),
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 3, 0.5, 0),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderSizePixel = 0,
		ZIndex = 2,
	}, pill)
	addCorner(knob, 9)
	local function apply(animate)
		local on = State[key] and true or false
		local goal = UDim2.new(if on then 1 else 0, if on then -21 else 3, 0.5, 0)
		local color = if on then ACCENT else SWITCH_OFF
		if animate then
			TweenService:Create(knob, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = goal }):Play()
			TweenService:Create(pill, TweenInfo.new(0.15), { BackgroundColor3 = color }):Play()
		else
			knob.Position = goal
			pill.BackgroundColor3 = color
		end
	end
	row.Activated:Connect(function()
		State[key] = not State[key]
		apply(true)
	end)
	apply(false)
	table.insert(refreshers, function()
		apply(false)
	end)
	return row
end

local function addSlider(page, text, key, minValue, maxValue, suffix, decimals)
	local row = create("Frame", {
		Size = UDim2.new(1, -8, 0, 50),
		BackgroundColor3 = CARD,
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		LayoutOrder = nextOrder(page),
	}, page)
	addCorner(row, 10)
	label(row, {
		Position = UDim2.fromOffset(12, 4),
		Size = UDim2.new(1, -110, 0, 22),
		Text = text,
		TextSize = 14,
	})
	local valueLabel = label(row, {
		Position = UDim2.new(1, -96, 0, 4),
		Size = UDim2.fromOffset(84, 22),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextSize = 13,
		TextColor3 = ACCENT,
		Font = Enum.Font.GothamMedium,
	})
	local track = create("Frame", {
		Size = UDim2.new(1, -24, 0, 6),
		Position = UDim2.fromOffset(12, 34),
		BackgroundColor3 = Color3.fromRGB(46, 52, 72),
		BorderSizePixel = 0,
	}, row)
	addCorner(track, 3)
	local fill = create("Frame", {
		Size = UDim2.new(0, 0, 1, 0),
		BackgroundColor3 = ACCENT,
		BorderSizePixel = 0,
	}, track)
	addCorner(fill, 3)
	local knob = create("Frame", {
		Size = UDim2.fromOffset(14, 14),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderSizePixel = 0,
		ZIndex = 2,
	}, track)
	addCorner(knob, 7)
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

local function addChoice(page, text, key, choices)
	local row = create("Frame", {
		Size = UDim2.new(1, -8, 0, 36),
		BackgroundColor3 = CARD,
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		LayoutOrder = nextOrder(page),
	}, page)
	addCorner(row, 10)
	label(row, {
		Position = UDim2.fromOffset(12, 0),
		Size = UDim2.new(1, -140, 1, 0),
		Text = text,
		TextSize = 14,
	})
	local btn = create("TextButton", {
		Size = UDim2.fromOffset(118, 26),
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8, 0.5, 0),
		BackgroundColor3 = Color3.fromRGB(32, 38, 56),
		BorderSizePixel = 0,
		Font = Enum.Font.GothamMedium,
		TextSize = 13,
		TextColor3 = TEXT,
		Text = State[key] .. "  ›",
		AutoButtonColor = true,
	}, row)
	addCorner(btn, 8)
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

-- Seiten und Inhalt ------------------------------------------------------------

local aimPage = newPage("aim")
addSection(aimPage, "Zielhilfe")
addToggle(aimPage, "Aimbot an", "aimOn")
addToggle(aimPage, "Nur bei Rechtsklick halten", "aimHold")
addToggle(aimPage, "Fadenkreuz-Kreis zeigen", "aimCircle")
addSection(aimPage, "Ziel-Suche")
addSlider(aimPage, "Sichtfeld (FOV)", "aimFov", 30, 500, " px", 0)
addSlider(aimPage, "Glättung (1 = sofort)", "aimSmooth", 0.05, 1, "", 2)
addSlider(aimPage, "Reichweite", "aimRange", 50, 1500, " studs", 0)
addChoice(aimPage, "Zielpunkt", "aimPart", { "Kopf", "Brust", "Körper" })
addToggle(aimPage, "Nur Gegner (Team-Prüfung)", "aimTeam")
addToggle(aimPage, "Sichtlinie prüfen (Wand-Check)", "aimWall")

local espPage = newPage("esp")
addSection(espPage, "Spieler-Ansicht")
addToggle(espPage, "ESP an", "espOn")
addToggle(espPage, "Nur Gegner (Team-Prüfung)", "espTeam")
addSection(espPage, "Anzeige")
addToggle(espPage, "Kiste (Box)", "espBox")
addToggle(espPage, "Lebensbalken", "espHealth")
addToggle(espPage, "Name & Distanz", "espName")
addToggle(espPage, "Linie zur Mitte (Tracer)", "espTracer")
addToggle(espPage, "Leuchten (Highlight)", "espGlow")
addSlider(espPage, "Max. Distanz", "espDist", 100, 1500, " studs", 0)

local infoPage = newPage("info")
addSection(infoPage, "Info")
addTextCard(
	infoPage,
	"Aimbot: Die Kamera zieht zum nächsten Gegner nahe der Bildschirmmitte. Schießen musst du selbst.\n\nESP: Box, Lebensbalken, Name, Distanz, Linie und Leuchten für Spieler.\n\nSilent Aim kommt im nächsten Update, sobald die Dumper-Daten da sind.",
	150
)
addSection(infoPage, "Steuerung")
addTextCard(
	infoPage,
	"GW-Symbol am Rand: Fenster öffnen und schließen.\nTitelzeile ziehen: Fenster verschieben.\nSchalter: antippen. Regler: ziehen.\nGegner = rot, eigenes Team = blau.",
	108
)
local resetBtn = create("TextButton", {
	Size = UDim2.new(1, -8, 0, 36),
	BackgroundColor3 = Color3.fromRGB(34, 40, 58),
	BorderSizePixel = 0,
	Font = Enum.Font.GothamMedium,
	TextSize = 14,
	TextColor3 = TEXT,
	Text = "Einstellungen zurücksetzen",
	AutoButtonColor = true,
	LayoutOrder = nextOrder(infoPage),
}, infoPage)
addCorner(resetBtn, 10)
resetBtn.Activated:Connect(function()
	for key, value in pairs(DEFAULTS) do
		State[key] = value
	end
	for _, refresh in ipairs(refreshers) do
		refresh()
	end
end)

local footer = create("Frame", {
	Size = UDim2.new(1, -24, 0, 22),
	Position = UDim2.new(0, 12, 1, -30),
	BackgroundTransparency = 1,
}, panel)
local statusLabel = label(footer, {
	Size = UDim2.fromScale(1, 1),
	Text = "Bereit",
	TextSize = 12,
	TextColor3 = MUTED,
})

setPanelOpen(true)
showTab("aim")
