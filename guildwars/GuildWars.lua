-- GUILD WARS · Aimbot & ESP · Loader
-- Laedt die Teile von GitHub und fuehrt sie zusammen aus.
local BASE = "https://raw.githubusercontent.com/leo3229/proriders-autofarm/main/guildwars/"
local PARTS = 2
local sources = {}
for index = 1, PARTS do
	local ok, body = pcall(function()
		return game:HttpGet(BASE .. "part" .. index .. ".lua", true)
	end)
	if not ok or type(body) ~= "string" or body == "" then
		warn("GuildWars: Teil " .. index .. " konnte nicht geladen werden: " .. tostring(body))
		return
	end
	sources[index] = body
end
local source = table.concat(sources, "")
local chunk, compileError = loadstring(source)
if not chunk then
	warn("GuildWars: Syntaxfehler: " .. tostring(compileError))
	return
end
local ok, runError = pcall(chunk)
if not ok then
	warn("GuildWars: Laufzeitfehler: " .. tostring(runError))
end
