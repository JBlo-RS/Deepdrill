extends Node
## Renders screenshots of key screens into build/shots/ for review.
##   godot --path . res://tests/shots.tscn --resolution 540x960

const D = preload("res://scripts/data.gd")
const Main = preload("res://scripts/main.gd")

var main: Control


func snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/shots"))
	img.save_png("res://build/shots/%s.png" % name)
	print("shot ", name)


func wait(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _ready() -> void:
	Game.s = Game.fresh()
	Game._cache.clear()
	main = Main.new()
	get_tree().root.add_child.call_deferred(main)
	await wait(20)
	await snap("01_title")
	main._show_hub()
	await wait(30)
	await snap("02_intro")
	while main.dialogue != null and is_instance_valid(main.dialogue):
		main.dialogue.lines = []
		main.dialogue.queue_free()
		main.dialogue = null
		main.story_queue.clear()
	await wait(10)
	await snap("03_hub_tree")
	# A mid-game save: some layers open, resources, upgrades.
	Game.s["biomes"] = 4
	for r in ["ore", "iron", "crystal", "ember"]:
		Game.add_res(r, 5e4)
	for n in ["core", "rad", "tung", "spin", "crit", "seismic", "val", "prospect", "refinery", "bat", "cells", "spawn", "supply", "drone", "arc", "charge"]:
		for i in 3:
			Game.buy_node(n)
	Game.buy_module("serrated")
	Game.s["sel"] = 2
	main._show_hub()
	await wait(20)
	main.hub.tree.sel = "lattice"
	main.hub._refresh_info()
	await wait(10)
	await snap("04_hub_mid")
	main.hub.show_page("forge")
	await wait(10)
	await snap("05_forge")
	main.hub.show_page("journal")
	await wait(10)
	await snap("06_journal")
	Game.s["lvl"] = 14
	Game.s["xp"] = 60.0
	Game.ensure_contracts()
	Game.s["contracts"][1]["prog"] = Game.s["contracts"][1]["target"]
	for i in 14:
		Game.roll_artifact()
	main._show_hub()
	await wait(10)
	main.hub.show_page("vault")
	await wait(10)
	await snap("06b_vault")
	for w in D.WORKSHOP:
		if w["res"] in ["ember", "crystal"]:
			Game.s["ws"][w["id"]] = randi_range(0, 60)
	Game.s["best"] = {"0": 6, "1": 3, "2": 1, "3": 10}
	Game._cache.clear()
	main.hub.show_page("workshop")
	await wait(10)
	await snap("06c_workshop")
	Game.s["biomes"] = D.BIOMES.size()
	for b in [0, 2, 3, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16]:
		main._start_dig(b)
		var d = main.dig
		for i in 200:
			var best = null
			var bd := 1e9
			for o in d.rocks:
				var dd: float = o["p"].distance_to(d.P)
				if dd < bd:
					bd = dd
					best = o
			if best != null:
				d.P = d.P.move_toward(best["p"], 12.0)
			if i == 60 and b >= 8:
				d.rocks.append(d.make_rock("jackpot", Vector2(270, 600), false))
			if i == 150 and b == 9:
				for k in D.POWERS.keys():
					d.active[k] = 8.0
				d.od = 5.0
			if i == 120 and b >= 2:
				d.progress = d.goal
			await get_tree().process_frame
		await snap("07_dig_%d" % b)
	# Worst case for the results screen: a huge haul and a pile of artifacts.
	for r in D.RES:
		main.dig.loot[r["id"]] = 1e20
	for i in 40:
		main.dig.arts_found.append(Game.roll_artifact())
	main.dig.jackpots = 74
	main.dig.levels = 3
	d_end()
	await get_tree().create_timer(1.6).timeout
	await snap("08_results")
	for s in main.dig.find_children("*", "ScrollContainer", true, false):
		s.scroll_vertical = 100000
	await wait(5)
	await snap("09_results_bottom")
	get_tree().quit()


func d_end() -> void:
	main.dig._end_early()
