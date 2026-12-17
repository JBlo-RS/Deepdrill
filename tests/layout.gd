extends Node
## Opens every tab on a late-game save (huge numbers, everything unlocked) and
## reports any control that is wider than the screen.
##   godot --path . res://tests/layout.tscn --resolution 540x960

const D = preload("res://scripts/data.gd")
const Main = preload("res://scripts/main.gd")

var fails := 0


func _ready() -> void:
	get_tree().create_timer(120.0).timeout.connect(func(): print("LAYOUT TIMEOUT"); get_tree().quit(2))
	Game.s = Game.fresh()
	Game.s["biomes"] = 12
	Game.s["sel"] = 11
	Game.s["stats"]["reforges"] = 3
	for st in ["intro", "first_return", "act2", "vault"]:
		Game.mark_seen(st)
	for r in D.RES:
		Game.add_res(r["id"], 7.77e44)
	for m in D.MODULES:
		Game.buy_module(m["id"])
		Game.s["mods"][m["id"]] = 188
	for m in D.MASTERY:
		Game.s["mast"][m["id"]] = 192
	for w in D.WORKSHOP:
		Game.s["ws"][w["id"]] = 149
	for i in 30:
		Game.roll_artifact()
	Game.s["lvl"] = 109
	Game._cache.clear()
	var main := Main.new()
	get_tree().root.add_child.call_deferred(main)
	await _wait(10)
	main._show_hub()
	await _wait(10)
	var hub = main.hub
	var width: float = hub.get_viewport_rect().size.x
	# A few different hauls: long and short numbers in different places.
	for profile in 5:
		seed(profile * 977)
		for r in D.RES:
			Game.s["res"][r["id"]] = pow(10.0, randf_range(2.0, 48.0)) * (7.77 if profile % 2 == 0 else 1.0)
		if profile == 4:
			# The player's save from their bug report.
			Game.s["res"] = {"ore": 747e30, "iron": 35e15, "crystal": 76.6e9, "ember": 1.21e15, "frost": 2.88e24,
				"spore": 351e12, "relic": 51.4e9, "heart": 583e9, "stardust": 78.1e12, "brass": 75.7e18,
				"bloom": 794e18, "volt": 54.5e18, "fossil": 0.0, "prism": 0.0, "grav": 0.0, "aether": 0.0, "echo": 25.1e6}
			Game.s["mast"] = {"m_volt": 192}
			Game.s["biomes"] = 12
			Game.s["ws"] = {}
		Game._cache.clear()
		for p in ["forge", "workshop", "vault", "reactor", "journal", "settings", "tree"]:
			hub.show_page(p)
			await _wait(6)
			_check(hub, width, p)
			if profile == 4 and p in ["forge", "reactor"]:
				hub.scrolls[p].scroll_vertical = 1400 if p == "forge" else 0
				await _wait(3)
				await RenderingServer.frame_post_draw
				DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/shots"))
				get_viewport().get_texture().get_image().save_png("res://build/shots/layout_%s.png" % p)
	# Max on a Mastery with a mountain of resources must not stall the game.
	for r in D.RES:
		Game.s["res"][r["id"]] = 1e300
	Game.s["mast"] = {}
	hub.show_page("forge")
	await _wait(5)
	var t0 := Time.get_ticks_msec()
	var presses := 0
	for b in hub.pages["forge"].find_children("*", "Button", true, false):
		if b.text == "Max" and not b.disabled:
			b.pressed.emit()
			presses += 1
	await _wait(3)
	var ms := Time.get_ticks_msec() - t0
	var lv := 0
	for k in Game.s["mast"].keys():
		lv += int(Game.s["mast"][k])
	print("max pressed on %d masteries: %d levels in %d ms" % [presses, lv, ms])
	if ms > 3000 or lv == 0:
		fails += 1
		print("MAX TOO SLOW OR DID NOTHING")
	print("LAYOUT DONE, problems: ", fails)
	get_tree().quit(1 if fails > 0 else 0)


func _wait(n: int) -> void:
	for i in n:
		await get_tree().process_frame


## Reports the deepest visible controls that stick out past the right edge.
func _check(root: Control, width: float, page: String) -> void:
	for c in root.find_children("*", "Control", true, false):
		if not c.is_visible_in_tree():
			continue
		var r: Rect2 = c.get_global_rect()
		if r.end.x <= width + 1.0 or r.size.x <= 0.0:
			continue
		var child_sticks := false
		for k in c.get_children():
			if k is Control and k.is_visible_in_tree() and k.get_global_rect().end.x > width + 1.0:
				child_sticks = true
				break
		if child_sticks:
			continue
		fails += 1
		var txt := ""
		if "text" in c:
			txt = str(c.text).left(40)
		if c.get_combined_minimum_size().x > width - 40.0:
			_blame(c, page)
		print("[%s] %s ends at %.0f (screen %.0f), min width %.0f  '%s'  parent=%s" % [page, c.get_class(), r.end.x, width, c.get_combined_minimum_size().x, txt, c.get_parent().get_class()])


## Follows the widest child down to whatever forces the width.
func _blame(c: Control, page: String) -> void:
	var path := []
	var n: Control = c
	while true:
		var txt := ""
		if "text" in n:
			txt = str(n.text).left(50)
		path.append("%s(%.0f '%s')" % [n.get_class(), n.get_combined_minimum_size().x, txt])
		var best: Control = null
		for k in n.get_children():
			if k is Control and k.visible and (best == null or k.get_combined_minimum_size().x > best.get_combined_minimum_size().x):
				best = k
		if best == null:
			break
		n = best
	print("  BLAME [%s] " % page, " > ".join(path))
