-- ============================================================================
--  ASTRO HUB · v6.0 · Teil 6/6 · Silent Aim (TirArme, Treffer-Remotes, Raycast)
--  Schreibt Schuss- und Treffer-Argumente auf das Ziel im Silent-Feld um.
-- ============================================================================

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local lp = Players.LocalPlayer

local State = Astro.State
local P = Astro.PALETTE
local api = Astro.api

local SHOT_REMOTES = {
	TirArme = true,
	ToucheArme = true,
	Roquette = true,
	CouteauLancer = true,
	CoupPoing = true,
	StandTirHit = true,
}
local HIT_REMOTES = { ToucheArme = true, StandTirHit = true }

local HOOK_NOTE = "wartet auf Schuss"
local hookMode = "aus"
local notified = false
local totalCalls = 0
local changedCalls = 0
local hitCalls = 0
local hitChanged = 0
local rayHits = 0
local seenRemote = {}
local unknownSig = {}

local function clip(t, n)
	t = tostring(t)
	if #t > n then
		return string.sub(t, 1, n) .. "..."
	end
	return t
end

-- Spieler hinter einem Modell/Teil finden (fuer Instanz-Argumente)
local function ownerOf(inst)
	local ok, owner = pcall(function()
		if inst:IsA("Player") then
			return inst
		end
		local cur = inst
		if cur:IsA("Model") then
			return Players:GetPlayerFromCharacter(cur)
		end
		for _ = 1, 5 do
			cur = cur.Parent
			if cur == nil then
				return nil
			end
			if cur:IsA("Model") then
				local p = Players:GetPlayerFromCharacter(cur)
				if p then
					return p
				end
			end
		end
		return nil
	end)
	if ok then
		return owner
	end
	return nil
end

local function argsSignature(args, n)
	if n == 0 then
		return "keine Args"
	end
	local parts = {}
	for i = 1, n do
		if i > 6 then
			parts[#parts + 1] = "..."
			break
		end
		parts[#parts + 1] = typeof(args[i])
	end
	return table.concat(parts, ", ")
end

local function describeArgs(args, n)
	local parts = {}
	for i = 1, n do
		if i > 6 then
			parts[#parts + 1] = "..."
			break
		end
		local v = args[i]
		local t = typeof(v)
		local txt
		if t == "Vector3" then
			txt = string.format("V3(%.1f, %.1f, %.1f)", v.X, v.Y, v.Z)
		elseif t == "CFrame" then
			local pos = v.Position
			txt = string.format("CF(%.1f, %.1f, %.1f)", pos.X, pos.Y, pos.Z)
		elseif t == "Instance" then
			txt = tostring(v.ClassName) .. ":" .. tostring(v.Name)
		elseif t == "string" then
			txt = '"' .. string.sub(tostring(v), 1, 30) .. '"'
		elseif t == "table" then
			txt = "{Tabelle}"
		else
			txt = tostring(v)
		end
		parts[#parts + 1] = tostring(t) .. "=" .. clip(txt, 60)
	end
	return table.concat(parts, "; ")
end

local function nearOtherBody(pos)
	for _, target in ipairs(api.getTargets()) do
		local char = target.model
		for _, name in ipairs({ "Head", "UpperTorso", "LowerTorso", "HumanoidRootPart" }) do
			local part = char:FindFirstChild(name)
			if part and part:IsA("BasePart") and (part.Position - pos).Magnitude <= 3 then
				return true
			end
		end
	end
	return false
end

local function targetPartFor(char, root, head, partName)
	if partName == "Kopf" and head then
		return head
	end
	if partName == "Brust" then
		local torso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
		if torso and torso:IsA("BasePart") then
			return torso
		end
	end
	return root
end

-- Liefert: Punkt, Name, Teil, Modell, Spieler
local function findSilentTarget(cam)
	local viewport = cam.ViewportSize
	local cx, cy = viewport.X * 0.5, viewport.Y * 0.5
	local fovPx = State.silentFov * (viewport.Y / 720)
	local camPos = cam.CFrame.Position
	local best, bestPoint, bestName = nil, nil, nil
	local bestScore = math.huge
	for _, target in ipairs(api.getTargets()) do
		if not (State.silentTeam and api.isTeammate(target.player)) then
			pcall(function()
				local dist = (target.root.Position - camPos).Magnitude
				if dist > State.silentRange then
					return
				end
				local point = api.aimPointFor(target.model, target.root, target.head, State.silentPart)
				local sp = cam:WorldToViewportPoint(point)
				if not (sp.Z and sp.Z > 0.1) then
					return
				end
				local dx, dy = sp.X - cx, sp.Y - cy
				local px = math.sqrt(dx * dx + dy * dy)
				if px > fovPx then
					return
				end
				local score = px + dist * 0.02
				if score >= bestScore then
					return
				end
				if State.silentWall and not api.hasLineOfSight(camPos, point, target.model) then
					return
				end
				bestScore = score
				best, bestPoint = target, point
				bestName = target.player and target.player.Name or target.model.Name
			end)
		end
	end
	if not best then
		return nil
	end
	return bestPoint, bestName, targetPartFor(best.model, best.root, best.head, State.silentPart), best.model, best.player
end

-- Schreibt Ziel in die Argumente eines Schuss-/Treffer-Remotes um.
-- Rueckgabe: true, wenn mindestens ein Argument umgelenkt wurde.
local function rewriteShotArgs(args, n, remoteName)
	local cam = Workspace.CurrentCamera
	if not cam then
		return false
	end
	local okF, target, targetName, targetPart, targetModel, targetPlayer = pcall(findSilentTarget, cam)
	if not okF then
		HOOK_NOTE = "Fehler: " .. clip(target, 80)
		return false
	end
	if not target then
		HOOK_NOTE = "kein Ziel im Silent-Feld"
		return false
	end
	local camPos = cam.CFrame.Position
	local handlePos = nil
	do
		local okH, hp = pcall(function()
			local char = lp.Character
			local tool = char and char:FindFirstChildOfClass("Tool")
			local handle = tool and tool:FindFirstChild("Handle")
			if handle and handle:IsA("BasePart") then
				return handle.Position
			end
			return nil
		end)
		if okH then
			handlePos = hp
		end
	end

	local vecSlots, cfSlots, instSlots, strSlots = {}, {}, {}, {}
	for i = 1, n do
		local v = args[i]
		local t = typeof(v)
		if t == "Vector3" then
			vecSlots[#vecSlots + 1] = { holder = args, key = i, v = v }
		elseif t == "CFrame" then
			cfSlots[#cfSlots + 1] = { holder = args, key = i, v = v }
		elseif t == "string" then
			strSlots[#strSlots + 1] = { holder = args, key = i, v = v }
		elseif t == "table" then
			pcall(function()
				for k, sub in pairs(v) do
					local st = typeof(sub)
					if st == "Vector3" then
						vecSlots[#vecSlots + 1] = { holder = v, key = k, v = sub }
					elseif st == "CFrame" then
						cfSlots[#cfSlots + 1] = { holder = v, key = k, v = sub }
					elseif st == "string" then
						strSlots[#strSlots + 1] = { holder = v, key = k, v = sub }
					end
				end
			end)
		elseif t == "Instance" then
			local kind, owner = "other", nil
			local okI, k, o = pcall(function()
				if v:IsA("Player") then
					return "player", v
				end
				if v:IsA("Model") then
					return "model", Players:GetPlayerFromCharacter(v)
				end
				if v:IsA("BasePart") then
					return "part", ownerOf(v)
				end
				return "other", ownerOf(v)
			end)
			if okI then
				kind, owner = k, o
			end
			if owner and owner ~= lp then
				instSlots[#instSlots + 1] = { holder = args, key = i, kind = kind }
			end
		end
	end

	local changed = 0

	-- Spielername als Text (z. B. "SpielerX" oder DisplayName)
	for _, slot in ipairs(strSlots) do
		local s = slot.v
		if s ~= "" and s ~= targetName then
			for _, t in ipairs(api.getTargets()) do
				local tp = t.player
				if tp and tp ~= lp and (s == tp.Name or (tp.DisplayName and tp.DisplayName ~= "" and s == tp.DisplayName)) then
					local replacement = targetName
					if targetPlayer and s == tp.DisplayName and targetPlayer.DisplayName and targetPlayer.DisplayName ~= "" and targetPlayer.DisplayName ~= targetPlayer.Name then
						replacement = targetPlayer.DisplayName
					end
					if pcall(function() slot.holder[slot.key] = replacement end) then
						changed += 1
					end
					break
				end
			end
		end
	end

	-- Instanz-Argumente: Spieler, Modell oder Koerperteil eines anderen Spielers
	for _, slot in ipairs(instSlots) do
		local newVal
		if slot.kind == "player" then
			newVal = targetPlayer
		elseif slot.kind == "model" then
			newVal = targetModel
		else
			newVal = targetPart
		end
		if newVal and pcall(function() slot.holder[slot.key] = newVal end) then
			changed += 1
		end
	end

	-- Vektor-Argumente: Ursprung erkennen, Richtung/Zielpunkt ersetzen
	local origin = nil
	local dirSlots, pointSlots = {}, {}
	for _, slot in ipairs(vecSlots) do
		local v = slot.v
		local mag = math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z)
		if mag > 0.97 and mag < 1.03 then
			dirSlots[#dirSlots + 1] = slot
		elseif mag >= 3 then
			if handlePos and (v - handlePos).Magnitude <= 3.5 then
				if not origin then
					origin = v
				end
			elseif nearOtherBody(v) then
				pointSlots[#pointSlots + 1] = slot
			elseif (v - camPos).Magnitude <= 15 then
				if not origin then
					origin = v
				end
			else
				pointSlots[#pointSlots + 1] = slot
			end
		end
	end
	origin = origin or camPos
	local aimDir = target - origin
	if aimDir.Magnitude < 0.05 then
		aimDir = target - camPos
	end
	if aimDir.Magnitude >= 0.001 then
		local unit = aimDir.Unit
		for _, slot in ipairs(dirSlots) do
			if pcall(function() slot.holder[slot.key] = unit end) then
				changed += 1
			end
		end
	end
	for _, slot in ipairs(pointSlots) do
		if pcall(function() slot.holder[slot.key] = target end) then
			changed += 1
		end
	end
	for _, slot in ipairs(cfSlots) do
		local pos = slot.v.Position
		if (pos - camPos).Magnitude <= 15 or (handlePos and (pos - handlePos).Magnitude <= 3.5) then
			if pcall(function() slot.holder[slot.key] = CFrame.lookAt(pos, target) end) then
				changed += 1
			end
		end
	end

	if changed == 0 then
		local sig = argsSignature(args, n)
		HOOK_NOTE = "Format? " .. sig
		if unknownSig[remoteName] ~= sig then
			unknownSig[remoteName] = sig
			local okD, txt = pcall(describeArgs, args, n)
			if okD then
				print("[Astro Hub] Silent: " .. tostring(remoteName) .. " nicht umgelenkt -> " .. txt)
			end
		end
		return false
	end
	HOOK_NOTE = "OK -> " .. tostring(targetName) .. " (" .. changed .. " Arg)"
	if not notified then
		notified = true
		if Astro.notify then
			pcall(Astro.notify, "Silent Aim", "Schuss wird auf " .. tostring(targetName) .. " umgelenkt", P.green)
		end
		print("[Astro Hub] Silent Aim greift: " .. tostring(remoteName) .. " -> " .. tostring(targetName))
	end
	return true
end

local oldNamecall = nil

local function runShotHook(self, remoteName, ...)
	local n = select("#", ...)
	local args = { ... }
	totalCalls += 1
	if HIT_REMOTES[remoteName] then
		hitCalls += 1
	end
	if not seenRemote[remoteName] then
		seenRemote[remoteName] = true
		local okD, txt = pcall(describeArgs, args, n)
		if okD then
			print("[Astro Hub] Silent: " .. tostring(remoteName) .. " erkannt -> " .. txt)
		end
	end
	if not State.silentOn then
		return oldNamecall(self, ...)
	end
	local okR, changed = pcall(rewriteShotArgs, args, n, remoteName)
	if not okR then
		HOOK_NOTE = "Fehler: " .. clip(changed, 80)
	elseif changed == true then
		changedCalls += 1
		if HIT_REMOTES[remoteName] then
			hitChanged += 1
		end
		return oldNamecall(self, table.unpack(args, 1, n))
	end
	return oldNamecall(self, ...)
end

-- Raycast des Clients: Schuss-Rays (lang, nicht senkrecht, nah an Kamera/Waffe)
-- werden auf das Ziel umgebogen. Boden-Checks (senkrecht) bleiben unberuehrt.
local function stripFilter(params, model)
	if not params or not model then
		return
	end
	pcall(function()
		local list = params.FilterDescendantsInstances
		if type(list) ~= "table" then
			return
		end
		local out, removed = {}, false
		for _, v in ipairs(list) do
			if v == model then
				removed = true
			else
				out[#out + 1] = v
			end
		end
		if removed then
			params.FilterDescendantsInstances = out
		end
	end)
end

local function handleRaycast(self, ...)
	local n = select("#", ...)
	if n < 2 then
		return oldNamecall(self, ...)
	end
	local args = { ... }
	local origin, direction = args[1], args[2]
	if typeof(origin) == "Vector3" and typeof(direction) == "Vector3" then
		local len = direction.Magnitude
		if len >= 20 and len <= 5000 then
			local dirY = math.abs(direction.Y / len)
			if dirY < 0.92 then
				local cam = Workspace.CurrentCamera
				local nearShot = false
				if cam then
					nearShot = (origin - cam.CFrame.Position).Magnitude <= 7
					if not nearShot then
						local okH, hp = pcall(function()
							local char = lp.Character
							local tool = char and char:FindFirstChildOfClass("Tool")
							local handle = tool and tool:FindFirstChild("Handle")
							if handle and handle:IsA("BasePart") then
								return handle.Position
							end
							return nil
						end)
						if okH and hp and (origin - hp).Magnitude <= 4 then
							nearShot = true
						end
					end
				end
				if nearShot and cam then
					local okF, point, targetName, targetPart, targetModel = pcall(findSilentTarget, cam)
					if okF and point then
						local nd = point - origin
						if nd.Magnitude > 1.5 then
							stripFilter(args[3], targetModel)
							args[2] = nd.Unit * len
							rayHits += 1
							HOOK_NOTE = "Raycast -> " .. tostring(targetName)
							return oldNamecall(self, table.unpack(args, 1, n))
						end
					end
				end
			end
		end
	end
	return oldNamecall(self, ...)
end

local function installHook()
	if type(hookmetamethod) ~= "function" and type(getrawmetatable) ~= "function" then
		hookMode = "aus (keine Hook-Funktion)"
		return
	end
	if type(getnamecallmethod) ~= "function" then
		hookMode = "aus (getnamecallmethod fehlt)"
		return
	end
	local ok, err = pcall(function()
		local newClosure = (type(newcclosure) == "function") and newcclosure or function(f) return f end
		local isCaller = (type(checkcaller) == "function") and checkcaller or function() return false end
		local getMethod = getnamecallmethod
		local handler = newClosure(function(self, ...)
			local method = getMethod()
			if method == "FireServer" or method == "InvokeServer" then
				if not isCaller() then
					local okName, name = pcall(function()
						return self.Name
					end)
					if okName and SHOT_REMOTES[name] then
						return runShotHook(self, name, ...)
					end
				end
			elseif method == "Raycast" then
				if State.silentOn and not isCaller() then
					return handleRaycast(self, ...)
				end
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
		HOOK_NOTE = "Hook-Fehler: " .. clip(err, 80)
	end
end

Astro.silentStatus = function()
	return string.format("Silent: %s | Hook: %s | Schuss %d/%d | Treffer %d/%d | Ray %d | %s", State.silentOn and "AN" or "AUS", hookMode, totalCalls, changedCalls, hitCalls, hitChanged, rayHits, HOOK_NOTE)
end

Astro.uninstallSilent = function()
	if oldNamecall and type(hookmetamethod) == "function" then
		pcall(function()
			hookmetamethod(game, "__namecall", oldNamecall)
		end)
		oldNamecall = nil
	end
end

installHook()
