-- ProRiders Auto Farm v6 - Loader (WindUI, 3 Routen, Pathfinding, Bremsen, Routen-Linie)
-- Laedt die 5 Teile aus diesem Repository und fuehrt sie zusammen aus.

local BASE = "https://raw.githubusercontent.com/leo3229/proriders-autofarm/main/"
local PARTS = 5

local sources = {}
for index = 1, PARTS do
	local url = BASE .. "parts/part" .. index .. ".lua"
	local ok, source = pcall(function()
		return game:HttpGet(url, true)
	end)
	if not ok or type(source) ~= "string" or source == "" then
		warn("ProRiders Auto Farm: Teil " .. index .. " konnte nicht geladen werden: " .. tostring(source))
		return
	end
	sources[index] = source
end

local chunk, compileError = loadstring(table.concat(sources, ""))
if not chunk then
	warn("ProRiders Auto Farm: Syntaxfehler: " .. tostring(compileError))
	return
end
chunk()
