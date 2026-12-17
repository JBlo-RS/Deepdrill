extends Control
## Pannable, zoomable upgrade tree.

const D = preload("res://scripts/data.gd")
const U = preload("res://scripts/util.gd")

signal picked(id: String)

var offset := Vector2(0, 120)
var zoom := 1.0
var sp := 132.0
var sel := "core"
var _press := false
var _moved := 0.0
var _touches := {}
var _pinch_d := 0.0
var _t := 0.0
var _box := StyleBoxFlat.new()


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	Game.changed.connect(queue_redraw)
	_box.set_corner_radius_all(20)
	_box.anti_aliasing = true


func _process(d: float) -> void:
	_t += d
	if is_visible_in_tree():
		queue_redraw()


func to_screen(n: Dictionary) -> Vector2:
	return size / 2.0 + offset + Vector2(float(n["x"]), float(n["y"])) * sp * zoom


func center_on(id: String) -> void:
	var n := Game.node(id)
	if not n.is_empty():
		offset = -Vector2(float(n["x"]), float(n["y"])) * sp * zoom + Vector2(0, -40)


func _state(n: Dictionary) -> String:
	if Game.node_visible(n):
		return "open"
	if n["p"] != "":
		var p := Game.node(n["p"])
		if Game.lvl(n["p"]) > 0 and n.has("b") and not Game.unlocked(int(n["b"])):
			return "locked"
		if Game.node_visible(p) and (not n.has("b") or Game.unlocked(int(n["b"]))):
			return "hint"
	return "hidden"


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_press = true
				_moved = 0.0
			else:
				if _press and _moved < 14.0 and _touches.size() < 2:
					_tap(e.position)
				_press = false
		elif e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed:
			_zoom_at(1.1, e.position)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed:
			_zoom_at(1.0 / 1.1, e.position)
	elif e is InputEventMouseMotion and _press and _touches.size() < 2:
		offset += e.relative
		_moved += e.relative.length()
		queue_redraw()
	elif e is InputEventMagnifyGesture:
		_zoom_at(e.factor, e.position)


func _input(e: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if e is InputEventScreenTouch:
		if e.pressed and get_global_rect().has_point(e.position):
			_touches[e.index] = e.position
		else:
			_touches.erase(e.index)
		_pinch_d = 0.0
	elif e is InputEventScreenDrag and _touches.has(e.index):
		_touches[e.index] = e.position
		if _touches.size() >= 2:
			var ks := _touches.keys()
			var a: Vector2 = _touches[ks[0]]
			var b: Vector2 = _touches[ks[1]]
			var d := a.distance_to(b)
			if _pinch_d > 0.0:
				_zoom_at(d / _pinch_d, (a + b) / 2.0 - global_position)
			_pinch_d = d
			_moved = 100.0


func _zoom_at(f: float, at: Vector2) -> void:
	var nz := clampf(zoom * f, 0.45, 1.6)
	var real := nz / zoom
	var c := size / 2.0 + offset
	offset += (c - at) * (real - 1.0)
	zoom = nz
	queue_redraw()


func _tap(pos: Vector2) -> void:
	var best := ""
	var bd := 60.0 * zoom
	for n in D.TREE:
		if _state(n) != "open":
			continue
		var d := to_screen(n).distance_to(pos)
		if d < bd:
			bd = d
			best = n["id"]
	if best == "":
		return
	if best == sel:
		if Game.buy_node(best):
			Sfx.play("buy")
			Sfx.vibrate(20)
		else:
			Sfx.play("ui", 0.7)
	else:
		sel = best
		Sfx.play("ui")
	picked.emit(sel)
	queue_redraw()


func _draw() -> void:
	var z := zoom
	# Faint survey grid.
	var step := sp * z
	var o := size / 2.0 + offset
	var gx := fposmod(o.x, step)
	var gy := fposmod(o.y, step)
	var x := gx
	while x < size.x:
		var y := gy
		while y < size.y:
			draw_circle(Vector2(x, y), 2.0, Color(1, 1, 1, 0.05))
			y += step
		x += step
	# Links.
	for n in D.TREE:
		var st := _state(n)
		if n["p"] == "" or st == "hidden":
			continue
		var a := to_screen(Game.node(n["p"]))
		var b := to_screen(n)
		var col := U.LINE
		var w := 5.0 * z
		if Game.lvl(n["id"]) > 0:
			col = U.AC.darkened(0.15)
			w = 6.0 * z
		if st == "open":
			draw_line(a, b, col, w, true)
		else:
			var dist := a.distance_to(b)
			var k := 0.0
			while k < dist:
				draw_line(a.lerp(b, k / dist), a.lerp(b, minf(k + 10.0, dist) / dist), Color(U.LINE, 0.7), 3.0 * z, true)
				k += 22.0
	# Nodes.
	var r := 44.0 * z
	for n in D.TREE:
		var st := _state(n)
		var c := to_screen(n)
		if c.x < -100 or c.y < -100 or c.x > size.x + 100 or c.y > size.y + 100:
			continue
		if st == "hint":
			draw_rect(Rect2(c - Vector2(12, 12) * z, Vector2(24, 24) * z), Color(U.LINE, 0.9), false, 3.0 * z)
			continue
		if st == "locked":
			draw_circle(c, 18.0 * z, Color(0, 0, 0, 0.4))
			U.ring(self, c, 18.0 * z, U.LINE, 3.0 * z)
			draw_string(ThemeDB.fallback_font, c + Vector2(-20, 9) * z, "?", HORIZONTAL_ALIGNMENT_CENTER, 40 * z, int(26 * z), U.MUT)
			continue
		if st != "open":
			continue
		var l := Game.lvl(n["id"])
		var mx := int(n["m"])
		var maxed := l >= mx
		var cost := Game.node_cost(n)
		var can := not maxed and Game.can_pay(cost)
		var rescol := Game.res_col(cost.keys()[0]) if cost.size() > 0 else U.AC
		var fill := U.PANEL2
		var border := U.LINE
		var ink := U.MUT
		if l > 0:
			border = Color("8a5a3c")
			ink = U.INK
		if can:
			border = rescol
			ink = rescol
			var glow := 0.5 + 0.5 * sin(_t * 4.0)
			draw_circle(c, r * 1.25, Color(rescol, 0.08 + 0.08 * glow))
		if maxed:
			fill = U.AC
			border = U.AC
			ink = Color("0f2f2b")
		_box.bg_color = fill
		_box.border_color = border
		_box.set_border_width_all(int(maxf(2.0, 4.0 * z)))
		_box.set_corner_radius_all(int(20 * z))
		draw_style_box(_box, Rect2(c - Vector2(r, r), Vector2(r, r) * 2))
		U.draw_glyph(self, n["i"], c, r * 0.5, ink)
		if n["id"] == sel:
			draw_arc(c, r * 1.45, 0, TAU, 48, U.INK, 3.0 * z, true)
		var lt := ("%d/%d" % [l, mx]) if mx > 1 else ("Done" if maxed else "New")
		var fs := int(20 * z)
		var font := ThemeDB.fallback_font
		var tw := font.get_string_size(lt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var br := Rect2(c + Vector2(-tw / 2.0 - 8 * z, r - 12 * z), Vector2(tw + 16 * z, 28 * z))
		draw_rect(br, Color("1a100b"))
		draw_rect(br, border, false, 2.0)
		draw_string(font, Vector2(c.x - tw / 2.0, br.position.y + 21 * z), lt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, U.INK)
