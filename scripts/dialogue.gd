extends Control
## Story overlay: portrait, speaker and typewriter text. Tap to advance.

const D = preload("res://scripts/data.gd")
const U = preload("res://scripts/util.gd")
const PainterC = preload("res://scripts/painter_c.gd")

signal done

const SPEAKERS := {
	"ADA": {"name": "Foreman Ada", "c": "ffa14a", "i": "hard-hat"},
	"BIT": {"name": "BIT", "c": "36f1dc", "i": "bot"},
	"HEART": {"name": "The Heart", "c": "ff4d6d", "i": "heart-pulse"},
	"LOG": {"name": "Rig log", "c": "8d97b5", "i": "scroll-text"},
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
	dim.color = Color(0.01, 0.015, 0.03, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var panel := PanelContainer.new()
	var psb := U.glass(34, 28, 0.94, Color(1, 1, 1, 0.12))
	psb.content_margin_top = 26
	panel.add_theme_stylebox_override("panel", psb)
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
	name_l.add_theme_font_size_override("font_size", 28)
	name_l.add_theme_font_override("font", U.font("display"))
	tv.add_child(name_l)
	var chap := Label.new()
	chap.name = "Chapter"
	chap.add_theme_font_size_override("font_size", 20)
	chap.add_theme_color_override("font_color", U.MUT)
	tv.add_child(chap)
	text_l = Label.new()
	text_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_l.custom_minimum_size = Vector2(0, 200)
	text_l.add_theme_font_size_override("font_size", 29)
	text_l.add_theme_constant_override("line_spacing", 6)
	text_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(text_l)
	hint_l = Label.new()
	hint_l.text = "TAP TO CONTINUE"
	hint_l.add_theme_font_override("font", U.font("bold"))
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
	var info: Dictionary = SPEAKERS.get(sp, SPEAKERS["LOG"])
	var c := ci.size / 2.0
	var col := Color(info["c"])
	var talk := shown < float(text_l.text.length())
	ci.draw_texture_rect(U.glow(), Rect2(c - Vector2(90, 90), Vector2(180, 180)), false, Color(col, 0.3 + (0.15 * sin(_t * 10.0) if talk else 0.0)))
	ci.draw_circle(c, 54, Color("0b1019"))
	ci.draw_circle(c, 54, Color(col, 0.16))
	if talk:
		var k := fposmod(_t * 1.6, 1.0)
		U.ring(ci, c, 54 + k * 16.0, Color(col, 0.5 * (1.0 - k)), 2.0)
	U.ring(ci, c, 54, Color(col, 0.85), 3.0)
	var bob := sin(_t * (9.0 if talk else 2.0)) * (2.0 if talk else 1.0)
	U.draw_icon(ci, info["i"], c + Vector2(0, bob), 56, col.lerp(Color.WHITE, 0.25))