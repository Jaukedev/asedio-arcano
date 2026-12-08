-- La partida en curso: tu tablero, los rivales (bot o jugadores) y quién gana.
-- Corre en su propio marco, así sigue aunque la ventana esté minimizada,
-- aterrices o cambies de zona. Solo termina por tiempo, o si te vas tú.

local _, ns = ...
ns = ns or {}
local E, C = ns.Engine, ns.Core
local M = {}
ns.Match = M

M.SNAP_EVERY = 0.5
M.GONE_AFTER = 15 -- segundos sin noticias del rival = abandonó
M.WAIT_FINAL = 8

local function ui(fn, ...) if ns.UI and ns.UI[fn] then ns.UI[fn](...) end end
local function newSeed() return (math.floor((time() + GetTime() * 1000) % 2147483000) + math.random(1, 9999)) % 2147483000 + 1 end

local function new(mode, seed, opts)
	local m = {
		mode = mode, seed = seed, rivals = {}, order = {}, kos = 0,
		countdown = opts.countdown or 3, level = opts.level, rating = opts.rating,
		snap = 0, waited = 0,
	}
	m.g = E.New(seed, { on = {
		attack = function(n, hole) M.Attack(m, n, hole) end,
		ko = function() M.OnMyKO(m) end,
		over = function() M.OnOver(m) end,
		lines = function(n, spin, combo, gone) ui("Fx", "lines", n, spin, combo); ui("Charge", gone) end,
	} })
	return m
end

local function addRival(m, r)
	r.kos, r.kod, r.sent, r.pending = 0, 0, 0, 0
	r.last = GetTime()
	m.rivals[r.name] = r
	m.order[#m.order + 1] = r.name
	return r
end

function M.Active() return M.cur and not M.cur.finished end

local function begin(m)
	-- cambiar de modo a mitad: contra gente cuenta como abandono (derrota)
	if M.cur and not M.cur.finished and (M.cur.mode == "net" or M.cur.mode == "group") then
		C.Say(ns.L["dejaste la partida contra %s: cuenta como derrota."]:format(table.concat(M.cur.order, ", ")))
		M.Leave()
	end
	M.cur = m
	ui("OnStart", m)
	return m
end

function M.StartSolo()
	return begin(new("solo", newSeed(), {}))
end

function M.StartBot(level)
	level = level or 2
	local seed = newSeed()
	local m = new("bot", seed, { level = level })
	local r = addRival(m, { name = ns.Bot.LEVELS[level].name, bot = true })
	r.g = E.New(seed)
	r.ai = ns.Bot.New(r.g, level, E.Rng(seed + 11))
	r.g.on.attack = function(n, hole) m.g:Receive(n, hole); m.lastFrom = r.name end
	r.g.on.ko = function() r.kod = r.kod + 1; m.kos = m.kos + 1; ui("Fx", "ko", r.name) end
	return begin(m)
end

-- 1v1 en fila o en grupo. rivals = { { name=, rating= }, ... }; transport = "WHISPER" | "PARTY" | "RAID"
function M.StartNet(seed, rivals, transport)
	local m = new(#rivals > 1 and "group" or "net", seed, { countdown = 3 })
	m.transport = transport
	for _, r in ipairs(rivals) do addRival(m, { name = r.name, rating = r.rating }) end
	return begin(m)
end

local function send(m, ...)
	if ns.Net then ns.Net.Send(m, ...) end
end

local function living(m)
	local out = {}
	for _, name in ipairs(m.order) do
		local r = m.rivals[name]
		if not r.gone and not r.done then out[#out + 1] = r end
	end
	return out
end

function M.Attack(m, n, hole)
	local alive = living(m)
	if #alive == 0 then return end
	local r = alive[#alive == 1 and 1 or math.random(1, #alive)]
	if r.g then
		r.g:Receive(n, hole)
	else
		send(m, "A", n, hole, C.Enc(r.name))
	end
	ui("Fx", "attack", n, r.name)
end

-- Caíste: el KO es de quien te mandó escombros por última vez.
function M.OnMyKO(m)
	local by = m.lastFrom
	if not by or not m.rivals[by] then by = m.order[1] end
	if by and m.rivals[by] then m.rivals[by].kos = m.rivals[by].kos + 1 end
	if m.mode == "net" or m.mode == "group" then send(m, "K", by and C.Enc(by) or "-") end
	m.lastFrom = nil
	ui("Fx", "fall", by)
end

function M.OnOver(m)
	if m.mode == "net" or m.mode == "group" then
		send(m, "F", m.kos, m.g.sent)
		m.waiting = true -- esperar el final de los demás
	else
		M.Finish(m)
	end
end

-- Mensajes del rival (desde Net)
function M.OnNet(sender, cmd, a, b, c)
	local m = M.cur
	if not m or m.finished or not m.rivals[sender] then return end
	local r = m.rivals[sender]
	r.last = GetTime()
	a, c = cmd == "K" and C.Dec(a) or a, cmd == "A" and C.Dec(c) or c
	if cmd == "A" then
		if c == C.Me() or #m.order == 1 then
			m.g:Receive(tonumber(a) or 0, tonumber(b) or 1)
			m.lastFrom = sender
		end
	elseif cmd == "K" then
		r.kod = r.kod + 1
		if a == C.Me() then m.kos = m.kos + 1; ui("Fx", "ko", sender)
		elseif m.rivals[a] then m.rivals[a].kos = m.rivals[a].kos + 1 end
	elseif cmd == "B" then
		r.board = E.Unpack(a or "")
		r.pending = tonumber(b) or 0
	elseif cmd == "F" then
		r.done, r.sent = true, tonumber(b) or r.sent
	elseif cmd == "X" then
		r.gone = true
		ui("Fx", "left", sender)
	end
end

function M.Tick(dt)
	local m = M.cur
	if not m or m.finished then return end
	if m.paused then return end
	if m.countdown > 0 then
		m.countdown = m.countdown - dt
		return
	end
	local g = m.g
	if not g.over then g:Tick(dt) end
	for _, name in ipairs(m.order) do
		local r = m.rivals[name]
		if r.ai and not r.g.over then r.ai:Tick(dt); r.g:Tick(dt) end
	end
	if m.mode == "net" or m.mode == "group" then
		m.snap = m.snap + dt
		if m.snap >= M.SNAP_EVERY and not g.over then
			m.snap = 0
			send(m, "B", g:Snapshot(), g:Pending())
		end
		local now, everyone = GetTime(), true
		for _, name in ipairs(m.order) do
			local r = m.rivals[name]
			if not r.gone and not r.done and now - r.last > M.GONE_AFTER then
				r.gone = true
				ui("Fx", "left", name)
			end
			if not r.gone and not r.done then everyone = false end
		end
		if m.waiting then
			m.waited = m.waited + dt
			if everyone or m.waited > M.WAIT_FINAL then M.Finish(m) end
		elseif #living(m) == 0 then
			-- todos se fueron: ganas por abandono
			m.forfeit = true
			g.over = true
			send(m, "F", m.kos, g.sent)
			M.Finish(m)
		end
	end
end

-- Quién ganó: más KO; si empatan, más escombros enviados.
function M.Standings(m)
	local rows = { { name = C.Me(), kos = m.kos, sent = m.g.sent, me = true } }
	for _, name in ipairs(m.order) do
		local r = m.rivals[name]
		rows[#rows + 1] = { name = name, kos = r.kos, sent = r.g and r.g.sent or r.sent, gone = r.gone }
	end
	table.sort(rows, function(x, y)
		if (x.gone or false) ~= (y.gone or false) then return not x.gone end
		if x.kos ~= y.kos then return x.kos > y.kos end
		return x.sent > y.sent
	end)
	return rows
end

function M.Finish(m)
	if m.finished then return end
	m.finished = true
	m.g.over = true
	local result, change
	if m.mode == "solo" then
		change = ns.Rank.Record("solo", nil, { score = m.g.score })
	else
		local rows = M.Standings(m)
		local top = rows[1]
		local tie = rows[2] and not rows[2].gone and rows[2].kos == top.kos and rows[2].sent == top.sent
		if top.me then result = tie and 0.5 or 1 else result = (tie and rows[2].me) and 0.5 or 0 end
		if m.forfeit then result = 1 end
		local rival = m.rivals[m.order[1]]
		change = ns.Rank.Record(m.mode, result, {
			level = m.level, rating = m.mode == "net" and rival and rival.rating or nil,
			rival = table.concat(m.order, ", "), kos = m.kos, kod = m.g.kod, score = m.g.score,
		})
	end
	m.result, m.change = result, change
	ui("OnFinish", m)
end

-- Irte a mitad cuenta como derrota en el 1v1.
function M.Leave()
	local m = M.cur
	if not m then return end
	if not m.finished then
		if m.mode == "net" or m.mode == "group" then
			send(m, "X")
			m.finished = true
			ns.Rank.Record(m.mode, 0, { rating = m.mode == "net" and m.rivals[m.order[1]].rating or nil,
				rival = table.concat(m.order, ", "), kos = m.kos, kod = m.g.kod, score = m.g.score })
		else
			m.finished = true
		end
	end
	M.cur = nil
	ui("OnLeave")
end

-- Combate: contra el bot o en récord, se pausa; contra gente no se puede pausar.
function M.SetPaused(on)
	local m = M.cur
	if m and not m.finished and (m.mode == "bot" or m.mode == "solo") then m.paused = on end
end

M.driver = CreateFrame("Frame")
M.driver:SetScript("OnUpdate", function(_, dt) M.Tick(math.min(dt, 0.25)) end)
