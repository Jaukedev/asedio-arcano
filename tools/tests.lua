local E, Bot = ns.Engine, ns.Bot
local function check(name, got, want)
	if got ~= want then error(name .. ": " .. tostring(got) .. " ~= " .. tostring(want), 2) end
	ok(name)
end
local function fill(g, row, except)
	for col = 1, E.W do if col ~= except then g.board[row][col] = "G" end end
end

-- misma semilla, mismas runas; otra semilla, otras
local a, b, c = E.New(42), E.New(42), E.New(43)
check("semilla igual", table.concat(a:Next(14)), table.concat(b:Next(14)))
check("semilla distinta", table.concat(a:Next(14)) ~= table.concat(c:Next(14)), true)
-- bolsa de 7: cada 7 aparecen las 7
local seen, q = {}, E.New(5)
for _ = 1, 7 do seen[q.cur.k] = true; q:HardDrop() end
local n = 0
for _ in pairs(seen) do n = n + 1 end
check("bolsa de 7", n, 7)

-- giros: 4 giros vuelven al inicio, y contra la pared empuja
for _, k in ipairs(E.KINDS) do
	local r0 = E.ROT[k][0]
	local back = {}
	for i, cell in ipairs(r0) do back[i] = cell end
	check("forma " .. k .. " cuatro celdas", #E.ROT[k][3], 4)
end
local g = E.New(1)
g.cur = { k = "I", r = 1, x = 1, y = 10 }
while g:Move(-1) do end
check("I vertical pegada a la izquierda puede girar", g:Rotate(1), true)
check("sigue dentro", g:fits(g.cur.k, g.cur.r, g.cur.x, g.cur.y), true)

-- una línea limpia no ataca; cuatro atacan 4
g = E.New(1)
local sent = 0
g.on.attack = function(n) sent = sent + n end
for r = 1, 4 do fill(g, r, 10) end
g.cur = { k = "I", r = 1, x = 8, y = 10 } -- vertical: columna x+2 = 10
g:HardDrop()
check("cuatro líneas", g.lines, 4)
check("cuatro líneas atacan 4 + tablero limpio 6", sent, 10)
check("tablero vacío", next(g.board[1]), nil)

-- dos líneas = 1, combo siguiente suma
g = E.New(1)
sent = 0
g.on.attack = function(n) sent = sent + n end
fill(g, 1, 9); fill(g, 2, 9)
g.board[1][10], g.board[2][10], g.board[1][1] = nil, nil, "G"
g.board[3][1] = "G" -- que no quede limpio
g.cur = { k = "O", r = 0, x = 9, y = 10 }
g:HardDrop()
check("dos líneas", g.lines, 2)
check("dos líneas atacan 1", sent, 1)

-- escombros: se cancelan con ataque, y si no limpias suben con hueco
g = E.New(1)
g:Receive(3, 4)
check("pendientes", g:Pending(), 3)
g.cur = { k = "O", r = 0, x = 1, y = 10 }
g:HardDrop()
check("subieron", g:Pending(), 0)
check("hueco en la columna 4", g.board[1][4], nil)
check("resto lleno", g.board[1][5], "G")
check("la O quedó encima", g.board[4][1], "O")

g = E.New(1)
sent = 0
g.on.attack = function(n) sent = sent + n end
g:Receive(2, 1)
for r = 1, 4 do fill(g, r, 10) end
g.cur = { k = "I", r = 1, x = 8, y = 10 }
g:HardDrop()
check("ataque cancela escombros", g:Pending(), 0)
check("el resto va al rival", sent, 8)

-- KO: la nueva runa no cabe
g = E.New(1)
local kos = 0
g.on.ko = function() kos = kos + 1 end
for r = 1, E.H + 2 do fill(g, r, (r % 2 == 0) and 1 or 2) end
g.cur = { k = "O", r = 0, x = 5, y = E.H + 3 }
g:Lock()
check("KO", kos, 1)
check("tablero limpio tras KO", next(g.board[1]), nil)
check("contador KO", g.kod, 1)

-- escombros que tapan la cima → KO
g = E.New(1)
kos = 0
g.on.ko = function() kos = kos + 1 end
for r = 1, E.H + E.HIDDEN - 1 do fill(g, r, 1) end
g.board[E.H + E.HIDDEN][3] = "S"
g:Receive(1, 2)
g:riseGarbage()
check("escombros derriban", kos, 1)

-- giro arcano: T girada en un hueco con 3 esquinas tapadas
g = E.New(1)
sent = 0
g.on.attack = function(n) sent = sent + n end
fill(g, 1, 5) -- fila 1 con hueco en 5
fill(g, 2, 4); g.board[2][5], g.board[2][6] = nil, nil -- fila 2 con hueco 4..6
g.board[3][4] = "G" -- techo a la izquierda
g.cur = { k = "T", r = 2, x = 4, y = 3 } -- T hacia abajo en (2,4..6)+(1,5)
check("la T cabe", g:fits("T", 2, 4, 3), true)
g.lastRotate = true
check("detecta giro arcano", g:tspin(), true)
g:Lock()
check("giro arcano doble", g.lines, 2)
check("giro arcano doble ataca 4", sent, 4)

-- caída con el tiempo y bloqueo
g = E.New(1)
local y0 = g.cur.y
g:Tick(0.85)
check("cae una fila", g.cur.y, y0 - 1)
local p = g.pieces
for _ = 1, 400 do g:Tick(0.05) end
check("se fija sola", g.pieces > p, true)
-- fin por tiempo
local overs = 0
g = E.New(1, { time = 1, on = { over = function() overs = overs + 1 end } })
g:Tick(0.5); g:Tick(0.6); g:Tick(0.1)
check("termina a tiempo", g.over and overs, 1)
check("no se mueve terminada", g:Move(1), false)

-- foto del tablero ida y vuelta
g = E.New(3)
fill(g, 1, 3); g.board[2][10] = "G"
local rows = E.Unpack(g:Snapshot())
check("foto fila 1", rows[1][3], false)
check("foto fila 1 llena", rows[1][4], true)
check("foto fila 2", rows[2][10], true)
check("foto 40 letras", #g:Snapshot(), 40)

-- el bot juega 2 minutos sin romperse y limpia líneas
for level = 1, 3 do
	local game = E.New(7 + level)
	local bot = Bot.New(game, level, E.Rng(level))
	for _ = 1, 121 * 30 do bot:Tick(1 / 30); game:Tick(1 / 30) end
	check("bot nivel " .. level .. " limpia líneas", game.lines > 5, true)
	check("bot nivel " .. level .. " terminó", game.over, true)
end
-- el archimago le gana al aprendiz casi siempre
local wins = 0
for s = 1, 6 do
	local A, B = E.New(s), E.New(s)
	A.on.attack = function(n, h) B:Receive(n, h) end
	B.on.attack = function(n, h) A:Receive(n, h) end
	local ba, bb = Bot.New(A, 3, E.Rng(s)), Bot.New(B, 1, E.Rng(s + 1))
	for _ = 1, 121 * 30 do ba:Tick(1 / 30); bb:Tick(1 / 30); A:Tick(1 / 30); B:Tick(1 / 30) end
	if B.kod > A.kod or (B.kod == A.kod and A.sent > B.sent) then wins = wins + 1 end
end
check("archimago gana", wins >= 5, true)
local A = E.New(9); local bA = Bot.New(A, 3, E.Rng(1))
for _ = 1, 121 * 30 do bA:Tick(1 / 30); A:Tick(1 / 30) end
ok("archimago solo: " .. A.lines .. " líneas, " .. A.kod .. " KO, " .. A.pieces .. " runas")

-- ===== el addon entero, con el juego simulado =====
local M, Net, UI, Fl, R = ns.Match, ns.Net, ns.UI, ns.Flight, ns.Rank
Fire("ADDON_LOADED", "AsedioArcano")
check("datos guardados", ns.db and ns.db.rating, 1000)
local function run(secs, step)
	step = step or 1 / 30
	for _ = 1, math.floor(secs / step) do
		STUB_TIME = (STUB_TIME or 0) + step
		M.Tick(step)
	end
end
local function lastSent() return SENT[#SENT] end

-- contra el bot: se juega entera y anota
M.StartBot(1)
check("ventana abierta al empezar", UI.frame:IsShown(), true)
check("cuenta atrás", M.cur.countdown, 3)
UI.frame._s_OnUpdate(UI.frame, 0.03) -- dibuja sin errores
run(1)
check("esconder pausa contra el bot", (function() UI.frame:Hide(); return M.cur.paused end)(), true)
local clock = M.cur.g.clock
run(5)
check("pausado no avanza", M.cur.g.clock, clock)
UI.Show()
check("abrir quita la pausa", M.cur.paused, false)
run(125)
check("terminó", M.cur.finished, true)
check("anotada", ns.db.games, 1)
UI.frame._s_OnUpdate(UI.frame, 0.03)

-- el récord
M.StartSolo()
local me = Bot.New(M.cur.g, 3)
for _ = 1, 124 * 30 do me:Tick(1 / 30); M.Tick(1 / 30) end

check("récord guardado", ns.db.best > 0 and ns.db.best == M.cur.g.score, true)

-- elo
check("elo parejo gana 16", R.Delta(1000, 1000, 1), 16)
check("elo parejo pierde 16", R.Delta(1000, 1000, 0), -16)
check("título", select(2, R.Title(1260)), "Mago")

-- fila: Deme < Zed, así que Deme invita
STUB_NAME, SENT = "Deme", {}
Net.Search()
check("buscando", Net.state, "searching")
for _, s in ipairs(SENT) do if s[3] == "YELL" or s[3] == "SAY" then error("YELL/SAY no existen para addons en el cliente moderno") end end
ok("sin YELL ni SAY")
SENT = {}
Fire("CHAT_MSG_ADDON", "AsedioA", "Q 1100 1", "CHANNEL", "Zed-Forever")
check("invita", lastSent()[2]:match("^I %d+ 1000$") ~= nil and lastSent()[3] == "WHISPER" and lastSent()[4] == "Zed", true)
local seed = tonumber(lastSent()[2]:match("^I (%d+)"))
-- otro más en la fila mientras espero: no lo invito dos veces
Fire("CHAT_MSG_ADDON", "AsedioA", "Q 1000 1", "CHANNEL", "Zorro")
check("no invita a dos", #SENT, 1)
Fire("CHAT_MSG_ADDON", "AsedioA", "I 777 900", "WHISPER", "Abel")
check("rechaza otra invitación", lastSent()[2], "N")
Fire("CHAT_MSG_ADDON", "AsedioA", "Y " .. seed, "WHISPER", "Zed")
check("arranca", lastSent()[2], "G " .. seed)
check("partida en línea", M.cur.mode, "net")
check("misma semilla", M.cur.seed, seed)
check("sale de la fila", Net.state, "idle")
run(3.1)
-- el rival ataca y me derriba
Fire("CHAT_MSG_ADDON", "AsedioA", "A 3 4 Deme", "WHISPER", "Zed")
check("escombros recibidos", M.cur.g:Pending(), 3)
Fire("CHAT_MSG_ADDON", "AsedioA", "K Deme", "WHISPER", "Zed")
check("mi KO", M.cur.kos, 1)
Fire("CHAT_MSG_ADDON", "AsedioA", "B " .. E.New(1):Snapshot() .. " 2", "WHISPER", "Zed")
check("foto del rival", M.cur.rivals.Zed.pending, 2)
SENT = {}
run(1)
local snaps = 0
for _, s in ipairs(SENT) do if s[2]:sub(1, 2) == "B " then snaps = snaps + 1 end end
check("mando mi tablero", snaps >= 1, true)
-- vuelo: aterrizar a mitad no corta
STUB_TAXI = true; Fl.Check()
UI.frame:Hide(); STUB_TAXI = false; Fl.Check()
check("aterrizar no corta", M.Active(), true)
-- combate contra gente: no se pausa
Fire("PLAYER_REGEN_DISABLED")
check("combate no pausa en línea", M.cur.paused, nil)
check("combate esconde tablero", UI.frame:IsShown(), false)
Fire("PLAYER_REGEN_ENABLED")
-- el rival deja de responder 15 s: gana por abandono
run(16)
check("abandono", M.cur.finished and M.cur.forfeit, true)
check("victoria", M.cur.result, 1)
check("sube elo", ns.db.rating > 1000, true)

-- el invitado: Zed recibe la invitación de Deme
STUB_NAME, SENT = "Zed", {}
Net.Search()
SENT = {}
Fire("CHAT_MSG_ADDON", "AsedioA", "Q 1000 1", "CHANNEL", "Deme")
check("Zed no invita a Deme", #SENT, 0)
Fire("CHAT_MSG_ADDON", "AsedioA", "I 555 1000", "WHISPER", "Deme-Forever")
check("acepta", lastSent()[2], "Y 555")
Fire("CHAT_MSG_ADDON", "AsedioA", "G 555", "WHISPER", "Deme")
check("empieza con 555", M.cur.seed, 555)
run(3.1)
-- termina el tiempo, espera el final del rival
for _ = 1, 125 do Fire("CHAT_MSG_ADDON", "AsedioA", "B " .. E.New(1):Snapshot() .. " 0", "WHISPER", "Deme"); run(1) end
check("esperando al rival", M.cur.waiting and not M.cur.finished, true)
Fire("CHAT_MSG_ADDON", "AsedioA", "F 0 0", "WHISPER", "Deme")
run(0.1)
check("termina con el final del rival", M.cur.finished, true)
Fire("CHAT_MSG_ADDON", "AsedioA", "K Zed", "WHISPER", "Deme")
check("mensajes viejos no cambian nada", M.cur.kos, 0)

-- retar a un amigo por su nombre: le llega por susurro
M.Leave()
Net.Cancel()
STUB_NAME, SENT, SAID, STUB_GROUP = "Deme", {}, nil, true
SlashCmdList.ASEDIOARCANO("retar Zoe")
check("reto: entra a la fila", Net.state, "searching")
check("reto: susurro a Zoe", lastSent()[2] .. " " .. lastSent()[3] .. " " .. lastSent()[4], "Q " .. ns.db.rating .. " 1 WHISPER Zoe")
local kinds = {}
for _, s in ipairs(SENT) do kinds[s[3]] = true end
check("la fila avisa al grupo y al retado (sin YELL)", kinds.PARTY and kinds.WHISPER and not kinds.YELL, true)
STUB_GROUP = false
Net.Cancel()
-- a Zoe le llega el reto sin estar buscando: se le avisa cómo responder
STUB_NAME = "Zoe"
Fire("CHAT_MSG_ADDON", "AsedioA", "Q 1000 1", "WHISPER", "Deme")
check("aviso del reto", SAID ~= nil and SAID:match("Deme te reta") ~= nil, true)

-- grupo
STUB_NAME, STUB_GROUP, SENT, TIMERS = "Deme", true, {}, {}
Net.GroupInvite()
check("invita al grupo", lastSent()[2]:match("^S %d+") ~= nil and lastSent()[3] == "PARTY", true)
local gseed = lastSent()[2]:match("^S (%d+)")
Fire("CHAT_MSG_ADDON", "AsedioA", "J " .. gseed, "PARTY", "Ana")
Fire("CHAT_MSG_ADDON", "AsedioA", "J " .. gseed, "PARTY", "Beto")
for _, f in ipairs(TIMERS) do f() end
check("arranca grupo", lastSent()[2], "P " .. gseed .. " Deme,Ana,Beto")
check("modo grupo", M.cur.mode == "group" and #M.cur.order, 2)
run(3.1)
Fire("CHAT_MSG_ADDON", "AsedioA", "K Ana", "PARTY", "Beto")
check("KO entre otros", M.cur.rivals.Ana.kos, 1)
Fire("CHAT_MSG_ADDON", "AsedioA", "A 2 1 Ana", "PARTY", "Beto")
check("ataque a otro no me llega", M.cur.g:Pending(), 0)
UI.frame:Show(); UI.frame._s_OnUpdate(UI.frame, 0.03)
M.Leave()
check("salir de grupo cuenta derrota", ns.db.history[1].result, 0)

-- el que acepta una invitación de grupo
STUB_NAME, SENT = "Ana", {}
Fire("CHAT_MSG_ADDON", "AsedioA", "S 99", "PARTY", "Deme")
Net.JoinGroup()
check("se une", lastSent()[2], "J 99")
Fire("CHAT_MSG_ADDON", "AsedioA", "P 99 Deme,Ana,Beto", "PARTY", "Deme")
check("entra al grupo", M.cur.mode == "group" and M.cur.rivals.Deme ~= nil and M.cur.rivals.Beto ~= nil and M.cur.rivals.Ana == nil, true)
M.Leave()

-- sugerencia al despegar
UI.toast:Hide()
UI.frame:Hide(); STUB_TAXI = false; Fl.Check()
STUB_TAXI = true; Fl.Check()
check("en vuelo el botón crece", UI.mini.wide, true)
-- Sala de Juegos: el Asedio está en el menú compartido y se abre desde ahí
check("asedio en la sala de juegos", SalaDeJuegos.games[1].id, "asedio")
SalaDeJuegos.Open()
check("menú con el asedio", SalaDeJuegos.rows[1].name:GetText(), "Asedio Arcano")

-- WoW Forever: nombre y apellido. El remitente llega "Nombre Apellido"; tu propio aviso no te invita
M.Leave()
Net.Cancel()
STUB_NAME, STUB_SURNAME, SENT = "Deme", "Té", {}
check("me llamo con apellido", ns.Core.Me(), "Deme Té")
Net.Search()
SENT = {}
Fire("CHAT_MSG_ADDON", "AsedioA", "Q 1000 1", "GUILD", "Deme Té")
check("mi propio aviso no me invita", #SENT, 0)
check("sigo buscando", Net.state, "searching")
Fire("CHAT_MSG_ADDON", "AsedioA", "Q 1000 1", "CHANNEL", "Zoe Paz")
check("invito a Zoe Paz por susurro", lastSent()[3] .. " " .. lastSent()[4], "WHISPER Zoe Paz")
local zs = lastSent()[2]:match("^I (%d+)")
Fire("CHAT_MSG_ADDON", "AsedioA", "Y " .. zs, "WHISPER", "Zoe Paz")
check("arranca con Zoe Paz", M.cur.mode == "net" and M.cur.rivals["Zoe Paz"] ~= nil, true)
run(3.1)
Fire("CHAT_MSG_ADDON", "AsedioA", "K Deme_Té", "WHISPER", "Zoe Paz")
check("me derriba por mi nombre completo", M.cur.kos, 1)
M.Leave()
-- en grupo, los nombres con apellido viajan sin espacios
STUB_GROUP, SENT, TIMERS = true, {}, {}
Net.GroupInvite()
local gs = lastSent()[2]:match("^S (%d+)")
Fire("CHAT_MSG_ADDON", "AsedioA", "J " .. gs, "PARTY", "Ana Sol")
for _, f in ipairs(TIMERS) do f() end
check("lista del grupo", lastSent()[2], "P " .. gs .. " Deme_Té,Ana_Sol")
check("rival con apellido", M.cur.rivals["Ana Sol"] ~= nil, true)
M.Leave()
STUB_GROUP, STUB_SURNAME = false, nil
-- retar con nombre y apellido
SlashCmdList.ASEDIOARCANO("retar Zoe Paz")
check("reto con apellido", lastSent()[4], "Zoe Paz")
Net.Cancel()

-- aviso de versión nueva (Sala de Juegos)
C_AddOns = { GetAddOnMetadata = function(addon, field) return addon == "AsedioArcano" and field == "Version" and "1.2.2" or nil end }
local S = SalaDeJuegos
check("versiones: 1.2.10 es más nueva que 1.2.9", S.Newer("1.2.10", "1.2.9"), true)
check("versiones: igual no es más nueva", S.Newer("1.2.2", "1.2.2"), false)
SAID = nil
S.OnVersion("V asedio=1.3.0 otro=5.0", "Ana Sol")
check("aviso en el chat", SAID ~= nil and SAID:match("versión nueva de Asedio Arcano %(1%.3%.0; tienes 1%.2%.2%)") ~= nil, true)
check("y en el menú", S.newer.asedio, "1.3.0")
SAID = nil
S.OnVersion("V asedio=1.3.0", "Beto Paz")
check("no repite el aviso", SAID, nil)
SENT = {}
S.OnVersion("V asedio=1.0.1", "Caro Luz")
check("al atrasado se le responde por susurro", SENT[1] and SENT[1][1] .. " " .. SENT[1][2] .. " " .. SENT[1][3] .. " " .. SENT[1][4], "SalaJuegos V asedio=1.2.2 WHISPER Caro Luz")
SENT = {}
S.OnVersion("V asedio=1.0.1", "Caro Luz")
check("una sola vez", #SENT, 0)
STUB_GROUP = true
S.Announce()
check("cuenta su versión al grupo", lastSent()[2] .. " " .. lastSent()[3], "V asedio=1.2.2 PARTY")
STUB_GROUP = false
S.Open()

-- si el juego rechaza un envío, la búsqueda sigue y se avisa una vez
local realSend = C_ChatInfo.SendAddonMessage
C_ChatInfo.SendAddonMessage = function() error("Invalid chat type") end
SAID, STUB_GROUP = nil, true
Net.Cancel()
Net.Search()
STUB_GROUP = false
check("la búsqueda sigue aunque falle un envío", Net.state, "searching")
check("y te avisa", SAID ~= nil and SAID:match("no se pudo enviar") ~= nil, true)
Net.Cancel()
C_ChatInfo.SendAddonMessage = realSend

-- emparejar por número al azar: me reconozco aunque el servidor escriba mi nombre distinto
STUB_NAME, STUB_SURNAME = "Deme", "Té"
Net.Search()
Net.token = 1000
SENT = {}
local heard0 = Net.heard
Fire("CHAT_MSG_ADDON", "AsedioA", "Q 1000 1 1000", "CHANNEL", "Deme-Té")
check("mi aviso con otro formato de nombre no me invita", #SENT, 0)
check("y cuenta como eco del canal", Net.echo.CHANNEL, true)
Fire("CHAT_MSG_ADDON", "AsedioA", "Q 1000 1 500", "CHANNEL", "Ana Sol")
check("número menor: invita el otro, yo espero", #SENT, 0)
Fire("CHAT_MSG_ADDON", "AsedioA", "Q 1000 1 2000", "CHANNEL", "Zoe Paz")
check("número mayor: invito yo", lastSent()[2]:match("^I ") ~= nil and lastSent()[4], "Zoe Paz")
check("avisos de otros contados", Net.heard - heard0, 2)
SAID = nil
Net.Status()
check("/asedio red responde", SAID ~= nil, true)
SlashCmdList.ASEDIOARCANO("red")
Net.Cancel()
STUB_SURNAME = nil

-- soldados: al limpiar una línea, sus soldados salen corriendo; los escombros se quedan
local Eng = ns.Engine
local gone
local g = Eng.New(7, { on = { lines = function(_, _, _, x) gone = x end } })
for c = 1, Eng.W do g.board[1][c] = (c == 1) and "G" or "S" end -- la pieza actual queda arriba
g:Lock()
check("el motor dice qué fila se fue", gone and #gone == 1 and gone[1].r, 1)
check("con sus piezas", gone and gone[1].row[2], "S")
check("cada raza en cada pieza", #ns.RACES * 7 * 3, 168)
check("raza por columna", ns.UI.Soldier("S", 1) .. " " .. ns.UI.Soldier("T", 13), "humanS orcT")
check("el escombro no es soldado", ns.UI.Soldier("G", 2), nil)
local UI = ns.UI
for _, s in ipairs(UI.runners) do s.t = false end
UI.Charge(gone)
local n = 0
for _, s in ipairs(UI.runners) do if s.t then n = n + 1 end end
check("salen a la carga todos menos el escombro", n, Eng.W - 1)
for _ = 1, 40 do UI.army:GetScript("OnUpdate")(UI.army, 0.05) end
n = 0
for _, s in ipairs(UI.runners) do if s.t then n = n + 1 end end
check("y llegan", n, 0)

-- idiomas: cada texto que pasa por L[...] tiene inglés y portugués
do
	local files = { "Core.lua", "Flight.lua", "Match.lua", "Net.lua", "Rank.lua", "UI.lua" }
	local missing = {}
	for _, f in ipairs(files) do
		local h = assert(io.open("../../AsedioArcano/" .. f, "rb"))
		local src = h:read("*a")
		h:close()
		for k in src:gmatch('L%["(.-)"%]') do
			local t = ns.LT[k]
			if not (t and t[1] and t[2]) then missing[#missing + 1] = k end
		end
	end
	for _, b in ipairs(ns.Bot.LEVELS) do if not ns.LT[b.name] then missing[#missing + 1] = b.name end end
	check("todo traducido", table.concat(missing, " | "), "")
	check("en español se ve la clave", ns.L["Ver"], "Ver")
end
