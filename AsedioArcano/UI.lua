-- Ventana del juego: tu tablero, la reserva, las próximas runas, el medidor de
-- escombros, los tableros rivales, el menú y una minibarra para cuando la escondes.
--
-- Teclas (solo mientras juegas y la ventana está abierta):
--   ← →  mover · ↓ bajar · ↑ o X girar · Z girar al revés · Espacio soltar
--   C o Mayús guardar · Esc esconder (la partida sigue)

local _, ns = ...
ns = ns or {}
local E, C = ns.Engine, ns.Core
local UI = {}
ns.UI = UI

local L = ns.L
local CELL, SMALL = 30, 18
local W, H = E.W, E.H
-- columnas: reserva | medidor | tablero | próximas | rivales
local BX = 14 + 4 * SMALL + 18
local NX = BX + W * CELL + 12
local RX = NX + 4 * SMALL + 16
local RBIG, RSMALL, RGAP = 12, 8, 90
local FW, FH = RX + 2 * RGAP + 6, H * CELL + 100
local COLORS = {
	I = { 1, 0.82, 0.25 },   -- luz sagrada
	O = { 0.62, 0.6, 0.55 },  -- piedra
	T = { 0.45, 0.9, 0.25 },  -- vil
	S = { 0.72, 0.45, 1 },    -- arcano
	Z = { 0.45, 0.82, 1 },    -- escarcha
	J = { 1, 0.47, 0.15 },    -- fuego
	L = { 0.95, 0.35, 0.6 },  -- sangre
	G = { 0.38, 0.33, 0.28 }, -- escombros
}
local EMPTY = { 0.035, 0.03, 0.05 }
-- Cada runa es un ícono de su escuela de magia, de los que son textura de punta a punta
-- (llamas, hielo, estrellas) y no una figura sobre un fondo; los escombros, tierra gris.
local ICONS = {
	I = "Spell_Holy_SearingLight", O = "Ability_GolemThunderClap", T = "Spell_Nature_CorrosiveBreath",
	S = "Spell_Nature_StarFall", Z = "Spell_Frost_FrostArmor02", J = "Spell_Fire_Immolation",
	L = "Spell_Shadow_AntiShadow", G = "Spell_Nature_EarthShock",
}

local KEYS = {
	LEFT = "left", RIGHT = "right", DOWN = "down", UP = "cw", X = "cw", Z = "ccw",
	SPACE = "drop", C = "hold", LSHIFT = "hold", RSHIFT = "hold",
}
UI.KEYS = KEYS

local F = CreateFrame("Frame", "AsedioArcanoFrame", UIParent, "BackdropTemplate")
UI.frame = F
F:SetSize(FW, FH)
if F.SetBackdrop then
	F:SetBackdrop({
		bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
		edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Gold-Border",
		tile = true, tileSize = 32, edgeSize = 32, insets = { left = 11, right = 12, top = 12, bottom = 11 },
	})
end
local header = F:CreateTexture(nil, "ARTWORK")
header:SetTexture("Interface\\DialogFrame\\UI-DialogBox-Header")
header:SetSize(300, 64)
header:SetPoint("TOP", 0, 12)
F.TitleText = F:CreateFontString(nil, "OVERLAY", "GameFontNormal")
F.TitleText:SetPoint("TOP", header, "TOP", 0, -14)
local close = CreateFrame("Button", nil, F, "UIPanelCloseButton")
close:SetPoint("TOPRIGHT", -4, -4)
F:SetPoint("CENTER", 0, 40)
F:SetFrameStrata("HIGH")
F:SetMovable(true)
F:EnableMouse(true)
F:RegisterForDrag("LeftButton")
F:SetScript("OnDragStart", F.StartMoving)
F:SetScript("OnDragStop", function(self)
	self:StopMovingOrSizing()
	local p, _, rp, x, y = self:GetPoint()
	if ns.db then ns.db.window = { p, rp, x, y } end
end)
F:Hide()
if UISpecialFrames then table.insert(UISpecialFrames, "AsedioArcanoFrame") end -- Esc la cierra fuera de partida
if F.TitleText then F.TitleText:SetText(L["Asedio Arcano"]) end

local function text(parent, font, x, y, anchor)
	local t = parent:CreateFontString(nil, "OVERLAY", font or "GameFontNormal")
	t:SetPoint(anchor or "TOPLEFT", x, y)
	return t
end

-- Una grilla de texturas de cols x rows, fila 1 abajo.
local function grid(parent, cols, rows, cell, x, y)
	local g = { cols = cols, rows = rows, cell = cell }
	local bg = parent:CreateTexture(nil, "BACKGROUND")
	bg:SetPoint("TOPLEFT", x - 1, y + 1)
	bg:SetSize(cols * cell + 2, rows * cell + 2)
	bg:SetColorTexture(0.6, 0.47, 0.18, 0.9) -- filete dorado
	g.bg = bg
	for r = 1, rows do
		g[r] = {}
		for c = 1, cols do
			-- dos capas: el color de la escuela abajo y el ícono encima, sumando brillo
			local col = parent:CreateTexture(nil, "BORDER")
			col:SetSize(cell - 1, cell - 1)
			col:SetPoint("TOPLEFT", x + (c - 1) * cell, y - (rows - r) * cell)
			col:SetColorTexture(EMPTY[1], EMPTY[2], EMPTY[3])
			local t = parent:CreateTexture(nil, "ARTWORK")
			t:SetAllPoints(col)
			t:SetBlendMode("ADD")
			t:SetAlpha(0)
			t.col, t.small, t.c = col, cell < 12, c -- en los tableros chicos el ícono no se distingue: solo color
			g[r][c] = t
		end
	end
	return g
end

-- k: letra de la runa (o true = escombro sin tipo), nil = vacía; a < 1 = sombra
local function paint(t, k, a)
	a = a or 1
	if t._k == k and t._a == a then return end -- no repintar lo mismo cada cuadro
	t._k, t._a = k, a
	if not k then
		t.col:SetColorTexture(EMPTY[1], EMPTY[2], EMPTY[3], 1)
		t:SetAlpha(0)
		return
	end
	if k == true then k = "G" end
	local c = COLORS[k] or COLORS.G
	local soldier = not t.small and UI.Soldier(k, t.c)
	local dim = soldier and 0.6 or 0.8 -- detrás del retrato, el color de la pieza (para que se lea su forma)
	t.col:SetColorTexture(c[1] * dim, c[2] * dim, c[3] * dim, a < 1 and 0.3 or 1)
	if t.small then t:SetAlpha(0); return end
	if soldier then
		t:SetTexture(ns.ATLAS.file)
		t:SetTexCoord(UI.Coords(ns.SPRITES[soldier]))
		t:SetBlendMode("BLEND")
		t:SetDesaturated(false)
		t:SetAlpha(a < 1 and 0.35 or 1)
		return
	end
	t:SetBlendMode("ADD")
	t:SetTexture("Interface\\Icons\\" .. (ICONS[k] or ICONS.G))
	t:SetTexCoord(0.2, 0.8, 0.2, 0.8) -- solo el centro: llena el cuadro, sin marco ni figura
	t:SetDesaturated(k == "G")
	t:SetAlpha(a < 1 and 0.25 or 0.95)
end

local function setShown(g, on)
	g.bg:SetShown(on)
	for r = 1, g.rows do for c = 1, g.cols do g[r][c]:SetShown(on); g[r][c].col:SetShown(on) end end
end

-- Una runa pequeña en una grilla de 4x2
local function drawPiece(g, k)
	for r = 1, g.rows do for c = 1, g.cols do paint(g[r][c], nil) end end
	if not k then return end
	for _, cell in ipairs(E.ROT[k][0]) do
		local r, c = 3 - cell[1], cell[2]
		if k == "I" then r = 1 end
		if g[r] and g[r][c] then paint(g[r][c], k) end
	end
end

-- Contenido
local top = -32
UI.timer = text(F, "GameFontNormalLarge", 0, top, "TOP")
UI.score = text(F, "GameFontHighlight", 14, top)
UI.rivalLabel = text(F, "GameFontHighlight", -14, top, "TOPRIGHT")
text(F, "GameFontNormalSmall", 14, top - 22):SetText(L["Reserva"])
UI.hold = grid(F, 4, 2, SMALL, 14, top - 36)
UI.meterBg = F:CreateTexture(nil, "BACKGROUND")
UI.meterBg:SetPoint("TOPLEFT", BX - 10, top - 28)
UI.meterBg:SetSize(6, H * CELL)
UI.meterBg:SetColorTexture(0.1, 0.05, 0.05, 0.9)
UI.meter = F:CreateTexture(nil, "ARTWORK")
UI.meter:SetPoint("BOTTOMLEFT", UI.meterBg, "BOTTOMLEFT")
UI.meter:SetWidth(6)
UI.meter:SetColorTexture(0.9, 0.15, 0.1)
UI.board = grid(F, W, H, CELL, BX, top - 28)
text(F, "GameFontNormalSmall", NX, top - 22):SetText(L["Próximas"])
UI.next = {}
for i = 1, 5 do UI.next[i] = grid(F, 4, 2, SMALL, NX, top - 36 - (i - 1) * (2 * SMALL + 10)) end
UI.stats = text(F, "GameFontDisableSmall", 14, 22 - FH)
UI.big = text(F, "GameFontNormalHuge", BX + W * CELL / 2, top - 28 - H * CELL / 2, "CENTER")
UI.fx = text(F, "GameFontNormalLarge", BX + W * CELL / 2, top - 28 - H * CELL / 3, "CENTER")
UI.fxLeft = 0

-- Tableros rivales: uno grande en 1v1, hasta 4 chicos en grupo
UI.rivalBig = grid(F, W, H, RBIG, RX, top - 46)
UI.rivalBigName = text(F, "GameFontNormalSmall", RX, top - 32)
UI.rivalSmall, UI.rivalSmallName = {}, {}
for i = 1, 4 do
	local x, y = RX + ((i - 1) % 2) * RGAP, top - 46 - math.floor((i - 1) / 2) * (H * RSMALL + 30)
	UI.rivalSmall[i] = grid(F, W, H, RSMALL, x, y)
	UI.rivalSmallName[i] = text(F, "GameFontNormalSmall", x, y + 14)
end

-- Menú
local menu = CreateFrame("Frame", nil, F)
UI.menu = menu
menu:SetPoint("TOPLEFT", 10, -26)
menu:SetPoint("BOTTOMRIGHT", -10, 10)
menu:SetFrameLevel(F:GetFrameLevel() + 20)
local shade = menu:CreateTexture(nil, "BACKGROUND")
shade:SetAllPoints()
shade:SetColorTexture(0.03, 0.01, 0.06, 0.93)
UI.result = text(menu, "GameFontNormalLarge", 0, -18, "TOP")
UI.rankText = text(menu, "GameFontHighlight", 0, -58, "TOP")
UI.searchText = text(menu, "GameFontNormal", 0, -330, "TOP")

local function button(label, y, onClick, width)
	local b = CreateFrame("Button", nil, menu, "UIPanelButtonTemplate")
	b:SetSize(width or 220, 26)
	b:SetPoint("TOP", 0, y)
	b:SetText(label)
	b:SetScript("OnClick", onClick)
	return b
end

UI.queueBtn = button(L["1v1 en fila"], -110, function()
	if ns.Net.state == "idle" then ns.Net.Search() else ns.Net.Cancel() end
end)
UI.botBtn = button(L["Contra el bot"], -146, function() ns.Match.StartBot(ns.db.botLevel) end)
UI.levelBtn = button("", -176, function()
	ns.db.botLevel = ns.db.botLevel % 3 + 1
	UI.Refresh()
end, 160)
UI.soloBtn = button(L["Récord (2 minutos)"], -212, function() ns.Match.StartSolo() end)
UI.groupBtn = button(L["Asedio en grupo"], -248, function() ns.Net.GroupInvite() end)
-- Durante una partida el menú se abre encima (pausa contra el bot o en récord) y deja cambiar de modo
UI.resumeBtn = button(L["Seguir jugando"], -288, function() UI.SetMenu(false) end, 150)
UI.resumeBtn:ClearAllPoints()
UI.resumeBtn:SetPoint("TOPRIGHT", menu, "TOP", -4, -288)
UI.leaveBtn = button(L["Abandonar"], -288, function() UI.SetMenu(false); ns.Match.Leave() end, 150)
UI.leaveBtn:ClearAllPoints()
UI.leaveBtn:SetPoint("TOPLEFT", menu, "TOP", 4, -288)
UI.menuBtn = CreateFrame("Button", nil, F, "UIPanelButtonTemplate")
UI.menuBtn:SetSize(64, 20)
UI.menuBtn:SetPoint("BOTTOMRIGHT", -16, 14)
UI.menuBtn:SetText(L["Menú"])
UI.menuBtn:SetScript("OnClick", function() UI.SetMenu(true) end)

function UI.SetMenu(on)
	UI.menuOpen = on
	ns.Match.SetPaused(on)
	UI.Refresh()
end

UI.helpText = text(menu, "GameFontDisableSmall", 0, -370, "TOP")
UI.helpText:SetWidth(380)
UI.helpText:SetText(L["Flechas: izq. y der. mover · abajo bajar · arriba o X girar · Z al revés · Espacio soltar · C guardar · Esc esconder"] .. "\n" ..
	L["Limpia líneas para mandar escombros. Gana quien haga más KO en 2 minutos."])

-- El botón del Asedio: al lado del orbe (o donde lo arrastres). En vuelo crece bajo el
-- temporizador del vuelo para invitarte a jugar; al aterrizar vuelve a su lugar.
local mini = CreateFrame("Button", "AsedioArcanoMini", UIParent, "BackdropTemplate")
UI.mini = mini
mini:SetFrameStrata("MEDIUM")
mini:SetMovable(true)
mini:SetClampedToScreen(true)
mini:RegisterForDrag("LeftButton")
mini:SetScript("OnDragStart", function(self) if not self.wide then self:StartMoving() end end)
mini:SetScript("OnDragStop", function(self)
	self:StopMovingOrSizing()
	local p, _, rp, x, y = self:GetPoint()
	if ns.db then ns.db.launcher = { p, rp, x, y } end
end)
if mini.SetBackdrop then
	mini:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
	mini:SetBackdropColor(0.06, 0.03, 0.1, 0.95)
	mini:SetBackdropBorderColor(1, 0.8, 0.3)
end
mini.icon = mini:CreateTexture(nil, "ARTWORK")
mini.icon:SetTexture("Interface\\AddOns\\AsedioArcano\\Media\\Icon")
mini.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
mini.glow = mini:CreateTexture(nil, "OVERLAY")
mini.glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
mini.glow:SetBlendMode("ADD")
mini.glow:SetPoint("CENTER", mini.icon, "CENTER")
mini.pulse = mini.glow:CreateAnimationGroup()
mini.pulse:SetLooping("BOUNCE")
local fade = mini.pulse:CreateAnimation("Alpha")
fade:SetFromAlpha(1)
fade:SetToAlpha(0.25)
fade:SetDuration(0.8)
UI.miniText = mini:CreateFontString(nil, "OVERLAY", "GameFontNormal")
mini.sub = mini:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
mini:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
mini:SetScript("OnClick", function() UI.Toggle() end)
mini:SetScript("OnEnter", function(self)
	GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
	GameTooltip:SetText(L["Asedio Arcano"])
	GameTooltip:AddLine(L["Clic: abrir el juego"], 1, 1, 1)
	if not self.wide then GameTooltip:AddLine(L["Arrástralo para moverlo"], 0.7, 0.7, 0.7) end
	GameTooltip:Show()
end)
mini:SetScript("OnLeave", function() GameTooltip:Hide() end)
mini:Hide()

local function place(wide)
	mini.wide = wide
	mini:ClearAllPoints()
	mini.icon:ClearAllPoints()
	UI.miniText:ClearAllPoints()
	mini.sub:ClearAllPoints()
	if wide then
		mini:SetSize(230, 42)
		mini.icon:SetSize(30, 30)
		mini.icon:SetPoint("LEFT", 6, 0)
		UI.miniText:SetPoint("TOPLEFT", mini.icon, "TOPRIGHT", 8, -1)
		mini.sub:SetPoint("BOTTOMLEFT", mini.icon, "BOTTOMRIGHT", 8, 1)
		local timer = _G.PolestarFlightTimer
		if timer and timer:IsShown() then mini:SetPoint("TOP", timer, "BOTTOM", 0, -6) else mini:SetPoint("TOP", 0, -120) end
		mini.glow:SetSize(58, 58)
		mini.pulse:Play()
	else
		mini:SetSize(38, 38)
		mini.icon:SetSize(28, 28)
		mini.icon:SetPoint("CENTER")
		mini.sub:SetPoint("TOP", mini, "BOTTOM", 0, -1)
		local pos, orb = ns.db and ns.db.launcher, _G.OrbeDeDalaranFloat
		if pos and pos[1] then mini:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
		elseif orb then mini:SetPoint("RIGHT", orb, "LEFT", -6, 0)
		else mini:SetPoint("TOP", 0, -120) end
		mini.glow:SetSize(0.1, 0.1)
		mini.pulse:Stop()
	end
	UI.miniText:SetShown(wide)
end

-- Aviso con hasta dos botones (sugerir al volar, invitación de grupo, aterrizaje)
local toast = CreateFrame("Frame", "AsedioArcanoToast", UIParent, "BackdropTemplate")
UI.toast = toast
toast:SetSize(320, 74)
toast:SetPoint("TOP", 0, -160)
toast:SetFrameStrata("DIALOG")
if toast.SetBackdrop then
	toast:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
	toast:SetBackdropColor(0.05, 0.02, 0.1, 0.92)
	toast:SetBackdropBorderColor(0.7, 0.45, 1, 0.9)
end
toast.text = text(toast, "GameFontHighlight", 0, -10, "TOP")
toast.text:SetWidth(300)
toast.b = {}
for i = 1, 3 do
	local b = CreateFrame("Button", nil, toast, "UIPanelButtonTemplate")
	b:SetSize(96, 22)
	b:SetPoint("BOTTOM", (i - 2) * 102, 8)
	toast.b[i] = b
end
toast:Hide()

-- opts = { { "Texto", fn }, ... }; secs = se cierra solo
function UI.Toast(msg, opts, secs)
	toast.text:SetText(msg)
	opts = opts or {}
	for i = 1, 3 do
		local o = opts[i]
		toast.b[i]:SetShown(o ~= nil)
		if o then
			toast.b[i]:SetText(o[1])
			toast.b[i]:SetScript("OnClick", function() toast:Hide(); if o[2] then o[2]() end end)
		end
	end
	toast:Show()
	toast.until_ = secs and (GetTime() + secs) or nil
	if PlaySound and SOUNDKIT and SOUNDKIT.TELL_MESSAGE then PlaySound(SOUNDKIT.TELL_MESSAGE) end
end
toast:SetScript("OnUpdate", function(self)
	if self.until_ and GetTime() > self.until_ then self:Hide() end
end)

-- Dibujo
local function fmtTime(s)
	s = math.max(0, math.ceil(s))
	return ("%d:%02d"):format(math.floor(s / 60), s % 60)
end

local function drawRival(g, r)
	for row = 1, H do
		local src = r.g and r.g.board[row] or (r.board and r.board[row])
		for col = 1, W do
			local v = src and src[col]
			if v == true then paint(g[row][col], "G")
			elseif v then paint(g[row][col], COLORS[v] and v or "G")
			else paint(g[row][col], nil) end
		end
	end
end

function UI.Draw()
	local m = ns.Match.cur
	if not m then return end
	local g = m.g
	local cur = g.cur
	local ghost = g:Ghost()
	local piece, shadow = {}, {}
	if not g.over and m.countdown <= 0 then
		for _, c in ipairs(E.Cells(cur.k, cur.r, cur.x, cur.y)) do piece[c[1] * 100 + c[2]] = true end
		for _, c in ipairs(E.Cells(cur.k, cur.r, cur.x, ghost)) do shadow[c[1] * 100 + c[2]] = true end
	end
	for r = 1, H do
		local row = g.board[r]
		for c = 1, W do
			local t, key = UI.board[r][c], r * 100 + c
			if piece[key] then paint(t, cur.k)
			elseif row[c] then paint(t, row[c])
			elseif shadow[key] then paint(t, cur.k, 0.3)
			else paint(t, nil) end
		end
	end
	drawPiece(UI.hold, g.hold)
	local nx = g:Next(5)
	for i = 1, 5 do drawPiece(UI.next[i], nx[i]) end
	UI.meter:SetHeight(math.max(0.01, math.min(H, g:Pending()) * CELL))
	UI.meter:SetShown(g:Pending() > 0)

	UI.timer:SetText(m.countdown > 0 and "" or fmtTime(g:Left()))
	UI.big:SetText(m.countdown > 0 and tostring(math.ceil(m.countdown)) or (m.paused and L["Pausa"] or ""))
	if m.mode == "solo" then
		UI.score:SetText(L["Puntos %d"]:format(g.score))
		UI.rivalLabel:SetText(L["Récord %d"]:format(ns.db.best))
	else
		UI.score:SetText(("|cffb48cffKO %d|r"):format(m.kos))
		UI.rivalLabel:SetText(L["caíste %d"]:format(g.kod))
	end
	UI.stats:SetText(L["Líneas %d · Enviados %d · Puntos %d"]:format(g.lines, g.sent, g.score))

	local n = #m.order
	setShown(UI.rivalBig, n == 1)
	UI.rivalBigName:SetShown(n == 1)
	for i = 1, 4 do
		setShown(UI.rivalSmall[i], n > 1 and i <= n)
		UI.rivalSmallName[i]:SetShown(n > 1 and i <= n)
	end
	for i, name in ipairs(m.order) do
		local r = m.rivals[name]
		local label = ("%s  KO %d%s"):format(name, r.kos, r.gone and L[" (se fue)"] or "")
		if n == 1 then
			drawRival(UI.rivalBig, r)
			UI.rivalBigName:SetText(label)
		elseif i <= 4 then
			drawRival(UI.rivalSmall[i], r)
			UI.rivalSmallName[i]:SetText(label)
		end
	end
	if UI.fxLeft > 0 then UI.fxLeft = UI.fxLeft - 0.03 else UI.fx:SetText("") end
end

function UI.Fx(kind, a, b, c)
	local msg
	if kind == "lines" then
		local names = { "", L["Doble"], L["Triple"], L["¡Asedio!"] }
		if b then msg = a > 1 and L["Giro arcano doble"] or L["Giro arcano"]
		elseif a > 1 then msg = names[a] end
		if c and c >= 1 then msg = (msg and msg .. " · " or "") .. "Combo " .. c end
	elseif kind == "ko" then
		msg = "|cff40ff40" .. L["KO a %s"]:format(tostring(a)) .. "|r"
		if PlaySound and SOUNDKIT and SOUNDKIT.RAID_WARNING then PlaySound(SOUNDKIT.RAID_WARNING) end
	elseif kind == "fall" then
		msg = "|cffff4040" .. L["Caíste"] .. "|r"
	elseif kind == "left" then
		msg = L["%s se fue"]:format(tostring(a))
	end
	if msg then UI.fx:SetText(msg); UI.fxLeft = 1.2 end
end

-- El soldado de la runa k en la columna c: la raza va por columna (las columnas no se corren al
-- limpiar líneas, así nadie cambia de cara) y la túnica es el color de la pieza. Escombros: ninguno.
function UI.Soldier(k, c)
	if not ns.SPRITES or not ns.RACES then return end
	local n = ns.RACES[(c - 1) % #ns.RACES + 1] .. tostring(k)
	return ns.SPRITES[n] and n
end

-- Coordenadas del sprite i dentro del atlas
function UI.Coords(i)
	local A = ns.ATLAS
	local n, x, y = A.cell / A.size, i % A.cols, math.floor(i / A.cols)
	return x * n, (x + 1) * n, y * n, (y + 1) * n
end

-- ¡A la carga! Los soldados de las filas limpiadas saltan del tablero y corren al del rival (en
-- récord, fuera de la ventana). Solo es dibujo: el ataque real ya lo calculó el motor.
local army = CreateFrame("Frame", nil, F)
army:SetAllPoints()
army:SetFrameLevel(F:GetFrameLevel() + 10)
UI.army, UI.runners = army, {}
local RUN = 0.9

local function target(c)
	local m = ns.Match.cur
	local n = m and #m.order or 0
	if n == 1 then return RX + W * RBIG / 2, top - 46 - H * RBIG / 2 end
	if n > 1 then
		local i = (c - 1) % math.min(n, 4)
		return RX + i % 2 * RGAP + W * RSMALL / 2, top - 46 - math.floor(i / 2) * (H * RSMALL + 30) - H * RSMALL / 2
	end
	return FW + 30, top - 28 - H * CELL / 2 -- fuera de la ventana
end

function UI.Charge(gone)
	if not ns.SPRITES or not gone or not F:IsShown() then return end -- escondida no corre el OnUpdate
	local free = 1
	for i, row in ipairs(gone) do
		if row.r <= H then
			for c = 1, W do
				local k = row.row[c]
				if UI.Soldier(k, c) then
					while UI.runners[free] and UI.runners[free].t do free = free + 1 end
					local s = UI.runners[free]
					if not s then
						s = army:CreateTexture(nil, "OVERLAY")
						s:SetTexture(ns.ATLAS.file)
						s:SetSize(CELL + 4, CELL + 4)
						UI.runners[free] = s
					end
					s.k, s.t, s.delay = UI.Soldier(k, c), 0, (c - 1) * 0.03 + (i - 1) * 0.08
					s.x0, s.y0 = BX + (c - 1) * CELL, top - 28 - (H - row.r) * CELL
					s.x1, s.y1 = target(c)
					s:SetTexCoord(UI.Coords(ns.SPRITES[s.k]))
					s:ClearAllPoints()
					s:SetPoint("TOPLEFT", s.x0, s.y0)
					s:SetAlpha(1)
					s:Show()
				end
			end
		end
	end
	if next(UI.runners) then army:Show() end
end

army:SetScript("OnUpdate", function(_, dt)
	local busy = false
	for _, s in ipairs(UI.runners) do
		if s.t then
			s.t = s.t + dt
			local p = (s.t - s.delay) / RUN
			if p >= 1 then
				s.t = false
				s:Hide()
			elseif p > 0 then
				busy = true
				local e = p * p * (3 - 2 * p) -- arranca y frena suave
				local hop = math.abs(math.sin(s.t * 18)) * 4
				s:SetPoint("TOPLEFT", s.x0 + (s.x1 - s.x0) * e, s.y0 + (s.y1 - s.y0) * e + hop)
				s:SetTexCoord(UI.Coords(ns.SPRITES[s.k .. (math.floor(s.t * 10) % 2 + 1)]))
				s:SetAlpha(p > 0.8 and (1 - p) * 5 or 1)
			else
				busy = true
			end
		end
	end
	if not busy then army:Hide() end
end)
army:Hide()

local function hideBoards(on)
	setShown(UI.board, on); setShown(UI.hold, on)
	for i = 1, 5 do setShown(UI.next[i], on) end
	if not on then
		setShown(UI.rivalBig, false); UI.rivalBigName:Hide()
		for i = 1, 4 do setShown(UI.rivalSmall[i], false); UI.rivalSmallName[i]:Hide() end
	end
end

function UI.Refresh()
	if not ns.db then return end
	local m = ns.Match.cur
	local playing = m and not m.finished
	if not playing then UI.menuOpen = false end
	menu:SetShown(not playing or UI.menuOpen)
	UI.menuBtn:SetShown(playing and not UI.menuOpen)
	UI.resumeBtn:SetShown(playing)
	UI.leaveBtn:SetShown(playing)
	local vsPeople = m and (m.mode == "net" or m.mode == "group")
	UI.leaveBtn:SetText(vsPeople and L["Abandonar (pierdes)"] or L["Abandonar"])
	UI.Bind(F:IsShown() and playing and not UI.menuOpen)
	local title = ns.Rank.Title(ns.db.rating)
	UI.rankText:SetText(L["Rango %s (%d) · %dV %dD %dE · Récord %d"]:format(title, ns.db.rating,
		ns.db.wins, ns.db.losses, ns.db.draws, ns.db.best))
	UI.levelBtn:SetText(L["Nivel del bot: "] .. L[ns.Bot.LEVELS[ns.db.botLevel].name])
	local searching = ns.Net.state ~= "idle"
	UI.queueBtn:SetText(searching and L["Cancelar búsqueda"] or L["1v1 en fila"])
	UI.searchText:SetText(searching and L["Buscando rival… ¿Un amigo? /asedio retar Nombre Apellido"] or "")
	UI.groupBtn:SetEnabled(IsInGroup and IsInGroup() or false)
	if not (m and m.finished) then UI.result:SetText("") end
	UI.UpdateMini()
end

function UI.UpdateMini()
	if not ns.db then return end
	if F:IsShown() then mini:Hide(); return end
	local m = ns.Match.cur
	local active = m and not m.finished
	local wide = (UnitOnTaxi and UnitOnTaxi("player") and ns.db.suggest) and true or false
	-- en tierra el Asedio vive en la Sala de Juegos (un solo botón para todos los juegos)
	if not wide and _G.SalaDeJuegos then mini:Hide(); mini.wide = nil; return end
	if mini.wide ~= wide or not mini:IsShown() then place(wide) end
	local status = active and (InCombatLockdown() and L["en combate"] or m.paused and L["en pausa"] or fmtTime(m.g:Left()))
	local searching = ns.Net.state ~= "idle"
	UI.miniText:SetText(active and L["Seguir el asedio"] or L["Jugar Asedio Arcano"])
	if wide then
		mini.sub:SetText(active and ("%s · KO %d"):format(status, m.kos) or searching and L["buscando rival…"] or L["duelo de runas mientras vuelas"])
	else
		mini.sub:SetText(active and status or searching and L["buscando…"] or "")
	end
	mini:Show()
end

function UI.Show()
	if InCombatLockdown() then C.Say(L["termina el combate primero."]); return end
	F:Show()
end

function UI.Toggle()
	if F:IsShown() then F:Hide() else UI.Show() end
end

-- Eventos desde Match / Net
function UI.OnStart(m)
	UI.menuOpen = false
	hideBoards(true)
	UI.result:SetText("")
	UI.Show()
	UI.Refresh()
	if PlaySound and SOUNDKIT and SOUNDKIT.READY_CHECK then PlaySound(SOUNDKIT.READY_CHECK) end
end

function UI.OnFinish(m)
	local msg
	if m.mode == "solo" then
		msg = L["Terminó: %d puntos"]:format(m.g.score) .. (m.g.score >= ns.db.best and (" · |cff40ff40" .. L["¡nuevo récord!"] .. "|r") or "")
	else
		local word = m.result == 1 and ("|cff40ff40" .. L["Victoria"] .. "|r") or m.result == 0 and ("|cffff4040" .. L["Derrota"] .. "|r") or L["Empate"]
		msg = L["%s · KO %d, caíste %d"]:format(word, m.kos, m.g.kod)
		if m.forfeit then msg = msg .. L[" (el rival se fue)"] end
		if m.change and m.change ~= 0 then msg = msg .. (" · %+d"):format(m.change) end
	end
	UI.result:SetText(msg)
	UI.Refresh()
	if not F:IsShown() then UI.Toast(L["Asedio Arcano"] .. ": " .. msg, { { L["Ver"], UI.Show }, { L["Cerrar"] } }, 15) end
	if ns.Flight then ns.Flight.MatchEnded() end
end

function UI.OnLeave()
	hideBoards(false)
	UI.Refresh()
end

function UI.OnSearch() UI.Refresh() end

function UI.GroupInvite(leader)
	UI.Toast(L["%s te invita a un asedio en grupo."]:format(leader), { { L["Unirme"], ns.Net.JoinGroup }, { L["No"] } }, 10)
end

-- Teclado
local held, heldFor, repeatIn = {}, {}, {}
local DAS, ARR, SOFT = 0.17, 0.05, 0.04

local function playing()
	local m = ns.Match.cur
	return m and not m.finished and not m.paused and not UI.menuOpen and m.countdown <= 0 and not m.g.over
end

local function act(a)
	local g = ns.Match.cur.g
	if a == "left" then g:Move(-1)
	elseif a == "right" then g:Move(1)
	elseif a == "down" then g:SoftDrop()
	elseif a == "cw" then g:Rotate(1)
	elseif a == "ccw" then g:Rotate(-1)
	elseif a == "drop" then g:HardDrop()
	elseif a == "hold" then g:Hold() end
end

-- Las teclas se toman con atajos temporales (override bindings) solo mientras juegas con la
-- ventana abierta: así funcionan aunque otra ventana tenga el foco, y Espacio no salta.
-- Se sueltan al cerrar, al terminar y antes del combate (en combate no se pueden tocar).
local heldKey = {}
local keyBtn = CreateFrame("Button", "AsedioArcanoKeys", UIParent)
keyBtn:RegisterForClicks("AnyDown", "AnyUp")
keyBtn:SetScript("OnClick", function(_, key, down) UI.Press(key, down ~= false) end)

function UI.Press(key, down)
	if key == "ESCAPE" then if down then F:Hide() end return end
	local a = KEYS[key]
	if not a then return end
	if not down then held[a] = nil; return end
	if not playing() then return end
	act(a)
	if a == "left" or a == "right" or a == "down" then
		held[a], heldKey[a], repeatIn[a] = true, key, a == "down" and SOFT or DAS
	end
end

local bound = false
function UI.Bind(on)
	if on == bound or InCombatLockdown() or not SetOverrideBindingClick then return end
	bound = on
	ClearOverrideBindings(keyBtn)
	if not on then wipe(held); return end
	for key in pairs(KEYS) do SetOverrideBindingClick(keyBtn, true, key, "AsedioArcanoKeys", key) end
	SetOverrideBindingClick(keyBtn, true, "ESCAPE", "AsedioArcanoKeys", "ESCAPE")
end

F:SetScript("OnUpdate", function(_, dt)
	if playing() then
		for a in pairs(held) do
			-- por si no llega el "soltar" de la tecla
			if IsKeyDown and heldKey[a] and not IsKeyDown(heldKey[a]) then held[a] = nil end
		end
		for a in pairs(held) do
			repeatIn[a] = repeatIn[a] - dt
			while repeatIn[a] <= 0 do
				act(a)
				repeatIn[a] = repeatIn[a] + (a == "down" and SOFT or ARR)
			end
		end
	else
		wipe(held)
	end
	UI.Draw()
	local m = ns.Match.cur
	UI.Bind(m and not m.finished and not UI.menuOpen or false)
end)

F:SetScript("OnShow", function()
	if ns.db and ns.db.window and ns.db.window[1] then
		F:ClearAllPoints()
		F:SetPoint(ns.db.window[1], UIParent, ns.db.window[2], ns.db.window[3], ns.db.window[4])
	end
	ns.Match.SetPaused(false)
	UI.Refresh()
end)
F:SetScript("OnHide", function()
	UI.Bind(false)
	wipe(held)
	ns.Match.SetPaused(true)
	UI.Refresh()
end)

-- En combate el tablero se esconde (el teclado no se puede soltar con seguridad en combate).
C.On("PLAYER_REGEN_DISABLED", function()
	if F:IsShown() then F:Hide() end
	ns.Match.SetPaused(true)
	if ns.Match.Active() and ns.Match.cur.mode ~= "bot" and ns.Match.cur.mode ~= "solo" then
		C.Say(L["entraste en combate: el tablero se esconde, pero tu rival sigue jugando."])
	end
end)
C.On("PLAYER_REGEN_ENABLED", function() UI.UpdateMini() end)

C_Timer.NewTicker(0.5, function() if ns.db then UI.UpdateMini() end end)

-- En la Sala de Juegos, con su estado (partida en curso o buscando rival)
if _G.SalaDeJuegos then
	SalaDeJuegos.Register({
		id = "asedio", name = L["Asedio Arcano"], icon = "Interface\\AddOns\\AsedioArcano\\Media\\Icon",
		addon = "AsedioArcano", url = "github.com/Jaukedev/asedio-arcano/releases",
		desc = L["Duelo de runas: 1v1, contra el bot, récord o en grupo"],
		open = function() UI.Toggle() end,
		store = function() return ns.db end,
		status = function()
			local m = ns.Match and ns.Match.cur
			if m and not m.finished then return L["Asedio en curso"] end
			if ns.Net and ns.Net.state ~= "idle" then return L["buscando rival…"] end
		end,
	})
end
