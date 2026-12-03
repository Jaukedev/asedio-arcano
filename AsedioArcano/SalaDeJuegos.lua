-- Sala de Juegos: un solo botón para todos los juegos (Asedio Arcano, Criptas de Karazhan y los
-- que vengan). Este archivo va copiado igual en cada juego; si hay varias copias, la de versión
-- más alta reemplaza las funciones y todas comparten el mismo botón y la misma lista.
--
--   SalaDeJuegos.Register({ id, name, icon, desc, open = fn, status = fn, store = fn })
--   status() → texto corto o nil (p. ej. "2:31 · KO 3"); store() → tabla guardada del juego,
--   donde la sala anota la posición del botón (en todas las que haya, para no perderla).

local VERSION = 1
local S = _G.SalaDeJuegos
if S and S.version >= VERSION then return end
S = S or { games = {} }
S.version = VERSION
_G.SalaDeJuegos = S

local ICON = "Interface\\Icons\\INV_Misc_Ticket_Darkmoon_01"
local ROW_H = 44

function S.Register(def)
	for i, g in ipairs(S.games) do
		if g.id == def.id then S.games[i] = def; S.Refresh(); return end
	end
	S.games[#S.games + 1] = def
	S.Refresh()
end

local function stores()
	local out = {}
	for _, g in ipairs(S.games) do
		local db = g.store and g.store()
		if type(db) == "table" then out[#out + 1] = db end
	end
	return out
end

-- El botón ------------------------------------------------------------------------------------

local b = _G.SalaDeJuegosBoton or CreateFrame("Button", "SalaDeJuegosBoton", UIParent, "BackdropTemplate")
S.button = b
b:SetSize(38, 38)
b:SetFrameStrata("MEDIUM")
b:SetMovable(true)
b:SetClampedToScreen(true)
b:RegisterForDrag("LeftButton")
if b.SetBackdrop then
	b:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
	b:SetBackdropColor(0.06, 0.03, 0.1, 0.95)
	b:SetBackdropBorderColor(1, 0.8, 0.3)
end
S.icon = S.icon or b:CreateTexture(nil, "ARTWORK")
S.icon:SetTexture(ICON)
S.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
S.icon:SetSize(28, 28)
S.icon:SetPoint("CENTER")
S.sub = S.sub or b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
S.sub:SetPoint("TOP", b, "BOTTOM", 0, -1)
b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
b:Hide()

function S.Place()
	b:ClearAllPoints()
	local pos
	for _, db in ipairs(stores()) do pos = pos or db.sala end
	local orb = _G.OrbeDeDalaranFloat
	if pos and pos[1] then b:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
	elseif orb then b:SetPoint("RIGHT", orb, "LEFT", -6, 0)
	else b:SetPoint("TOP", 0, -120) end
end

b:SetScript("OnDragStart", function(self) self:StartMoving() end)
b:SetScript("OnDragStop", function(self)
	self:StopMovingOrSizing()
	local p, _, rp, x, y = self:GetPoint()
	for _, db in ipairs(stores()) do db.sala = { p, rp, x, y } end
end)
b:SetScript("OnEnter", function(self)
	GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
	GameTooltip:SetText("Sala de Juegos")
	GameTooltip:AddLine("Clic: elegir un juego", 1, 1, 1)
	GameTooltip:AddLine("Arrástralo para moverlo", 0.7, 0.7, 0.7)
	GameTooltip:Show()
end)
b:SetScript("OnLeave", function() GameTooltip:Hide() end)

-- El menú -------------------------------------------------------------------------------------

local menu = _G.SalaDeJuegosMenu or CreateFrame("Frame", "SalaDeJuegosMenu", UIParent, "BackdropTemplate")
S.menu = menu
menu:SetFrameStrata("DIALOG")
if menu.SetBackdrop then
	menu:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
		edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Gold-Border",
		tile = true, tileSize = 32, edgeSize = 24, insets = { left = 7, right = 7, top = 7, bottom = 7 } })
end
S.title = S.title or menu:CreateFontString(nil, "OVERLAY", "GameFontNormal")
S.title:SetPoint("TOP", 0, -12)
S.title:SetText("Sala de Juegos")
S.rows = S.rows or {}
menu:Hide()
if UISpecialFrames then table.insert(UISpecialFrames, "SalaDeJuegosMenu") end

local function row(i)
	local r = S.rows[i]
	if r then return r end
	r = CreateFrame("Button", nil, menu)
	r:SetSize(264, ROW_H - 4)
	r:SetPoint("TOPLEFT", 12, -30 - (i - 1) * ROW_H)
	r:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
	r.icon = r:CreateTexture(nil, "ARTWORK")
	r.icon:SetSize(34, 34)
	r.icon:SetPoint("LEFT", 2, 0)
	r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	r.name = r:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 8, -2)
	r.desc = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	r.desc:SetPoint("BOTTOMLEFT", r.icon, "BOTTOMRIGHT", 8, 2)
	r.desc:SetWidth(214)
	r.desc:SetJustifyH("LEFT")
	r:SetScript("OnClick", function(self)
		menu:Hide()
		if self.game and self.game.open then self.game.open() end
	end)
	S.rows[i] = r
	return r
end

function S.Open()
	for i, g in ipairs(S.games) do
		local r = row(i)
		r.game = g
		r.icon:SetTexture(g.icon or ICON)
		r.name:SetText(g.name)
		local st = g.status and g.status()
		r.desc:SetText(st and st ~= "" and ("|cff7fff7f" .. st .. "|r") or (g.desc or ""))
		r:Show()
	end
	for i = #S.games + 1, #S.rows do S.rows[i]:Hide() end
	menu:SetSize(288, 40 + #S.games * ROW_H)
	menu:ClearAllPoints()
	menu:SetPoint("TOPLEFT", b, "BOTTOMLEFT", 0, -16)
	menu:Show()
end

b:SetScript("OnClick", function() if menu:IsShown() then menu:Hide() else S.Open() end end)

-- Se muestra en cuanto hay un juego; debajo, el estado del que esté en curso.
function S.Refresh()
	if #S.games == 0 then b:Hide(); return end
	if not b:IsShown() then S.Place() end
	local sub = ""
	for _, g in ipairs(S.games) do
		local st = g.status and g.status()
		if st and st ~= "" then sub = st; break end
	end
	S.sub:SetText(sub)
	b:Show()
end

if not S.ticker and C_Timer then S.ticker = C_Timer.NewTicker(1, function() S.Refresh() end) end
-- la posición guardada llega con los datos de los juegos (después de cargar)
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function() S.Place(); S.Refresh() end)
