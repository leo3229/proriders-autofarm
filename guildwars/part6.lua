-- ============================================================================
--  ASTRO HUB · v5.0 · Teil 6/6 · Silent Aim (Hook auf Remotes.TirArme)
--  Faengt FireServer auf ReplicatedStorage.Remotes.TirArme ab und schreibt die
--  Schussrichtung auf das Ziel im Silent-Feld um (Vektor, CFrame oder Teil).
-- ============================================================================

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local lp = Players.LocalPlayer

local State = Astro.State
local P = Astro.PALETTE
local api = Astro.api

local REMOTE_NAME = "TirArme"
local HOOK_NOTE = "wartet auf Schuss"
local hookMode = "aus"
local hits = 0
local notified = false
local badFormat = false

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

local function findSilentTarget(cam)
	local viewport = cam.ViewportSize
	local cx, cy = viewport.X * 0.5, viewport.Y * 0.5
	local fovPx = State.silentFov * (viewport.Y / 720)
	local camPos = cam.CFrame.Position
	local best, bestPoint, bestName = nil, nil, nil
	local bestScore = math.huge
	for _, target in ipairs(api.getTargets()) do
		if not (State.silentTeam and api.isTeammate(target.player)) then
			local dist = (target.root.Position - camPos).Magnitude
			if dist <= State.silentRange then
				local point = api.aimPointFor(target.model, target.root, target.head, State.silentPart)
				local sp = cam:WorldToViewportPoint(point)
				if sp.Z and sp.Z > 0.1 then
					local dx, dy = sp.X - cx, sp.Y - cy
					local px = math.sqrt(dx * dx + dy * dy)
					if px <= fovPx then
						local score = px + dist * 0.02
						if score < bestScore and ((not State.silentWall) or api.hasLineOfSight(camPos, point, target.model)) then
							bestScore = score
							best, bestPoint = target, point
							bestName = target.player and target.player.Name or target.model.Name
						end
					end
				end
			end
		end
	end
	if not best then
		return nil
	end
	return bestPoint, bestName, targetPartFor(best.model, best.root, best.head, State.silentPart)
end

-- Schreibt die Zielrichtung in die TirArme-Argumente um.
-- Rueckgabe: true, wenn mindestens ein Argument umgelenkt wurde.
local function rewriteShotArgs(args, n)
	local cam = Workspace.CurrentCamera
	if not cam then
		return false
	end
	local okT, target, targetName, targetPart = pcall(findSilentTarget, cam)
	if not okT then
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
	local vecSlots, cfSlots, instSlots = {}, {}, {}
	for i = 1, n do
		local v = args[i]
		local t = typeof(v)
		if t == "Vector3" then
			vecSlots[#vecSlots + 1] = { holder = args, key = i, v = v }
		elseif t == "CFrame" then
			cfSlots[#cfSlots + 1] = { holder = args, key = i, v = v }
		elseif t == "table" then
			pcall(function()
				for k, sub in pairs(v) do
					local st = typeof(sub)
					if st == "Vector3" then
						vecSlots[#vecSlots + 1] = { holder = v, key = k, v = sub }
					elseif st == "CFrame" then
						cfSlots[#cfSlots + 1] = { holder = v, key = k, v = sub }
					end
				end
			end)
		elseif t == "Instance" then
			local owner = ownerOf(v)
			if owner and owner ~= lp then
				instSlots[#instSlots + 1] = { holder = args, key = i }
			end
		end
	end
	if #vecSlots == 0 and #cfSlots == 0 and #instSlots == 0 then
		local sig = argsSignature(args, n)
		HOOK_NOTE = "Format? " .. sig
		if not badFormat then
			badFormat = true
			print("[Astro Hub] Silent Aim: TirArme-Argumente unerwartet: " .. sig)
		end
		return false
	end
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
	if aimDir.Magnitude < 0.001 then
		return false
	end
	local unit = aimDir.Unit
	local changed = 0
	for _, slot in ipairs(dirSlots) do
		if pcall(function() slot.holder[slot.key] = unit end) then
			changed += 1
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
	for _, slot in ipairs(instSlots) do
		if targetPart and pcall(function() slot.holder[slot.key] = targetPart end) then
			changed += 1
		end
	end
	if changed == 0 then
		HOOK_NOTE = "nichts umgelenkt (" .. argsSignature(args, n) .. ")"
		return false
	end
	hits += 1
	HOOK_NOTE = string.format("OK -> %s (%d Arg)", tostring(targetName), changed)
	if not notified then
		notified = true
		if Astro.notify then
			pcall(Astro.notify, "Silent Aim", "Schuss wird auf " .. tostring(targetName) .. " umgelenkt", P.green)
		end
		print("[Astro Hub] Silent Aim greift: " .. tostring(targetName) .. " (" .. changed .. " Arg)")
	end
	return true
end

local oldNamecall = nil

local function runShotHook(self, ...)
	if State.silentOn then
		local n = select("#", ...)
		local args = { ... }
		local okR, changed = pcall(rewriteShotArgs, args, n)
		if not okR then
			HOOK_NOTE = "Fehler: " .. clip(changed, 80)
		elseif changed == true then
			return oldNamecall(self, table.unpack(args, 1, n))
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
			if getMethod() == "FireServer" and not isCaller() then
				local okName, isTarget = pcall(function()
					return self.Name == REMOTE_NAME
				end)
				if okName and isTarget then
					return runShotHook(self, ...)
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
	return "Silent: " .. (if State.silentOn then "AN" else "AUS") .. " | Hook: " .. hookMode .. " | OK: " .. tostring(hits) .. " | " .. HOOK_NOTE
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
