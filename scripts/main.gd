extends Control
## Root: builds the theme and swaps between title, base and dig.

const U = preload("res://scripts/util.gd")
const D = preload("res://scripts/data.gd")
const Title = preload("res://scripts/title.gd")
const Hub = preload("res://scripts/hub.gd")
const Dig = preload("res://scripts/dig.gd")
const Dialogue = preload("res://scripts/dialogue.gd")

var screen: Control
var hub: Control
var dig: Control
var layer: CanvasLayer
var toast_box: VBoxContainer
var story_queue: Array = []
var dialogue: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_viewport().size_changed.connect(_fit)
	_fit()
	get_tree().set_auto_accept_quit(false)
	get_tree().set_quit_on_go_back(false)
	theme = _make_theme()
	layer = CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	toast_box = VBoxContainer.new()
	toast_box.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	toast_box.offset_top = 150
	toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	toast_box.theme = theme
	layer.add_child(toast_box)
	Game.toast.connect(toast)
	Game.feat_done.connect(func(f):
		Sfx.play("feat")
		toast("Feat: %s" % f["n"], U.GOLD))
	_show_title()


func _fit() -> void:
	if not get_parent() is Control:
		position = Vector2.ZERO
		size = get_viewport_rect().size


func _make_theme() -> Theme:
	var body := SystemFont.new()
	body.font_names = PackedStringArray(["Rubik", "Roboto", "Segoe UI", "Noto Sans", "Helvetica", "sans-serif"])
	body.font_weight = 600
	body.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	ThemeDB.fallback_font = body
	ThemeDB.fallback_font_size = 26
	var t := Theme.new()
	t.default_font = body
	t.default_font_size = 26
	t.set_color("font_color", "Label", U.INK)
	var mk := func(bg: Color, border: Color) -> StyleBoxFlat:
		return U.box(bg, border, 20, 2, 16)
	t.set_stylebox("normal", "Button", mk.call(U.PANEL2, U.LINE))
	t.set_stylebox("hover", "Button", mk.call(U.PANEL2.lightened(0.08), Color("8a5a3c")))
	t.set_stylebox("pressed", "Button", mk.call(U.PANEL.darkened(0.2), U.AC))
	t.set_stylebox("disabled", "Button", mk.call(Color(0.12, 0.08, 0.06, 0.8), Color(U.LINE, 0.5)))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", U.INK)
	t.set_color("font_hover_color", "Button", U.INK)
	t.set_color("font_pressed_color", "Button", U.AC)
	t.set_color("font_disabled_color", "Button", Color(U.MUT, 0.45))
	t.set_font_size("font_size", "Button", 28)
	t.add_type("Primary")
	t.set_type_variation("Primary", "Button")
	t.set_stylebox("normal", "Primary", mk.call(U.AC, U.AC.lightened(0.2)))
	t.set_stylebox("hover", "Primary", mk.call(U.AC.lightened(0.1), U.AC.lightened(0.3)))
	t.set_stylebox("pressed", "Primary", mk.call(U.AC.darkened(0.2), U.AC))
	t.set_stylebox("disabled", "Primary", mk.call(Color("24423e"), Color("24423e")))
	t.set_color("font_color", "Primary", Color("0c2a26"))
	t.set_color("font_hover_color", "Primary", Color("0c2a26"))
	t.set_color("font_pressed_color", "Primary", Color("0c2a26"))
	t.set_color("font_disabled_color", "Primary", Color(0.6, 0.8, 0.77, 0.5))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.15)
	sb.set_corner_radius_all(4)
	t.set_stylebox("grabber", "VScrollBar", sb)
	t.set_stylebox("grabber_highlight", "VScrollBar", sb)
	t.set_stylebox("grabber_pressed", "VScrollBar", sb)
	t.set_stylebox("scroll", "VScrollBar", StyleBoxEmpty.new())
	return t


func _swap(c: Control) -> void:
	if screen:
		screen.queue_free()
	screen = c
	add_child(c)
	move_child(c, 0)


func _show_title() -> void:
	var t := Title.new()
	t.start.connect(_show_hub)
	_swap(t)


func _show_hub() -> void:
	hub = Hub.new()
	hub.descend.connect(_start_dig)
	hub.replay.connect(func(k): _queue_story([k]))
	_swap(hub)
	Sfx.set_mood(int(Game.s["sel"]))
	if not Game.seen("intro"):
		_queue_story(["intro"])
	elif not Game.offline_report.is_empty():
		_offline_popup()


func _start_dig(b: int) -> void:
	Sfx.play("power", 0.8)
	dig = Dig.new()
	dig.finished.connect(_dig_done)
	_swap(dig)
	hub = null
	dig.start(b)


func _dig_done(r: Dictionary) -> void:
	_show_hub()
	var keys: Array = r.get("story", []).duplicate()
	if not Game.seen("first_return"):
		keys.push_front("first_return")
	_queue_story(keys)


func _queue_story(keys: Array) -> void:
	for k in keys:
		if D.STORY.has(k):
			story_queue.append(k)
	_next_story()


func _next_story() -> void:
	if dialogue != null and is_instance_valid(dialogue):
		return
	if story_queue.is_empty():
		return
	var k: String = story_queue.pop_front()
	dialogue = Dialogue.new()
	dialogue.theme = theme
	layer.add_child(dialogue)
	dialogue.play(k)
	dialogue.done.connect(func():
		dialogue = null
		call_deferred("_next_story"))


func toast(text: String, col: Color = U.INK) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", U.box(Color(0.08, 0.05, 0.03, 0.92), col, 18, 2, 18))
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", col)
	l.add_theme_font_size_override("font_size", 26)
	p.add_child(l)
	toast_box.add_child(p)
	var tw := create_tween()
	tw.tween_interval(2.4)
	tw.tween_property(p, "modulate:a", 0.0, 0.5)
	tw.tween_callback(p.queue_free)


func _offline_popup() -> void:
	var rep := Game.offline_report.duplicate()
	Game.offline_report = {}
	var parts := []
	for k in rep.keys():
		if k != "_secs":
			parts.append("%s %s" % [U.fmt(rep[k]), Game.res_info(k)["name"].to_lower()])
	if parts.is_empty():
		return
	toast("Auto-Miner, %s away: +%s" % [U.fmt_time(float(rep["_secs"])), ", ".join(parts)], U.AC)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_back()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		Game.save_game()
		get_tree().quit()


func _back() -> void:
	if dialogue != null and is_instance_valid(dialogue):
		dialogue.advance()
	elif dig != null and is_instance_valid(dig) and screen == dig:
		dig._open_pause()
	elif hub != null and is_instance_valid(hub) and hub.page != "tree":
		hub.show_page("tree")
	else:
		Game.save_game()
		get_tree().quit()
