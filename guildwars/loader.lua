-- ASTRO HUB v8.4 · Loader (GUILD WARS)
-- Laedt die Teile von GitHub (mit Ersatz-Servern) und fuehrt sie zusammen aus.
local BASES = {
	"https://raw.githubusercontent.com/leo3229/proriders-autofarm/main/guildwars/",
	"https://rawcdn.githack.com/leo3229/proriders-autofarm/main/guildwars/",
	"https://raw.githack.com/leo3229/proriders-autofarm/main/guildwars/",
	"https://github.com/leo3229/proriders-autofarm/raw/main/guildwars/",
	"https://cdn.jsdelivr.net/gh/leo3229/proriders-autofarm@main/guildwars/",
}
local PARTS = 7
-- Teile 2, 3, 4 und 7 sind unveraendert seit v8.3 und tragen weiter deren Marker.
local OLD_TAG = { [2] = "ASTRO HUB · v8.3", [3] = "ASTRO HUB · v8.3", [4] = "ASTRO HUB · v8.3", [7] = "ASTRO HUB · v8.3" }

local function fetchPart(index)
	for _, base in ipairs(BASES) do
		local ok, body = pcall(function()
			return game:HttpGet(base .. "part" .. index .. ".lua?v=84", true)
		end)
		local good = ok and type(body) == "string" and #body > 100 and (string.find(body, "ASTRO HUB · v8.4", 1, true) ~= nil or (OLD_TAG[index] ~= nil and string.find(body, OLD_TAG[index], 1, true) ~= nil))
		if good then
			return body
		end
	end
	return nil
end

local sources = {}
for index = 1, PARTS do
	local body = fetchPart(index)
	if not body then
		warn("Astro Hub: Teil " .. index .. " konnte von keinem Server geladen werden.")
		return
	end
	sources[index] = body
end

local source = table.concat(sources, "")
local chunk, compileError = loadstring(source)
if not chunk then
	warn("Astro Hub: Syntaxfehler: " .. tostring(compileError))
	return
end

local ok, runError = pcall(chunk)
if not ok then
	warn("Astro Hub: Laufzeitfehler: " .. tostring(runError))
end
