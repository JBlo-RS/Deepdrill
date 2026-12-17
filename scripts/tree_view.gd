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
		_clamp_pan()
		queue_redraw()


## Keep at least part of the visible tree on screen, so it can't be lost.
func _clamp_pan() -> void:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for n in D.TREE:
		if _state(n) == "hidden":
			continue
		var p := Vector2(float(n["x"]), float(n["y"])) * sp * zoom
		lo = lo.min(p)
		hi = hi.max(p)
	if lo.x == INF:
		return
	var half := size / 2.0 - Vector2(60, 60)
	offset.x = clampf(offset.x, -hi.x - half.x, -lo.x + half.x)
	offset.y = clampf(offset.y, -hi.y - half.y, -lo.y + half.y)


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
	var font := U.font("bold")
	# Faint survey grid of dots.
	var step := sp * z * 0.5
	var o := size / 2.0 + offset
	var x := fposmod(o.x, step)
	while x < size.x:
		var y := fposmod(o.y, step)
		while y < size.y:
			draw_circle(Vector2(x, y), 1.6, Color(1, 1, 1, 0.045))
			y += step
		x += step
	# Links, with light flowing along the ones already bought.
	for n in D.TREE:
		var st := _state(n)
		if n["p"] == "" or st == "hidden":
			continue
		var a := to_screen(Game.node(n["p"]))
		var b := to_screen(n)
		var dist := a.distance_to(b)
		if dist < 1.0:
			continue
		if st == "open":
			var bought := Game.lvl(n["id"]) > 0
			if bought:
				var cost := Game.node_cost(n)
				var lc := Game.res_col(cost.keys()[0]) if cost.size() > 0 else U.AC
				draw_line(a, b, Color(lc, 0.18), 12.0 * z, true)
				draw_line(a, b, Color(lc, 0.85), 3.5 * z, true)
				var k := fposmod(_t * 0.6 + float(n["x"]) * 0.13 + float(n["y"]) * 0.07, 1.0)
				var fp := a.lerp(b, k)
				draw_texture_rect(U.glow(), Rect2(fp - Vector2(14, 14) * z, Vector2(28, 28) * z), false, Color(lc, 0.9))
			else:
				draw_line(a, b, Color(1, 1, 1, 0.14), 3.0 * z, true)
		else:
			var k2 := 0.0
			while k2 < dist:
				draw_line(a.lerp(b, k2 / dist), a.lerp(b, minf(k2 + 8.0, dist) / dist), Color(1, 1, 1, 0.12), 2.5 * z, true)
				k2 += 18.0
	# Nodes.
	var r := 42.0 * z
	for n in D.TREE:
		var st := _state(n)
		var c := to_screen(n)
		if c.x < -100 or c.y < -100 or c.x > size.x + 100 or c.y > size.y + 100:
			continue
		if st == "hint":
			draw_circle(c, 14.0 * z, Color(1, 1, 1, 0.04))
			draw_arc(c, 14.0 * z, 0, TAU, 24, Color(1, 1, 1, 0.18), 2.0 * z, true)
			continue
		if st == "locked":
			draw_circle(c, 22.0 * z, Color(0, 0, 0, 0.35))
			draw_arc(c, 22.0 * z, 0, TAU, 32, Color(1, 1, 1, 0.14), 2.0 * z, true)
			U.draw_icon(self, "lock", c, 22.0 * z, U.DIM)
			continue
		if st != "open":
			continue
		var l := Game.lvl(n["id"])
		var mx := int(n["m"])
		var maxed := l >= mx
		var cost := Game.node_cost(n)
		var can := not maxed and Game.can_pay(cost)
		var rescol := Game.res_col(cost.keys()[0]) if cost.size() > 0 else U.AC
		var is_sel: bool = n["id"] == sel
		var rr := r * (1.08 if is_sel else 1.0)
		if can:
			var pul := 0.5 + 0.5 * sin(_t * 4.0 + float(n["x"]))
			draw_texture_rect(U.glow(), Rect2(c - Vector2(rr, rr) * 2.0, Vector2(rr, rr) * 4.0), false, Color(rescol, 0.18 + 0.14 * pul))
		elif maxed:
			draw_texture_rect(U.glow(), Rect2(c - Vector2(rr, rr) * 1.8, Vector2(rr, rr) * 3.6), false, Color(U.AC, 0.14))
		draw_circle(c + Vector2(0, 5 * z), rr, Color(0, 0, 0, 0.35))
		var fill := Color("0c111c")
		if maxed:
			fill = Color("0e2a2c")
		draw_circle(c, rr, fill)
		draw_circle(c, rr * 0.86, Color(1, 1, 1, 0.025))
		# Level ring: dim track plus the part already bought.
		var ring_col := U.AC if maxed else (rescol if can else (U.INK if l > 0 else U.DIM))
		draw_arc(c, rr, 0, TAU, 48, Color(1, 1, 1, 0.1), 3.0 * z, true)
		if l > 0:
			var f := float(l) / float(mx)
			draw_arc(c, rr, -PI / 2.0, -PI / 2.0 + TAU * f, 48, U.AC if maxed else Color(ring_col, 0.95), 5.0 * z, true)
		elif can:
			draw_arc(c, rr, 0, TAU, 48, Color(rescol, 0.9), 3.0 * z, true)
		var ink := U.AC if maxed else (rescol if can else (U.INK if l > 0 else U.MUT))
		U.draw_icon(self, n["i"], c, rr * 0.95, ink)
		if is_sel:
			draw_arc(c, rr + 9.0 * z, 0, TAU, 56, Color(1, 1, 1, 0.85), 2.5 * z, true)
		# Level tag.
		var lt := ("%d/%d" % [l, mx]) if mx > 1 else ("MAX" if maxed else "NEW")
		if maxed and mx > 1:
			lt = "MAX"
		var fs := int(17 * z)
		var tw := font.get_string_size(lt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var br := Rect2(c + Vector2(-tw / 2.0 - 9 * z, rr - 13 * z), Vector2(tw + 18 * z, 26 * z))
		_box.bg_color = Color("0a0e17")
		_box.border_color = ink if (maxed or can) else Color(1, 1, 1, 0.14)
		_box.set_border_width_all(2)
		_box.set_corner_radius_all(int(13 * z))
		draw_style_box(_box, br)
		draw_string(font, Vector2(c.x - tw / 2.0, br.position.y + 19 * z), lt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, U.INK if not maxed else U.AC)
