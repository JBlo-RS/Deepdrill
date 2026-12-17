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
	_add_glow()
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
	var body := U.font("body")
	ThemeDB.fallback_font = body
	ThemeDB.fallback_font_size = 26
	var t := Theme.new()
	t.default_font = body
	t.default_font_size = 26
	t.set_color("font_color", "Label", U.INK)
	t.set_constant("line_spacing", "Label", 2)
	var mk := func(bg: Color, border: Color) -> StyleBoxFlat:
		var sb := U.box(bg, border, 24, 2, 18)
		return sb
	t.set_stylebox("normal", "Button", mk.call(Color(1, 1, 1, 0.06), Color(1, 1, 1, 0.1)))
	t.set_stylebox("hover", "Button", mk.call(Color(1, 1, 1, 0.1), Color(1, 1, 1, 0.18)))
	t.set_stylebox("pressed", "Button", mk.call(Color(U.AC, 0.12), Color(U.AC, 0.6)))
	t.set_stylebox("disabled", "Button", mk.call(Color(1, 1, 1, 0.025), Color(1, 1, 1, 0.05)))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_font("font", "Button", U.font("semi"))
	t.set_color("font_color", "Button", U.INK)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", U.AC)
	t.set_color("font_disabled_color", "Button", Color(U.MUT, 0.4))
	t.set_font_size("font_size", "Button", 28)
	t.add_type("Primary")
	t.set_type_variation("Primary", "Button")
	var dark := Color("03131a")
	t.set_stylebox("normal", "Primary", U.grad_box(Color("3ff5e0"), Color("38b6ff"), 38, 18))
	t.set_stylebox("hover", "Primary", U.grad_box(Color("6ffbeb"), Color("62c8ff"), 38, 18))
	t.set_stylebox("pressed", "Primary", U.grad_box(Color("2cc9b8"), Color("2a8fd0"), 38, 18))
	t.set_stylebox("disabled", "Primary", U.grad_box(Color("16262e"), Color("172433"), 38, 18))
	t.set_color("font_color", "Primary", dark)
	t.set_color("font_hover_color", "Primary", dark)
	t.set_color("font_pressed_color", "Primary", dark)
	t.set_color("font_disabled_color", "Primary", Color(U.MUT, 0.45))
	t.set_font("font", "Primary", U.font("bold"))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.14)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 3
	sb.content_margin_right = 3
	t.set_stylebox("grabber", "VScrollBar", sb)
	t.set_stylebox("grabber_highlight", "VScrollBar", sb)
	t.set_stylebox("grabber_pressed", "VScrollBar", sb)
	t.set_stylebox("scroll", "VScrollBar", StyleBoxEmpty.new())
	return t


func _add_glow() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_CANVAS
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_strength = 1.05
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 0.8
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.set_glow_level(0, 0.0)
	env.set_glow_level(1, 1.0)
	env.set_glow_level(2, 1.0)
	env.set_glow_level(3, 0.6)
	env.set_glow_level(4, 0.3)
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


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
	if not Game.s["pending"].is_empty():
		var pend: Array = Game.s["pending"].duplicate()
		Game.s["pending"].clear()
		Game.save_game()
		_queue_story(pend)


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
	# At most 3 on screen: a burst of feats shouldn't cover the whole screen.
	var shown := toast_box.get_children().filter(func(c): return not c.is_queued_for_deletion())
	while shown.size() >= 3:
		var old: Node = shown.pop_front()
		toast_box.remove_child(old)
		old.queue_free()
	var p := PanelContainer.new()
	var sb := U.glass(30, 22, 0.94, Color(col, 0.45))
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	p.add_theme_stylebox_override("panel", sb)
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(h)
	var ic := TextureRect.new()
	ic.texture = U.icon("star" if col == U.GOLD else "sparkle")
	ic.custom_minimum_size = Vector2(30, 30)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.modulate = col
	h.add_child(ic)
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", U.INK)
	l.add_theme_font_override("font", U.font("semi"))
	l.add_theme_font_size_override("font_size", 25)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var tw0 := U.font("semi").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x + 4.0
	l.custom_minimum_size = Vector2(minf(tw0, get_viewport_rect().size.x - 140.0), 0)
	h.add_child(l)
	toast_box.add_child(p)
	p.pivot_offset = Vector2(200, 30)
	p.modulate.a = 0.0
	p.scale = Vector2(0.92, 0.92)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(p, "modulate:a", 1.0, 0.18)
	tw.tween_property(p, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_interval(2.4)
	tw.chain().tween_property(p, "modulate:a", 0.0, 0.4)
	tw.chain().tween_callback(p.queue_free)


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
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if dig != null and is_instance_valid(dig) and screen == dig:
			dig._open_pause()
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		Game.on_resume()
		if hub != null and is_instance_valid(hub) and screen == hub and not Game.offline_report.is_empty():
			_offline_popup()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_back()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		Game.save_game()
		get_tree().quit()


func _back() -> void:
	if dialogue != null and is_instance_valid(dialogue):
		dialogue.advance()
	elif dig != null and is_instance_valid(dig) and screen == dig:
		if dig.paused and not dig.over:
			dig._resume()
		else:
			dig._open_pause()
	elif hub != null and is_instance_valid(hub) and hub.page != "tree":
		hub.show_page("tree")
	else:
		Game.save_game()
		get_tree().quit()
