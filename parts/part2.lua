-- Tab "Scan"
local ScanTab = Window:Tab({ Title = "Scan", Icon = "scan" })
ScanTab:Section({ Title = "Raycast-Scan" })
ScanTab:Slider({
	Title = "Scan-Reichweite",
	Desc = "Studs",
	Step = 1,
	Value = { Min = 15, Max = 60, Default = CONFIG.ScanRange },
	Callback = function(value)
		CONFIG.ScanRange = tonumber(value) or CONFIG.ScanRange
	end,
})
ScanTab:Slider({
	Title = "Bremsabstand",
	Desc = "Studs – davor bremst der Roller ab",
	Step = 1,
	Value = { Min = 5, Max = 20, Default = CONFIG.BrakeDistance },
	Callback = function(value)
		CONFIG.BrakeDistance = tonumber(value) or CONFIG.BrakeDistance
	end,
})
ScanTab:Slider({
	Title = "Eingeklemmt ab",
	Desc = "Studs – weniger freier Weg überall = zurücksetzen",
	Step = 1,
	Value = { Min = 2, Max = 12, Default = CONFIG.BoxedInDistance },
	Callback = function(value)
		CONFIG.BoxedInDistance = tonumber(value) or CONFIG.BoxedInDistance
	end,
})
ScanTab:Section({ Title = "Rettung" })
ScanTab:Slider({
	Title = "Stuck-Tempo",
	Desc = "Studs pro Sekunde – darunter gilt es als festgefahren",
	Step = 0.5,
	Value = { Min = 1, Max = 8, Default = CONFIG.StuckSpeed },
	Callback = function(value)
		CONFIG.StuckSpeed = tonumber(value) or CONFIG.StuckSpeed
	end,
})
ScanTab:Slider({
	Title = "Stuck-Zeit",
	Desc = "Sekunden ohne Bewegung, bevor zurückgesetzt wird",
	Step = 0.1,
	Value = { Min = 1, Max = 6, Default = CONFIG.StuckTime },
	Callback = function(value)
		CONFIG.StuckTime = tonumber(value) or CONFIG.StuckTime
	end,
})
ScanTab:Slider({
	Title = "Rückwärts-Zeit",
	Desc = "Sekunden",
	Step = 0.1,
	Value = { Min = 0.5, Max = 3, Default = CONFIG.ReverseTime },
	Callback = function(value)
		CONFIG.ReverseTime = tonumber(value) or CONFIG.ReverseTime
	end,
})
ScanTab:Slider({
	Title = "Max. Fehlversuche",
	Desc = "Danach pausiert die Farm",
	Step = 1,
	Value = { Min = 1, Max = 10, Default = CONFIG.MaxUnstickFails },
	Callback = function(value)
		CONFIG.MaxUnstickFails = math.floor((tonumber(value) or CONFIG.MaxUnstickFails) + 0.5)
	end,
})
ScanTab:Section({ Title = "Navigation" })
ScanTab:Toggle({
	Title = "Pathfinding (Map)",
	Desc = "Berechnet den Weg um Gebäude und Wasser",
	Value = true,
	Callback = function(on)
		CONFIG.UsePathfinding = on
		invalidateNavigation()
	end,
})
ScanTab:Section({ Title = "Auto-Mount" })
ScanTab:Toggle({
	Title = "Automatisch aufsteigen",
	Value = true,
	Callback = function(on)
		CONFIG.AutoMount = on
	end,
})
ScanTab:Toggle({
	Title = "Handy → Garage → Spawn klicken",
	Value = true,
	Callback = function(on)
		CONFIG.AutoUiClick = on
	end,
})
ScanTab:Slider({
	Title = "Suchradius Roller",
	Desc = "Studs",
	Step = 5,
	Value = { Min = 30, Max = 400, Default = CONFIG.MountSearchRange },
	Callback = function(value)
		CONFIG.MountSearchRange = tonumber(value) or CONFIG.MountSearchRange
	end,
})

-- Tab "Diagnose"
local DiagTab = Window:Tab({ Title = "Diagnose", Icon = "activity" })
local DiagParagraph = DiagTab:Paragraph({ Title = "Was das Skript sieht", Desc = "Sammle Daten …" })

-- Tab "Info"
local InfoTab = Window:Tab({ Title = "Info", Icon = "info" })
InfoTab:Section({ Title = "Benutzung" })
InfoTab:Paragraph({
	Title = "So geht's",
	Desc = "1. Roller ausfahren (Handy → Garage → Spawn) – das Skript klickt auch selbst.\n2. Auto Farm läuft sofort. Rechts-Shift schaltet es an/aus, K öffnet oder schließt das Fenster.\n3. Im Tab „Routen“ wählst du die Route. Die Linie auf dem Boden zeigt den Weg, die grüne Säule den nächsten Wegpunkt.",
})
InfoTab:Paragraph({
	Title = "Routen, Map & Bremsen",
	Desc = "Die 3 Routen starten dort, wo du gerade mit dem Roller stehst. „Kleine Runde“, „Große Runde“ und „Slalom“ sind feste Ziele; das Pathfinding berechnet zwischen ihnen den Weg um Gebäude und Wasser.\nDer Roller scannt die Fahrbahn in viele Richtungen, weicht Hindernissen aus und bremst rechtzeitig ab (Gas weg, dann S). Ist vorn alles dicht, setzt er zurück.\nDie erste Fahrt einer Vorgabe-Route wird gelernt: Kommt die Runde ohne Fehler durch, speichert das Skript die gefahrene Strecke (ProRidersRoutes.json) und nutzt sie ab dann als Route.\nEigene Route: „Aufzeichnung starten“, selbst fahren, nochmal drücken.",
})
InfoTab:Paragraph({
	Title = "Gut zu wissen",
	Desc = "Der Akku wird nicht geladen – ab und zu selbst zur Garage fahren.\nSteckt der Roller fest: 'Fahrt neu starten' im Farm-Tab drücken.\nLenkt der Roller nicht mit der Kamera: Lenkmodus im Fahrt-Tab auf 'A/D' stellen.\nDer Kontostand wird nur angezeigt, wenn das Spiel einen Wert dafür freigibt.\nSteigt der Charakter nicht auf: Im Tab 'Diagnose' steht, was das Skript gerade sieht.",
})

-- Math helpers -----------------------------------------------------------------

local function dirFromYaw(yaw)
	return Vector3.new(math.sin(yaw), 0, math.cos(yaw))
end

local function yawFromDir(dir)
	return math.atan2(dir.X, dir.Z)
end

local function wrapAngle(angle)
	return (angle + math.pi) % (2 * math.pi) - math.pi
end

local function signOf(value)
	if value > 0 then
		return 1
	elseif value < 0 then
		return -1
	end
	return 0
end

-- Input helpers ----------------------------------------------------------------

local function rawKeyEvent(keyCode, down)
	if VIM then
		local ok = pcall(function()
			VIM:SendKeyEvent(down, keyCode, false, game)
		end)
		if ok then
			return true
		end
	end
	if type(keypress) == "function" and type(keyrelease) == "function" then
		local keyName = string.lower(keyCode.Name)
		local ok = pcall(function()
			if down then
				keypress(keyName)
			else
				keyrelease(keyName)
			end
		end)
		return ok
	end
	return false
end

local function setKey(keyCode, down)
	if heldKeys[keyCode] == down then
		return
	end
	heldKeys[keyCode] = down
	rawKeyEvent(keyCode, down)
end

local function pressKey(keyCode, holdSeconds)
	rawKeyEvent(keyCode, true)
	task.delay(holdSeconds, function()
		rawKeyEvent(keyCode, false)
	end)
end

local activeSeat = nil
local driveThrottle = 0
local driveSteer = 0

-- VehicleSeat fallback: direct throttle/steer works even when key simulation does not.
local function writeSeatDrive(seat, throttle, steer)
	if seat == nil or not CONFIG.DirectSeatDrive then
		return false
	end
	if not seat:IsA("VehicleSeat") then
		return false
	end
	local ok = pcall(function()
		seat.Throttle = throttle
		seat.Steer = steer
		seat.ThrottleFloat = throttle
		seat.SteerFloat = steer
	end)
	return ok
end

local function releaseMovementKeys()
	setKey(CONFIG.ThrottleKey, false)
	setKey(CONFIG.BrakeKey, false)
	setKey(CONFIG.LeftKey, false)
	setKey(CONFIG.RightKey, false)
	driveThrottle = 0
	driveSteer = 0
	if activeSeat then
		writeSeatDrive(activeSeat, 0, 0)
	end
end

-- Ride detection ---------------------------------------------------------------

local function getRide()
	local character = localPlayer.Character
	if not character then
		return nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not humanoid:IsA("Humanoid") or not root or not root:IsA("BasePart") then
		return nil
	end
	if humanoid.Health <= 0 then
		return nil
	end

	local seat = humanoid.SeatPart
	if seat and seat:IsA("BasePart") then
		return { character = character, humanoid = humanoid, root = root, seat = seat }
	end
	if humanoid.Sit then
		return { character = character, humanoid = humanoid, root = root, seat = root }
	end

	-- Fallback for scooters that weld the rider on without a real seat.
	for _, part in ipairs(root:GetConnectedParts(true)) do
		if not part:IsDescendantOf(character) then
			return { character = character, humanoid = humanoid, root = root, seat = part }
		end
	end

	return nil
end

local function readMotion(ride)
	local velocity = ride.root.AssemblyLinearVelocity
	local flatVelocity = Vector3.new(velocity.X, 0, velocity.Z)
	local speed = flatVelocity.Magnitude
	if speed > 3 then
		return speed, yawFromDir(flatVelocity)
	end

	local facing = ride.seat.CFrame.LookVector
	local flatFacing = Vector3.new(facing.X, 0, facing.Z)
	if flatFacing.Magnitude < 0.01 then
		local rootFacing = ride.root.CFrame.LookVector
		flatFacing = Vector3.new(rootFacing.X, 0, rootFacing.Z)
	end
	if flatFacing.Magnitude < 0.01 then
		return speed, 0
	end
	return speed, yawFromDir(flatFacing)
end

-- Obstacle scan ----------------------------------------------------------------

local scanParams = RaycastParams.new()
scanParams.FilterType = Enum.RaycastFilterType.Exclude
scanParams.IgnoreWater = false

local scanFilter = {}

local function buildScanFilter(ride)
	table.clear(scanFilter)
	table.insert(scanFilter, ride.character)
	if ride.seat then
		local model = ride.seat:FindFirstAncestorOfClass("Model")
		if model and model ~= ride.character then
			table.insert(scanFilter, model)
		else
			table.insert(scanFilter, ride.seat)
		end
		local count = 0
		for _, part in ipairs(ride.seat:GetConnectedParts(true)) do
			count += 1
			if count > 60 then
				break
			end
			if not part:IsDescendantOf(ride.character) then
				table.insert(scanFilter, part)
			end
		end
	end
	scanParams.FilterDescendantsInstances = scanFilter
end

-- The corridor scan probes many directions at two heights and also checks that
-- the ground continues (no water, no drops). This is the local "eyes" of the scooter.
local SCAN_OFFSETS = { 0, 16, -16, 34, -34, 55, -55, 80, -80, 110, -110, 180 }
local GROUND_PROBES = { 10, 20 }
local SCAN_LOW_LIFT = -1.0 -- on HumanoidRootPart height: about the lower body of the scooter
local SCAN_HIGH_LIFT = 1.6 -- about the rider's head
local GROUND_PROBE_LIFT = 4.5
local GROUND_PROBE_DOWN = 12

local function flatDistance(a, b)
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

local function rayDistance(origin, yaw, range)
	local direction = dirFromYaw(yaw) * range
	local hit = workspace:Raycast(origin, direction, scanParams)
	if hit then
		return hit.Distance
	end
	return range
end

local function corridorClear(origin, yaw, range)
	local rangeHere = range or CONFIG.ScanRange
	local lowOrigin = origin + Vector3.new(0, SCAN_LOW_LIFT, 0)
	local highOrigin = origin + Vector3.new(0, SCAN_HIGH_LIFT, 0)
	local clear = math.min(rayDistance(lowOrigin, yaw, rangeHere), rayDistance(highOrigin, yaw, rangeHere))
	if clear <= 10 then
		return clear
	end
	local direction = dirFromYaw(yaw)
	for _, dist in ipairs(GROUND_PROBES) do
		if dist < clear then
			local probePos = origin + direction * dist + Vector3.new(0, GROUND_PROBE_LIFT, 0)
			local hit = workspace:Raycast(probePos, Vector3.new(0, -GROUND_PROBE_DOWN, 0), scanParams)
			if not hit or hit.Material == Enum.Material.Water then
				return dist - 2
			end
		end
	end
	return clear
end

-- Scores every candidate direction around seekYaw: far free road is good, big
-- turns cost points, and keeping the last side keeps the scooter from flipping
-- left/right in front of one obstacle.
local function scanCorridors(origin, seekYaw, stopped)
	local penalty = CONFIG.AnglePenalty
	if stopped then
		penalty *= 0.45 -- allow a U-turn when standing in front of a wall
	end
	local bestYaw = seekYaw
	local bestClear = -1
	local bestOffset = 0
	local bestScore = -math.huge
	for _, offset in ipairs(SCAN_OFFSETS) do
		local yaw = wrapAngle(seekYaw + math.rad(offset))
		local clear = corridorClear(origin, yaw, CONFIG.ScanRange)
		local score = clear - math.abs(offset) * penalty
		if offset == lastChosenOffset then
			score += CONFIG.Stickiness
		end
		if lastTurnSign ~= 0 and offset ~= 0 and offset * lastTurnSign > 0 then
			score += 1.5
		end
		if score > bestScore then
			bestScore = score
			bestOffset = offset
			bestYaw = yaw
			bestClear = clear
		end
	end
	return bestYaw, bestClear, bestOffset
end

-- Auto mount: seats, prompts, phone UI ----------------------------------------

local cachedSeats = {}
local cachedPrompts = {}
local cachedScooters = {}
local mountCacheAt = 0
local lastPromptAt = 0
local lastSeatAt = 0
local lastUseKeyAt = 0
local lastUiActionAt = 0
local lastWalkAt = 0
local lastJumpAt = 0
local lastClickAt = 0
local lastProgressAt = 0
local lastWalkPos = nil
local mountNote = "–"

local SCOOTER_WORDS = { "scooter", "roller", "kukirin", "escooter", "e-scooter", "moped", "e-bike", "ebike" }
local RIDE_PROMPT_WORDS = {
	"ride", "drive", "mount", "scooter", "roller", "fahren", "losfahren", "einsteig", "aufsteig",
	"aufsitzen", "besteig", "equip", "use ", "benutz", "interact", "start", "take", "nehmen", "abholen",
}
local BLOCK_PROMPT_WORDS = {
	"charge", "laden", "lade", "charger", "akku", "battery", "buy", "kauf", "sell", "verkauf", "tune",
	"custom", "anpass", "paint", "farbe", "led", "sticker", "garage", "store", "shop", "bank", "atm",
	"job", "deliver", "liefer", "race", "renn", "heist", "safe", "tresor", "door", "tür", "elevator",
	"aufzug", "talk", "reden", "dialog", "mission", "quest", "crate", "box", "kiste", "claim", "reward",
	"belohn", "sleep", "schlaf", "bench", "stuhl",
}

local function promptPosition(prompt)
	local parent = prompt.Parent
	if not parent then
		return nil
	end
	if parent:IsA("BasePart") then
		return parent.Position
	end
	if parent:IsA("Attachment") then
		local ancestor = parent.Parent
		if ancestor and ancestor:IsA("BasePart") then
			return ancestor.Position
		end
		return nil
	end
	if parent:IsA("Model") then
		local part = parent:FindFirstChildWhichIsA("BasePart")
		if part then
			return part.Position
		end
	end
	return nil
end

local function matchesAny(text, patterns)
	for _, pattern in ipairs(patterns) do
		if string.find(text, pattern, 1, true) then
			return true
		end
	end
	return false
end

local function isButtonVisible(button)
	if button.AbsoluteSize.X <= 0 or button.AbsoluteSize.Y <= 0 then
		return false
	end
	local node = button
	while node and node ~= game do
		if node:IsA("LayerCollector") then
			if not node.Enabled then
				return false
			end
		elseif node:IsA("GuiObject") then
			if not node.Visible then
				return false
			end
		end
		node = node.Parent
	end
	return true
end

local function buttonSearchText(button)
	local pieces = { string.lower(button.Name) }
	if button:IsA("TextButton") then
		table.insert(pieces, string.lower(button.Text))
	end
	for _, descendant in ipairs(button:GetDescendants()) do
		if descendant:IsA("TextLabel") then
			table.insert(pieces, string.lower(descendant.Text))
		end
	end
	return table.concat(pieces, " ")
end

local function isOwnInterface(instance)
	local node = instance
	while node and node ~= game do
		if node:IsA("ScreenGui") then
			if ownGuis[node] then
				return true
			end
			local lowerName = string.lower(node.Name)
			if
				string.find(lowerName, "windui", 1, true)
				or string.find(lowerName, "velvet", 1, true)
				or string.find(lowerName, "rayfield", 1, true)
			then
				return true
			end
		end
		node = node.Parent
	end
	return false
end

local function findButton(patterns)
	local roots = {}
	local playerGui = localPlayer:FindFirstChild("PlayerGui")
	if playerGui then
		table.insert(roots, playerGui)
	end
	if guiParent and guiParent ~= playerGui then
		table.insert(roots, guiParent)
	end
	for _, root in ipairs(roots) do
		local ok, descendants = pcall(function()
			return root:GetDescendants()
		end)
		if ok then
			for _, descendant in ipairs(descendants) do
				if
					descendant:IsA("GuiButton")
					and not isOwnInterface(descendant)
					and isButtonVisible(descendant)
					and matchesAny(buttonSearchText(descendant), patterns)
				then
					return descendant
				end
			end
		end
	end
	return nil
end

local function fireSignalConnections(signal)
	local getconnections = executorEnv.getconnections
	if type(getconnections) ~= "function" then
		return false
	end
	local fired = false
	pcall(function()
		local connections = getconnections(signal)
		if type(connections) == "table" then
			for _, connection in ipairs(connections) do
				if type(connection) == "table" and type(connection.Fire) == "function" then
					connection:Fire()
					fired = true
				elseif type(connection) == "function" then
					connection()
					fired = true
				end
			end
		end
	end)
	return fired
end

local function clickButton(button)
	if type(executorEnv.getconnections) == "function" then
		if fireSignalConnections(button.Activated) or fireSignalConnections(button.MouseButton1Click) then
			return
		end
	elseif type(firesignal) == "function" then
		pcall(firesignal, button.Activated)
		pcall(firesignal, button.MouseButton1Click)
		return
	end
	if VIM then
		local pos = button.AbsolutePosition + button.AbsoluteSize * 0.5
		local x = math.floor(pos.X)
		local y = math.floor(pos.Y)
		pcall(function()
			VIM:SendMouseMoveEvent(x, y, game)
			VIM:SendMouseButtonEvent(x, y, 0, true, game, 1)
			VIM:SendMouseButtonEvent(x, y, 0, false, game, 1)
		end)
	end
end

