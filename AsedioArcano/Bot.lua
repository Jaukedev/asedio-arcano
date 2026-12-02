-- El rival automático: prueba cada giro y columna de la runa actual, se queda con
-- la que deja el tablero más bajo, parejo y sin huecos, y la juega a su ritmo.

local _, ns = ...
ns = ns or {}
local E = ns.Engine
local Bot = {}
ns.Bot = Bot

-- aprendiz / mago / archimago: segundos por acción y cuánto se equivoca
Bot.LEVELS = {
	{ name = "Aprendiz", step = 0.16, think = 0.6, miss = 0.35 },
	{ name = "Mago", step = 0.08, think = 0.3, miss = 0.1 },
	{ name = "Archimago", step = 0.035, think = 0.1, miss = 0 },
}

local function evaluate(board)
	local heights, agg, holes, bump, maxH = {}, 0, 0, 0, 0
	for col = 1, E.W do
		local h = 0
		for r = E.H + E.HIDDEN, 1, -1 do
			if board[r][col] then h = r; break end
		end
		heights[col] = h
		agg = agg + h
		if h > maxH then maxH = h end
		for r = 1, h - 1 do if not board[r][col] then holes = holes + 1 end end
	end
	for col = 1, E.W - 1 do bump = bump + math.abs(heights[col] - heights[col + 1]) end
	return -0.51 * agg - 0.36 * holes * 2 - 0.18 * bump - (maxH > 14 and (maxH - 14) * 2 or 0)
end

local function fitsOn(board, k, r, x, y)
	for _, c in ipairs(E.Cells(k, r, x, y)) do
		if c[2] < 1 or c[2] > E.W or c[1] < 1 then return false end
		if c[1] <= E.H + E.HIDDEN and board[c[1]][c[2]] then return false end
	end
	return true
end

-- La mejor jugada para la runa k: { r, x, score }
function Bot.Best(g, k)
	local best
	local startY = E.H + 1 + (E.SHAPES[k].n == 4 and 1 or 0)
	for r = 0, 3 do
		for x = -2, E.W do
			if fitsOn(g.board, k, r, x, startY) then
				local y = startY
				while fitsOn(g.board, k, r, x, y - 1) do y = y - 1 end
				-- copiar, colocar, limpiar
				local b = {}
				for row = 1, E.H + E.HIDDEN do
					local src, dst = g.board[row], {}
					for col = 1, E.W do dst[col] = src[col] end
					b[row] = dst
				end
				for _, c in ipairs(E.Cells(k, r, x, y)) do
					if c[1] <= E.H + E.HIDDEN then b[c[1]][c[2]] = k end
				end
				local lines, row = 0, 1
				while row <= #b do
					local full = true
					for col = 1, E.W do if not b[row][col] then full = false; break end end
					if full then table.remove(b, row); b[#b + 1] = {}; lines = lines + 1 else row = row + 1 end
				end
				local score = evaluate(b) + 0.76 * lines + (lines == 4 and 3 or 0)
				if not best or score > best.score then best = { r = r, x = x, score = score } end
			end
		end
	end
	return best
end

-- Un bot que juega una partida `g` al ritmo de su nivel. Llamar :Tick(dt) cada cuadro.
function Bot.New(g, level, rand)
	local L = Bot.LEVELS[level] or Bot.LEVELS[2]
	return { g = g, L = L, wait = L.think, plan = nil, rand = rand or E.Rng(97), Tick = Bot.Tick }
end

function Bot.Tick(self, dt)
	local g = self.g
	if g.over then return end
	self.wait = self.wait - dt
	if self.wait > 0 then return end
	local c = g.cur
	if not self.plan or self.plan.piece ~= g.pieces then
		local best = Bot.Best(g, c.k)
		if not best then g:HardDrop(); return end
		if self.rand(100) <= self.L.miss * 100 then best.x = best.x + (self.rand(2) == 1 and -1 or 1) end
		self.plan = { piece = g.pieces, r = best.r, x = best.x }
	end
	local p = self.plan
	self.wait = self.L.step
	if c.r ~= p.r then
		if not g:Rotate(1) then p.r = c.r end
	elseif c.x < p.x then
		if not g:Move(1) then p.x = c.x end
	elseif c.x > p.x then
		if not g:Move(-1) then p.x = c.x end
	else
		g:HardDrop()
		self.wait = self.L.think
	end
end

return Bot
