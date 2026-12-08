-- Vuelos: al despegar te sugiere una partida; al aterrizar NO corta nada,
-- solo te avisa que llegaste y te deja terminar.

local _, ns = ...
ns = ns or {}
local C = ns.Core
local Fl = {}
ns.Flight = Fl

Fl.flying = false
Fl.landedDuring = false

function Fl.Check()
	if not ns.db then return end
	local now = UnitOnTaxi("player") and true or false
	if now == Fl.flying then return end
	Fl.flying = now
	local active = ns.Match.Active()
	if now then
		Fl.landedDuring = false
		-- el botón del Asedio crece bajo el temporizador del vuelo (UI.UpdateMini)
		ns.UI.UpdateMini()
		if not active and ns.db.suggest and PlaySound and SOUNDKIT and SOUNDKIT.TELL_MESSAGE then PlaySound(SOUNDKIT.TELL_MESSAGE) end
	elseif active then
		Fl.landedDuring = true
		ns.UI.Toast(ns.L["Llegaste a tu destino. Termina la partida tranquilo: no se corta."], nil, 6)
	end
end

-- Al terminar una partida que siguió después de aterrizar
function Fl.MatchEnded()
	if Fl.landedDuring and not Fl.flying then
		C.Say(ns.L["partida terminada. Ya estabas en tierra; buen viaje."])
	end
	Fl.landedDuring = false
end

C_Timer.NewTicker(1, Fl.Check)

-- Polestar ofrece su propio juego bajo el temporizador del vuelo. Lo apagamos una vez con su
-- opción (arcade.game = "none", su "No volver a preguntar"); si lo vuelves a elegir allá, se respeta.
C.On("PLAYER_LOGIN", function()
	if not ns.db or ns.db.polestarArcadeOff then return end
	local P = _G.Polestar
	if P and P.Get and P.Set then
		pcall(P.Set, "arcade.game", "none")
		ns.db.polestarArcadeOff = true
	end
end)
