-- Lo común: datos guardados, eventos, el comando /asedio.

local ADDON, ns = ...
ns = ns or {}
local C = {}
ns.Core = C

C.PREFIX = "AsedioA"
C.VERSION = 1

local DEFAULTS = {
	rating = 1000, wins = 0, losses = 0, draws = 0, games = 0,
	best = 0, botWins = { 0, 0, 0 }, botLevel = 2,
	suggest = true, window = {}, history = {},
}

-- En WoW Forever cada personaje tiene nombre y apellido: UnitName da los dos y el remitente de un
-- mensaje llega como "Nombre Apellido". Con solo el nombre no te reconoces y te invitas a ti mismo.
function C.Me()
	local n, s = UnitName("player")
	if s and s ~= "" then return n .. " " .. s end
	return n
end
-- "Nombre-Reino" → "Nombre" (el apellido, separado por espacio, se queda)
function C.Short(name) return name and name:match("^[^%-]+") or name end
-- Los nombres viajan sin espacios dentro de los mensajes (se separan por espacios)
function C.Enc(name) return (tostring(name):gsub(" ", "_")) end
function C.Dec(s) return s and (s:gsub("_", " ")) end

local handlers = {}
function C.On(event, f)
	handlers[event] = handlers[event] or {}
	table.insert(handlers[event], f)
	if C.frame then C.frame:RegisterEvent(event) end
end

C.frame = CreateFrame("Frame")
C.frame:SetScript("OnEvent", function(_, event, ...)
	for _, f in ipairs(handlers[event] or {}) do f(...) end
end)
C.frame:RegisterEvent("ADDON_LOADED")
C.On("ADDON_LOADED", function(name)
	if name ~= ADDON then return end
	AsedioArcanoDB = AsedioArcanoDB or {}
	for k, v in pairs(DEFAULTS) do
		if AsedioArcanoDB[k] == nil then AsedioArcanoDB[k] = type(v) == "table" and {} or v end
	end
	for i = 1, 3 do AsedioArcanoDB.botWins[i] = AsedioArcanoDB.botWins[i] or 0 end
	ns.db = AsedioArcanoDB
	if ns.Net then ns.Net.Init() end
end)

function C.Say(msg)
	DEFAULT_CHAT_FRAME:AddMessage("|cffb48cffAsedio Arcano:|r " .. msg)
end

SLASH_ASEDIOARCANO1 = "/asedio"
SlashCmdList.ASEDIOARCANO = function(arg)
	local raw = arg or ""
	arg = (arg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
	if arg == "fila" or arg == "1v1" then ns.Net.Search()
	elseif arg == "bot" then ns.Match.StartBot(ns.db.botLevel)
	elseif arg == "solo" or arg == "record" then ns.Match.StartSolo()
	elseif arg == "grupo" then ns.Net.GroupInvite()
	elseif arg:match("^retar") then ns.Net.Challenge(raw:match("[Rr]etar%s+(.-)%s*$"))
	elseif arg == "red" then ns.Net.Status()
	elseif arg == "salir" then ns.Match.Leave()
	elseif arg == "sugerir" then
		ns.db.suggest = not ns.db.suggest
		C.Say("sugerir partida al volar: " .. (ns.db.suggest and "sí" or "no"))
	else ns.UI.Toggle() end
end
