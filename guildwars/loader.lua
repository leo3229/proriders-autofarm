-- ASTRO HUB v8.0 · Loader (GUILD WARS)
-- Laedt die Teile von GitHub (mit Ersatz-Servern) und fuehrt sie zusammen aus.
local BASES = {
	"https://raw.githubusercontent.com/leo3229/proriders-autofarm/main/guildwars/",
	"https://rawcdn.githack.com/leo3229/proriders-autofarm/main/guildwars/",
	"https://raw.githack.com/leo3229/proriders-autofarm/main/guildwars/",
	"https://github.com/leo3229/proriders-autofarm/raw/main/guildwars/",
	"https://cdn.jsdelivr.net/gh/leo3229/proriders-autofarm@main/guildwars/",
}
local PARTS = 7

local function fetchPart(index)
	for _, base in ipairs(BASES) do
		local ok, body = pcall(function()
			return game:HttpGet(base .. "part" .. index .. ".lua?v=80", true)
		end)
		if ok and type(body) == "string" and #body > 100 and string.find(body, "ASTRO HUB · v8.0", 1, true) then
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
