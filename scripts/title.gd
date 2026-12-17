extends Control
## Title screen.

const U = preload("res://scripts/util.gd")
const CAVE = preload("res://shaders/cave.gdshader")

signal start

var mat: ShaderMaterial
var _t := 0.0
var art: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mat = ShaderMaterial.new()
	mat.shader = CAVE
	mat.set_shader_parameter("c_top", Color("3b2418"))
	mat.set_shader_parameter("c_deep", Color("17040a"))
	mat.set_shader_parameter("c_band", Color("4a2f22"))
	mat.set_shader_parameter("c_speck", Color("c2411f"))
	mat.set_shader_parameter("size", get_viewport_rect().size)
	bg.material = mat
	add_child(bg)
	art = preload("res://scripts/painter_c.gd").new()
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.fn = _draw_art
	add_child(art)


func _process(d: float) -> void:
	_t += d
	mat.set_shader_parameter("scroll", _t * 40.0)
	mat.set_shader_parameter("glow", 0.4 + 0.2 * sin(_t * 2.0))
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
	var font := ThemeDB.fallback_font
	# The Heart glows far below.
	var hc := Vector2(W / 2.0, H * 0.86)
	for k in 6:
		ci.draw_circle(hc, 260.0 - k * 38.0, Color(1.0, 0.3, 0.4, 0.05 + k * 0.03))
	ci.draw_circle(hc, 46 + 6 * sin(_t * 3.0), Color("ff4d6d"))
	# A shaft of rock layers falling past.
	for i in 6:
		var y := fposmod(_t * 60.0 + i * 160.0, H * 0.9) + 40.0
		ci.draw_line(Vector2(W * 0.18, y), Vector2(W * 0.82, y + 8), Color(1, 1, 1, 0.04), 3.0)
	# The drill, spinning, heading down.
	var dc := Vector2(W / 2.0, H * 0.5 + sin(_t * 1.7) * 10.0)
	var rr := 82.0
	ci.draw_circle(dc, rr * 1.8, Color(0.27, 0.88, 0.81, 0.06))
	ci.draw_circle(dc, rr, Color(0.27, 0.88, 0.81, 0.1))
	U.ring(ci, dc, rr, U.AC, 5.0)
	for i in 14:
		var d := Vector2.from_angle(_t * 4.0 + TAU * i / 14.0)
		var t := d.orthogonal()
		ci.draw_colored_polygon(PackedVector2Array([dc + d * (rr + 4) + t * 9, dc + d * (rr + 4) - t * 9, dc + d * (rr - 18)]), U.AC)
	ci.draw_circle(dc, 18, U.AC)
	ci.draw_circle(dc + Vector2(-5, -5), 6, Color.WHITE)
	# Title
	var title := "DEEPDRILL"
	var ts := 112
	var tw := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, ts).x
	var tp := Vector2((W - tw) / 2.0, H * 0.24)
	ci.draw_string_outline(font, tp + Vector2(0, 8), title, HORIZONTAL_ALIGNMENT_LEFT, -1, ts, 18, Color(0, 0, 0, 0.6))
	ci.draw_string(font, tp, title, HORIZONTAL_ALIGNMENT_LEFT, -1, ts, U.GOLD)
	ci.draw_string(font, Vector2(0, H * 0.24 + 60), "Dig to the heart of the world", HORIZONTAL_ALIGNMENT_CENTER, W, 32, U.INK)
	var a := 0.5 + 0.5 * sin(_t * 3.0)
	ci.draw_string(font, Vector2(0, H * 0.7), "Tap to start", HORIZONTAL_ALIGNMENT_CENTER, W, 36, Color(U.INK, a))
