extends Control
## Story overlay: portrait, speaker and typewriter text. Tap to advance.

const D = preload("res://scripts/data.gd")
const U = preload("res://scripts/util.gd")
const PainterC = preload("res://scripts/painter_c.gd")

signal done

const SPEAKERS := {
	"ADA": {"name": "Foreman Ada", "c": "ff9a4a"},
	"BIT": {"name": "BIT", "c": "46e0cf"},
	"HEART": {"name": "The Heart", "c": "ff4d6d"},
	"LOG": {"name": "Rig log", "c": "c9ad97"},
}

var lines: Array = []
var i := 0
var shown := 0.0
var title := ""
var portrait: Control
var name_l: Label
var text_l: Label
var hint_l: Label
var _t := 0.0


func play(key: String) -> void:
	var st: Dictionary = D.STORY[key]
	lines = st["lines"]
	title = st["t"]
	i = 0
	shown = 0.0
	Game.mark_seen(key)
	_show()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.01, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", U.box(Color("21140e"), U.LINE, 30, 3, 26))
	panel.anchor_left = 0.0
	panel.anchor_right = 1.0
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = 16
	panel.offset_right = -16
	panel.offset_bottom = -40
	panel.offset_top = -40
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(v)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(h)
	portrait = PainterC.new()
	portrait.custom_minimum_size = Vector2(120, 120)
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.fn = _draw_portrait
	h.add_child(portrait)
	var tv := VBoxContainer.new()
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(tv)
	name_l = Label.new()
	name_l.add_theme_font_size_override("font_size", 34)
	tv.add_child(name_l)
	var chap := Label.new()
	chap.name = "Chapter"
	chap.add_theme_font_size_override("font_size", 20)
	chap.add_theme_color_override("font_color", U.MUT)
	tv.add_child(chap)
	text_l = Label.new()
	text_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_l.custom_minimum_size = Vector2(0, 200)
	text_l.add_theme_font_size_override("font_size", 30)
	text_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(text_l)
	hint_l = Label.new()
	hint_l.text = "Tap to continue"
	hint_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint_l.add_theme_font_size_override("font_size", 20)
	hint_l.add_theme_color_override("font_color", U.MUT)
	v.add_child(hint_l)


func _show() -> void:
	if i >= lines.size():
		return
	var sp: String = lines[i][0]
	var info: Dictionary = SPEAKERS.get(sp, SPEAKERS["LOG"])
	name_l.text = info["name"]
	name_l.add_theme_color_override("font_color", Color(info["c"]))
	var chap := find_child("Chapter", true, false) as Label
	if chap:
		chap.text = title
	text_l.text = lines[i][1]
	text_l.visible_ratio = 0.0
	shown = 0.0
	portrait.queue_redraw()


func _process(d: float) -> void:
	_t += d
	if lines.is_empty() or i >= lines.size():
		return
	var total := float(text_l.text.length())
	shown = minf(total, shown + d * 60.0)
	text_l.visible_ratio = shown / maxf(1.0, total)
	hint_l.modulate.a = 0.5 + 0.5 * sin(_t * 4.0) if shown >= total else 0.0
	portrait.queue_redraw()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		advance()
		accept_event()


func _unhandled_key_input(e: InputEvent) -> void:
	if e.pressed and not e.echo and (e.keycode == KEY_SPACE or e.keycode == KEY_ENTER):
		advance()


func advance() -> void:
	if i >= lines.size():
		return
	if text_l.visible_ratio < 1.0:
		shown = float(text_l.text.length())
		text_l.visible_ratio = 1.0
		return
	Sfx.play("ui", 1.3, -6.0)
	i += 1
	if i >= lines.size():
		done.emit()
		queue_free()
	else:
		_show()


func _draw_portrait(ci: Control) -> void:
	if i >= lines.size():
		return
	var sp: String = lines[i][0]
	var c := ci.size / 2.0
	var col := Color(SPEAKERS.get(sp, SPEAKERS["LOG"])["c"])
	var talk := shown < float(text_l.text.length())
	ci.draw_circle(c, 58, Color("120a07"))
	U.ring(ci, c, 58, col, 4.0)
	match sp:
		"ADA":
			# Hard hat, visor and a radio headset.
			ci.draw_circle(c + Vector2(0, 14), 30, Color("c98f6a"))
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-40, -2), c + Vector2(40, -2), c + Vector2(30, -26), c + Vector2(0, -38), c + Vector2(-30, -26)]), col)
			ci.draw_rect(Rect2(c + Vector2(-44, -6), Vector2(88, 8)), col.darkened(0.2))
			ci.draw_circle(c + Vector2(-11, 12), 4, Color("2a1912"))
			ci.draw_circle(c + Vector2(11, 12), 4, Color("2a1912"))
			var mh := 3.0 + (4.0 * absf(sin(_t * 14.0)) if talk else 0.0)
			ci.draw_rect(Rect2(c + Vector2(-8, 26), Vector2(16, mh)), Color("2a1912"))
			ci.draw_arc(c + Vector2(0, 8), 34, PI * 0.15, PI * 0.55, 10, Color("3a3a3a"), 4.0)
			ci.draw_circle(c + Vector2(22, 36), 5, Color("3a3a3a"))
		"BIT":
			var a := _t * (6.0 if talk else 1.5)
			U.ring(ci, c, 34, col, 4.0)
			for k in 10:
				var d := Vector2.from_angle(a + TAU * k / 10.0)
				var t := d.orthogonal()
				ci.draw_colored_polygon(PackedVector2Array([c + d * 36 + t * 5, c + d * 36 - t * 5, c + d * 26]), col)
			ci.draw_circle(c, 12 + (3.0 * sin(_t * 18.0) if talk else 0.0), col)
			ci.draw_circle(c + Vector2(-3, -3), 4, Color.WHITE)
		"HEART":
			var beat := 1.0 + 0.12 * absf(sin(_t * 3.0))
			ci.draw_circle(c, 40 * beat, col.darkened(0.3))
			ci.draw_circle(c, 26 * beat, col)
			ci.draw_circle(c, 12 * beat, Color("ffd0da"))
		_:
			U.draw_glyph(ci, "book", c, 30, col)
