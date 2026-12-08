-- Rangos: Elo en el 1v1 en fila; el bot y el modo récord solo suman estadísticas.

local _, ns = ...
ns = ns or {}
local R = {}
ns.Rank = R

R.TITLES = {
	{ 0, "Aprendiz", "ffffffff" },
	{ 1100, "Iniciado", "ff1eff00" },
	{ 1250, "Mago", "ff0070dd" },
	{ 1400, "Magister", "ffa335ee" },
	{ 1550, "Archimago", "ffff8000" },
}

function R.Title(rating)
	local t = R.TITLES[1]
	for _, row in ipairs(R.TITLES) do if rating >= row[1] then t = row end end
	return "|c" .. t[3] .. ns.L[t[2]] .. "|r", t[2]
end

-- Elo: resultado 1 gana, 0.5 empata, 0 pierde. Devuelve el cambio.
function R.Delta(mine, theirs, result)
	local expected = 1 / (1 + 10 ^ ((theirs - mine) / 400))
	local d = 32 * (result - expected)
	return d >= 0 and math.floor(d + 0.5) or -math.floor(-d + 0.5)
end

-- Anota una partida. mode: "net" | "group" | "bot" | "solo"
function R.Record(mode, result, info)
	local db = ns.db
	if not db then return 0 end
	local change = 0
	if mode == "solo" then
		if info.score > db.best then db.best = info.score end
	else
		db.games = db.games + 1
		if result == 1 then db.wins = db.wins + 1 elseif result == 0 then db.losses = db.losses + 1 else db.draws = db.draws + 1 end
		if mode == "bot" and result == 1 then db.botWins[info.level] = (db.botWins[info.level] or 0) + 1 end
		if mode == "net" and info.rating then
			change = R.Delta(db.rating, info.rating, result)
			db.rating = math.max(0, db.rating + change)
		end
	end
	table.insert(db.history, 1, { mode = mode, result = result, rival = info.rival, kos = info.kos, kod = info.kod,
		score = info.score, change = change, t = time() })
	while #db.history > 30 do table.remove(db.history) end
	return change
end
