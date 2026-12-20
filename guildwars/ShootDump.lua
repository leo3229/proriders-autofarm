-- ============================================================================
--  ASTRO HUB · GW-SHOOT-DUMP v1 · GUILD WARS (Place 85144937817055)
--  Faengt die Schuss-Remotes ab (TirArme, EffetsDeTir, ToucheArme, ...) und
--  schreibt jeden Aufruf mit Argumenten + Ziel-Kontext in die Datei
--  "AstroGW_ShootDump.txt" im Executor-Workspace (Delta: Workspace-Tab).
--
--  Ablauf: Waffe ausruesten (M4/AK/MP5), raus aus der Safe-Zone, 5-10 Mal
--  schiessen, nachladen, Waffe wechseln -> Datei hierher schicken.
--  Liest nur mit und aendert nichts am Spiel.
-- ============================================================================

local Players = game:GetService("Players")
local WS = game:GetService("Workspace")
local lp = Players.LocalPlayer

local FILE = "AstroGW_ShootDump.txt"
local VER = "1.0"
local MAX_PER_SIG = 12
local MAX_SAMPLES = 80

local IGNORE = {
	PartageCamera = true, BattementReseau = true, PerfReleve = true,
	ApparitionSolPret = true, FinProtection = true, ViseeRelais = true,
	EffetLocal = true, SpectateFeed = true, EtatVoitures = true,
	PerfTelemetrie = true, JournalClient = true, MajMessage = true,
}

local writeFn = (type(writefile) == "function") and writefile or nil
local clipFn = (type(setclipboard) == "function") and setclipboard or nil

local samples, sigCount, sigSample, sigOrder = {}, {}, {}, {}
local callN, sampleN, overflow = 0, 0, false
local startAt = os.clock()
local headerText = ""
local lastText, dirty, lastWrite = "", false, 0
local statusLabel, lastLabel

-- Helfer ---------------------------------------------------------------------------

local function clip(t, n)
	t = tostring(t)
	if #t > n then
		return string.sub(t, 1, n) .. "..."
	end
	return t
end

local function sname(inst)
	local ok, name = pcall(function() return inst:GetFullName() end)
	return ok and name or "?"
end

local function vecText(v)
	return string.format("V3(%.2f, %.2f, %.2f)", v.X, v.Y, v.Z)
end

local function viewInfo(v, camPos, look)
	local dx, dy, dz = v.X - camPos.X, v.Y - camPos.Y, v.Z - camPos.Z
	local dist = math.sqrt(dx * dx + dy * dy + dz * dz)
	local ang = 0
	if dist > 0.001 then
		ang = math.deg(math.acos(math.clamp((dx * look.X + dy * look.Y + dz * look.Z) / dist, -1, 1)))
	end
	return dist, ang
end

local function screenText(cam, v)
	local ok, sp = pcall(function() return cam:WorldToViewportPoint(v) end)
	if ok and sp then
		return string.format("screen=(%.0f, %.0f, z=%.1f)", sp.X, sp.Y, sp.Z)
	end
	return "screen=?"
end

-- Naechster Koerperteil eines anderen Spielers zu einer Position
local function matchBody(v)
	local bestTxt, bestD = nil, 1.6
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= lp and p.Character then
			for _, partName in ipairs({ "Head", "UpperTorso", "LowerTorso", "HumanoidRootPart" }) do
				local part = p.Character:FindFirstChild(partName)
				if part and part:IsA("BasePart") then
					local pp = part.Position
					local dx, dy, dz = v.X - pp.X, v.Y - pp.Y, v.Z - pp.Z
					local d = math.sqrt(dx * dx + dy * dy + dz * dz)
					if d < bestD then
						bestD = d
						bestTxt = partName .. " von " .. p.Name .. string.format(" (%.2fm)", d)
					end
				end
			end
		end
	end
	return bestTxt
end

local function aimCandidate(cam, vp)
	local cx, cy = vp.X * 0.5, vp.Y * 0.5
	local bestName, bestPx = nil, math.huge
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= lp and p.Character then
			local head = p.Character:FindFirstChild("Head")
			local hum = p.Character:FindFirstChildOfClass("Humanoid")
			if head and head:IsA("BasePart") and (not hum or hum.Health > 0) then
				local ok, sp = pcall(function() return cam:WorldToViewportPoint(head.Position) end)
				if ok and sp and sp.Z and sp.Z > 0 then
					local dx, dy = sp.X - cx, sp.Y - cy
					local px = math.sqrt(dx * dx + dy * dy)
					if px < bestPx then
						bestPx, bestName = px, p.Name
					end
				end
			end
		end
	end
	return bestName, bestPx
end

local function tableText(tbl, maxN, depth)
	local parts, n = {}, 0
	for k, v in pairs(tbl) do
		n += 1
		if n > maxN then
			parts[#parts + 1] = "..."
			break
		end
		local key = tostring(k)
		local tv = typeof(v)
		if tv == "Vector3" then
			parts[#parts + 1] = key .. "=" .. vecText(v)
		elseif tv == "CFrame" then
			parts[#parts + 1] = key .. "=" .. vecText(v.Position)
		elseif tv == "Instance" then
			parts[#parts + 1] = key .. "=Inst:" .. sname(v)
		elseif tv == "table" then
			if depth > 1 then
				parts[#parts + 1] = key .. "=" .. tableText(v, 12, depth - 1)
			else
				parts[#parts + 1] = key .. "={...}"
			end
		elseif tv == "string" then
			parts[#parts + 1] = key .. '="' .. clip(v, 60) .. '"'
		else
			parts[#parts + 1] = key .. "=" .. tostring(v)
		end
	end
	return "{" .. table.concat(parts, ", ") .. "}"
end

local function describeArg(v, cam, camPos, look)
	local t = typeof(v)
	if t == "Vector3" then
		local dist, ang = viewInfo(v, camPos, look)
		local mag = math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z)
		local extra = ""
		if mag > 0.9 and mag < 1.1 then
			extra = extra .. " | Laenge~1 (Richtung?)"
		end
		local body = matchBody(v)
		if body then
			extra = extra .. " | == " .. body
		end
		if dist < 1.5 then
			extra = extra .. " | == nahe Kamera"
		end
		return string.format("Vector3 %s | dist=%.1fm winkel=%.1fdeg | %s%s", vecText(v), dist, ang, screenText(cam, v), extra)
	elseif t == "CFrame" then
		local p, l = v.Position, v.LookVector
		local dist = viewInfo(p, camPos, look)
		local body = matchBody(p)
		return string.format("CFrame pos=%s look=(%.2f, %.2f, %.2f) | dist=%.1fm | %s%s", vecText(p), l.X, l.Y, l.Z, dist, screenText(cam, p), body and (" | == " .. body) or "")
	elseif t == "Instance" then
		local text = "Instance " .. sname(v) .. " (" .. v.ClassName .. ")"
		pcall(function()
			if v:IsA("Model") then
				local hum = v:FindFirstChildOfClass("Humanoid")
				if hum then
					local owner = Players:GetPlayerFromCharacter(v)
					local head = v:FindFirstChild("Head") or v:FindFirstChild("HumanoidRootPart")
					local posTxt = ""
					if head and head:IsA("BasePart") then
						posTxt = " | head=" .. vecText(head.Position) .. " " .. screenText(cam, head.Position)
					end
					text = string.format("Instance Model %s | Besitzer=%s | HP=%.0f/%.0f%s", sname(v), owner and owner.Name or "-", hum.Health, hum.MaxHealth, posTxt)
				end
			elseif v:IsA("BasePart") then
				local p = v.Position
				local dist, ang = viewInfo(p, camPos, look)
				text = string.format("Instance Part %s | pos=%s | dist=%.1fm winkel=%.1fdeg | %s", sname(v), vecText(p), dist, ang, screenText(cam, p))
			end
		end)
		return text
	elseif t == "table" then
		return "table " .. tableText(v, 24, 2)
	elseif t == "string" then
		return 'string "' .. clip(v, 120) .. '"'
	end
	return tostring(t) .. " " .. tostring(v)
end

-- Status-Fenster -------------------------------------------------------------------

local updateStatus

local function makeUi()
	local gui = Instance.new("ScreenGui")
	gui.Name = "AstroShootDumpUI"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 99991
	if not pcall(function() gui.Parent = (gethui and gethui()) or game:GetService("CoreGui") end) then
		gui.Parent = lp:WaitForChild("PlayerGui")
	end
	local function mk(class, props, parent)
		local i = Instance.new(class)
		for k, v in pairs(props) do
			i[k] = v
		end
		if parent then
			i.Parent = parent
		end
		return i
	end
	local frame = mk("Frame", {
		Size = UDim2.fromOffset(332, 86), Position = UDim2.fromOffset(10, 46),
		BackgroundColor3 = Color3.fromRGB(10, 14, 28), BackgroundTransparency = 0.08, BorderSizePixel = 0,
	}, gui)
	mk("UICorner", { CornerRadius = UDim.new(0, 12) }, frame)
	mk("UIStroke", { Color = Color3.fromRGB(255, 196, 92), Thickness = 1, Transparency = 0.5 }, frame)
	mk("TextLabel", {
		Position = UDim2.fromOffset(10, 6), Size = UDim2.fromOffset(314, 16), BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = Color3.fromRGB(240, 244, 255),
		TextXAlignment = Enum.TextXAlignment.Left, Text = "GW-Shoot-Dump v" .. VER .. "  |  " .. FILE,
	}, frame)
	mk("TextLabel", {
		Position = UDim2.fromOffset(10, 22), Size = UDim2.fromOffset(314, 14), BackgroundTransparency = 1,
		Font = Enum.Font.GothamMedium, TextSize = 10, TextColor3 = Color3.fromRGB(255, 196, 92),
		TextXAlignment = Enum.TextXAlignment.Left, Text = "Waffe ausruesten (M4/AK/MP5), raus aus Safe-Zone, 5-10x schiessen!",
	}, frame)
	statusLabel = mk("TextLabel", {
		Position = UDim2.fromOffset(10, 37), Size = UDim2.fromOffset(314, 14), BackgroundTransparency = 1,
		Font = Enum.Font.GothamMedium, TextSize = 11, TextColor3 = Color3.fromRGB(150, 162, 196), Text = "startet...",
	}, frame)
	lastLabel = mk("TextLabel", {
		Position = UDim2.fromOffset(10, 51), Size = UDim2.fromOffset(314, 12), BackgroundTransparency = 1,
		Font = Enum.Font.GothamMedium, TextSize = 10, TextColor3 = Color3.fromRGB(92, 200, 255),
		TextXAlignment = Enum.TextXAlignment.Left, Text = "noch keine Schuss-Aufrufe",
	}, frame)
	local function btn(text, x, color)
		local b = mk("TextButton", {
			Size = UDim2.fromOffset(92, 20), Position = UDim2.fromOffset(x, 64), BackgroundColor3 = color,
			BorderSizePixel = 0, AutoButtonColor = false, Text = text, Font = Enum.Font.GothamBold,
			TextSize = 11, TextColor3 = Color3.fromRGB(10, 14, 28),
		}, frame)
		mk("UICorner", { CornerRadius = UDim.new(0, 8) }, b)
		return b
	end
	btn("Kopieren", 10, Color3.fromRGB(92, 200, 255)).Activated:Connect(function()
		if clipFn then
			pcall(clipFn, lastText)
			updateStatus("in Zwischenablage kopiert")
		else
			updateStatus("setclipboard fehlt")
		end
	end)
	btn("Schliessen", 108, Color3.fromRGB(139, 124, 255)).Activated:Connect(function()
		pcall(function() gui:Destroy() end)
	end)
end

-- Datei ----------------------------------------------------------------------------

local function buildText()
	local out = { headerText, "", "==== SCHUSS-AUFRUFE (Mitschrift) ====" }
	if #samples == 0 then
		out[#out + 1] = "  (noch keine Aufrufe - Waffe ausruesten und schiessen!)"
	end
	for _, block in ipairs(samples) do
		out[#out + 1] = block
	end
	if #sigOrder > 0 then
		out[#out + 1] = ""
		out[#out + 1] = "-- Zusammenfassung --"
		for _, sig in ipairs(sigOrder) do
			out[#out + 1] = string.format("  [%dx] %s", sigCount[sig] or 0, sig)
		end
	end
	return table.concat(out, "\n") .. "\n"
end

updateStatus = function(extra)
	if not statusLabel then
		return
	end
	pcall(function()
		local kb = math.floor(#lastText / 102.4 + 0.5) / 10
		local text
		if writeFn then
			text = string.format("gespeichert: %s KB | Calls: %d | Proben: %d", tostring(kb), callN, sampleN)
		else
			text = "writefile fehlt - Kopieren nutzen | Calls: " .. callN
		end
		if extra then
			text = text .. " | " .. tostring(extra)
		end
		statusLabel.Text = text
	end)
end

local function writeNow()
	lastText = buildText()
	if writeFn then
		local ok, err = pcall(writeFn, FILE, lastText)
		if ok then
			updateStatus(nil)
		else
			updateStatus("Schreibfehler: " .. clip(err, 40))
		end
	else
		updateStatus(nil)
	end
	dirty = false
	lastWrite = os.clock()
end

local function wantWrite()
	dirty = true
	if os.clock() - lastWrite > 0.6 then
		writeNow()
	end
end

-- Aufruf protokollieren -------------------------------------------------------------

local function toolInfo()
	local tool = lp.Character and lp.Character:FindFirstChildOfClass("Tool")
	if not tool then
		return "keine Waffe in der Hand"
	end
	local ok, name, weapon, ammo, reserve, mag = pcall(function()
		return tool.Name, tool:GetAttribute("Weapon"), tool:GetAttribute("Ammo"), tool:GetAttribute("Reserve"), tool:GetAttribute("MagSize")
	end)
	if not ok then
		return "Tool"
	end
	return string.format("%s | Weapon=%s Ammo=%s/%s Reserve=%s", tostring(name), tostring(weapon), tostring(ammo), tostring(mag), tostring(reserve))
end

local function record(method, inst, args)
	callN += 1
	local sig = method .. " " .. sname(inst) .. " #" .. #args
	if not sigCount[sig] then
		sigCount[sig] = 0
		sigSample[sig] = 0
		sigOrder[#sigOrder + 1] = sig
	end
	sigCount[sig] += 1
	if lastLabel then
		pcall(function()
			lastLabel.Text = string.format("letzter: %s %s (%dx)", method, sname(inst), sigCount[sig])
		end)
	end
	if sigSample[sig] >= MAX_PER_SIG or #samples >= MAX_SAMPLES then
		if not overflow then
			overflow = true
			samples[#samples + 1] = "... (Probenspeicher voll - weitere Aufrufe nur in der Zusammenfassung gezaehlt)"
		end
		wantWrite()
		return
	end
	sigSample[sig] += 1
	sampleN += 1
	local okBlock, block = pcall(function()
		local cam = WS.CurrentCamera
		local camPos = cam.CFrame.Position
		local look = cam.CFrame.LookVector
		local vp = cam.ViewportSize
		local lines = {}
		lines[#lines + 1] = string.format("--- PROBE %d | t=+%.1fs | %s %s #%d (Aufruf %d)", sampleN, os.clock() - startAt, method, sname(inst), #args, sigCount[sig])
		lines[#lines + 1] = string.format("  Waffe: %s", toolInfo())
		local fov = tonumber(cam.FieldOfView) or 0
		lines[#lines + 1] = string.format("  Kamera: pos=%s look=(%.2f, %.2f, %.2f) FOV=%.1f | Viewport=%dx%d", vecText(camPos), look.X, look.Y, look.Z, fov, math.floor(vp.X), math.floor(vp.Y))
		for i = 1, #args do
			lines[#lines + 1] = "  arg" .. i .. ": " .. describeArg(args[i], cam, camPos, look)
		end
		local candName, candPx = aimCandidate(cam, vp)
		if candName then
			lines[#lines + 1] = string.format("  Ziel-Kandidat (Kopf am naechsten zur Bildmitte): %s | %.0f px", candName, candPx or -1)
		end
		return table.concat(lines, "\n")
	end)
	if okBlock and block then
		samples[#samples + 1] = block
	else
		samples[#samples + 1] = "--- PROBE " .. sampleN .. " FEHLER: " .. clip(block, 160)
	end
	wantWrite()
end

-- Hook -----------------------------------------------------------------------------

local hookMode = "aus"

local function installHooks()
	local ok, err = pcall(function()
		if type(hookmetamethod) ~= "function" and type(getrawmetatable) ~= "function" then
			error("keine Hook-Funktion vorhanden")
		end
		local newClosure = (type(newcclosure) == "function") and newcclosure or function(f) return f end
		local isCaller = (type(checkcaller) == "function") and checkcaller or function() return false end
		local getMethod = getnamecallmethod
		local oldNamecall
		local handler = newClosure(function(self, ...)
			local method = getMethod()
			if (method == "FireServer" or method == "InvokeServer") and not isCaller() then
				local args = { ... }
				pcall(function()
					if typeof(self) ~= "Instance" then
						return
					end
					local cls = self.ClassName
					if cls ~= "RemoteEvent" and cls ~= "UnreliableRemoteEvent" and cls ~= "RemoteFunction" then
						return
					end
					if IGNORE[self.Name] then
						return
					end
					record(method, self, args)
				end)
			end
			return oldNamecall(self, ...)
		end)
		if type(hookmetamethod) == "function" then
			oldNamecall = hookmetamethod(game, "__namecall", handler)
			hookMode = "hookmetamethod"
		else
			local mt = getrawmetatable(game)
			oldNamecall = mt.__namecall
			setreadonly(mt, false)
			mt.__namecall = handler
			setreadonly(mt, true)
			hookMode = "getrawmetatable"
		end
	end)
	if not ok then
		hookMode = "aus (" .. clip(err, 60) .. ")"
	end
end

-- Kopf der Datei -------------------------------------------------------------------

local function buildHeader()
	local lines = {}
	lines[#lines + 1] = "ASTRO HUB - GW-SHOOT-DUMP v" .. VER .. " - GUILD WARS"
	lines[#lines + 1] = "Zeit: " .. tostring(os.date("%Y-%m-%d %H:%M:%S")) .. " | Hook: " .. hookMode
	local exec = "?"
	if type(identifyexecutor) == "function" then
		local okE, name = pcall(identifyexecutor)
		if okE then
			exec = tostring(name)
		end
	end
	lines[#lines + 1] = "Executor: " .. exec .. " | writefile: " .. tostring(writeFn ~= nil)
	lines[#lines + 1] = "Spieler: " .. lp.Name .. " | UserId: " .. tostring(lp.UserId)
	pcall(function()
		local cam = WS.CurrentCamera
		local vp = cam.ViewportSize
		lines[#lines + 1] = string.format("Kamera: Viewport=%dx%d FOV=%.1f Typ=%s | Eingabe: Touch=%s Maus=%s Tastatur=%s Gamepad=%s", math.floor(vp.X), math.floor(vp.Y), tonumber(cam.FieldOfView) or 0, tostring(cam.CameraType), tostring(game:GetService("UserInputService").TouchEnabled), tostring(game:GetService("UserInputService").MouseEnabled), tostring(game:GetService("UserInputService").KeyboardEnabled), tostring(game:GetService("UserInputService").GamepadEnabled))
	end)
	pcall(function()
		local bp = lp:FindFirstChildOfClass("Backpack")
		local parts = {}
		if bp then
			for _, t in ipairs(bp:GetChildren()) do
				if t:IsA("Tool") then
					parts[#parts + 1] = string.format("%s(Weapon=%s, Ammo=%s, Slot=%s)", t.Name, tostring(t:GetAttribute("Weapon")), tostring(t:GetAttribute("Ammo")), tostring(t:GetAttribute("Slot")))
				end
			end
		end
		lines[#lines + 1] = "Backpack-Tools: " .. (#parts > 0 and table.concat(parts, ", ") or "keine")
	end)
	pcall(function()
		local remotes = game:GetService("ReplicatedStorage"):FindFirstChild("Remotes")
		if remotes then
			local names = {}
			for _, c in ipairs(remotes:GetChildren()) do
				if c:IsA("RemoteEvent") or c:IsA("UnreliableRemoteEvent") or c:IsA("RemoteFunction") then
					names[#names + 1] = c.Name .. ":" .. c.ClassName
				end
			end
			lines[#lines + 1] = "Remotes-Ordner: " .. table.concat(names, ", ")
		end
	end)
	return table.concat(lines, "\n")
end

-- Start ----------------------------------------------------------------------------

makeUi()
updateStatus("sammelt...")
installHooks()
headerText = buildHeader()
writeNow()

print("[GW-ShootDump] Datei: " .. FILE .. " (" .. tostring(math.floor(#lastText / 1024)) .. " KB), Hook: " .. hookMode)
print("[GW-ShootDump] Jetzt Waffe ausruesten (M4/AK/MP5), raus aus der Safe-Zone und 5-10 Mal schiessen. Danach nachladen und Waffe wechseln.")

if type(task) == "table" and task.spawn then
	task.spawn(function()
		while true do
			task.wait(0.5)
			if dirty and os.clock() - lastWrite > 0.6 then
				writeNow()
			end
		end
	end)
end
