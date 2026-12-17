extends Control
## Title screen: the drill hangs above the glowing Heart, far below.

const U = preload("res://scripts/util.gd")
const CAVE = preload("res://shaders/cave.gdshader")

signal start

var mat: ShaderMaterial
var _t := 0.0
var art: Control
var embers: Array = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mat = ShaderMaterial.new()
	mat.shader = CAVE
	mat.set_shader_parameter("c_top", Color("141a2e"))
	mat.set_shader_parameter("c_deep", Color("1a0710"))
	mat.set_shader_parameter("c_band", Color("22284a"))
	mat.set_shader_parameter("c_speck", Color("8a63ff"))
	mat.set_shader_parameter("light_col", U.AC)
	mat.set_shader_parameter("light2_col", Color("ff3a5c"))
	mat.set_shader_parameter("light_r", 520.0)
	mat.set_shader_parameter("light2_r", 760.0)
	bg.material = mat
	add_child(bg)
	art = preload("res://scripts/painter_c.gd").new()
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.fn = _draw_art
	add_child(art)
	for i in 40:
		embers.append({"p": Vector2(randf(), randf()), "v": randf_range(0.02, 0.07), "s": randf_range(1.5, 4.0), "ph": randf() * TAU})


func _process(d: float) -> void:
	_t += d
	var vs := get_viewport_rect().size
	mat.set_shader_parameter("size", vs)
	mat.set_shader_parameter("scroll", _t * 26.0)
	mat.set_shader_parameter("time", _t)
	mat.set_shader_parameter("light_pos", Vector2(vs.x / 2.0, vs.y * 0.5))
	mat.set_shader_parameter("light_e", 0.9)
	mat.set_shader_parameter("light2_pos", Vector2(vs.x / 2.0, vs.y * 1.02))
	mat.set_shader_parameter("light2_e", 0.9 + 0.2 * sin(_t * 2.6))
	for e in embers:
		e["p"].y -= e["v"] * d
		if e["p"].y < -0.02:
			e["p"] = Vector2(randf(), 1.02)
	art.queue_redraw()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		Sfx.play("power")
		start.emit()
		accept_event()


func _unhandled_key_input(e: InputEvent) -> void:
	if e.pressed:
		Sfx.play("power")
		start.emit()


func _draw_art(ci: Control) -> void:
	var W := ci.size.x
	var H := ci.size.y
	if W < 10.0 or H < 10.0:
		return
	var g := U.glow()
	# The Heart, far below.
	var beat := 1.0 + 0.04 * absf(sin(_t * 2.6))
	var hc := Vector2(W / 2.0, H * 1.0)
	ci.draw_texture_rect(g, Rect2(hc - Vector2(420, 420) * beat, Vector2(840, 840) * beat), false, Color(1.0, 0.2, 0.35, 0.45))
	var ht := U.boss_tex("heart")
	if ht:
		var hs := 300.0 * beat
		ci.draw_texture_rect(ht, Rect2(hc - Vector2(hs, hs * 0.92), Vector2(hs, hs) * 2.0), false)
	for e in embers:
		var p := Vector2(e["p"].x * W, e["p"].y * H)
		var a := (0.35 + 0.35 * sin(_t * 3.0 + e["ph"])) * clampf(e["p"].y * 1.4, 0.0, 1.0)
		var s: float = e["s"] * 3.0
		ci.draw_texture_rect(g, Rect2(p - Vector2(s, s), Vector2(s, s) * 2.0), false, Color(1.0, 0.45, 0.5, a))
	# The drill, spinning, heading down.
	var dc := Vector2(W / 2.0, H * 0.5 + sin(_t * 1.6) * 12.0)
	ci.draw_texture_rect(g, Rect2(dc - Vector2(260, 260), Vector2(520, 520)), false, Color(U.AC, 0.22))
	var rr := 126.0
	for i in 6:
		var a0 := _t * 0.8 + TAU * i / 6.0
		ci.draw_arc(dc, rr, a0, a0 + TAU / 6.0 * 0.72, 24, Color(U.AC, 0.85), 3.0, true)
	for i in 48:
		var a := -_t * 0.4 + TAU * i / 48.0
		var d := Vector2.from_angle(a)
		var long := i % 12 == 0
		ci.draw_line(dc + d * (rr - 10.0 - (8.0 if long else 0.0)), dc + d * (rr - 5.0), Color(U.AC, 0.6 if long else 0.22), 2.0, true)
	var dt := U.art("res://art/ui/drill.png")
	if dt:
		ci.draw_set_transform(dc, _t * 3.0, Vector2.ONE)
		ci.draw_texture_rect(dt, Rect2(-86, -86, 172, 172), false)
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Title with a cyan-to-violet gradient, letter by letter.
	var fd := U.font("display")
	var title := "DEEPDRILL"
	var ts := 84
	while fd.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, ts).x > W - 60 and ts > 40:
		ts -= 4
	var tw := fd.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, ts).x
	var x := (W - tw) / 2.0
	var y := H * 0.2
	ci.draw_texture_rect(g, Rect2(Vector2(W / 2.0 - tw * 0.7, y - ts * 1.4), Vector2(tw * 1.4, ts * 2.2)), false, Color(U.AC2, 0.25))
	for i in title.length():
		var ch := title[i]
		var col := Color("3ff5e0").lerp(Color("9a7cff"), float(i) / (title.length() - 1))
		ci.draw_string_outline(fd, Vector2(x, y + 6), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, ts, 14, Color(0, 0, 0, 0.35))
		ci.draw_string(fd, Vector2(x, y), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, ts, col)
		x += fd.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, ts).x
	var sub := "D I G   T O   T H E   H E A R T"
	U.text_c(ci, U.font("semi"), sub, Vector2(W / 2.0, y + 54), 22, Color(U.INK, 0.75))
	# Start prompt.
	var a2 := 0.6 + 0.4 * sin(_t * 3.0)
	var pw := 320.0
	var pr := Rect2(Vector2((W - pw) / 2.0, H * 0.72), Vector2(pw, 78))
	ci.draw_style_box(U.box(Color(U.PANEL, 0.75), Color(U.AC, 0.35 + 0.4 * a2), 39, 2, 0), pr)
	U.text_c(ci, U.font("bold"), "TAP TO START", pr.get_center(), 28, Color(U.INK, 0.7 + 0.3 * a2))
	U.text_c(ci, U.font("body"), "v1.1", Vector2(W / 2.0, H - 30), 18, Color(U.MUT, 0.6))
