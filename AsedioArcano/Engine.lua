-- Asedio Arcano: el motor. Lógica pura, sin nada del juego, para probarla fuera.
--
-- Reglas (fase 0):
--  * Tablero de 10 x 20 (más 3 filas ocultas arriba). Fila 1 = abajo.
--  * Partida de 2 minutos; gana quien haga más KO, y si empatan, quien mandó más escombros.
--  * KO: la runa nueva aparece y choca con tu pila. Tu tablero se limpia y sigues.
--  * Ataque: 1 línea 0, 2 líneas 1, 3 líneas 2, 4 líneas 4. Giro arcano (la T girada
--    en un hueco) dobla: 2/4/6. Seguidas difíciles +1. Combos suman. Tablero limpio +6.
--  * Los escombros que te mandan esperan en el medidor: limpiar líneas los cancela;
--    si fijas una runa sin limpiar, suben desde abajo con un hueco.
--  * Generador con semilla: en 1v1 los dos reciben las mismas runas en el mismo orden.

local _, ns = ...
ns = ns or {}
local E = {}
ns.Engine = E

E.W, E.H, E.HIDDEN = 10, 20, 3
E.TIME = 120
E.KINDS = { "I", "O", "T", "S", "Z", "J", "L" }

-- Formas en su caja (fila 1 = arriba de la caja). Los giros se calculan.
local SHAPES = {
	I = { n = 4, cells = { { 2, 1 }, { 2, 2 }, { 2, 3 }, { 2, 4 } } },
	O = { n = 2, cells = { { 1, 1 }, { 1, 2 }, { 2, 1 }, { 2, 2 } } },
	T = { n = 3, cells = { { 1, 2 }, { 2, 1 }, { 2, 2 }, { 2, 3 } } },
	S = { n = 3, cells = { { 1, 2 }, { 1, 3 }, { 2, 1 }, { 2, 2 } } },
	Z = { n = 3, cells = { { 1, 1 }, { 1, 2 }, { 2, 2 }, { 2, 3 } } },
	J = { n = 3, cells = { { 1, 1 }, { 2, 1 }, { 2, 2 }, { 2, 3 } } },
	L = { n = 3, cells = { { 1, 3 }, { 2, 1 }, { 2, 2 }, { 2, 3 } } },
}

-- ROT[k][r] = lista de {fila, col} dentro de la caja, r = 0..3
local ROT = {}
for k, s in pairs(SHAPES) do
	ROT[k] = { [0] = s.cells }
	for r = 1, 3 do
		local prev, cur = ROT[k][r - 1], {}
		for i, c in ipairs(prev) do cur[i] = { c[2], s.n + 1 - c[1] } end -- 90° a la derecha
		ROT[k][r] = cur
	end
end
E.ROT, E.SHAPES = ROT, SHAPES

-- Empujes al girar contra paredes o runas (propios, simples)
local KICKS = { { 0, 0 }, { -1, 0 }, { 1, 0 }, { 0, 1 }, { -2, 0 }, { 2, 0 }, { 0, -1 } }

-- Aleatorio con semilla (Park-Miller: exacto con números de Lua)
local function rng(seed)
	local s = math.floor(seed or 1) % 2147483647
	if s <= 0 then s = s + 2147483646 end
	return function(n)
		s = (s * 16807) % 2147483647
		return s % n + 1
	end
end
E.Rng = rng

local ATTACK = { 0, 1, 2, 4 }
local COMBO = { 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 4, 5 }

local G = {}
G.__index = G

function E.New(seed, opts)
	opts = opts or {}
	local g = setmetatable({
		board = {}, queue = {}, incoming = {}, rand = rng(seed), holeRand = rng((seed or 1) * 7 + 3),
		hold = nil, held = false, combo = -1, b2b = false,
		kos = 0, kod = 0, sent = 0, lines = 0, score = 0, pieces = 0,
		time = opts.time or E.TIME, clock = 0, fall = 0, lock = nil, resets = 0, over = false,
		lastRotate = false, on = opts.on or {},
	}, G)
	for r = 1, E.H + E.HIDDEN do g.board[r] = {} end
	g:Spawn()
	return g
end

function G:emit(name, ...)
	local f = self.on[name]
	if f then f(...) end
end

local unpack = unpack or table.unpack

function G:refill(n)
	while #self.queue < (n or 7) do
		local bag = { unpack(E.KINDS) }
		for i = #bag, 2, -1 do
			local j = self.rand(i)
			bag[i], bag[j] = bag[j], bag[i]
		end
		for _, k in ipairs(bag) do self.queue[#self.queue + 1] = k end
	end
end

function G:Next(n)
	n = n or 5
	self:refill(n)
	local out = {}
	for i = 1, n do out[i] = self.queue[i] end
	return out
end

-- Celdas del tablero que ocupa una runa en (fila de arriba de la caja = y, col izq = x)
function E.Cells(k, r, x, y)
	local out = {}
	for i, c in ipairs(ROT[k][r]) do out[i] = { y - c[1] + 1, x + c[2] - 1 } end
	return out
end

function G:fits(k, r, x, y)
	for _, c in ipairs(E.Cells(k, r, x, y)) do
		local row, col = c[1], c[2]
		if col < 1 or col > E.W or row < 1 then return false end
		if row <= E.H + E.HIDDEN and self.board[row][col] then return false end
	end
	return true
end

function G:Spawn(kind)
	if not kind then
		self:refill()
		kind = table.remove(self.queue, 1)
	end
	local n = SHAPES[kind].n
	self.cur = { k = kind, r = 0, x = math.floor((E.W - n) / 2) + 1, y = E.H + 1 + (n == 4 and 1 or 0) }
	self.fall, self.lock, self.resets, self.lastRotate = 0, nil, 0, false
	if not self:fits(kind, 0, self.cur.x, self.cur.y) then self:KO() end
end

-- Te derribaron: cuenta para el rival, tablero limpio y sigues.
function G:KO()
	self.kod = self.kod + 1
	for r = 1, E.H + E.HIDDEN do self.board[r] = {} end
	self.incoming = {}
	self.combo, self.b2b = -1, false
	self:emit("ko")
end

function G:try(dx, dy, dr)
	local c = self.cur
	if not c or self.over then return false end
	local r = (c.r + (dr or 0)) % 4
	local kicks = dr and dr ~= 0 and KICKS or { { 0, 0 } }
	for _, k in ipairs(kicks) do
		local x, y = c.x + dx + k[1], c.y + dy + k[2]
		if self:fits(c.k, r, x, y) then
			c.x, c.y, c.r = x, y, r
			self.lastRotate = dr ~= nil and dr ~= 0
			if self.lock and self.resets < 15 then self.lock, self.resets = 0, self.resets + 1 end
			return true
		end
	end
	return false
end

function G:Move(dx) return self:try(dx, 0) end
function G:Rotate(dir) return self:try(0, 0, dir or 1) end
function G:SoftDrop()
	if self:try(0, -1) then self.score = self.score + 1; self.lastRotate = false; return true end
	return false
end

function G:Ghost()
	local c = self.cur
	local y = c.y
	while self:fits(c.k, c.r, c.x, y - 1) do y = y - 1 end
	return y
end

function G:HardDrop()
	if self.over then return end
	local y = self:Ghost()
	self.score = self.score + 2 * (self.cur.y - y)
	if y ~= self.cur.y then self.lastRotate = false end
	self.cur.y = y
	self:Lock()
end

function G:Hold()
	if self.held or self.over then return false end
	local k = self.cur.k
	if self.hold then self:Spawn(self.hold) else self:Spawn() end
	self.hold, self.held = k, true
	return true
end

-- Giro arcano: la T giró a su lugar y 3 de sus 4 esquinas están tapadas.
function G:tspin()
	local c = self.cur
	if c.k ~= "T" or not self.lastRotate then return false end
	local cy, cx, n = c.y - 1, c.x + 1, 0
	for _, d in ipairs({ { 1, -1 }, { 1, 1 }, { -1, -1 }, { -1, 1 } }) do
		local r, col = cy + d[1], cx + d[2]
		if r < 1 or col < 1 or col > E.W or (self.board[r] and self.board[r][col]) then n = n + 1 end
	end
	return n >= 3
end

function G:Lock()
	local c = self.cur
	local spin = self:tspin()
	for _, cell in ipairs(E.Cells(c.k, c.r, c.x, c.y)) do
		if cell[1] <= E.H + E.HIDDEN then self.board[cell[1]][cell[2]] = c.k end
	end
	self.pieces = self.pieces + 1
	-- limpiar líneas
	local cleared, r, gone = 0, 1, {}
	while r <= E.H + E.HIDDEN do
		local full = true
		for col = 1, E.W do if not self.board[r][col] then full = false; break end end
		if full then
			gone[#gone + 1] = { r = r + cleared, row = self.board[r] } -- para que la UI sepa quién sale a pelear
			table.remove(self.board, r)
			self.board[#self.board + 1] = {}
			cleared = cleared + 1
		else
			r = r + 1
		end
	end
	local attack = 0
	if cleared > 0 then
		self.combo = self.combo + 1
		local hard = cleared == 4 or spin
		attack = spin and cleared * 2 or ATTACK[cleared]
		if hard and self.b2b then attack = attack + 1 end
		self.b2b = hard
		attack = attack + COMBO[math.min(self.combo + 1, #COMBO)]
		local empty = true
		for col = 1, E.W do if self.board[1][col] then empty = false end end
		if empty then attack = attack + 6 end
		self.lines = self.lines + cleared
		self.score = self.score + ({ 100, 300, 500, 800 })[cleared] * (spin and 2 or 1)
		self:emit("lines", cleared, spin, self.combo, gone)
	else
		self.combo = -1
	end
	-- cancelar escombros que esperan; lo que sobra va al rival
	while attack > 0 and #self.incoming > 0 do
		local inc = self.incoming[1]
		local n = math.min(attack, inc.n)
		inc.n, attack = inc.n - n, attack - n
		if inc.n == 0 then table.remove(self.incoming, 1) end
	end
	if attack > 0 then
		self.sent = self.sent + attack
		self:emit("attack", attack, self.holeRand(E.W))
	end
	if cleared == 0 then self:riseGarbage() end
	self.held = false
	if not self.over then self:Spawn() end
end

-- Te mandan escombros: n filas con el hueco en la columna `hole`.
function G:Receive(n, hole)
	if n and n > 0 then self.incoming[#self.incoming + 1] = { n = n, hole = hole or 1 } end
end

function G:Pending()
	local n = 0
	for _, i in ipairs(self.incoming) do n = n + i.n end
	return n
end

function G:riseGarbage()
	local topped = false
	for _, inc in ipairs(self.incoming) do
		for _ = 1, inc.n do
			local top = table.remove(self.board) -- la fila de más arriba se pierde
			for col = 1, E.W do if top[col] then topped = true end end
			local row = {}
			for col = 1, E.W do if col ~= inc.hole then row[col] = "G" end end
			table.insert(self.board, 1, row)
		end
	end
	self.incoming = {}
	if topped then self:KO() end
end

-- Velocidad de caída: más rápida cada 30 segundos.
function G:Gravity()
	local stage = math.floor(self.clock / 30)
	return math.max(0.12, 0.8 - stage * 0.17)
end

function G:Tick(dt)
	if self.over then return end
	self.clock = self.clock + dt
	if self.clock >= self.time then
		self.over = true
		self:emit("over")
		return
	end
	local c = self.cur
	if self:fits(c.k, c.r, c.x, c.y - 1) then
		self.lock = nil
		self.fall = self.fall + dt
		local g = self:Gravity()
		while self.fall >= g do
			self.fall = self.fall - g
			if not self:try(0, -1) then break end
			self.lastRotate = false
		end
	else
		self.lock = (self.lock or 0) + dt
		if self.lock >= 0.5 then self:Lock() end
	end
end

function G:Left() return math.max(0, self.time - self.clock) end

-- Foto compacta del tablero para el rival: 20 filas x 10 columnas en 40 letras.
local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
function G:Snapshot()
	local out = {}
	local cells = {}
	for _, cell in ipairs(E.Cells(self.cur.k, self.cur.r, self.cur.x, self.cur.y)) do cells[cell[1] * 100 + cell[2]] = true end
	for r = 1, E.H do
		local v = 0
		for col = 1, E.W do
			if self.board[r][col] or cells[r * 100 + col] then v = v + 2 ^ (col - 1) end
		end
		local hi, lo = math.floor(v / 64), v % 64
		out[#out + 1] = B64:sub(hi + 1, hi + 1) .. B64:sub(lo + 1, lo + 1)
	end
	return table.concat(out)
end

function E.Unpack(s)
	local rows = {}
	for r = 1, E.H do
		local a, b = s:sub(2 * r - 1, 2 * r - 1), s:sub(2 * r, 2 * r)
		local v = ((B64:find(a, 1, true) or 1) - 1) * 64 + ((B64:find(b, 1, true) or 1) - 1)
		local row = {}
		for col = 1, E.W do
			row[col] = math.floor(v / 2 ^ (col - 1)) % 2 == 1
		end
		rows[r] = row
	end
	return rows
end

return E
