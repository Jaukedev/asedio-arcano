// sprites dibuja los soldados de Asedio Arcano: 8 razas a cara descubierta, cada una en las 7 túnicas
// (el color de cada pieza). Por soldado: uno de frente (el que se ve dentro del bloque) y dos de
// perfil corriendo (los que salen a la carga al limpiar una línea). 16×16, una letra por color,
// escalado ×2 a un atlas de 512×512 (Media/Atlas.tga) más Sprites.lua con el índice y las razas.
//
//	go run . ../../AsedioArcano [vista.png]
package main

import (
	"fmt"
	"image"
	"image/color"
	"image/png"
	"os"
	"path/filepath"
	"strings"
)

const (
	N     = 16
	SCALE = 2
	CELL  = N * SCALE
	COLS  = 16
	SIZE  = CELL * COLS
)

var palette = map[byte]color.RGBA{
	'k': {20, 16, 26, 255},
	'c': {232, 190, 150, 255}, 'C': {190, 140, 105, 255},
	'y': {232, 196, 74, 255}, 'Y': {170, 130, 40, 255},
	'e': {200, 204, 215, 255}, 'W': {250, 250, 245, 255},
	'n': {100, 66, 40, 255}, 'N': {70, 44, 28, 255},
	'o': {120, 78, 42, 255}, 'O': {196, 96, 40, 255}, // pelo castaño, barba colorina
	'r': {220, 50, 40, 255}, 'g': {60, 170, 150, 255}, // cresta roja, pelo verde azulado
	'u': {214, 206, 176, 255}, // hueso, cuerno
	'R': {255, 130, 170, 255}, // pelo rosado
	's': {176, 146, 214, 255}, 'S': {128, 98, 168, 255}, // elfo de la noche
	't': {118, 168, 84, 255}, 'T': {80, 122, 56, 255}, // orco
	'j': {170, 180, 166, 255}, 'J': {118, 128, 116, 255}, // no-muerto
	'd': {150, 108, 74, 255}, 'H': {106, 74, 50, 255}, // tauren
	'l': {96, 150, 180, 255}, 'K': {62, 104, 134, 255}, // trol
	// túnica: la tiñe cada pieza (ver pieces)
	'q': {0, 0, 0, 255}, 'p': {0, 0, 0, 255}, 'Q': {0, 0, 0, 255},
}

// cabezas sin capucha: 'h' es el pelo y cada raza le pone su color
var heroSideBody = []string{
	"................",
	"................",
	".....kkkkk......",
	"....khhhhhk.....",
	"....khhccccck...",
	"....khccckcck...",
	"....khcccccck...",
	".....kkCCcck....",
	"....kQppyypk....",
	"...kQpppypppkck.",
	"...kQpppppppk...",
	"...kQpppppppk...",
	"....kQQppQQk....",
}

var sideLegsA = []string{
	".....kNNNk......",
	".....kNkNk......",
	".....kk.kk......",
}

var sideLegsB = []string{
	"....kNNkNNk.....",
	"...kNk...kNk....",
	"...kk.....kk....",
}

// Retrato que va dentro de cada bloque: cabeza grande y hombros con la túnica, de borde a borde,
// para que se distinga la raza aunque la casilla mida 30 px.
var portrait = []string{
	"................",
	".....kkkkkk.....",
	"....khhhhhhk....",
	"...khhhhhhhhk...",
	"...khcccccchk...",
	"...kcWkcckWck...",
	"...kcccccccck...",
	"...kcccCCccck...",
	"...kccNNNNcck...",
	"....kcccccck....",
	".....kCCCCk.....",
	"...kkqqqqqqkk...",
	"..kqqppyyppqqk..",
	".kqppppyyppppqk.",
	".kQppppyyppppQk.",
	".kQQQppyyppQQQk.",
}

// rasgos de cada raza sobre el retrato
var faces = map[string][]string{
	"human": blank(nil),
	"dwarf": blank(map[int]string{8: "...kOOOOOOOOk...", 9: "....OOOOOOOO....", 10: ".....OOOOOO.....", 11: "......OOOO......"}),
	"gnome": blank(map[int]string{0: "......RRRR......", 3: ".RR..........RR.", 4: ".RR..........RR.", 5: "..R..........R.."}),
	"nightelf": blank(map[int]string{2: "s..............s", 3: ".ss..........ss.", 4: "..ss........ss..", 5: "..s..........s.."}),
	"orc": blank(map[int]string{0: ".......NN.......", 7: "......W..W......", 8: "......W..W......"}),
	"undead": blank(map[int]string{5: ".....yy..yy.....", 7: "....J......J....", 8: "......WkWk......"}),
	"tauren": blank(map[int]string{0: "u..............u", 1: "uu............uu", 2: ".uu..........uu.", 3: "..uu........uu..", 7: "......HkkH......", 8: ".......yy......."}),
	"troll": blank(map[int]string{0: "......rrrr......", 1: ".......rr.......", 4: "l..............l", 5: ".ll..........ll.", 7: ".....W....W.....", 8: ".....W....W....."}),
}

// espada en alto sobre la mano de adelante
var blade = blank(map[int]string{4: ".............W..", 5: ".............e..", 6: ".............e..", 7: ".............e..", 8: "............YyY."})

func blank(rows map[int]string) []string {
	out := make([]string, N)
	for i := range out {
		if r, ok := rows[i]; ok {
			out[i] = r
		} else {
			out[i] = "................"
		}
	}
	return out
}

func overlay(base, top []string) []string {
	out := make([]string, N)
	for y := range base {
		b := []byte(base[y])
		for x := 0; x < N; x++ {
			if top[y][x] != '.' {
				b[x] = top[y][x]
			}
		}
		out[y] = string(b)
	}
	return out
}

func swap(s []string, m map[byte]byte) []string {
	out := make([]string, N)
	for y, row := range s {
		b := []byte(row)
		for x := range b {
			if to, ok := m[b[x]]; ok {
				b[x] = to
			}
		}
		out[y] = string(b)
	}
	return out
}

func join(parts ...[]string) []string {
	var out []string
	for _, p := range parts {
		out = append(out, p...)
	}
	return out
}

type race struct {
	id         string
	skin       map[byte]byte // piel (c, C) y pelo (h)
	down, side []string      // rasgos encima (down ya no se usa: el de frente es el retrato de faces)
}

var races = []race{
	{"human", map[byte]byte{'h': 'o'}, blank(nil), blank(nil)},
	{"dwarf", map[byte]byte{'h': 'O'},
		blank(map[int]string{6: "....O......O....", 7: "....OOOOOOOO....", 8: ".....OOOOOO.....", 9: "......OOOO......"}),
		blank(map[int]string{6: "...........O....", 7: "........OOOO....", 8: "........OOO.....", 9: ".........O......"})},
	{"gnome", map[byte]byte{'h': 'R'},
		blank(map[int]string{0: ".......RR.......", 1: "......RRRR......", 4: "...c........c..."}),
		blank(map[int]string{0: "......RR........", 1: ".....RRRR......."})},
	{"nightelf", map[byte]byte{'c': 's', 'C': 'S', 'h': 'g'},
		blank(map[int]string{3: ".s............s.", 4: "..ss........ss.."}),
		blank(map[int]string{2: "..s.............", 3: "...s............"})},
	{"orc", map[byte]byte{'c': 't', 'C': 'T', 'h': 'N'},
		blank(map[int]string{7: "......W..W......"}),
		blank(map[int]string{7: "...........W...."})},
	{"undead", map[byte]byte{'c': 'j', 'C': 'J', 'h': 'N'},
		blank(map[int]string{5: "......y..y......", 7: "......kWWk......"}),
		blank(map[int]string{5: ".........y......", 7: "..........W....."})},
	{"tauren", map[byte]byte{'c': 'd', 'C': 'H', 'h': 'H'},
		blank(map[int]string{1: "..u..........u..", 2: "..uu........uu..", 3: "...u........u...", 7: "......uuuu......"}),
		blank(map[int]string{0: "......u.........", 1: ".....uu.........", 6: "............u...", 7: "..........uuu..."})},
	{"troll", map[byte]byte{'c': 'l', 'C': 'K', 'h': 'r'},
		blank(map[int]string{0: ".......rr.......", 1: "......rrrr......", 3: ".l............l.", 4: "..l..........l..", 7: "......W..W......"}),
		blank(map[int]string{0: ".....rr.........", 1: "....rrrr........", 2: "..l.............", 3: "...l............", 7: "...........W...."})},
}

// cada pieza: la túnica (claro, medio, oscuro) del color de su escuela en UI.lua
var pieces = []struct {
	k    string
	robe [3]color.RGBA
}{
	{"I", [3]color.RGBA{{255, 232, 120, 255}, {230, 190, 50, 255}, {150, 116, 20, 255}}},
	{"O", [3]color.RGBA{{196, 192, 180, 255}, {150, 146, 134, 255}, {96, 92, 84, 255}}},
	{"T", [3]color.RGBA{{150, 240, 100, 255}, {96, 200, 50, 255}, {50, 120, 26, 255}}},
	{"S", [3]color.RGBA{{210, 160, 255, 255}, {170, 104, 240, 255}, {100, 50, 160, 255}}},
	{"Z", [3]color.RGBA{{170, 230, 255, 255}, {100, 190, 245, 255}, {40, 110, 170, 255}}},
	{"J", [3]color.RGBA{{255, 170, 80, 255}, {240, 110, 30, 255}, {150, 60, 14, 255}}},
	{"L", [3]color.RGBA{{255, 130, 180, 255}, {220, 70, 130, 255}, {130, 30, 70, 255}}},
}

type sprite struct {
	name string
	art  []string
	robe [3]color.RGBA
}

func sprites() []sprite {
	var out []sprite
	for _, r := range races {
		down := overlay(swap(portrait, r.skin), faces[r.id])
		run := func(legs []string) []string {
			return overlay(overlay(swap(join(heroSideBody, legs), r.skin), r.side), blade)
		}
		for _, p := range pieces {
			out = append(out,
				sprite{r.id + p.k, down, p.robe},
				sprite{r.id + p.k + "1", run(sideLegsA), p.robe},
				sprite{r.id + p.k + "2", run(sideLegsB), p.robe},
			)
		}
	}
	return out
}

func check(sp sprite) {
	if len(sp.art) != N {
		panic(fmt.Sprintf("%s: %d filas, deben ser %d", sp.name, len(sp.art), N))
	}
	for y, row := range sp.art {
		if len(row) != N {
			panic(fmt.Sprintf("%s fila %d: %d columnas: %q", sp.name, y, len(row), row))
		}
		for x := 0; x < N; x++ {
			if _, ok := palette[row[x]]; !ok && row[x] != '.' {
				panic(fmt.Sprintf("%s fila %d col %d: color %q sin paleta", sp.name, y, x, row[x]))
			}
		}
	}
}

func main() {
	if len(os.Args) < 2 {
		fmt.Println("uso: sprites <carpeta del addon> [vista.png]")
		os.Exit(2)
	}
	addon := os.Args[1]
	img := image.NewRGBA(image.Rect(0, 0, SIZE, SIZE))
	list := sprites()
	if len(list) > COLS*COLS {
		panic("el atlas está lleno")
	}
	var lua strings.Builder
	lua.WriteString("-- Generado por tools/sprites. No editar: cambia el arte allá y vuelve a correrlo.\n")
	lua.WriteString("local _, ns = ...\nns = ns or {}\n")
	fmt.Fprintf(&lua, "ns.ATLAS = { file = \"Interface\\\\AddOns\\\\AsedioArcano\\\\Media\\\\Atlas\", cols = %d, size = %d, cell = %d }\n", COLS, SIZE, CELL)
	lua.WriteString("ns.RACES = {")
	for _, r := range races {
		fmt.Fprintf(&lua, " %q,", r.id)
	}
	lua.WriteString(" }\nns.SPRITES = {\n")
	for i, sp := range list {
		check(sp)
		cx, cy := (i%COLS)*CELL, (i/COLS)*CELL
		for y := 0; y < N; y++ {
			for x := 0; x < N; x++ {
				ch := sp.art[y][x]
				c, ok := palette[ch]
				if !ok {
					continue
				}
				switch ch {
				case 'q':
					c = sp.robe[0]
				case 'p':
					c = sp.robe[1]
				case 'Q':
					c = sp.robe[2]
				}
				for dy := 0; dy < SCALE; dy++ {
					for dx := 0; dx < SCALE; dx++ {
						img.SetRGBA(cx+x*SCALE+dx, cy+y*SCALE+dy, c)
					}
				}
			}
		}
		fmt.Fprintf(&lua, "\t%s = %d,\n", sp.name, i)
	}
	lua.WriteString("}\n")
	media := filepath.Join(addon, "Media")
	must(os.MkdirAll(media, 0o755))
	must(os.WriteFile(filepath.Join(media, "Atlas.tga"), tga(img), 0o644))
	must(os.WriteFile(filepath.Join(addon, "Sprites.lua"), []byte(lua.String()), 0o644))
	if len(os.Args) > 2 {
		must(preview(img, os.Args[2]))
	}
	fmt.Printf("%d sprites\n", len(list))
}

// TGA sin comprimir, 32 bits, origen arriba a la izquierda.
func tga(img *image.RGBA) []byte {
	w, h := img.Bounds().Dx(), img.Bounds().Dy()
	out := make([]byte, 18, 18+w*h*4)
	out[2] = 2
	out[12], out[13] = byte(w), byte(w>>8)
	out[14], out[15] = byte(h), byte(h>>8)
	out[16] = 32
	out[17] = 0x28
	for y := 0; y < h; y++ {
		for x := 0; x < w; x++ {
			c := img.RGBAAt(x, y)
			out = append(out, c.B, c.G, c.R, c.A)
		}
	}
	return out
}

// vista previa del atlas ×2, con fondo oscuro
func preview(img *image.RGBA, path string) error {
	const z = 2
	b := img.Bounds()
	out := image.NewRGBA(image.Rect(0, 0, b.Dx()*z, b.Dy()*z))
	for y := 0; y < b.Dy()*z; y++ {
		for x := 0; x < b.Dx()*z; x++ {
			c := img.RGBAAt(x/z, y/z)
			if c.A == 0 {
				c = color.RGBA{36, 30, 44, 255}
			}
			out.SetRGBA(x, y, c)
		}
	}
	f, err := os.Create(path)
	if err != nil {
		return err
	}
	defer f.Close()
	return png.Encode(f, out)
}

func must(err error) {
	if err != nil {
		fmt.Println("FALLA:", err)
		os.Exit(1)
	}
}
