extends Node
## Drags a finger up the Forge page, starting on a module card, and checks the
## page scrolled and nothing was bought or unequipped.
##   godot --path . res://tests/scroll.tscn --resolution 540x960

const D = preload("res://scripts/data.gd")
const Main = preload("res://scripts/main.gd")


func _ready() -> void:
	get_tree().create_timer(60.0).timeout.connect(func(): print("SCROLL TEST TIMEOUT"); get_tree().quit(2))
	Game.s = Game.fresh()
	Game.s["biomes"] = 9
	Game.mark_seen("intro")
	for r in D.RES:
		Game.add_res(r["id"], 1e40)
	for m in D.MODULES:
		Game.buy_module(m["id"])
	Game._cache.clear()
	var main := Main.new()
	get_tree().root.add_child.call_deferred(main)
	for i in 10:
		await get_tree().process_frame
	main._show_hub()
	for i in 10:
		await get_tree().process_frame
	var hub = main.hub
	hub.show_page("forge")
	for i in 10:
		await get_tree().process_frame
	var sc: ScrollContainer = hub.scrolls["forge"]
	var before_eq: Array = Game.s["equip"].duplicate()
	var before_lv := Game.modlvl(D.MODULES[0]["id"])
	# Find a point on a button inside the first card, the worst case.
	var target: Vector2
	for b in hub.pages["forge"].find_children("*", "Button", true, false):
		if b.is_visible_in_tree():
			target = b.get_global_rect().get_center()
			break
	print("start at ", target)
	var y0 := sc.scroll_vertical
	_touch(target, true)
	await get_tree().process_frame
	var p := target
	for i in 20:
		var np := p + Vector2(0, -25)
		var e := InputEventScreenDrag.new()
		e.position = _win(np)
		e.relative = _win(np) - _win(p)
		e.velocity = Vector2(0, -750)
		Input.parse_input_event(e)
		p = np
		await get_tree().process_frame
	_touch(p, false)
	for i in 30:
		await get_tree().process_frame
	var moved: int = sc.scroll_vertical - y0
	var ok: bool = moved > 100 and Game.s["equip"] == before_eq and Game.modlvl(D.MODULES[0]["id"]) == before_lv
	print("scrolled ", moved, " px; equip same: ", Game.s["equip"] == before_eq, "; level same: ", Game.modlvl(D.MODULES[0]["id"]) == before_lv)
	# A plain tap on a button must still press it.
	sc.scroll_vertical = 0
	hub.show_page("forge")
	for i in 10:
		await get_tree().process_frame
	var tapped: Button = null
	for b in hub.pages["forge"].find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and not b.disabled:
			tapped = b
			break
	var tname := tapped.text
	var tat := tapped.get_global_rect().get_center()
	var snap := JSON.stringify([Game.s["mods"], Game.s["equip"]])
	_touch(tat, true)
	await get_tree().process_frame
	_touch(tat, false)
	for i in 5:
		await get_tree().process_frame
	var tap_ok := JSON.stringify([Game.s["mods"], Game.s["equip"]]) != snap
	print("tap on '", tname, "' worked: ", tap_ok)
	ok = ok and tap_ok
	print("SCROLL TEST ", "PASS" if ok else "FAIL")
	Game.wipe()
	get_tree().quit(0 if ok else 1)


## Game coordinates to window coordinates (the window may be scaled).
func _win(at: Vector2) -> Vector2:
	return get_tree().root.get_final_transform() * at


func _touch(at: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.position = _win(at)
	e.pressed = down
	Input.parse_input_event(e)
