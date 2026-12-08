// luatest carga los archivos de Asedio Arcano en Lua 5.1 (gopher-lua), en el orden
// del TOC, con funciones de WoW simuladas, y corre tests.lua.
//
//	go run . <carpeta del addon> <tests.lua>
package main

import (
	"bufio"
	"fmt"
	"os"
	"path/filepath"
	"strings"

	lua "github.com/yuin/gopher-lua"
)

const stubs = `
local realprint = print
function ok(name) realprint("ok: " .. name) end
local noop = function() end
-- "any": se puede llamar e indexar sin fin, para lo que no importa en las pruebas
local any
any = setmetatable({}, { __call = function() return any end, __index = function() return any end })
local methods, frameMT = {}
frameMT = { __index = function(_, k) return methods[k] or any end }
local function newFrame() return setmetatable({ _shown = true }, frameMT) end
function methods:SetScript(k, f) rawset(self, "_s_" .. k, f) end
function methods:GetScript(k) return rawget(self, "_s_" .. k) end
function methods:Show() local was = self._shown; self._shown = true; if not was and self._s_OnShow then self._s_OnShow(self) end end
function methods:Hide() local was = self._shown; self._shown = false; if was and self._s_OnHide then self._s_OnHide(self) end end
function methods:IsShown() return self._shown end
function methods:SetShown(on) if on then self:Show() else self:Hide() end end
function methods:SetText(t) self._text = t end
function methods:GetText() return self._text end
function methods:GetFrameLevel() return 1 end
function methods:RegisterEvent(e) self._events = self._events or {}; self._events[e] = true end
methods.CreateTexture, methods.CreateFontString = newFrame, newFrame
function CreateFrame() return newFrame() end
-- dispara un evento a todos los marcos que lo registraron
FRAMES = {}
local realCreate = CreateFrame
function CreateFrame(...) local f = realCreate(...); FRAMES[#FRAMES + 1] = f; return f end
function Fire(event, ...)
	for _, f in ipairs(FRAMES) do
		if f._events and f._events[event] and f._s_OnEvent then f._s_OnEvent(f, event, ...) end
	end
end
UIParent = CreateFrame()
DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) SAID = m end }
function hooksecurefunc() end
function InCombatLockdown() return STUB_COMBAT end
function print() end
function IsInGroup() return STUB_GROUP end
function IsInRaid() return false end
function IsInGuild() return false end
UISpecialFrames, SlashCmdList = {}, {}
TIMERS = {}
C_Timer = { After = function(_, f) TIMERS[#TIMERS + 1] = f end, NewTicker = function() return { Cancel = noop } end }
C_ChatInfo = { RegisterAddonMessagePrefix = noop, SendAddonMessage = function(...) SENT = SENT or {}; SENT[#SENT + 1] = { ... } end }
function UnitName() return STUB_NAME or "Deme", STUB_SURNAME end
function GetRealmName() return "Forever" end
function UnitLevel() return 31 end
function UnitClass() return "Cazador", "HUNTER" end
function UnitFactionGroup() return "Horde" end
function UnitOnTaxi() return STUB_TAXI end
function GetTime() return STUB_TIME or 0 end
function time() return STUB_TIME or 0 end
local function chan(n) if type(n) ~= "string" or n == "" then error("Usage: canal sin nombre", 2) end end
function GetChannelName(n) chan(n); return 0 end
function JoinTemporaryChannel(n) chan(n) end
function LeaveChannelByName(n) chan(n) end
function PlaySound() end
SOUNDKIT = {}
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
tinsert = table.insert
`

func main() {
	if len(os.Args) != 3 {
		fmt.Println("uso: luatest <carpeta del addon> <tests.lua>")
		os.Exit(2)
	}
	addon := os.Args[1]
	L := lua.NewState()
	defer L.Close()
	must(L.DoString(stubs))
	must(L.DoString(`ns = {}`))
	for _, f := range tocFiles(filepath.Join(addon, "AsedioArcano.toc")) {
		fn, err := L.LoadFile(filepath.Join(addon, f))
		must(err)
		checkLimits(f, fn.Proto)
		L.Push(fn)
		L.Push(lua.LString("AsedioArcano"))
		L.Push(L.GetGlobal("ns"))
		must(L.PCall(2, 0, nil))
		fmt.Println("carga ok:", f)
	}
	must(L.DoFile(os.Args[2]))
	fmt.Println("todo bien")
}

func tocFiles(toc string) []string {
	f, err := os.Open(toc)
	must(err)
	defer f.Close()
	var out []string
	sc := bufio.NewScanner(f)
	for sc.Scan() {
		line := strings.TrimSpace(sc.Text())
		if strings.HasSuffix(line, ".lua") && !strings.HasPrefix(line, "#") {
			out = append(out, line)
		}
	}
	return out
}

func must(err error) {
	if err != nil {
		fmt.Println("FALLA:", err)
		os.Exit(1)
	}
}
// El Lua de WoW (5.1) no deja más de 60 variables de afuera (upvalues) por función; gopher-lua sí.
func checkLimits(file string, p *lua.FunctionProto) {
	if p.NumUpvalues > 60 {
		fmt.Printf("FALLA: %s: la función de la línea %d usa %d upvalues (WoW deja 60)\n", file, p.LineDefined, p.NumUpvalues)
		os.Exit(1)
	}
	// y no más de 200 variables locales vivas a la vez (contamos las que llegan al final: el peor caso del archivo)
	live := 0
	for _, l := range p.DbgLocals {
		if l.EndPc >= len(p.Code)-1 {
			live++
		}
	}
	if live > 180 {
		fmt.Printf("FALLA: %s: la función de la línea %d tiene %d locales (WoW deja 200; margen 180)\n", file, p.LineDefined, live)
		os.Exit(1)
	}
	for _, c := range p.FunctionPrototypes {
		checkLimits(file, c)
	}
}
