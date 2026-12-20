-- GW-DUMP v1: sammelt Infos über GUILD WARS (Place 85144937817055).
-- Liest nur und loggt Aufrufe mit. Es ändert nichts am Spiel.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local lp = Players.LocalPlayer

-- Fenster mit Log (zum Scrollen und Screenshot machen) ------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "GWDump"
gui.ResetOnSpawn = false
gui.DisplayOrder = 99999
local okGui = pcall(function()
	gui.Parent = (gethui and gethui()) or game:GetService("CoreGui")
end)
if not okGui then
	gui.Parent = lp:WaitForChild("PlayerGui")
end

local frame = Instance.new("Frame")
frame.Size = UDim2.new(0, 560, 0, 430)
frame.Position = UDim2.new(0.5, -280, 0.5, -215)
frame.BackgroundColor3 = Color3.fromRGB(14, 16, 22)
frame.BackgroundTransparency = 0.05
frame.BorderSizePixel = 0
frame.Parent = gui
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 12)
corner.Parent = frame

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -50, 0, 34)
title.Position = UDim2.new(0, 12, 0, 0)
title.BackgroundTransparency = 1
title.Font = Enum.Font.GothamBold
title.TextSize = 16
title.TextColor3 = Color3.fromRGB(120, 220, 255)
title.TextXAlignment = Enum.TextXAlignment.Left
title.Text = "GW-DUMP – Infos (scrollen, Screenshots)"
title.Parent = frame

local close = Instance.new("TextButton")
close.Size = UDim2.new(0, 34, 0, 30)
close.Position = UDim2.new(1, -42, 0, 3)
close.BackgroundColor3 = Color3.fromRGB(40, 44, 58)
close.BorderSizePixel = 0
close.Font = Enum.Font.GothamBold
close.TextSize = 16
close.TextColor3 = Color3.fromRGB(255, 255, 255)
close.Text = "X"
close.Parent = frame
local closeCorner = Instance.new("UICorner")
closeCorner.CornerRadius = UDim.new(0, 8)
closeCorner.Parent = close
close.MouseButton1Click:Connect(function()
	gui:Destroy()
end)

local scroll = Instance.new("ScrollingFrame")
scroll.Size = UDim2.new(1, -20, 1, -46)
scroll.Position = UDim2.new(0, 10, 0, 40)
scroll.BackgroundColor3 = Color3.fromRGB(8, 9, 13)
scroll.BorderSizePixel = 0
scroll.ScrollBarThickness = 8
scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
scroll.Parent = frame
local scrollCorner = Instance.new("UICorner")
scrollCorner.CornerRadius = UDim.new(0, 8)
scrollCorner.Parent = scroll
local layout = Instance.new("UIListLayout")
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Padding = UDim.new(0, 2)
layout.Parent = scroll

local lineCount = 0
local function out(text)
	text = tostring(text)
	print("[GW-DUMP] " .. text)
	lineCount += 1
	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, -14, 0, 0)
	label.AutomaticSize = Enum.AutomaticSize.Y
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.Code
	label.TextSize = 13
	label.TextColor3 = Color3.fromRGB(225, 232, 240)
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextWrapped = true
	label.Text = text
	label.LayoutOrder = lineCount
	label.Parent = scroll
end

-- Kopf, Remotes, Workspace -----------------------------------------------------
local okHead, errHead = pcall(function()
	out("PlaceId " .. game.PlaceId .. " | JobId " .. string.sub(game.JobId, 1, 8))
	out("Executor: " .. tostring((identifyexecutor and identifyexecutor()) or "?"))
	local myAttrs = {}
	for k, v in pairs(lp:GetAttributes()) do
		table.insert(myAttrs, k .. "=" .. tostring(v))
	end
	out("Ich: " .. lp.Name .. " | Team=" .. tostring(lp.Team and lp.Team.Name) .. " | TeamColor=" .. tostring(lp.TeamColor and lp.TeamColor.Name) .. " | Neutral=" .. tostring(lp.Neutral))
	out("Meine Attribute: " .. (#myAttrs > 0 and table.concat(myAttrs, ", ") or "keine"))

	local remotes = {}
	for _, d in ipairs(ReplicatedStorage:GetDescendants()) do
		if d:IsA("RemoteEvent") or d:IsA("RemoteFunction") or d:IsA("UnreliableRemoteEvent") then
			if #remotes < 150 then
				table.insert(remotes, d.ClassName .. " " .. d:GetFullName())
			end
		end
	end
	out("REMOTES (" .. #remotes .. "):")
	for _, r in ipairs(remotes) do
		out("  " .. r)
	end

	local rsKids = {}
	for _, c in ipairs(ReplicatedStorage:GetChildren()) do
		table.insert(rsKids, c.Name .. "(" .. c.ClassName .. ")")
		if #rsKids >= 40 then
			break
		end
	end
	out("ReplicatedStorage: " .. table.concat(rsKids, ", "))

	local wsKids = {}
	for _, c in ipairs(Workspace:GetChildren()) do
		if not c:IsA("Camera") then
			table.insert(wsKids, c.Name .. "(" .. c.ClassName .. ")")
			if #wsKids >= 40 then
				break
			end
		end
	end
	out("Workspace: " .. table.concat(wsKids, ", "))
end)
if not okHead then
	out("FEHLER Kopf: " .. tostring(errHead))
end

-- Spieler ----------------------------------------------------------------------
local okPlayers, errPlayers = pcall(function()
	local list = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= lp then
			table.insert(list, p)
		end
	end
	out("Andere Spieler: " .. #list)
	for i = 1, math.min(#list, 10) do
		local p = list[i]
		local char = p.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local attrs = {}
		for k, v in pairs(p:GetAttributes()) do
			if #attrs < 8 then
				table.insert(attrs, k .. "=" .. tostring(v))
			end
		end
		local parts = {}
		if char then
			for _, c in ipairs(char:GetChildren()) do
				if c:IsA("BasePart") or c:IsA("Accoutrement") then
					table.insert(parts, c.Name)
					if #parts >= 8 then
						break
					end
				end
			end
		end
		out(string.format(
			"SP %s | Team=%s | TeamColor=%s | Neutral=%s | Char=%s | Humanoid=%s | HP=%s | Teile: %s | Attr: %s",
			p.Name,
			tostring(p.Team and p.Team.Name),
			tostring(p.TeamColor and p.TeamColor.Name),
			tostring(p.Neutral),
			char and char.Name or "nil",
			hum and hum.RigType.Name or "nil",
			hum and tostring(math.floor(hum.Health)) or "-",
			table.concat(parts, ","),
			table.concat(attrs, ",")
		))
	end
end)
if not okPlayers then
	out("FEHLER Spieler: " .. tostring(errPlayers))
end

-- Waffen / Tools ---------------------------------------------------------------
local function dumpTools(tag)
	local ok, err = pcall(function()
		local items = {}
		local backpack = lp:FindFirstChildOfClass("Backpack")
		local char = lp.Character
		for _, container in ipairs({ backpack, char }) do
			if container then
				for _, t in ipairs(container:GetChildren()) do
					if t:IsA("Tool") then
						local kids = {}
						for _, c in ipairs(t:GetChildren()) do
							table.insert(kids, c.Name .. ":" .. c.ClassName)
							if #kids >= 14 then
								break
							end
						end
						local attrs = {}
						for k, v in pairs(t:GetAttributes()) do
							if #attrs < 8 then
								table.insert(attrs, k .. "=" .. tostring(v))
							end
						end
						table.insert(items, string.format(
							"%s (%s) [%s] {%s}",
							t.Name,
							container == char and "ausgerüstet" or "Backpack",
							table.concat(kids, ", "),
							table.concat(attrs, ", ")
						))
					end
				end
			end
		end
		out(tag .. " TOOLS (" .. #items .. "):")
		for _, line in ipairs(items) do
			out("  " .. line)
		end
	end)
	if not ok then
		out("FEHLER Tools: " .. tostring(err))
	end
end
dumpTools("VORHER")

-- Logger für Remote-Aufrufe und Raycasts ---------------------------------------
local function summarize(v)
	local t = typeof(v)
	if t == "Vector3" then
		return string.format("V3(%.1f, %.1f, %.1f)", v.X, v.Y, v.Z)
	elseif t == "Instance" then
		return "Inst:" .. v:GetFullName()
	elseif t == "CFrame" then
		local p = v.Position
		return string.format("CFrame(%.1f, %.1f, %.1f)", p.X, p.Y, p.Z)
	elseif t == "table" then
		local parts = {}
		for i, x in ipairs(v) do
			if i > 4 then
				table.insert(parts, "…")
				break
			end
			table.insert(parts, summarize(x))
		end
		return "{" .. table.concat(parts, ", ") .. "}"
	elseif t == "string" then
		return '"' .. string.sub(v, 1, 28) .. '"'
	elseif t == "EnumItem" then
		return "Enum." .. tostring(v)
	end
	local s = tostring(v)
	if #s > 28 then
		s = string.sub(s, 1, 28) .. "…"
	end
	return s .. ":" .. t
end

local callStats = {}
local callOrder = {}
local rayLogged = 0

local function logCall(method, self, args)
	local sig = method .. " " .. self:GetFullName() .. " #" .. #args
	local entry = callStats[sig]
	if not entry then
		entry = { count = 0 }
		callStats[sig] = entry
		table.insert(callOrder, sig)
		local parts = {}
		for i = 1, math.min(#args, 6) do
			table.insert(parts, summarize(args[i]))
		end
		if #args > 6 then
			table.insert(parts, "...(" .. #args .. " Argumente)")
		end
		out("CALL " .. sig .. ": " .. table.concat(parts, ", "))
	end
	entry.count += 1
end

local hookOk, hookErr = pcall(function()
	local mt = getrawmetatable(game)
	local oldNamecall = mt.__namecall
	setreadonly(mt, false)
	mt.__namecall = newcclosure(function(self, ...)
		local method = getnamecallmethod()
		local args = { ... }
		if method == "FireServer" or method == "InvokeServer" then
			if typeof(self) == "Instance" then
				pcall(logCall, method, self, args)
			end
		elseif method == "Raycast" or method == "FindPartOnRay" or method == "FindPartOnRayWithIgnoreList" or method == "FindPartOnRayWithWhitelist" or method == "RaycastWithParams" then
			if rayLogged < 10 then
				rayLogged += 1
				pcall(function()
					local parts = {}
					for i = 1, math.min(#args, 3) do
						table.insert(parts, summarize(args[i]))
					end
					out("RAY " .. method .. " #" .. #args .. ": " .. table.concat(parts, ", "))
				end)
			end
		end
		return oldNamecall(self, ...)
	end)
	setreadonly(mt, true)
end)
if hookOk then
	out("LOGGER AKTIV – jetzt 30 Sekunden schießen, nachladen, Waffe wechseln …")
else
	out("HOOK FEHLER: " .. tostring(hookErr))
end

task.delay(30, function()
	local ok, err = pcall(function()
		dumpTools("NACHHER")
		out("AUSWERTUNG (30 s):")
		for _, sig in ipairs(callOrder) do
			out(string.format("  %dx  %s", callStats[sig].count, sig))
		end
		if #callOrder == 0 then
			out("  keine Remote-Aufrufe – Skript neu starten und sofort schießen.")
		end
		out("FERTIG – Screenshots von diesem Fenster schicken (oben, Mitte, unten scrollen).")
	end)
	if not ok then
		print("[GW-DUMP] Fehler Ende: " .. tostring(err))
	end
end)
