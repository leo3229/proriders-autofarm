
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
	Title = "Routen & Linie",
	Desc = "Die 3 Routen starten dort, wo du gerade mit dem Roller stehst. „Kleine Runde“ fährt einen kleinen Kreis, „Große Runde“ einen weiten Bogen, „Slalom“ fährt Zickzack und kommt zurück.\nEigene Route: „Aufzeichnung starten“ drücken, selbst mit dem Roller fahren, nochmal drücken. Die Punkte werden gespeichert (ProRidersRoutes.json) und beim nächsten Mal wieder geladen.\nBlockierte Wegpunkte werden nach dem Zeitlimit übersprungen.",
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

local SCAN_OFFSETS = { 15, -15, 30, -30, 45, -45, 60, -60, 75, -75, 90, -90 }
local ESCAPE_OFFSETS = { 35, -35, 60, -60, 90, -90, 120, -120, 150, -150, 180 }

local function clearance(origin, yaw)
	local direction = dirFromYaw(yaw) * CONFIG.ScanRange
	local hit = workspace:Raycast(origin, direction, scanParams)
	if hit then
		return hit.Distance
	end
	return CONFIG.ScanRange
end

local function pickEscapeYaw(ride, baseYaw)
	local origin = ride.root.Position + Vector3.new(0, CONFIG.ScanLift, 0)
	local bestYaw = wrapAngle(baseYaw + math.pi)
	local bestScore = -math.huge
	for _, offset in ipairs(ESCAPE_OFFSETS) do
		local candidateYaw = wrapAngle(baseYaw + math.rad(offset))
		local clear = clearance(origin, candidateYaw)
		local score = clear - math.abs(offset) * CONFIG.AnglePenalty
		if lastTurnSign ~= 0 and offset * lastTurnSign < 0 then
			score += 1.5 -- after backing up, try the other side first
		end
		if score > bestScore then
			bestScore = score
			bestYaw = candidateYaw
		end
	end
	return bestYaw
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

local function tryUiFlow(now)
	if not CONFIG.AutoUiClick then
		return
	end
	if now - lastUiActionAt < 1.0 then
		return
	end

	local spawnButton = findButton({ "spawn", "ausfahren", "losfahren", "scooter rufen", "roller rufen", "call scooter", "call vehicle" })
	if spawnButton then
		lastUiActionAt = now
		clickButton(spawnButton)
		return
	end

	local garageButton = findButton({ "garage" })
	if garageButton then
		lastUiActionAt = now
		clickButton(garageButton)
		return
	end

	local phoneButton = findButton({ "phone", "handy", "telefon", "smartphone", "mobile", "cellphone" })
	if phoneButton then
		lastUiActionAt = now
		clickButton(phoneButton)
	end
end

local function promptText(prompt)
	local pieces = {
		tostring(prompt.ActionText or ""),
		tostring(prompt.ObjectText or ""),
		tostring(prompt.Parent and prompt.Parent.Name or ""),
	}
	local model = prompt:FindFirstAncestorOfClass("Model")
	if model then
		table.insert(pieces, model.Name)
	end
	return string.lower(table.concat(pieces, " "))
end

local function modelMatches(a, b)
	if not a or not b then
		return false
	end
	if a == b then
		return true
	end
	local ok, related = pcall(function()
		return a:IsAncestorOf(b) or b:IsAncestorOf(a)
	end)
	return ok and related
end

local function refreshMountCache(now)
	if now - mountCacheAt < CONFIG.MountCacheSeconds then
		return
	end
	mountCacheAt = now
	table.clear(cachedSeats)
	table.clear(cachedPrompts)
	table.clear(cachedScooters)

	local character = localPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	local origin = root.Position
	local range = CONFIG.MountSearchRange

	local ok, descendants = pcall(function()
		return workspace:GetDescendants()
	end)
	if not ok then
		return
	end

	for _, instance in ipairs(descendants) do
		local class = instance.ClassName
		if class == "VehicleSeat" or class == "Seat" then
			local dist = (instance.Position - origin).Magnitude
			if dist <= range then
				table.insert(cachedSeats, {
					instance = instance,
					pos = instance.Position,
					dist = dist,
					model = instance:FindFirstAncestorOfClass("Model"),
				})
			end
		elseif class == "ProximityPrompt" then
			local pos = promptPosition(instance)
			if pos then
				local dist = (pos - origin).Magnitude
				if dist <= range then
					table.insert(cachedPrompts, {
						prompt = instance,
						pos = pos,
						dist = dist,
						text = promptText(instance),
						model = instance:FindFirstAncestorOfClass("Model"),
					})
				end
			end
		elseif class == "Model" then
			if matchesAny(string.lower(instance.Name), SCOOTER_WORDS) then
				local part = instance.PrimaryPart
				if not part then
					for _, child in ipairs(instance:GetChildren()) do
						if child:IsA("BasePart") then
							part = child
							break
						end
					end
				end
				if not part then
					part = instance:FindFirstChildWhichIsA("BasePart", true)
				end
				if part then
					local dist = (part.Position - origin).Magnitude
					if dist <= range then
						table.insert(cachedScooters, {
							model = instance,
							part = part,
							pos = part.Position,
							dist = dist,
						})
					end
				end
			end
		end
	end
end

local function pickMountTarget(origin)
	local targets = {}

	local function findByKey(key)
		for _, target in ipairs(targets) do
			if target.key == key then
				return target
			end
		end
		return nil
	end

	-- 1) Seats are the most reliable way to mount.
	for _, entry in ipairs(cachedSeats) do
		local key = entry.model or entry.instance
		local target = findByKey(key)
		if not target then
			target = { key = key, model = entry.model, pos = entry.pos, dist = entry.dist }
			table.insert(targets, target)
		end
		if target.seat == nil or entry.dist < target.dist then
			target.seat = entry.instance
			target.pos = entry.pos
			target.dist = entry.dist
		end
	end

	-- 2) Scooter models: walk to them, click them and press E even without a seat class.
	for _, entry in ipairs(cachedScooters) do
		local target = findByKey(entry.model)
		if not target then
			target = { key = entry.model, model = entry.model, pos = entry.pos, dist = entry.dist, part = entry.part }
			table.insert(targets, target)
		end
		if not target.part then
			target.part = entry.part
		end
		if not target.seat and not target.prompt and entry.dist < target.dist then
			target.pos = entry.pos
			target.dist = entry.dist
		end
	end
