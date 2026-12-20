--[[
	ProRiders Auto Farm v6 — Auto Ride mit 3 Routen, Pathfinding, Bremsen, Routen-Linie und WindUI

	Benutzung:
	  1. ProRiders in Roblox beitreten und warten, bis du in der Stadt bist.
	  2. Skript im Executor einfügen und ausführen (HTTP-Anfragen müssen erlaubt sein,
	     das Skript lädt WindUI von GitHub).
	  3. Roller einmal ausfahren (Handy → Garage → Spawn). Das Skript versucht auch
	     selbst, durch die Handy-Buttons zu klicken, und läuft zu freien VehicleSeats
	     bzw. drückt Aufsteigen-Prompts, solange du zu Fuß bist.
	  4. Auto Farm ist sofort an. Rechts-Shift schaltet es an/aus, K öffnet/schließt das Fenster.
	  5. Im Tab „Routen“ wählst du eine von 3 Routen, siehst die Linie auf dem Boden
	     und kannst mit „Aufzeichnung starten“ eine eigene Route fahren.

	Was es macht:
	  - kennt die Map: PathfindingService berechnet zwischen den Wegpunkten den Weg
	    um Gebäude, Wände und Wasser (Agent-Radius 3, kein Springen)
	  - zeichnet die Route als leuchtende Linie und markiert den nächsten Wegpunkt
	  - scannt die Fahrbahn in 12 Richtungen (zwei Höhen + Bodenprobe auf Wasser/Löcher)
	    und wählt die Richtung mit dem meisten freien Weg in Zielrichtung
	  - bremst rechtzeitig: Gas weg, dann S; bei Hindernis direkt voraus stoppt der Roller
	    und setzt zurück statt weiterzufahren
	  - lernt die Map: eine Vorgabe-Route, die fehlerfrei durchgefahren wird, speichert
	    das Skript als gelernte Strecke und nutzt sie danach als Route
	  - testet, ob der Roller der Kamera folgt; sonst lenkt es mit A/D
	  - setzt kurz zurück, wenn es feststeckt, überspringt blockierte Wegpunkte und sucht einen freien Weg
	  - zeigt Status, Lenkmodus, Tempo und einen Kontostand, falls das Spiel einen Wert anzeigt

	Nicht enthalten: Akku laden, Lieferaufträge, Tricks.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")
local PathfindingService = game:GetService("PathfindingService")

local localPlayer = Players.LocalPlayer

local CONFIG = {
	-- keys
	ToggleKey = Enum.KeyCode.RightShift,
	ThrottleKey = Enum.KeyCode.W,
	BrakeKey = Enum.KeyCode.S,
	LeftKey = Enum.KeyCode.A,
	RightKey = Enum.KeyCode.D,

	-- steering
	TurnSpeed = 100, -- degrees per second the steering heading changes
	CameraTurnSpeed = 140, -- degrees per second the camera follows
	KeySteerDeadzone = 8, -- degrees of heading error before A/D is pressed
	ProbeWindow = 1.2, -- seconds per steering test window
	ProbeCamTurn = 10, -- camera degrees needed in a window to judge steering
	ProbeQuietLimit = 2, -- quiet windows before switching to A/D steering

	-- corridor scan and braking
	ScanInterval = 0.15, -- seconds between scans
	ScanRange = 42, -- studs
	BoxedInDistance = 5, -- reverses when no direction is clear for at least this distance
	AnglePenalty = 0.12, -- score cost per degree of turn
	Stickiness = 3, -- score bonus for keeping the last chosen direction
	BrakeDistance = 8, -- studs in front of an obstacle where braking starts
	BrakeSpeedFactor = 0.5, -- extra braking distance per stud per second of speed
	SlowExtra = 12, -- studs added to the braking distance where the throttle is released
	SlowSpeed = 14, -- above this speed (stud/s) the scooter coasts in the slow zone

	-- stuck recovery
	StuckSpeed = 3, -- studs per second
	StuckTime = 2.4, -- seconds without movement before reversing
	ReverseTime = 1.3, -- seconds of brake/reverse
	MaxUnstickFails = 4, -- pauses the farm after this many reverses in a row

	-- routes
	WaypointRadius = 14, -- studs; a waypoint counts as reached inside this distance
	WaypointTimeout = 12, -- seconds without getting closer before skipping a waypoint
	RecordSpacing = 12, -- studs between two recorded route points

	-- map / pathfinding
	UsePathfinding = true, -- compute paths around buildings with PathfindingService
	PathWaypointRadius = 6, -- studs; a path point counts as reached inside this distance
	PathWaypointTimeout = 3.5, -- seconds without reaching a path point before skipping it
	PathSpacing = 6, -- studs between path points
	PathAgentRadius = 3, -- studs; room the pathfinder leaves to walls
	PathAgentHeight = 5, -- studs

	-- camera
	CameraDistance = 13, -- studs behind the rider
	CameraHeight = 5.5, -- studs above the rider
	CameraPitch = -8, -- degrees, negative looks down

	-- mounting and UI
	AutoMount = true, -- walk to seats and press ride prompts while on foot
	AutoUiClick = true, -- try phone -> garage -> spawn through visible UI buttons
	DirectSeatDrive = true, -- drive VehicleSeats directly (works when key simulation does not)
	MountCacheSeconds = 3, -- seconds between seat/prompt scans
	MountSearchRange = 250, -- studs
}

-- Executor environment ---------------------------------------------------------

local executorEnv = _G
do
	local ok, env = pcall(getfenv, 1)
	if ok and type(env) == "table" then
		executorEnv = env
	end
end
if type(executorEnv.getgenv) == "function" then
	local ok, shared = pcall(executorEnv.getgenv)
	if ok and type(shared) == "table" then
		executorEnv = shared
	end
end

local gethui = executorEnv.gethui
local firesignal = executorEnv.firesignal
local keypress = executorEnv.keypress
local keyrelease = executorEnv.keyrelease
local writefileFn = executorEnv.writefile
local readfileFn = executorEnv.readfile
local isfileFn = executorEnv.isfile

local VIM = nil
do
	local ok, service = pcall(function()
		return game:GetService("VirtualInputManager")
	end)
	if ok then
		VIM = service
	end
end

-- Stop a previous run of this script so two farms do not fight each other.
if type(executorEnv.ProRidersAutoFarmStop) == "function" then
	pcall(executorEnv.ProRidersAutoFarmStop)
end

-- State ------------------------------------------------------------------------

local farmOn = true
local canInput = VIM ~= nil or (type(keypress) == "function" and type(keyrelease) == "function")

local heldKeys = {}

local rideSession = false
local pausedStuck = false
local steerMode = "unknown" -- "unknown" | "camera" | "keys"
local steerOverride = "auto" -- "auto" | "camera" | "keys"
local desiredYaw = 0
local camYaw = 0
local lastTurnSign = 0
local stuckTimer = 0
local reverseUntil = 0
local unstickCount = 0
local skipStreak = 0
local boxedStreak = 0
local goodMovingTime = 0
local lastScanAt = 0
local lastChosenYaw = 0
local lastChosenOffset = 0

local probe = {
	active = false,
	startTime = 0,
	camStart = 0,
	travelStart = 0,
	quietWindows = 0,
}

-- Routes: the three built-in presets. Offsets are { forward, right } in studs,
-- relative to the rider when the route starts. They are snapped to the ground
-- when the route starts.
local PRESET_ROUTES = {
	{
		name = "Route 1 · Kleine Runde",
		offsets = {
			{ 40, 0 },
			{ 40, 32 },
			{ 8, 36 },
			{ -28, 36 },
			{ -34, 8 },
			{ -8, -18 },
		},
	},
	{
		name = "Route 2 · Große Runde",
		offsets = {
			{ 100, 0 },
			{ 81, 59 },
			{ 31, 95 },
			{ -31, 95 },
			{ -81, 59 },
			{ -100, 0 },
			{ -81, -59 },
			{ -31, -95 },
			{ 31, -95 },
			{ 81, -59 },
		},
	},
	{
		name = "Route 3 · Slalom",
		offsets = {
			{ 30, -18 },
			{ 55, 18 },
			{ 80, -18 },
			{ 105, 18 },
			{ 132, 0 },
			{ 150, 34 },
			{ 140, 64 },
			{ 100, 78 },
			{ 55, 80 },
			{ 15, 62 },
			{ -14, 30 },
		},
	},
}

-- Route state used by the UI switches (the rest follows in the routes section).
local routeFollow = true
local showRouteLine = true
local lineDirty = true

-- UI (WindUI) ------------------------------------------------------------------

local guiParent = localPlayer:WaitForChild("PlayerGui")
if type(gethui) == "function" then
	local ok, container = pcall(gethui)
	if ok and typeof(container) == "Instance" then
		guiParent = container
	end
end

local statusText = "Bereit"
local statusKind = "info"
local modeText = "Lenkung: –"
local moneyValue = nil
local moneyText = "–"
local lastMoneyRefresh = 0
local scriptStopped = false
local ownGuis = {}

-- Forward declarations: the UI callbacks below call these, they are filled in later.
local applyFarmState
local restartRide
local toggleFarm
local stopScript
local notify
local selectRoute
local toggleRecording
local clearActiveRoute
local invalidateNavigation
local rebuildRouteLine

local function setStatus(text, kind)
	statusText = text
	statusKind = kind or "info"
end

local function setMode(text)
	modeText = text
end

-- Remember which ScreenGuis existed before WindUI, so the auto-clicker never
-- presses buttons of our own window.
local existingGuis = {}
for _, container in ipairs({ guiParent, localPlayer:FindFirstChild("PlayerGui") }) do
	if container then
		for _, child in ipairs(container:GetChildren()) do
			existingGuis[child] = true
		end
	end
end

-- WindUI von GitHub laden (Release zuerst, dann der Build aus dem Repository).
local function loadWindUi()
	local urls = {
		"https://github.com/Footagesus/WindUI/releases/latest/download/main.lua",
		"https://raw.githubusercontent.com/Footagesus/WindUI/main/dist/main.lua",
	}
	local lastError = nil
	for _, url in ipairs(urls) do
		local ok, result = pcall(function()
			local source = game:HttpGet(url, true)
			if type(source) ~= "string" or source == "" then
				error("leere Antwort von " .. url)
			end
			local chunk, compileError = loadstring(source)
			if not chunk then
				error("Syntaxfehler: " .. tostring(compileError))
			end
			return chunk()
		end)
		if ok and type(result) == "table" then
			return result
		end
		lastError = result
	end
	return nil, lastError
end

local windOk, WindUI, windError = pcall(loadWindUi)
if not windOk or type(WindUI) ~= "table" then
	warn("ProRiders Auto Farm: WindUI konnte nicht geladen werden: " .. tostring(if windOk then windError else WindUI))
	return
end

local windowOk, Window = pcall(function()
	return WindUI:CreateWindow({
		Title = "ProRiders Auto Farm",
		Icon = "wind",
		Folder = "ProRidersAutoFarm",
		Theme = "Dark",
		Size = UDim2.fromOffset(640, 460),
		HideSearchBar = true,
		OpenButton = {
			Title = "ProRiders Auto Farm",
			Enabled = true,
			Draggable = true,
			OnlyMobile = false,
		},
	})
end)
if not windowOk or type(Window) ~= "table" then
	warn("ProRiders Auto Farm: WindUI-Fenster konnte nicht erstellt werden: " .. tostring(Window))
	return
end
pcall(function()
	Window:SetToggleKey(Enum.KeyCode.K)
end)

for _, container in ipairs({ guiParent, localPlayer:FindFirstChild("PlayerGui") }) do
	if container then
		for _, child in ipairs(container:GetChildren()) do
			if child:IsA("ScreenGui") and not existingGuis[child] then
				ownGuis[child] = true
			end
		end
	end
end

notify = function(title, content)
	pcall(function()
		WindUI:Notify({ Title = title, Content = content, Icon = "bell", Duration = 4 })
	end)
end

-- Tab "Farm"
local FarmTab = Window:Tab({ Title = "Farm", Icon = "play" })
local StatusParagraph = FarmTab:Paragraph({ Title = "Status", Desc = "Starte …" })
local DriveParagraph = FarmTab:Paragraph({ Title = "Fahrt", Desc = "Lenkung: –   Konto: –" })
FarmTab:Section({ Title = "Steuerung" })
local FarmToggle = FarmTab:Toggle({
	Title = "Auto Farm (Rechts-Shift)",
	Desc = "Rechts-Shift schaltet ebenfalls an/aus",
	Value = true,
	Callback = function(on)
		applyFarmState(on)
	end,
})
FarmTab:Button({
	Title = "Fahrt neu starten",
	Desc = "Nach Festfahren",
	Icon = "rotate-ccw",
	Callback = function()
		restartRide()
	end,
})
FarmTab:Button({
	Title = "Skript beenden",
	Desc = "UI schließen und Auto Farm stoppen",
	Icon = "power",
	Color = Color3.fromHex("#ff4830"),
	Callback = function()
		stopScript()
	end,
})

-- Tab "Routen"
local ROUTE_NAMES = { PRESET_ROUTES[1].name, PRESET_ROUTES[2].name, PRESET_ROUTES[3].name }
local RouteTab = Window:Tab({ Title = "Routen", Icon = "map" })
RouteTab:Section({ Title = "Route wählen" })
RouteTab:Dropdown({
	Title = "Aktive Route",
	Desc = "Die Route startet dort, wo du gerade mit dem Roller stehst",
	Values = ROUTE_NAMES,
	Value = 1,
	Callback = function(choice)
		selectRoute(choice)
	end,
})
RouteTab:Toggle({
	Title = "Route abfahren",
	Desc = "Aus = frei fahren ohne Wegpunkte",
	Value = true,
	Callback = function(on)
		routeFollow = on
		if not on then
			boxedStreak = 0
			skipStreak = 0
		end
	end,
})
RouteTab:Toggle({
	Title = "Linie anzeigen",
	Desc = "Linie auf dem Boden + grüne Säule am nächsten Wegpunkt",
	Value = true,
	Callback = function(on)
		showRouteLine = on
		lineDirty = true
	end,
})
RouteTab:Slider({
	Title = "Wegpunkt-Radius",
	Desc = "Studs – ab hier zählt ein Wegpunkt als erreicht",
	Step = 1,
	Value = { Min = 6, Max = 30, Default = CONFIG.WaypointRadius },
	Callback = function(value)
		CONFIG.WaypointRadius = tonumber(value) or CONFIG.WaypointRadius
	end,
})
RouteTab:Slider({
	Title = "Zeitlimit pro Wegpunkt",
	Desc = "Sekunden ohne Fortschritt, dann wird der Wegpunkt übersprungen",
	Step = 1,
	Value = { Min = 5, Max = 30, Default = CONFIG.WaypointTimeout },
	Callback = function(value)
		CONFIG.WaypointTimeout = math.max(3, tonumber(value) or CONFIG.WaypointTimeout)
	end,
})
RouteTab:Section({ Title = "Eigene Route aufzeichnen" })
local RecordButton = RouteTab:Button({
	Title = "Aufzeichnung starten",
	Desc = "Du fährst selbst – das Skript merkt sich die Punkte",
	Icon = "circle-dot",
	Callback = function()
		toggleRecording()
	end,
})
RouteTab:Slider({
	Title = "Punkt-Abstand",
	Desc = "Studs zwischen zwei aufgezeichneten Punkten",
	Step = 1,
	Value = { Min = 6, Max = 40, Default = CONFIG.RecordSpacing },
	Callback = function(value)
		CONFIG.RecordSpacing = math.max(4, tonumber(value) or CONFIG.RecordSpacing)
	end,
})
RouteTab:Button({
	Title = "Route löschen",
	Desc = "Zurück zur Vorgabe der aktiven Route",
	Icon = "trash",
	Color = Color3.fromHex("#ff4830"),
	Callback = function()
		clearActiveRoute()
	end,
})
local RouteInfo = RouteTab:Paragraph({ Title = "Routen-Status", Desc = ROUTE_NAMES[1] })

-- Tab "Fahrt"
local DriveTab = Window:Tab({ Title = "Fahrt", Icon = "navigation" })
DriveTab:Section({ Title = "Lenkung" })
DriveTab:Dropdown({
	Title = "Lenkmodus",
	Desc = "Auto testet, ob der Roller der Kamera oder A/D folgt",
	Values = { "Auto (testen)", "Kamera", "A/D" },
	Value = 1,
	Callback = function(choice)
		if choice == "Kamera" then
			steerOverride = "camera"
		elseif choice == "A/D" then
			steerOverride = "keys"
		else
			steerOverride = "auto"
		end
		probe.active = false
		if rideSession then
			steerMode = if steerOverride == "auto" then "unknown" else steerOverride
		end
	end,
})
DriveTab:Slider({
	Title = "Lenkgeschwindigkeit",
	Desc = "Grad pro Sekunde",
	Step = 5,
	Value = { Min = 30, Max = 240, Default = CONFIG.TurnSpeed },
	Callback = function(value)
		CONFIG.TurnSpeed = tonumber(value) or CONFIG.TurnSpeed
	end,
})
DriveTab:Slider({
	Title = "Kamera-Drehgeschwindigkeit",
	Desc = "Grad pro Sekunde",
	Step = 10,
	Value = { Min = 40, Max = 320, Default = CONFIG.CameraTurnSpeed },
	Callback = function(value)
		CONFIG.CameraTurnSpeed = tonumber(value) or CONFIG.CameraTurnSpeed
	end,
})
DriveTab:Slider({
	Title = "A/D-Totzone",
	Desc = "Grad Abweichung, bevor A/D gedrückt wird",
	Step = 1,
	Value = { Min = 2, Max = 25, Default = CONFIG.KeySteerDeadzone },
	Callback = function(value)
		CONFIG.KeySteerDeadzone = tonumber(value) or CONFIG.KeySteerDeadzone
	end,
})
DriveTab:Section({ Title = "Kamera" })
DriveTab:Slider({
	Title = "Kamera-Abstand",
	Desc = "Studs hinter dem Roller",
	Step = 1,
	Value = { Min = 6, Max = 25, Default = CONFIG.CameraDistance },
	Callback = function(value)
		CONFIG.CameraDistance = tonumber(value) or CONFIG.CameraDistance
	end,
})
DriveTab:Slider({
	Title = "Kamera-Höhe",
	Desc = "Studs über dem Roller",
	Step = 0.5,
	Value = { Min = 0, Max = 12, Default = CONFIG.CameraHeight },
	Callback = function(value)
		CONFIG.CameraHeight = tonumber(value) or CONFIG.CameraHeight
	end,
})
DriveTab:Slider({
	Title = "Kamera-Neigung",
	Desc = "Grad – negativ schaut nach unten",
	Step = 1,
	Value = { Min = -30, Max = 15, Default = CONFIG.CameraPitch },
	Callback = function(value)
		CONFIG.CameraPitch = tonumber(value) or CONFIG.CameraPitch
	end,
})

