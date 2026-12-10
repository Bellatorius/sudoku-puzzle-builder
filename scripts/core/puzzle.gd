class_name Puzzle
extends RefCounted
## A 9x9 (or 6x6 Mini) puzzle definition. Cells are indexed 0..size*size-1 (row * size + col).
## Mini variants have ids "mini_<rule>" (e.g. mini_killer): size 6, 2x3 boxes, digits 1-6, and the
## rules of <rule> (`rule`), which the solver / generator / board use instead of the id.
##
## JSON format (used by puzzle packs in res://puzzles/*.json):
## {
##   "id": "thermo-e-001", "variant": "thermo", "difficulty": "easy",
##   "givens":   "0030...",   81 chars, 0 = empty
##   "solution": "4836...",   81 chars (optional for hand-made puzzles: solved on load)
##   "regions":  "0001112...", 81 chars, region id per cell (optional; default 3x3 boxes)
##   "diagonals": true,
##   "cages":   [{"cells": [0, 1, 9], "sum": 14}],
##   "thermos": [[10, 11, 12]],            bulb first
##   "arrows":  [{"circle": 40, "line": [41, 42]}],
##   "edges":   {"3,4": "w", "12,21": "b", "5,6": "x", "30,31": "v"},
##   "negative": true,                      all possible dots / X / V are shown
##   "parity":  {"12": "e", "40": "o"},      Even-Odd: e = even (square), o = odd (circle)
##   "lines":   [{"t": "gw", "cells": [3, 4, 13]}]   line clues, in order along the line:
##              gw German Whispers (neighbours differ >= 5), dw Dutch Whispers (>= 4), rb Renban,
##              pal Palindrome, bt Between (ends = circles), lo Lockout (ends = squares),
##              st Slow Thermo (bulb first), bi Bishop (no repeats), rf Reflection (+ "g": group id;
##              lines of one group carry the same digits from their start)
##   edges also: "c" Consecutive (with negative), ">"/"<" Greater-than (lower-index cell > / < other),
##              "s" same parity, "d" different parity (Couples)
##   "outer":   [{"t": "sw", "s": "L", "i": 3, "v": 12}]  clues outside the grid: sw Sandwich, sk Skyscraper,
##              as Ascending Sequences, rn Running Cells; s = side L/R (rows) or T/B (columns), i = row/col
##   "sums":    [{"cells": [...], "sum": 23, "o": [-1, 2], "dir": [1, 1]}]  Little Killer diagonals
##              (o = the outside cell the clue sits in, dir = arrow direction)
##   "twists":  [10, 33]   Twisted Consecutive: top-left cell of each 2x2 whose corner has a hollow square
##   "quads":   [{"c": 10, "d": [1, 4]}]   Quadruple: circle at the corner below-right of cell c
##   "marks":   {"12": "ax"}  cell marks: ax Axia, fr Friendly, pu Pulse, ih / iv / ihv Index Lookup
##   "vertices":[{"tip": 40, "a": 30, "b": 32}]   Vertex: tip = sum or difference of the arm digits
##   "slings":  [{"s": 39, "a": 40, "dir": [0, 1]}] Slingshot: digit N in cell a means the digit of s
##              repeats N cells beyond a in direction dir
##   "clones":  [{"a": [10, 11], "b": [40, 41]}]  Clone: matching cells hold the same digit
##   more line types: rs region sum, en entropic, mo modular, pa parity, nb nabner, tn ten, da double arrow
##              (ends = circles), pl pill arrow (cells 0-1 = the pill read as a 2-digit number)
##   more outside clues: fs frame (first 3 sum), nr numbered rooms, ro rossini (v 1 up / -1 down / 0 neither,
##              read from the clue side), bf battlefield; edges "+N" sum dot, "*N" product dot
##   marks also: fo fortress (grey: bigger than white neighbours), mn minimum, mx maximum,
##              pm prime / cm composite, xN digit N is forbidden here, d2 / d3 / d4 divisible by 2 / 3 / 4
##   more line types: pr product (box pieces share a product), df difference (neighbours all differ by the
##              same amount), rt ratio (neighbours are always 2:1); edges "/N" ratio 1:N, "-N" difference N
##   outer "md" missing digit (v isn't among the first three cells); cages may have "op" (+ - * /, Mathdoku)
##   "areas":   [{"cells": [...], "t": "e"}] Even-Odd Regions;  "word": "BLACKSMITH"-style letters for Wordoku
##   "rules":   ["killer", "thermo", "king", …]  Ultimate Sudoku: the puzzle's rule ids (global rules such as
##              king / windoku are switched on by this list; "type" = its number in Ultimate.types(variant))
## }
## Rules without clues (Non-consecutive, Anti-King, Anti-Knight) come from the variant id alone.

var id := ""
var variant := "classic":
	set(v):
		variant = v
		rule = "ultimate" if v.begins_with("ultimate_") else ("classic" if SIZES.has(v) or is_multi(v) else v.trim_prefix("mini_"))
		var n := size_of(v)
		if is_multi(v):
			size = 9
			shape_regions = []
			_set_shape()
		elif n != size or not shape.is_empty():
			shape = {}
			size = n
			givens.resize(n * n)
			solution.resize(n * n)
			regions = standard_regions(n)
var rule := "classic"   # the variant's rules: the id without "mini_" ("ultimate" for Ultimate 6 / 3 / 2 too;
						# "classic" for the other grid sizes: tiny, giant_12, giant_16)
var size := 9           # grid size N (cells N*N, digits 1..N; multi-grids: digits 1..9, cells = shape.cells)
## Multi-grid variants (Samurai & co, 2026-11-23): GridShapes.shape(variant, shape_regions) = {cells, units, pos,
## polys, grids, …}; the cells are numbered in reading order over the whole canvas, not size * size. Empty otherwise.
var shape: Dictionary = {}
var shape_regions: Array = []   # jigsaw_samurai: one 81-character region string per 9x9 grid
var difficulty := "medium"
var givens := PackedInt32Array()
var solution := PackedInt32Array()
var regions := PackedInt32Array()
var diagonals := false
var cages: Array = []      # [{cells: Array[int], sum: int}]
var thermos: Array = []    # [Array[int]]
var arrows: Array = []     # [{circle: int, line: Array[int]}]
var edges: Dictionary = {} # "a,b" (a < b) -> "w" | "b" | "x" | "v"
var negative := false
var parity: Dictionary = {}  # cell -> "e" | "o"
var lines: Array = []        # [{t: String, cells: Array[int], g?: int}]
var outer: Array = []        # [{t, s, i, v}]
var sums: Array = []         # [{cells, sum, o, dir}]
var twists: Array = []       # [top-left cell]
var quads: Array = []        # [{c, d: Array[int]}]
var marks: Dictionary = {}   # cell -> "ax" | "fr" | "pu" | "ih" | "iv" | "ihv"
var vertices: Array = []     # [{tip, a, b}]
var slings: Array = []       # [{s, a, dir}]
var clones: Array = []       # [{a: Array[int], b: Array[int]}] same-shaped areas holding the same digits
var areas: Array = []        # [{cells, t: "e" | "o"}] Even-Odd Regions: every digit in the area is even / odd
var word := ""               # Wordoku: the 9 letters shown for digits 1-9
var title := ""              # picture puzzles: the picture's name ("Black Widow")
var rules: Array = []        # Ultimate: the puzzle's rule ids
var type := 0                # Ultimate: number of its rule set (1-100)
var twist_gen := false       # generator only: build a solution whose 2x2 diagonals agree (Twisted)


func _init() -> void:
	givens.resize(81)
	solution.resize(81)
	regions = standard_regions()


## Classic Sudoku on other grid sizes (2026-11-23): variant id -> grid size. Their packs are in puzzles/shapes/
## (built by tools/build_shapes.gd, see GridShapes), the rules are Classic's.
const SIZES := {"tiny": 4, "giant_12": 12, "giant_16": 16}


## Variants made of several overlapping 9x9 grids (GridShapes; Tiny / Giant are SIZES). "cube" (2026-12-02) = three
## 9x9 faces of a cube sharing their edge cells; its shape has "faces" and the board draws it slanted (Board._cube).
## Circular / hexagonal / triangular aren't playable yet.
const MULTI := ["twin", "dual", "triple", "gattai", "quad", "windmill", "flower", "samurai", "samurai_x",
	"jigsaw_samurai", "six_grid", "decathlon", "cube"]


static func is_multi(v: String) -> bool:
	return v in MULTI


func _set_shape() -> void:
	shape = GridShapes.shape(variant, shape_regions)
	var nc: int = shape.cells
	givens.resize(nc)
	solution.resize(nc)
	regions.resize(nc)
	regions.fill(0)


## Grid size of a variant: 6 for Mini, 4 / 12 / 16 for SIZES, else 9.
static func size_of(v: String) -> int:
	if v.begins_with("mini_"):
		return 6
	return int(SIZES.get(v, 9))


## Box id per cell: 3x3 boxes on 9x9, 2-row x 3-column boxes on 6x6, 2x2 on 4x4, 3x4 on 12x12, 4x4 on 16x16.
static func standard_regions(n := 9) -> PackedInt32Array:
	var r := PackedInt32Array()
	r.resize(n * n)
	var bh := box_h(n)
	var bw := box_w(n)
	for i in n * n:
		r[i] = (i / n / bh) * (n / bw) + (i % n) / bw
	return r


## Box height in rows.
static func box_h(n: int) -> int:
	match n:
		9: return 3
		12: return 3
		16: return 4
	return 2


## Box width in columns.
static func box_w(n: int) -> int:
	return n / box_h(n)


func cell_count() -> int:
	return int(shape.cells) if not shape.is_empty() else size * size


static func edge_key(a: int, b: int) -> String:
	return "%d,%d" % [mini(a, b), maxi(a, b)]


## True if the puzzle plays by this rule: the variant's own rule, or one of an Ultimate puzzle's rules.
func has_rule(id: String) -> bool:
	return rule == id or rules.has(id)


func uses_boxes() -> bool:
	return not rule in ["jigsaw", "toroidal", "kenken"] and not rules.has("jigsaw")


func given_count() -> int:
	var n := 0
	for v in givens:
		if v > 0:
			n += 1
	return n


## The cells of every clue that covers 2+ cells (cages, lines, thermos, arrows, sums, dots / X / V, quads,
## vertices, clones, areas). A clue whose cells are all givens tells the player nothing ("dead").
## Magic Square's centre-box sums are the rule itself, so they don't count.
func clue_groups() -> Array:
	var out: Array = []
	for x in cages: out.append(x.cells)
	for x in thermos: out.append(x)
	for x in arrows: out.append([x.circle] + Array(x.line))
	if rule != "magic_square":
		for x in sums: out.append(x.cells)
	for x in lines: out.append(x.cells)
	for x in areas: out.append(x.cells)
	for x in vertices: out.append([x.tip, x.a, x.b])
	for x in clones: out.append(Array(x.a) + Array(x.b))
	for x in quads: out.append([x.c, x.c + 1, x.c + size, x.c + size + 1])
	for k in edges:
		var ab: PackedStringArray = str(k).split(",")
		out.append([int(ab[0]), int(ab[1])])
	return out.filter(func(g): return g.size() > 1)


## Clues whose cells are all given in `g`.
func dead_clues(g: PackedInt32Array) -> Array:
	return clue_groups().filter(func(cells): return cells.all(func(c): return g[int(c)] != 0))


## One character per cell: "0" or "." = empty, "1"-"9", then "A" = 10 … "G" = 16 (Giant grids).
const DIGIT_CHARS := "0123456789ABCDEFG"


static func _str_to_arr(s: String, n := 81) -> PackedInt32Array:
	var a := PackedInt32Array()
	a.resize(n)
	for i in mini(n, s.length()):
		var ch := s[i]
		a[i] = 0 if ch == "." else maxi(0, DIGIT_CHARS.find(ch.to_upper()))
	return a


static func _arr_to_str(a: PackedInt32Array) -> String:
	var s := ""
	for v in a:
		s += DIGIT_CHARS[clampi(v, 0, 16)]
	return s


func to_dict() -> Dictionary:
	var d := {
		"id": id, "variant": variant, "difficulty": difficulty,
		"givens": _arr_to_str(givens), "solution": _arr_to_str(solution),
	}
	if has_rule("jigsaw") or rule == "toroidal":
		d.regions = _arr_to_str(regions)
	if not shape_regions.is_empty():
		d.regions = shape_regions
	if diagonals:
		d.diagonals = true
	if not cages.is_empty():
		d.cages = cages
	if not thermos.is_empty():
		d.thermos = thermos
	if not arrows.is_empty():
		d.arrows = arrows
	if not edges.is_empty():
		d.edges = edges
		d.negative = negative
	if not parity.is_empty():
		var pd := {}
		for k in parity:
			pd[str(k)] = parity[k]
		d.parity = pd
	if not lines.is_empty():
		d.lines = lines
	for key in ["outer", "sums", "twists", "quads", "vertices", "slings", "clones", "areas"]:
		var arr: Array = get(key)
		if not arr.is_empty():
			d[key] = arr
	if word != "":
		d.word = word
	if title != "":
		d.title = title
	if not rules.is_empty():
		d.rules = rules
		d.type = type
	if not marks.is_empty():
		var md := {}
		for k in marks:
			md[str(k)] = marks[k]
		d.marks = md
	return d


static func from_dict(d: Dictionary) -> Puzzle:
	var p := Puzzle.new()
	p.id = str(d.get("id", ""))
	p.variant = str(d.get("variant", "classic"))
	p.difficulty = str(d.get("difficulty", "medium"))
	if not p.shape.is_empty() and d.get("regions", null) is Array:   # jigsaw_samurai: regions per grid
		for r in d.regions:
			p.shape_regions.append(str(r))
		p._set_shape()
	var nc := p.cell_count()
	p.givens = _str_to_arr(str(d.get("givens", "")), nc)
	p.solution = _str_to_arr(str(d.get("solution", "")), nc)
	if d.has("regions") and p.shape.is_empty():
		p.regions = _str_to_arr(str(d.regions), nc)
	p.diagonals = bool(d.get("diagonals", p.rule == "diagonal"))
	for c in d.get("cages", []):
		var cg := {"cells": _ints(c.cells), "sum": int(c.sum)}
		if c.has("op"):
			cg.op = str(c.op)   # Mathdoku: "+", "-", "*", "/"
		p.cages.append(cg)
	for t in d.get("thermos", []):
		p.thermos.append(_ints(t))
	for a in d.get("arrows", []):
		p.arrows.append({"circle": int(a.circle), "line": _ints(a.line)})
	var e: Dictionary = d.get("edges", {})
	for k in e:
		var parts := str(k).split(",")
		p.edges[edge_key(int(parts[0]), int(parts[1]))] = str(e[k])
	p.negative = bool(d.get("negative", false))
	var pd: Dictionary = d.get("parity", {})
	for k in pd:
		p.parity[int(k)] = str(pd[k])
	for ln in d.get("lines", []):
		var l2 := {"t": str(ln.t), "cells": _ints(ln.cells)}
		if ln.has("g"):
			l2.g = int(ln.g)
		p.lines.append(l2)
	for o in d.get("outer", []):
		p.outer.append({"t": str(o.t), "s": str(o.s), "i": int(o.i), "v": int(o.v)})
	for sm in d.get("sums", []):
		var s2 := {"cells": _ints(sm.cells), "sum": int(sm.sum), "o": _ints(sm.get("o", [])), "dir": _ints(sm.get("dir", []))}
		p.sums.append(s2)   # no "o" = a sum without an outside clue (magic square lines)
	for cl in d.get("clones", []):
		p.clones.append({"a": _ints(cl.a), "b": _ints(cl.b)})
	for ar in d.get("areas", []):
		p.areas.append({"cells": _ints(ar.cells), "t": str(ar.t)})
	p.word = str(d.get("word", ""))
	p.title = str(d.get("title", ""))
	for r in d.get("rules", []):
		p.rules.append(str(r))
	p.type = int(d.get("type", 0))
	p.twists = _ints(d.get("twists", []))
	for q in d.get("quads", []):
		p.quads.append({"c": int(q.c), "d": _ints(q.d)})
	var md: Dictionary = d.get("marks", {})
	for k in md:
		p.marks[int(k)] = str(md[k])
	for v in d.get("vertices", []):
		p.vertices.append({"tip": int(v.tip), "a": int(v.a), "b": int(v.b)})
	for sl in d.get("slings", []):
		p.slings.append({"s": int(sl.s), "a": int(sl.a), "dir": _ints(sl.dir)})
	# Hand-made puzzles may omit the solution — solve it now.
	if p.solution.count(0) > 0:
		var sol := Solver.new(p).solve(p.givens)
		if sol.size() == nc:
			p.solution = sol
	return p


static func _ints(a) -> Array:
	var out: Array = []
	for v in a:
		out.append(int(v))
	return out
