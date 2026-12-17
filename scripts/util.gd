extends RefCounted
## Shared helpers: number formatting, colours, procedural icons and styles.

const INK := Color("f6e7d8")
const MUT := Color("c9ad97")
const BG := Color("1a100b")
const PANEL := Color("2e1d15")
const PANEL2 := Color("3a2519")
const LINE := Color("5a3a28")
const AC := Color("46e0cf")
const GOLD := Color("ffd45a")
const BAD := Color("ff6b4a")
const GOOD := Color("9be15d")

const SUFFIX := ["", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc"]


static func fmt(n: float) -> String:
	if n < 0.0:
		return "-" + fmt(-n)
	if n < 10.0 and absf(n - roundf(n)) > 0.05:
		return "%.1f" % n
	if n < 1000.0:
		return str(int(floorf(n)))
	var i := 0
	while n >= 1000.0 and i < SUFFIX.size() - 1:
		n /= 1000.0
		i += 1
	if n >= 1000.0:
		var e := int(floorf(log(n) / log(10.0)))
		return "%.2fe%d" % [n / pow(10.0, e), e + i * 3]
	if n < 10.0:
		return "%.2f%s" % [n, SUFFIX[i]]
	if n < 100.0:
		return "%.1f%s" % [n, SUFFIX[i]]
	return "%d%s" % [int(n), SUFFIX[i]]


static func fmt_time(sec: float) -> String:
	var s := int(sec)
	if s < 60:
		return "%ds" % s
	if s < 3600:
		return "%dm %ds" % [s / 60, s % 60]
	return "%dh %dm" % [s / 3600, (s % 3600) / 60]


const STAT_NAMES := {
	"dmg": "Damage", "rad": "Drill radius", "speed": "Hits per second", "bat": "Battery", "drain": "Drain growth",
	"res": "Resource gain", "spawn": "Rocks per second", "cap": "Max rocks", "crit": "Critical chance",
	"critm": "Critical damage", "chain": "Arc damage", "chain_n": "Arc targets", "cell": "Cell chance",
	"cellsec": "Seconds per cell", "cellmax": "Cells per dig", "drones": "Drones", "drone_dmg": "Drone damage",
	"burn": "Burn damage", "burn_t": "Burn time", "pierce": "Armour pierce", "luck": "Rich rock bonus",
	"big": "Boulder chance", "power": "Power-up chance", "pdur": "Power-up duration", "pull": "Pull strength",
	"combo": "Combo bonus cap", "boss": "Boss damage", "slots": "Module slots", "offline": "Auto-Miner level",
	"offline_x": "Auto-Miner rate", "bounty": "Boss rewards", "seismic": "Seismic power", "od_t": "Overdrive time",
	"ion_n": "Ion strikes", "stasis": "Stasis time", "refine": "Refining cost",
}


static func stat_text(k: String, v: float) -> String:
	if k == "drain":
		return "x%.2f" % (v / 0.02)
	if k in ["crit", "chain", "cell", "big", "power", "luck", "combo", "pierce", "burn", "drone_dmg"]:
		return fmt(v) + "%"
	if k in ["res", "boss", "bounty", "seismic", "pdur", "refine", "offline_x", "drain"]:
		return "x" + ("%.2f" % v if v < 100.0 else fmt(v))
	if k in ["bat", "cellsec", "od_t", "burn_t", "stasis"]:
		return fmt(v) + "s"
	if k == "speed":
		return "%.1f" % v
	return fmt(v)


static func box(bg: Color, border: Color = Color(0, 0, 0, 0), radius: int = 18, bw: int = 0, pad: int = 12) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad * 0.75
	sb.content_margin_bottom = pad * 0.75
	sb.anti_aliasing = true
	return sb


static func ring(ci: CanvasItem, c: Vector2, r: float, col: Color, w: float = 2.0) -> void:
	ci.draw_arc(c, r, 0.0, TAU, maxi(16, int(r * 1.2)), col, w, true)


## Small resource icon: each resource has its own silhouette.
static func draw_res(ci: CanvasItem, id: String, c: Vector2, s: float, col: Color) -> void:
	var dark := col.darkened(0.45)
	match id:
		"ore":
			var p := PackedVector2Array([c + Vector2(0, -s), c + Vector2(s * 0.8, 0), c + Vector2(0, s), c + Vector2(-s * 0.8, 0)])
			ci.draw_colored_polygon(p, col)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s), c + Vector2(s * 0.8, 0), c]), col.lightened(0.35))
		"iron":
			var p := PackedVector2Array()
			for i in 6:
				p.append(c + Vector2.from_angle(TAU * i / 6.0 + PI / 6.0) * s)
			ci.draw_colored_polygon(p, col)
			ci.draw_circle(c, s * 0.35, dark)
		"crystal":
			var p := PackedVector2Array([c + Vector2(0, -s * 1.1), c + Vector2(s * 0.55, -s * 0.2), c + Vector2(0, s * 1.0), c + Vector2(-s * 0.55, -s * 0.2)])
			ci.draw_colored_polygon(p, col)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s * 1.1), c + Vector2(s * 0.55, -s * 0.2), c + Vector2(0, s)]), col.lightened(0.3))
		"ember":
			var p := PackedVector2Array()
			for i in 16:
				var a := TAU * i / 16.0
				var rr := s * (0.75 + 0.35 * sin(a * 3.0 + 1.0)) if a > PI else s * 0.75
				p.append(c + Vector2(cos(a), sin(a)) * rr + Vector2(0, s * 0.1))
			ci.draw_colored_polygon(p, col)
			ci.draw_circle(c + Vector2(0, s * 0.25), s * 0.35, Color("ffd27a"))
		"frost":
			for i in 3:
				var a := PI * i / 3.0
				var d := Vector2.from_angle(a) * s
				ci.draw_line(c - d, c + d, col, maxf(2.0, s * 0.28), true)
			ci.draw_circle(c, s * 0.25, Color.WHITE)
		"spore":
			ci.draw_circle(c, s * 0.8, col)
			ci.draw_circle(c + Vector2(-s * 0.25, -s * 0.2), s * 0.2, col.lightened(0.5))
			ci.draw_circle(c + Vector2(s * 0.3, s * 0.15), s * 0.15, dark)
		"relic":
			ring(ci, c, s * 0.75, col, maxf(2.0, s * 0.3))
			ci.draw_circle(c, s * 0.22, col)
		"heart":
			ci.draw_circle(c + Vector2(-s * 0.38, -s * 0.2), s * 0.45, col)
			ci.draw_circle(c + Vector2(s * 0.38, -s * 0.2), s * 0.45, col)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.82, 0), c + Vector2(s * 0.82, 0), c + Vector2(0, s * 0.95)]), col)
		"echo":
			ring(ci, c, s * 0.9, col, maxf(1.5, s * 0.15))
			ring(ci, c, s * 0.5, col, maxf(1.5, s * 0.18))
			ci.draw_circle(c, s * 0.18, col)
		_:
			ci.draw_circle(c, s * 0.7, col)


## Line-art glyphs for upgrade nodes and buttons.
static func draw_glyph(ci: CanvasItem, g: String, c: Vector2, s: float, col: Color) -> void:
	var w := maxf(2.0, s * 0.14)
	var L := func(a: Vector2, b: Vector2) -> void:
		ci.draw_line(c + a * s, c + b * s, col, w, true)
	var P := func(pts: Array, closed: bool = false) -> void:
		var arr := PackedVector2Array()
		for p in pts:
			arr.append(c + p * s)
		if closed:
			arr.append(arr[0])
		ci.draw_polyline(arr, col, w, true)
	match g:
		"drill":
			P.call([Vector2(-0.45, -0.7), Vector2(0.45, -0.7), Vector2(0.45, -0.2), Vector2(0, 0.85), Vector2(-0.45, -0.2)], true)
			L.call(Vector2(-0.3, 0.05), Vector2(0.3, -0.2))
			L.call(Vector2(-0.18, 0.4), Vector2(0.2, 0.22))
		"ring":
			ring(ci, c, s * 0.7, col, w)
			ring(ci, c, s * 0.25, col, w)
		"teeth":
			P.call([Vector2(-0.8, 0.4), Vector2(-0.53, -0.4), Vector2(-0.27, 0.4), Vector2(0, -0.4), Vector2(0.27, 0.4), Vector2(0.53, -0.4), Vector2(0.8, 0.4)])
		"spin":
			ci.draw_arc(c, s * 0.65, -0.3, PI * 1.5, 24, col, w, true)
			P.call([Vector2(0.62, -0.6), Vector2(0.62, -0.18), Vector2(0.2, -0.18)])
		"star":
			var pts := []
			for i in 10:
				var r := 0.8 if i % 2 == 0 else 0.35
				pts.append(Vector2.from_angle(-PI / 2.0 + TAU * i / 10.0) * r)
			P.call(pts, true)
		"bomb":
			ring(ci, c + Vector2(0, 0.15) * s, s * 0.55, col, w)
			P.call([Vector2(0.3, -0.3), Vector2(0.55, -0.65), Vector2(0.8, -0.6)])
		"bolt":
			P.call([Vector2(0.15, -0.85), Vector2(-0.4, 0.1), Vector2(0.05, 0.1), Vector2(-0.15, 0.85), Vector2(0.45, -0.15), Vector2(0, -0.15)], true)
		"crack":
			P.call([Vector2(-0.2, -0.85), Vector2(0.15, -0.3), Vector2(-0.2, 0.1), Vector2(0.2, 0.5), Vector2(0, 0.85)])
			L.call(Vector2(0.15, -0.3), Vector2(0.6, -0.4))
			L.call(Vector2(-0.2, 0.1), Vector2(-0.6, 0.25))
		"fork":
			P.call([Vector2(0, 0.85), Vector2(0, 0), Vector2(-0.6, -0.7)])
			L.call(Vector2(0, 0), Vector2(0.6, -0.7))
			L.call(Vector2(0, 0), Vector2(0, -0.8))
		"gem":
			P.call([Vector2(-0.7, -0.25), Vector2(-0.35, -0.65), Vector2(0.35, -0.65), Vector2(0.7, -0.25), Vector2(0, 0.75)], true)
			L.call(Vector2(-0.7, -0.25), Vector2(0.7, -0.25))
		"clock":
			ring(ci, c, s * 0.72, col, w)
			P.call([Vector2(0, -0.45), Vector2(0, 0), Vector2(0.35, 0.2)])
		"flame":
			P.call([Vector2(0, -0.85), Vector2(0.5, -0.1), Vector2(0.45, 0.4), Vector2(0, 0.8), Vector2(-0.45, 0.4), Vector2(-0.5, -0.1), Vector2(-0.15, -0.35)], true)
		"coin":
			ring(ci, c, s * 0.7, col, w)
			L.call(Vector2(0, -0.4), Vector2(0, 0.4))
			L.call(Vector2(-0.25, -0.2), Vector2(0.25, -0.2))
			L.call(Vector2(-0.25, 0.2), Vector2(0.25, 0.2))
		"eye":
			P.call([Vector2(-0.85, 0), Vector2(-0.4, -0.45), Vector2(0.4, -0.45), Vector2(0.85, 0), Vector2(0.4, 0.45), Vector2(-0.4, 0.45)], true)
			ring(ci, c, s * 0.22, col, w)
		"arrow":
			P.call([Vector2(-0.75, 0.6), Vector2(-0.1, -0.05), Vector2(0.2, 0.25), Vector2(0.75, -0.4)])
			P.call([Vector2(0.35, -0.45), Vector2(0.75, -0.4), Vector2(0.7, 0)])
		"skull":
			ring(ci, c + Vector2(0, -0.1) * s, s * 0.6, col, w)
			ci.draw_circle(c + Vector2(-0.22, -0.12) * s, s * 0.13, col)
			ci.draw_circle(c + Vector2(0.22, -0.12) * s, s * 0.13, col)
			L.call(Vector2(-0.2, 0.75), Vector2(0.2, 0.75))
		"flask":
			P.call([Vector2(-0.2, -0.8), Vector2(-0.2, -0.25), Vector2(-0.65, 0.7), Vector2(0.65, 0.7), Vector2(0.2, -0.25), Vector2(0.2, -0.8)])
			L.call(Vector2(-0.4, 0.25), Vector2(0.4, 0.25))
		"drone":
			ring(ci, c, s * 0.3, col, w)
			for d in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
				L.call(d * 0.22, d * 0.6)
				ring(ci, c + d * 0.6 * s, s * 0.16, col, w * 0.7)
		"rack":
			P.call([Vector2(-0.75, -0.65), Vector2(0.75, -0.65), Vector2(0.75, 0.65), Vector2(-0.75, 0.65)], true)
			L.call(Vector2(-0.75, 0), Vector2(0.75, 0))
			L.call(Vector2(0, -0.65), Vector2(0, 0.65))
		"book":
			P.call([Vector2(0, -0.5), Vector2(-0.8, -0.7), Vector2(-0.8, 0.6), Vector2(0, 0.8), Vector2(0.8, 0.6), Vector2(0.8, -0.7)], true)
			L.call(Vector2(0, -0.5), Vector2(0, 0.8))
		"battery":
			P.call([Vector2(-0.75, -0.4), Vector2(0.6, -0.4), Vector2(0.6, 0.4), Vector2(-0.75, 0.4)], true)
			L.call(Vector2(0.8, -0.15), Vector2(0.8, 0.15))
			L.call(Vector2(-0.45, 0), Vector2(0.25, 0))
		"cell":
			P.call([Vector2(-0.4, -0.65), Vector2(0.4, -0.65), Vector2(0.4, 0.75), Vector2(-0.4, 0.75)], true)
			L.call(Vector2(-0.15, -0.85), Vector2(0.15, -0.85))
			P.call([Vector2(0.08, -0.35), Vector2(-0.15, 0.08), Vector2(0.12, 0.08), Vector2(-0.08, 0.45)])
		"snow":
			for i in 3:
				var d := Vector2.from_angle(PI * i / 3.0) * 0.8
				L.call(-d, d)
		"wave":
			P.call([Vector2(-0.9, 0), Vector2(-0.55, 0), Vector2(-0.35, -0.55), Vector2(-0.05, 0.6), Vector2(0.25, -0.75), Vector2(0.45, 0.2), Vector2(0.6, 0), Vector2(0.9, 0)])
		"grid":
			for d in [Vector2(-0.4, -0.4), Vector2(0.4, -0.4), Vector2(-0.4, 0.4), Vector2(0.4, 0.4)]:
				ci.draw_rect(Rect2(c + (d - Vector2(0.22, 0.22)) * s, Vector2(0.44, 0.44) * s), col, false, w)
		"boulder":
			P.call([Vector2(-0.8, 0.5), Vector2(-0.6, -0.3), Vector2(-0.1, -0.7), Vector2(0.55, -0.45), Vector2(0.8, 0.2), Vector2(0.4, 0.7), Vector2(-0.4, 0.75)], true)
		"capsule":
			P.call([Vector2(-0.3, -0.7), Vector2(0.3, -0.7), Vector2(0.3, 0.7), Vector2(-0.3, 0.7)], true)
			L.call(Vector2(-0.3, 0), Vector2(0.3, 0))
		"magnet":
			ci.draw_arc(c + Vector2(0, 0.1) * s, s * 0.5, 0.0, PI, 16, col, w, true)
			L.call(Vector2(-0.5, 0.1), Vector2(-0.5, -0.7))
			L.call(Vector2(0.5, 0.1), Vector2(0.5, -0.7))
		"heart":
			draw_res(ci, "heart", c, s * 0.75, col)
		"tree":
			ci.draw_circle(c + Vector2(0, -0.55) * s, s * 0.2, col)
			ci.draw_circle(c + Vector2(-0.55, 0.5) * s, s * 0.2, col)
			ci.draw_circle(c + Vector2(0.55, 0.5) * s, s * 0.2, col)
			L.call(Vector2(0, -0.4), Vector2(-0.45, 0.35))
			L.call(Vector2(0, -0.4), Vector2(0.45, 0.35))
		"anvil":
			P.call([Vector2(-0.85, -0.4), Vector2(0.55, -0.4), Vector2(0.85, -0.15), Vector2(0.3, 0.05), Vector2(0.3, 0.4), Vector2(0.55, 0.65), Vector2(-0.55, 0.65), Vector2(-0.3, 0.4), Vector2(-0.3, 0.05), Vector2(-0.85, -0.1)], true)
		"reactor":
			ring(ci, c, s * 0.75, col, w)
			for i in 3:
				var a := TAU * i / 3.0 - PI / 2.0
				ci.draw_colored_polygon(PackedVector2Array([c, c + Vector2.from_angle(a - 0.45) * s * 0.6, c + Vector2.from_angle(a + 0.45) * s * 0.6]), col)
		"gear":
			ring(ci, c, s * 0.5, col, w)
			ring(ci, c, s * 0.18, col, w)
			for i in 8:
				var d := Vector2.from_angle(TAU * i / 8.0)
				L.call(d * 0.5, d * 0.8)
		"pause":
			L.call(Vector2(-0.3, -0.6), Vector2(-0.3, 0.6))
			L.call(Vector2(0.3, -0.6), Vector2(0.3, 0.6))
		_:
			ring(ci, c, s * 0.5, col, w)
