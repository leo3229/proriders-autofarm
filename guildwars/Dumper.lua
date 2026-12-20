-- ============================================================================
--  ASTRO HUB · GW-DUMPER v2 · GUILD WARS (Place 85144937817055)
--  1. Einmal in Delta ausfuehren (im Spiel).  2. 2-3 Mal schiessen, nachladen,
--  Waffe wechseln.  3. Datei "AstroGW_Dump.txt" aus dem Delta-Workspace schicken.
--  Liest nur mit, aendert nichts. Aktualisiert die Datei bei jedem Remote-Aufruf.
-- ============================================================================

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RF = game:GetService("ReplicatedFirst")
local WS = game:GetService("Workspace")
local UIS = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local Teams = game:GetService("Teams")
local lp = Players.LocalPlayer

local FILE = "AstroGW_Dump.txt"
local VER = "2.0"
local MAX_LIVE = 70
local SIG_SAMPLES = 4
local MAX_RAYS = 6

local base, live, order, counts, samples, seen = {}, {}, {}, {}, {}, {}
local liveN, rayN, overflow = 0, 0, false
local hookMode = "aus"
local lastText, dirty, lastWrite = "", false, 0
local statusLabel
local writeFn = (type(writefile) == "function") and writefile or nil
local clipFn = (type(setclipboard) == "function") and setclipboard or nil

-- Helfer ---------------------------------------------------------------------------

local function clip(t, n)
	t = tostring(t)
	if #t > n then
		return string.sub(t, 1, n) .. "..."
	end
	return t
end

local function fmt(n)
	if type(n) ~= "number" then
		return tostring(n)
	end
	if n == math.floor(n) then
		return tostring(n)
	end
	return string.format("%.3f", n)
end

local function sum(v, d)
	local t = typeof(v)
	if t == "Vector3" then
		return string.format("V3(%.2f, %.2f, %.2f)", v.X, v.Y, v.Z)
	elseif t == "Vector2" then
		return string.format("V2(%.1f, %.1f)", v.X, v.Y)
	elseif t == "CFrame" then
		local p, l = v.Position, v.LookVector
		return string.format("CF(%.2f, %.2f, %.2f | look %.2f, %.2f, %.2f)", p.X, p.Y, p.Z, l.X, l.Y, l.Z)
	elseif t == "Instance" then
		return "Inst:" .. clip((pcall(function() return v:GetFullName() end)) and v:GetFullName() or "?", 90)
	elseif t == "table" then
		if d <= 0 then
			return "{...}"
		end
		local parts, n = {}, 0
		for k, x in pairs(v) do
			n += 1
			if n > 8 then
				parts[#parts + 1] = "..."
				break
			end
			parts[#parts + 1] = (type(k) == "number") and sum(x, d - 1) or (tostring(k) .. "=" .. sum(x, d - 1))
		end
		return "{" .. table.concat(parts, ", ") .. "}"
	elseif t == "string" then
		return '"' .. clip(v, 70) .. '"'
	elseif t == "number" then
		return fmt(v)
	elseif t == "EnumItem" then
		return "Enum." .. tostring(v)
	elseif t == "boolean" or t == "nil" then
		return tostring(v)
	end
	return clip(tostring(v), 40) .. ":" .. t
end

local function rigOf(hum)
	local ok, r = pcall(function() return hum.RigType.Name end)
	return ok and r or "?"
end

local function sname(inst)
	if inst == nil then
		return "nil"
	end
	local ok, name = pcall(function() return inst:GetFullName() end)
	return ok and name or "?"
end

local function attrs(inst, maxN)
	local parts = {}
	local ok, list = pcall(function() return inst:GetAttributes() end)
	if ok and list then
		for k, v in pairs(list) do
			if #parts >= maxN then
				parts[#parts + 1] = "..."
				break
			end
			parts[#parts + 1] = tostring(k) .. "=" .. sum(v, 0)
		end
	end
	return table.concat(parts, ", ")
end

local function add(t)
	base[#base + 1] = tostring(t)
end

local function sec(title)
	add("")
	add("==== " .. title .. " ====")
end

local function safe(title, fn)
	local ok, ok2 = pcall(fn)
	if not ok then
		add("  [Fehler " .. title .. ": " .. clip(ok2, 140) .. "]")
	end
end

-- Status-Fenster -------------------------------------------------------------------

local updateStatus

local function makeUi()
	local gui = Instance.new("ScreenGui")
	gui.Name = "AstroDumpUI"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 99990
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
		Size = UDim2.fromOffset(312, 68), Position = UDim2.fromOffset(10, 46),
		BackgroundColor3 = Color3.fromRGB(10, 14, 28), BackgroundTransparency = 0.08, BorderSizePixel = 0,
	}, gui)
	mk("UICorner", { CornerRadius = UDim.new(0, 12) }, frame)
	mk("UIStroke", { Color = Color3.fromRGB(92, 200, 255), Thickness = 1, Transparency = 0.5 }, frame)
	mk("TextLabel", {
		Position = UDim2.fromOffset(10, 6), Size = UDim2.fromOffset(294, 16), BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = Color3.fromRGB(240, 244, 255),
		TextXAlignment = Enum.TextXAlignment.Left, Text = "GW-Dumper v" .. VER .. "  |  Datei: " .. FILE,
	}, frame)
	statusLabel = mk("TextLabel", {
		Position = UDim2.fromOffset(10, 23), Size = UDim2.fromOffset(294, 14), BackgroundTransparency = 1,
		Font = Enum.Font.GothamMedium, TextSize = 11, TextColor3 = Color3.fromRGB(150, 162, 196), Text = "startet...",
	}, frame)
	local function btn(text, x, color)
		local b = mk("TextButton", {
			Size = UDim2.fromOffset(92, 22), Position = UDim2.fromOffset(x, 40), BackgroundColor3 = color,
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

-- Datei schreiben ------------------------------------------------------------------

local function buildText()
	local out = {}
	for i = 1, #base do
		out[i] = base[i]
	end
	out[#out + 1] = ""
	out[#out + 1] = "==== LIVE: REMOTE-AUFRUFE ===="
	out[#out + 1] = "[nx] = so oft aufgerufen. Args in Reihenfolge, max. " .. SIG_SAMPLES .. " Beispiele pro Art."
	if #live == 0 then
		out[#out + 1] = "  (noch keine Aufrufe - bitte 2-3 Mal schiessen, nachladen, Waffe wechseln)"
	end
	for _, line in ipairs(live) do
		out[#out + 1] = line
	end
	if #order > 0 then
		out[#out + 1] = ""
		out[#out + 1] = "-- Zusammenfassung --"
		for _, sig in ipairs(order) do
			out[#out + 1] = string.format("  [%dx] %s", counts[sig] or 0, sig)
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
		local text = writeFn and string.format("gespeichert: %s KB | Calls: %d", tostring(kb), liveN) or ("writefile fehlt - Kopieren nutzen | Calls: " .. liveN)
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

-- Live-Log -------------------------------------------------------------------------

local function logRemote(method, inst, args)
	local sig = method .. " " .. sname(inst) .. " #" .. #args
	counts[sig] = (counts[sig] or 0) + 1
	liveN += 1
	if not seen[sig] then
		seen[sig] = true
		order[#order + 1] = sig
	end
	local n = samples[sig] or 0
	if n < SIG_SAMPLES then
		samples[sig] = n + 1
		if #live < MAX_LIVE then
			local parts = {}
			for i = 1, math.min(#args, 10) do
				parts[#parts + 1] = sum(args[i], 2)
			end
			if #args > 10 then
				parts[#parts + 1] = "...(+" .. (#args - 10) .. ")"
			end
			live[#live + 1] = string.format("CALL %s | args(%d): %s", sig, #args, table.concat(parts, ", "))
		elseif not overflow then
			overflow = true
			live[#live + 1] = "... (Liste voll - weitere Aufrufe nur in der Zusammenfassung)"
		end
	end
	dirty = true
	if os.clock() - lastWrite > 0.6 then
		writeNow()
	end
end

local function logRay(method, args)
	if rayN >= MAX_RAYS or #live >= MAX_LIVE then
		return
	end
	rayN += 1
	live[#live + 1] = string.format("RAY %s | origin=%s | dir=%s | params=%s", method, sum(args[1], 1), sum(args[2], 1), sum(args[3], 1))
	dirty = true
	if os.clock() - lastWrite > 0.6 then
		writeNow()
	end
end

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
			if (method == "FireServer" or method == "InvokeServer" or method == "Raycast" or method == "RaycastWithParams") and not isCaller() then
				local args = { ... }
				pcall(function()
					if typeof(self) ~= "Instance" then
						return
					end
					if method == "Raycast" or method == "RaycastWithParams" then
						logRay(method, args)
					else
						local cls = self.ClassName
						if cls == "RemoteEvent" or cls == "UnreliableRemoteEvent" or cls == "RemoteFunction" then
							logRemote(method, self, args)
						end
					end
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

-- Snapshot -------------------------------------------------------------------------

local REMOTE_CLASSES = { RemoteEvent = true, UnreliableRemoteEvent = true, RemoteFunction = true, BindableEvent = true, BindableFunction = true }
local remotes, remoteSeen = {}, {}

local function isRemote(inst)
	return REMOTE_CLASSES[inst.ClassName] == true
end

local function addRemote(inst)
	if not remoteSeen[inst] then
		remoteSeen[inst] = true
		remotes[#remotes + 1] = inst
	end
end

local function collectRemotes(root)
	if not root then
		return
	end
	local ok, desc = pcall(function() return root:GetDescendants() end)
	if ok and desc then
		for _, d in ipairs(desc) do
			if isRemote(d) then
				addRemote(d)
			end
		end
	end
end

local function scanRemotes(root, maxDepth, maxNodes)
	if not root then
		return
	end
	local queue = {}
	for _, c in ipairs(root:GetChildren()) do
		queue[#queue + 1] = { inst = c, depth = 0 }
	end
	local head, visited = 1, 0
	while head <= #queue and visited < maxNodes do
		local item = queue[head]
		head += 1
		visited += 1
		local inst = item.inst
		if isRemote(inst) then
			addRemote(inst)
		end
		if item.depth < maxDepth and (inst.ClassName == "Folder" or inst.ClassName == "Model" or inst.ClassName == "Configuration") then
			local ok, kids = pcall(inst.GetChildren, inst)
			if ok and kids then
				for _, k in ipairs(kids) do
					queue[#queue + 1] = { inst = k, depth = item.depth + 1 }
				end
			end
		end
	end
end

local function weaponHint(name)
	local lower = string.lower(name)
	for _, w in ipairs({ "fire", "shoot", "shot", "gun", "weapon", "bullet", "hit", "damage", "aim", "kill", "attack", "melee", "reload", "ammo" }) do
		if string.find(lower, w, 1, true) then
			return "  <== evtl. Schuss-Remote"
		end
	end
	return ""
end

local function dumpTree(root, depth, maxDepth, maxLines, count)
	local ok, kids = pcall(root.GetChildren, root)
	if not ok or not kids then
		return count
	end
	for _, c in ipairs(kids) do
		if count >= maxLines then
			add("  ... (gekuerzt)")
			return count
		end
		count += 1
		local extra = ""
		if isRemote(c) then
			extra = " [REMOTE]"
		end
		if c:IsA("ValueBase") then
			local okV, v = pcall(function() return c.Value end)
			if okV then
				extra = extra .. " [=" .. sum(v, 0) .. "]"
			end
		end
		local a = attrs(c, 6)
		if a ~= "" then
			extra = extra .. " {" .. a .. "}"
		end
		add(string.rep("  ", depth) .. c.Name .. " (" .. c.ClassName .. ")" .. extra)
		if depth < maxDepth and not c:IsA("BasePart") then
			count = dumpTree(c, depth + 1, maxDepth, maxLines, count)
		end
	end
	return count
end

local function buildSnapshot()
	add("ASTRO HUB - GW-DUMPER v" .. VER .. " - GUILD WARS")
	add("Zeit: " .. tostring(os.date("%Y-%m-%d %H:%M:%S")) .. " | Hook: " .. hookMode)
	local exec = "?"
	if type(identifyexecutor) == "function" then
		local okE, name, ver = pcall(identifyexecutor)
		if okE then
			exec = tostring(name) .. (ver and (" " .. tostring(ver)) or "")
		end
	end
	add("Executor: " .. exec .. " | writefile: " .. tostring(writeFn ~= nil) .. " | setclipboard: " .. tostring(clipFn ~= nil))

	sec("SPIEL & ICH")
	safe("Spiel", function()
		add("PlaceId: " .. tostring(game.PlaceId) .. " | GameId: " .. tostring(game.GameId) .. " | JobId: " .. tostring(game.JobId) .. " | Name: " .. tostring(game.Name))
		add("Ich: " .. lp.Name .. " | Anzeige: " .. tostring(lp.DisplayName) .. " | UserId: " .. tostring(lp.UserId) .. " | Mitgliedschaft: " .. sum(lp.MembershipType, 0))
		add("Team: " .. tostring(lp.Team and lp.Team.Name) .. " | TeamColor: " .. tostring(lp.TeamColor and lp.TeamColor.Name) .. " | Neutral: " .. tostring(lp.Neutral) .. " | Alter: " .. tostring(lp.AccountAge) .. " Tage")
		add("Attribute: " .. (attrs(lp, 15) ~= "" and attrs(lp, 15) or "keine"))
		local char = lp.Character
		if char then
			local hrp = char:FindFirstChild("HumanoidRootPart")
			local hum = char:FindFirstChildOfClass("Humanoid")
			local humText = "nil"
			if hum then
				humText = rigOf(hum) .. " HP " .. fmt(hum.Health) .. "/" .. fmt(hum.MaxHealth) .. " Speed " .. fmt(hum.WalkSpeed)
			end
			add("Charakter: " .. char.Name .. " | Humanoid: " .. humText .. " | Pos: " .. (hrp and hrp:IsA("BasePart") and sum(hrp.Position, 0) or "?") .. " | Char-Attribute: " .. (attrs(char, 10) ~= "" and attrs(char, 10) or "keine"))
		else
			add("Charakter: nil")
		end
		local cam = WS.CurrentCamera
		if cam then
			local camKids = {}
			for _, c in ipairs(cam:GetChildren()) do
				camKids[#camKids + 1] = c.Name .. ":" .. c.ClassName
			end
			local okInset, inset = pcall(function() return GuiService:GetGuiInset() end)
			add("Kamera: Viewport " .. sum(cam.ViewportSize, 0) .. " | FOV " .. fmt(cam.FieldOfView) .. " | Typ " .. tostring(cam.CameraType) .. " | Subjekt " .. sname(cam.CameraSubject) .. " | Inset " .. (okInset and sum(inset, 0) or "?"))
			add("Kamera-Kinder: " .. (#camKids > 0 and table.concat(camKids, ", ") or "keine"))
		end
		add("Eingabe: Touch=" .. tostring(UIS.TouchEnabled) .. " Tastatur=" .. tostring(UIS.KeyboardEnabled) .. " Maus=" .. tostring(UIS.MouseEnabled) .. " Gamepad=" .. tostring(UIS.GamepadEnabled))
		local teamText = {}
		for _, t in ipairs(Teams:GetTeams()) do
			local n = 0
			for _, p in ipairs(Players:GetPlayers()) do
				if p.Team == t then
					n += 1
				end
			end
			teamText[#teamText + 1] = t.Name .. "(" .. t.TeamColor.Name .. ", " .. n .. " Spieler)"
		end
		add("Teams: " .. (#teamText > 0 and table.concat(teamText, ", ") or "keine"))
	end)

	sec("REPLICATEDSTORAGE (Baum)")
	safe("RS", function()
		dumpTree(RS, 1, 3, 240, 0)
	end)

	sec("REMOTES (Kandidaten fuer Silent Aim)")
	safe("Remotes", function()
		collectRemotes(RS)
		collectRemotes(RF)
		collectRemotes(lp:FindFirstChildOfClass("PlayerGui"))
		collectRemotes(lp:FindFirstChildOfClass("Backpack"))
		collectRemotes(lp.Character)
		collectRemotes(lp:FindFirstChild("PlayerScripts"))
		scanRemotes(WS, 3, 400)
		for _, r in ipairs(remotes) do
			add(string.format("  [%s] %s | Attr: %s%s", r.ClassName, sname(r), attrs(r, 6), weaponHint(r.Name)))
		end
		add("  Remotes gesamt: " .. #remotes)
		local ps = lp:FindFirstChild("PlayerScripts")
		if ps then
			local names = {}
			for _, c in ipairs(ps:GetChildren()) do
				names[#names + 1] = c.Name .. ":" .. c.ClassName
			end
			add("  PlayerScripts: " .. (#names > 0 and table.concat(names, ", ") or "leer"))
		end
	end)

	sec("WORKSPACE")
	safe("Workspace", function()
		local kids = {}
		for _, c in ipairs(WS:GetChildren()) do
			if not c:IsA("Camera") then
				kids[#kids + 1] = c
			end
		end
		add("Direkte Kinder: " .. #kids)
		for i, c in ipairs(kids) do
			if i > 70 then
				add("  ... weitere " .. (#kids - 70))
				break
			end
			local okK, kc = pcall(function() return #c:GetChildren() end)
			local okD, dc = pcall(function() return #c:GetDescendants() end)
			add(string.format("  %s (%s) kinder=%s desc=%s", c.Name, c.ClassName, okK and tostring(kc) or "?", okD and tostring(dc) or "?"))
			if c:IsA("Folder") or c:IsA("Model") then
				local ok, sub = pcall(c.GetChildren, c)
				if ok and sub then
					for j, k in ipairs(sub) do
						if j > 20 then
							add("      ...")
							break
						end
						add("      " .. k.Name .. " (" .. k.ClassName .. ")")
					end
				end
			end
		end
	end)

	sec("WORKSPACE: MODELLE MIT HUMANOID (einmaliger Scan)")
	safe("Humanoids", function()
		local queue = {}
		for _, c in ipairs(WS:GetChildren()) do
			if not c:IsA("Camera") then
				queue[#queue + 1] = { inst = c, depth = 0 }
			end
		end
		local head, visited, found = 1, 0, 0
		while head <= #queue and visited < 1500 and found < 60 do
			local item = queue[head]
			head += 1
			visited += 1
			local inst = item.inst
			if not inst:IsA("BasePart") and not inst:IsA("Terrain") then
				if inst:IsA("Model") then
					local hum = inst:FindFirstChildOfClass("Humanoid")
					if hum then
						found += 1
						local owner = Players:GetPlayerFromCharacter(inst)
						add(string.format("  %s | HP=%s/%s | Rig=%s | Spieler=%s | Teile=%d {%s}", sname(inst), fmt(hum.Health), fmt(hum.MaxHealth), rigOf(hum), owner and owner.Name or "-", #inst:GetChildren(), attrs(inst, 5)))
					end
				end
				if item.depth < 5 then
					local ok, sub = pcall(inst.GetChildren, inst)
					if ok and sub then
						for _, k in ipairs(sub) do
							queue[#queue + 1] = { inst = k, depth = item.depth + 1 }
						end
					end
				end
			end
		end
		add("  Besucht: " .. visited .. " | Humanoid-Modelle: " .. found)
	end)

	sec("SPIELER")
	safe("Spieler", function()
		local list = Players:GetPlayers()
		add("Anzahl: " .. #list .. " | Max: " .. tostring(Players.MaxPlayers))
		for i, p in ipairs(list) do
			if i > 24 then
				add("  ...")
				break
			end
			local char = p.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local parts = {}
			if char then
				for _, c in ipairs(char:GetChildren()) do
					if c:IsA("BasePart") then
						parts[#parts + 1] = c.Name
					end
				end
			end
			add(string.format("  %s%s | Team=%s | TeamColor=%s | Neutral=%s | Char=%s | Hum=%s | Teile: %s | Attr: %s | CharAttr: %s", p.Name, p == lp and " (ICH)" or "", tostring(p.Team and p.Team.Name), tostring(p.TeamColor and p.TeamColor.Name), tostring(p.Neutral), char and char.Name or "nil", hum and (rigOf(hum) .. " " .. fmt(hum.Health) .. "/" .. fmt(hum.MaxHealth)) or "nil", table.concat(parts, ","), attrs(p, 8), char and attrs(char, 6) or ""))
		end
	end)

	sec("WAFFEN / TOOLS (Backpack + ausgeruestet)")
	safe("Tools", function()
		local function dumpTools(container, tag)
			if not container then
				add("  [" .. tag .. "] nicht vorhanden")
				return
			end
			local n = 0
			for _, t in ipairs(container:GetChildren()) do
				if t:IsA("Tool") then
					n += 1
					local kids = {}
					for _, c in ipairs(t:GetChildren()) do
						if #kids >= 22 then
							kids[#kids + 1] = "..."
							break
						end
						local line = c.Name .. ":" .. c.ClassName
						if c:IsA("ValueBase") then
							local okV, v = pcall(function() return c.Value end)
							if okV then
								line = line .. "=" .. sum(v, 0)
							end
						end
						kids[#kids + 1] = line
					end
					add(string.format("  [%s] %s | Attr: %s | Kinder: %s", tag, t.Name, attrs(t, 8), table.concat(kids, ", ")))
				end
			end
			add("  [" .. tag .. "] Tools: " .. n)
		end
		dumpTools(lp:FindFirstChildOfClass("Backpack"), "Backpack")
		dumpTools(lp.Character, "Hand")
		local pg = lp:FindFirstChildOfClass("PlayerGui")
		if pg then
			local names = {}
			for _, c in ipairs(pg:GetChildren()) do
				if #names >= 30 then
					names[#names + 1] = "..."
					break
				end
				names[#names + 1] = c.Name .. ":" .. c.ClassName
			end
			add("  PlayerGui: " .. table.concat(names, ", "))
		end
	end)
end

-- Start ----------------------------------------------------------------------------

makeUi()
updateStatus("sammelt...")
installHooks()
buildSnapshot()
writeNow()

print("[GW-Dumper] Datei geschrieben: " .. FILE .. " (" .. tostring(math.floor(#lastText / 1024)) .. " KB), Hook: " .. hookMode)
print("[GW-Dumper] Jetzt 2-3 Mal schiessen, nachladen, Waffe wechseln. Die Datei aktualisiert sich selbst.")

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
