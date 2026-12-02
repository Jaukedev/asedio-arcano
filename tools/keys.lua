local UI, M = ns.UI, ns.Match
Fire("ADDON_LOADED", "AsedioArcano")
M.StartBot(1); M.Tick(3.1)
local g, F = M.cur.g, UI.frame
local r, x = g.cur.r, g.cur.x
UI.Press("RIGHT", true); UI.Press("RIGHT", false); assert(g.cur.x == x + 1); ok("derecha mueve")
UI.Press("LEFT", true); UI.Press("LEFT", false); assert(g.cur.x == x); ok("izquierda mueve")
UI.Press("UP", true); assert(g.cur.r == (r + 1) % 4); ok("arriba gira")
UI.Press("Z", true); assert(g.cur.r == r); ok("Z gira al revés")
local p = g.pieces; UI.Press("SPACE", true); assert(g.pieces == p + 1); ok("espacio suelta")
UI.Press("C", true); assert(g.hold ~= nil); ok("C guarda contra el bot")
local p2 = g.pieces; UI.Press("SPACE", true); assert(g.pieces == p2 + 1); ok("espacio suelta tras guardar")
UI.SetMenu(true); assert(M.cur.paused); local x2 = g.cur.x
UI.Press("RIGHT", true); UI.Press("RIGHT", false); assert(g.cur.x == x2); ok("con el menú abierto no se juega")
M.StartSolo(); assert(M.cur.mode == "solo" and not UI.menuOpen); ok("cambiar de modo a mitad")
M.StartNet(5, { { name = "Ana", rating = 1000 } }, "WHISPER"); M.StartBot(1)
assert(M.cur.mode == "bot" and ns.db.history[1].result == 0); ok("dejar un 1v1 por otro modo cuenta derrota")
