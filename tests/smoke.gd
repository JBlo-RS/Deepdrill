extends Node
## Automated smoke test. Run with:
##   godot --headless --path . res://tests/smoke.tscn
## Plays through every menu and every layer, then quits with exit code 0 on success.

const D = preload("res://scripts/data.gd")
const Hub = preload("res://scripts/hub.gd")
const Dig = preload("res://scripts/dig.gd")

var fails := 0


func check(cond: bool, msg: String) -> void:
	if not cond:
		fails += 1
		push_error("FAIL: " + msg)
	else:
		print("ok   " + msg)


func _ready() -> void:
	await get_tree().process_frame
	Game.s = Game.fresh()
	Game._cache.clear()
	_test_data()
	await _test_hub()
	await _test_digs()
	_test_economy()
	print("SMOKE DONE, failures: %d" % fails)
	get_tree().quit(1 if fails > 0 else 0)


func _test_data() -> void:
	var ids := {}
	var spots := {}
	for n in D.TREE:
		check(not ids.has(n["id"]), "unique node id " + n["id"])
		ids[n["id"]] = true
		var key := "%d,%d" % [n["x"], n["y"]]
		check(not spots.has(key), "free grid spot for %s (%s)" % [n["id"], key])
		spots[key] = n["id"]
	for n in D.TREE:
		check(n["p"] == "" or ids.has(n["p"]), "parent exists for " + n["id"])
		for k in n["c"].keys():
			check(Game.res_info(k)["id"] == k, "cost resource %s on %s" % [k, n["id"]])
	for b in D.BIOMES:
		for r in b["rocks"]:
			check(D.ROCKS.has(r[0]), "rock type %s exists" % r[0])
		check(D.BOSSES.has(b["boss"]), "boss %s exists" % b["boss"])
	for k in D.ROCKS.keys():
		check(ResourceLoader.exists("res://art/rocks/%s_0.png" % (k if k != "plate" else "plate")) or k == "sporeling", "art for rock %s" % k)
	for k in D.BOSSES.keys():
		check(ResourceLoader.exists("res://art/bosses/%s.png" % k), "art for boss %s" % k)
	for r in D.RES:
		check(ResourceLoader.exists("res://art/ui/res_%s.png" % r["id"]), "icon for %s" % r["id"])
	for a in D.ARTIFACTS:
		check(D.RARITY.has(a["r"]), "rarity for " + a["id"])
	check(D.BIOMES.size() == D.ABYSS + 1, "abyss is the last layer")


func _test_hub() -> void:
	var h := Hub.new()
	add_child(h)
	await get_tree().process_frame
	var first: bool = int(Game.s["biomes"]) < 2
	if first:
		check(not h.nav.has("forge"), "forge tab hidden on a new game")
		check(not h.nav.has("reactor"), "reactor tab hidden on a new game")
		h.show_page("forge")
		check(h.page != "forge", "locked forge page can't be opened")
	for p in ["journal", "settings", "tree"]:
		h.show_page(p)
		await get_tree().process_frame
	var keep_b: int = Game.s["biomes"]
	Game.s["biomes"] = maxi(keep_b, 2)
	h.queue_free()
	h = Hub.new()
	add_child(h)
	await get_tree().process_frame
	check(h.nav.has("forge"), "forge tab shows once Rustveins is reached")
	h.show_page("forge")
	await get_tree().process_frame
	check(h.page == "forge", "forge page opens once unlocked")
	check(h.nav.has("vault"), "vault tab shows once Rustveins is reached")
	Game.ensure_contracts()
	check(Game.s["contracts"].size() == 3, "three contracts posted")
	for i in 6:
		Game.roll_artifact()
	check(Game.s["arts"].size() >= 1, "artifacts roll")
	Game.s["contracts"][0]["prog"] = Game.s["contracts"][0]["target"]
	check(not Game.claim_contract(0).is_empty(), "claim a finished contract")
	check(Game.reroll_contract(0), "swap a contract")
	check(not Game.reroll_contract(1), "only one swap per dig")
	var lv: int = Game.s["lvl"]
	Game.add_xp(Game.xp_need() * 3.0)
	check(int(Game.s["lvl"]) > lv, "rig levels up")
	h.show_page("vault")
	await get_tree().process_frame
	check(h.page == "vault", "vault page opens")
	# Workshop: infinite upgrades with milestone doubling.
	check(D.WORKSHOP.size() == 96, "96 workshop upgrades")
	Game.add_res("ore", 1e12)
	var d0: float = Game.stats()["dmg"]
	check(Game.buy_ws("w_ore_0") == 1, "buy a workshop level")
	check(Game.stats()["dmg"] > d0, "workshop raises damage")
	Game.s["ws"]["w_ore_0"] = 24
	var p24 := Game.ws_power(Game.ws_item("w_ore_0"))
	Game.s["ws"]["w_ore_0"] = 25
	check(Game.ws_power(Game.ws_item("w_ore_0")) > p24 * 1.9, "effect doubles at level 25")
	check(Game.buy_ws_all("ore") > 5, "max all spends a bench")
	check(Game.res("ore") < Game.ws_cost(Game.ws_item("w_ore_1")) or Game.res("ore") < Game.ws_cost(Game.ws_item("w_ore_0")), "max all leaves you short")
	h.show_page("workshop")
	await get_tree().process_frame
	check(h.page == "workshop", "workshop page opens")
	check(Game.record_depth(0, 3) == 2, "beating 3 bosses in a dig earns 2 stars")
	check(Game.record_depth(0, 2) == 0, "a worse dig earns no stars")
	check(Game.total_stars() == 2, "stars counted")
	var keep_bio: int = Game.s["biomes"]
	Game.s["biomes"] = 9
	Game.s["best"]["8"] = 1
	check(not Game.gate_ready(), "layer 10 is sealed without enough stars")
	for i in 9:
		Game.s["best"][str(i)] = 15
	check(Game.gate_ready(), "layer 10 opens with enough stars")
	Game.s["biomes"] = keep_bio
	Game.s["best"] = {}
	var stops := []
	var walk := func(n: Node, f: Callable) -> void:
		for c in n.get_children():
			if c is Control and not (c is Range) and c.mouse_filter == Control.MOUSE_FILTER_STOP:
				stops.append(c.get_class())
			f.call(c, f)
	walk.call(h.pages["vault"], walk)
	check(stops.is_empty(), "vault cards let drags scroll the page (%s)" % [stops])
	Game.s["equip"] = ["a", "b", "c", "d", "e"]
	Game.trim_equip()
	check(Game.s["equip"].size() <= Game.slots(), "extra modules are unequipped")
	Game.s["equip"] = []
	h.show_page("tree")
	Game.s["biomes"] = keep_b
	Game.add_res("ore", 1e6)
	check(Game.buy_node("core"), "buy first node")
	h.tree.sel = "rad"
	h._refresh_info()
	await get_tree().process_frame
	h.queue_free()
	await get_tree().process_frame


func _play(b: int, frames: int, kill_boss: bool) -> Dictionary:
	var d := Dig.new()
	add_child(d)
	await get_tree().process_frame
	d.start(b)
	var result := {}
	d.finished.connect(func(r): result = r)
	for i in frames:
		# Steer the drill toward the nearest rock, like a player would.
		var best = null
		var bd := 1e9
		for o in d.rocks:
			var dd: float = o["p"].distance_to(d.P)
			if dd < bd:
				bd = dd
				best = o
		if best != null:
			d.P = d.P.move_toward(best["p"], 30.0)
		if i == 30 and kill_boss:
			d.progress = d.goal
		# Keep hitting: armoured bosses only open now and then, and some revive once.
		if i >= 60 and i % 15 == 0 and not d.boss.is_empty() and kill_boss:
			for r in d.rocks.duplicate():
				if r["plate"]:
					d.damage(r, 1e300, "zap")
			d.damage(d.boss, 1e300, "ability")
		if i % 40 == 0:
			for k in ["seismic", "overdrive", "ion"]:
				d.cds[k] = 0.0
				d._use_ability(k)
		d._process(1.0 / 30.0)
		if d.over:
			break
	if not d.over:
		d._end_early()
	check(d.over, "dig in %s ended" % D.BIOMES[b]["name"])
	var out := {"broke": d.broke, "bosses": d.bosses_killed, "loot": d.loot}
	d.queue_free()
	await get_tree().process_frame
	return out


func _test_digs() -> void:
	var r := await _play(0, 900, false)
	check(r["broke"] > 0, "rocks broke in first dig (%d)" % r["broke"])
	# Max out everything so every mechanic is active, then visit each layer.
	for res in D.RES:
		Game.add_res(res["id"], 1e30)
	for i in 3:
		for n in D.TREE:
			Game.s["biomes"] = D.BIOMES.size()
			while Game.buy_node(n["id"]):
				pass
	for m in D.MODULES:
		Game.buy_module(m["id"])
	for b in D.BIOMES.size():
		var res := await _play(b, 240, true)
		check(res["bosses"] >= 1, "boss defeated in %s" % D.BIOMES[b]["name"])
	check(int(Game.s["abyss"]) >= 1, "abyss depth recorded")


func _test_economy() -> void:
	var before := Game.res("echo")
	var gain := Game.echo_gain()
	check(gain >= 1.0, "echo gain available (%s)" % gain)
	Game.reforge()
	check(Game.res("echo") >= before + gain, "reforge grants echoes")
	check(Game.lvl("core") == 0, "reforge resets tree")
	check(Game.buy_reso("r_dmg"), "buy resonance")
	Game.add_res("ore", 1e9)
	check(Game.buy_mastery("m_ore"), "buy mastery")
	Game.s["up"]["refinery"] = 1
	Game._cache.clear()
	Game.add_res("ore", 1e6)
	check(Game.refine(D.RECIPES[0], 1.0) > 0.0, "refinery converts ore to iron")
	Game.save_game()
	Game.load_game()
	check(Game.rlvl("r_dmg") == 1, "save and load keeps resonance")
	Game.wipe()
