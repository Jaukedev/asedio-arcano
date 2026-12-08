// sprites dibuja los soldados de Asedio Arcano: cada pieza es una raza con la túnica del color de su
// escuela. Por pieza: uno de frente (el que se ve dentro del bloque) y dos de perfil corriendo (los
// que salen a la batalla al limpiar una línea). El arte viene de Criptas de Karazhan (16×16, una
// letra por color), escalado ×2 a un atlas de 256×256 (Media/Atlas.tga) más Sprites.lua.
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
	COLS  = 8
	SIZE  = CELL * COLS
)

var palette = map[byte]color.RGBA{
	'k': {20, 16, 26, 255},
	'c': {232, 190, 150, 255}, 'C': {190, 140, 105, 255},
	'y': {232, 196, 74, 255}, 'Y': {170, 130, 40, 255},
	'e': {200, 204, 215, 255}, 'W': {250, 250, 245, 255},
	'n': {100, 66, 40, 255}, 'N': {70, 44, 28, 255},
	'u': {214, 206, 176, 255},
	'R': {255, 130, 120, 255},
	's': {176, 146, 214, 255}, 'S': {128, 98, 168, 255},
	't': {118, 168, 84, 255}, 'T': {80, 122, 56, 255},
	'j': {170, 180, 166, 255}, 'J': {118, 128, 116, 255},
	'd': {150, 108, 74, 255}, 'H': {106, 74, 50, 255},
	'l': {96, 150, 180, 255}, 'K': {62, 104, 134, 255},
	// túnica: la tiñe cada pieza (ver robes)
	'q': {0, 0, 0, 255}, 'p': {0, 0, 0, 255}, 'Q': {0, 0, 0, 255},
}

var heroDownBody = []string{
	"................",
	".....kkkkkk.....",
	"....kQppppQk....",
	"...kQpqqqqpQk...",
	"...kpqccccqpk...",
	"...kpckcckcpk...",
	"...kpccccccpk...",
	"....kpCccCpk....",
	"...kQppyyppQk...",
	"..kQpppyypppQk..",
	"..kcQppppppQck..",
	"..kkQppppppQkk..",
	"...kQQppppQQk...",
}

var legsA = []string{
	"....kNNkkNNk....",
	"....kNNk.kNNk...",
	"....kkk...kkk...",
}

var heroSideBody = []string{
	"................",
	".....kkkkk......",
	"....kQpppQk.....",
	"...kQpqqqpQk....",
	"...kpqqqcccck...",
	"...kpqqckcck....",
	"...kpqqccccck...",
	"....kppkCCck....",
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
	skin       map[byte]byte
	down, side []string
}

var (
	human  = race{nil, blank(nil), blank(nil)}
	dwarf  = race{nil, blank(map[int]string{7: ".....nnnnnn.....", 8: "......nnnn......", 9: ".......nn......."}), blank(map[int]string{7: ".......nnnn.....", 8: "........nnn....."})}
	elf    = race{map[byte]byte{'c': 's', 'C': 'S'}, blank(map[int]string{3: ".s............s.", 4: "..s..........s.."}), blank(map[int]string{3: ".s..............", 4: "..s............."})}
	orc    = race{map[byte]byte{'c': 't', 'C': 'T'}, blank(map[int]string{7: "......W..W......"}), blank(map[int]string{7: "..........W....."})}
	undead = race{map[byte]byte{'c': 'j', 'C': 'J'}, blank(map[int]string{5: "......y..y......"}), blank(map[int]string{5: "........y......."})}
	tauren = race{map[byte]byte{'c': 'd', 'C': 'H'}, blank(map[int]string{0: "..uu........uu..", 1: "...u........u..."}), blank(map[int]string{0: "....uu..........", 1: "....u..........."})}
	troll  = race{map[byte]byte{'c': 'l', 'C': 'K'}, blank(map[int]string{3: ".l............l.", 4: "..l..........l..", 7: "......W..W......"}), blank(map[int]string{3: ".l..............", 4: "..l.............", 7: "..........W....."})}
)

// cada pieza: su raza y su túnica (claro, medio, oscuro), del color de su escuela en UI.lua
var pieces = []struct {
	k    string
	r    race
	robe [3]color.RGBA
}{
	{"I", human, [3]color.RGBA{{255, 232, 120, 255}, {230, 190, 50, 255}, {150, 116, 20, 255}}},
	{"O", dwarf, [3]color.RGBA{{196, 192, 180, 255}, {150, 146, 134, 255}, {96, 92, 84, 255}}},
	{"T", orc, [3]color.RGBA{{150, 240, 100, 255}, {96, 200, 50, 255}, {50, 120, 26, 255}}},
	{"S", elf, [3]color.RGBA{{210, 160, 255, 255}, {170, 104, 240, 255}, {100, 50, 160, 255}}},
	{"Z", troll, [3]color.RGBA{{170, 230, 255, 255}, {100, 190, 245, 255}, {40, 110, 170, 255}}},
	{"J", tauren, [3]color.RGBA{{255, 170, 80, 255}, {240, 110, 30, 255}, {150, 60, 14, 255}}},
	{"L", undead, [3]color.RGBA{{255, 130, 180, 255}, {220, 70, 130, 255}, {130, 30, 70, 255}}},
}

type sprite struct {
	name string
	art  []string
	robe [3]color.RGBA
}

func sprites() []sprite {
	var out []sprite
	for _, p := range pieces {
		down := overlay(swap(join(heroDownBody, legsA), p.r.skin), p.r.down)
		run := func(legs []string) []string { return overlay(overlay(swap(join(heroSideBody, legs), p.r.skin), p.r.side), blade) }
		out = append(out,
			sprite{p.k, down, p.robe},
			sprite{p.k + "1", run(sideLegsA), p.robe},
			sprite{p.k + "2", run(sideLegsB), p.robe},
		)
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
	var lua strings.Builder
	lua.WriteString("-- Generado por tools/sprites. No editar: cambia el arte allá y vuelve a correrlo.\n")
	lua.WriteString("local _, ns = ...\nns = ns or {}\n")
	fmt.Fprintf(&lua, "ns.ATLAS = { file = \"Interface\\\\AddOns\\\\AsedioArcano\\\\Media\\\\Atlas\", cols = %d, size = %d, cell = %d }\n", COLS, SIZE, CELL)
	lua.WriteString("ns.SPRITES = {\n")
	for i, sp := range sprites() {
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
	fmt.Println("listo")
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

func preview(img *image.RGBA, path string) error {
	const z = 3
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
