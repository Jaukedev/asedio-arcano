-- En línea, solo con mensajes de addon (nada de servidores externos).
--
-- Fila 1v1: los que buscan entran a un canal oculto y avisan "Q" cada 8 s ahí, a su grupo y a su
-- hermandad (YELL no existe para addons en el cliente moderno de Forever). Para un amigo: /asedio retar Nombre (le llega por susurro).
-- Cada búsqueda lleva un número al azar (Q puntaje versión número): con eso te reconoces aunque el
-- servidor escriba tu nombre distinto, y el de número menor invita: I → Y → G.
-- Así nunca se invitan los dos a la vez, y si alguien ya está con otro responde N.
-- Partida: A ataque, K caída, B foto del tablero, F final, X abandono.
-- Grupo: el que invita manda S al grupo, los que aceptan responden J, y a los 10 s P arranca.

local _, ns = ...
ns = ns or {}
local C = ns.Core
local N = {}
ns.Net = N

N.state = "idle" -- idle | searching | pending
N.EVERY = 8
N.PENDING_FOR = 5
N.GROUP_WAIT = 10

-- Un envío que falla (canal, cuenta de prueba, bloqueo del juego) no corta la búsqueda: se avisa una vez
local warned = false
N.last, N.echo, N.heard = {}, {}, 0 -- para /asedio red: resultado de cada envío, eco propio, avisos de otros
local function sendTo(msg, kind, target)
	local ok, res = pcall(C_ChatInfo.SendAddonMessage, C.PREFIX, msg, kind, target)
	N.last[kind] = ok and (res == nil or res == true or res == 0) and "ok" or tostring(res)
	if not ok and not warned then
		warned = true
		C.Say(ns.L["no se pudo enviar un mensaje (%s): %s"]:format(tostring(kind), tostring(res)))
	end
end

local function groupKind() return IsInRaid and IsInRaid() and "RAID" or "PARTY" end

function N.Init()
	C_ChatInfo.RegisterAddonMessagePrefix(C.PREFIX)
	C.On("CHAT_MSG_ADDON", N.OnMessage)
end

local function hideChannel()
	for i = 1, (NUM_CHAT_WINDOWS or 1) do
		local f = _G["ChatFrame" .. i]
		if f and ChatFrame_RemoveChannel then ChatFrame_RemoveChannel(f, C.CHANNEL) end
	end
end

local function announce()
	if N.pending and GetTime() - N.pending.since > N.PENDING_FOR then
		N.pending, N.state = nil, "searching"
	end
	if N.state ~= "searching" then return end
	local msg = ("Q %d %d %d"):format(ns.db.rating, C.VERSION, N.token)
	local id = GetChannelName(C.CHANNEL)
	if id and id > 0 then
		sendTo(msg, "CHANNEL", id)
	else
		JoinTemporaryChannel(C.CHANNEL) -- no entró (o lo sacaron): vuelve a intentar
		hideChannel()
	end
	if IsInGroup and IsInGroup() then sendTo(msg, groupKind()) end
	if IsInGuild and IsInGuild() then sendTo(msg, "GUILD") end
	if N.rival then sendTo(msg, "WHISPER", N.rival) end
end

function N.Search()
	if ns.Match.Active() and ns.Match.cur.mode ~= "bot" and ns.Match.cur.mode ~= "solo" then
		C.Say(ns.L["termina primero la partida en curso."])
		return
	end
	if N.state ~= "idle" then return end
	N.state = "searching"
	N.since = GetTime()
	N.token = math.random(1, 2147483000)
	JoinTemporaryChannel(C.CHANNEL)
	hideChannel()
	N.ticker = C_Timer.NewTicker(N.EVERY, announce)
	announce()
	C_Timer.After(1.5, function() hideChannel(); announce() end)
	if ns.UI then ns.UI.OnSearch(true) end
end

function N.Cancel()
	if N.ticker then N.ticker:Cancel(); N.ticker = nil end
	if N.state ~= "idle" then LeaveChannelByName(C.CHANNEL) end
	N.state, N.pending, N.rival = "idle", nil, nil
	if ns.UI then ns.UI.OnSearch(false) end
end

local function startWith(name, seed, rating)
	N.Cancel()
	if ns.Match.cur and not ns.Match.cur.finished then ns.Match.Leave() end -- dejar el bot o el récord
	ns.Match.StartNet(seed, { { name = name, rating = rating } }, "WHISPER")
end

-- Retar a alguien por su nombre (o a tu objetivo): entra a la fila y le avisa por susurro
function N.Challenge(name)
	if (not name or name == "") and UnitExists and UnitExists("target") and UnitIsPlayer("target") then
		local n, realm = UnitName("target")
		name = realm and realm ~= "" and (n .. " " .. realm) or n
	end
	name = name and name:gsub("_", " ")
	if not name or name == "" then C.Say(ns.L["escribe /asedio retar Nombre, o selecciona a tu amigo."]); return end
	if N.state == "idle" then N.Search() end
	if N.state ~= "searching" then return end
	N.rival = name
	sendTo(("Q %d %d"):format(ns.db.rating, C.VERSION), "WHISPER", name)
	C.Say(ns.L["retaste a %s. Tiene que buscar partida o retarte también."]:format(name))
end

-- /asedio red: qué funciona de la red (para saber por qué no aparece nadie)
function N.Status()
	local id = GetChannelName(C.CHANNEL)
	local L = ns.L
	local function yes(b) return b and ("|cff7fff7f" .. L["sí"] .. "|r") or ("|cffff6060" .. L["no"] .. "|r") end
	C.Say(L["tú: %s · estado: %s · versión de la red: %d"]:format(C.Me(), N.state, C.VERSION))
	C.Say(L["canal oculto: %s · tu aviso volvió por el canal: %s"]:format(id and id > 0 and ("|cff7fff7f#" .. id .. "|r") or ("|cffff6060" .. L["no entraste"] .. "|r"), yes(N.echo.CHANNEL)))
	C.Say(L["grupo: %s · hermandad: %s · avisos de otros: %d%s"]:format(yes(IsInGroup and IsInGroup()), yes(IsInGuild and IsInGuild()), N.heard,
		N.lastHeard and L[" (último: %s)"]:format(N.lastHeard) or ""))
	local parts = {}
	for kind, r in pairs(N.last) do parts[#parts + 1] = kind .. " " .. r end
	if #parts > 0 then C.Say(L["últimos envíos: "] .. table.concat(parts, " · ")) end
	if N.state == "idle" then C.Say(L["busca partida (1v1 en fila) y vuelve a escribir /asedio red en unos segundos."]) end
end

-- Envío durante la partida
function N.Send(m, ...)
	local parts = { ... }
	for i = 1, #parts do parts[i] = tostring(parts[i]) end
	local msg = table.concat(parts, " ")
	if m.transport == "WHISPER" then
		sendTo(msg, "WHISPER", m.order[1])
	else
		sendTo(msg, m.transport)
	end
end

-- Grupo
function N.GroupInvite()
	if not (IsInGroup and IsInGroup()) then C.Say(ns.L["necesitas estar en grupo."]); return end
	local seed = math.random(1, 2147483000)
	N.group = { leader = C.Me(), seed = seed, joined = {} }
	sendTo("S " .. seed, groupKind())
	C.Say(ns.L["invitaste a tu grupo a un asedio. Empieza en %d segundos."]:format(N.GROUP_WAIT))
	C_Timer.After(N.GROUP_WAIT, function()
		local grp = N.group
		if not grp or grp.leader ~= C.Me() or grp.seed ~= seed then return end
		N.group = nil
		if #grp.joined == 0 then C.Say(ns.L["nadie se unió."]); return end
		local names = { C.Enc(C.Me()) }
		for _, n in ipairs(grp.joined) do names[#names + 1] = C.Enc(n) end
		sendTo("P " .. seed .. " " .. table.concat(names, ","), groupKind())
		local rivals = {}
		for _, n in ipairs(grp.joined) do rivals[#rivals + 1] = { name = n } end
		N.Cancel()
		ns.Match.StartNet(seed, rivals, groupKind())
	end)
end

function N.JoinGroup()
	local inv = N.invite
	if not inv then return end
	sendTo("J " .. inv.seed, groupKind())
	inv.joined = true
	C.Say(ns.L["te uniste. Espera a que empiece."])
end

local function words(text)
	local t = {}
	for w in text:gmatch("%S+") do t[#t + 1] = w end
	return t
end

function N.OnMessage(prefix, text, kind, sender)
	if prefix ~= C.PREFIX or not text then return end
	sender = C.Short(sender)
	local me = C.Me()
	-- mi propio aviso vuelve (por el canal, el grupo o la hermandad): prueba de que ese camino anda
	local tok = text:match("^Q %d+ %d+ (%d+)")
	if tok and tonumber(tok) == N.token then N.echo[kind] = true; return end
	if sender == me then return end
	local w = words(text)
	local cmd = w[1]

	if cmd == "Q" then
		local token = tonumber(w[4])
		if token and token == N.token then N.echo[kind] = true; return end -- mi propio aviso
		if tonumber(w[3]) ~= C.VERSION then return end
		N.heard, N.lastHeard = N.heard + 1, sender
		if N.state == "idle" and kind == "WHISPER" then
			C.Say(ns.L["%s te reta a un asedio: escribe /asedio retar %s"]:format(sender, sender))
			return
		end
		if N.state ~= "searching" then return end
		if (token and N.token < token) or (not token and me < sender) then
			local seed = math.random(1, 2147483000)
			N.state = "pending"
			N.pending = { with = sender, seed = seed, rating = tonumber(w[2]), since = GetTime() }
			sendTo(("I %d %d"):format(seed, ns.db.rating), "WHISPER", sender)
		end
	elseif cmd == "I" then
		if N.state == "searching" then
			N.state = "pending"
			N.pending = { with = sender, seed = tonumber(w[2]), rating = tonumber(w[3]), since = GetTime() }
			sendTo("Y " .. w[2], "WHISPER", sender)
		else
			sendTo("N", "WHISPER", sender)
		end
	elseif cmd == "Y" then
		local p = N.pending
		if N.state == "pending" and p and p.with == sender and tonumber(w[2]) == p.seed then
			sendTo("G " .. p.seed, "WHISPER", sender)
			startWith(sender, p.seed, p.rating)
		else
			sendTo("N", "WHISPER", sender)
		end
	elseif cmd == "G" then
		local p = N.pending
		if N.state == "pending" and p and p.with == sender and tonumber(w[2]) == p.seed then
			startWith(sender, p.seed, p.rating)
		end
	elseif cmd == "N" then
		if N.pending and N.pending.with == sender then N.pending, N.state = nil, "searching" end
	elseif cmd == "S" then
		N.invite = { leader = sender, seed = tonumber(w[2]) }
		if ns.UI then ns.UI.GroupInvite(sender) end
	elseif cmd == "J" then
		local grp = N.group
		if grp and grp.leader == me and tonumber(w[2]) == grp.seed then
			for _, n in ipairs(grp.joined) do if n == sender then return end end
			grp.joined[#grp.joined + 1] = sender
			C.Say(ns.L["%s se unió al asedio."]:format(sender))
		end
	elseif cmd == "P" then
		local inv = N.invite
		if not inv or not inv.joined or inv.leader ~= sender or tonumber(w[2]) ~= inv.seed then return end
		N.invite = nil
		local rivals, inList = {}, false
		for n in (w[3] or ""):gmatch("[^,]+") do
			n = C.Dec(n)
			if n == me then inList = true else rivals[#rivals + 1] = { name = n } end
		end
		if not inList then return end
		N.Cancel()
		if ns.Match.cur and not ns.Match.cur.finished then ns.Match.Leave() end
		ns.Match.StartNet(inv.seed, rivals, groupKind())
	else
		ns.Match.OnNet(sender, cmd, w[2], w[3], w[4])
	end
end
