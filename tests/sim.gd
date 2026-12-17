extends Node
## Balance simulator. A bot plays the real dig code at high speed, shops between
## digs, and logs how long (in player time) each milestone takes. Run with:
##   godot --headless --path . res://tests/sim.tscn -- hours=12
## It wipes the desktop save, so never run it on a machine with a save you want.

const D = preload("res://scripts/data.gd")
const Dig = preload("res://scripts/dig.gd")

const DT := 1.0 / 30.0
const HUB_SECS := 25.0 # menu time a player spends between digs
const AIM_SPEED := 1800.0 # how fast the bot's finger moves, px/s

var clock := 0.0
var runs := 0
var marks := []
var all_maxed_at := -1.0
var reforge_at := 0.0
var progress_at := 0.0
var won := {}
var opts := {"hours": 12.0, "reforge": 1.0, "refine": 1.0}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		if kv.size() == 2:
			opts[kv[0]] = float(kv[1])
	await get_tree().process_frame
	seed(1234)
	Game.s = Game.fresh()
	Game._cache.clear()
	var last_b := 1
	var limit: float = opts["hours"] * 3600.0
	while clock < limit:
		_shop()
		var b := _pick_biome()
		var r := _play(b)
		if opts.get("verbose", 0.0) > 0.0 and runs < int(opts["verbose"]):
			var st := Game.stats()
			print("  run %d b%d t=%.0fs depth=%d bosses=%d dmg=%s spd=%.1f bat=%.0f res=%s echo=%d" % [runs, b, r["time"], r["depth"], r["bosses"], _f(st["dmg"]), st["speed"], st["bat"], _f(st["res"]), Game.echo_gain()])
			var rs := ""
			for k in ["ore", "iron", "crystal", "ember", "frost", "spore"]:
				rs += "%s=%s " % [k, _f(Game.res(k))]
			print("     " + rs)
		runs += 1
		clock += float(r["time"]) + HUB_SECS
		if int(Game.s["biomes"]) != last_b:
			last_b = int(Game.s["biomes"])
			progress_at = clock (%s)" % [last_b, D.BIOMES[last_b - 1]["name"]])
		if int(Game.s["biomes"]) >= D.BIOMES.size() and int(Game.s["abyss"]) > 0 and runs % 10 == 0:
			pass
		if all_maxed_at < 0.0 and _tree_maxed():
			all_maxed_at = clock
			_mark("every tree node maxed")
		if opts["reforge"] > 0.0 and _want_reforge():
			var g := Game.reforge()
			reforge_at = clock
			_mark("reforge for %d echoes, echo stat %s (total reforges %d)" % [g, Game.s["stats"]["reforges"]])
			_shop_reactor()
		if runs % 10 == 0:
			_status(r)
	_status({})
	print("SIM DONE")
	for m in marks:
		print(m)
	get_tree().quit(0)


func _mark(t: String) -> void:
	var line := "%6.2fh  run %4d  %s  [echo score %s, gain %d]" % [clock / 3600.0, runs, t, _f(Game.echo_score()), Game.echo_gain()]
	marks.append(line)
	print(line)


func _status(r: Dictionary) -> void:
	var st := Game.stats()
	var maxed := 0
	var total := 0
	for n in D.TREE:
		total += 1
		if Game.lvl(n["id"]) >= int(n["m"]):
			maxed += 1
	print("%6.2fh run %4d  layer %d  abyss %d  dmg %s  bat %.0fs  nodes maxed %d/%d  last dig %.0fs depth %d" % [
		clock / 3600.0, runs, Game.s["biomes"], Game.s["abyss"], _f(st["dmg"]), st["bat"], maxed, total,
		float(r.get("time", 0.0)), int(r.get("depth", 0))])


func _f(v: float) -> String:
	if v < 1000.0:
		return "%.0f" % v
	var e := floori(log(v) / log(10.0))
	return "%.2fe%d" % [v / pow(10.0, e), e]


## Deepest layer whose rocks the rig can still crack quickly, as a player would choose.
func _pick_biome() -> int:
	var st := Game.stats()
	var dps := float(st["dmg"]) * float(st["speed"])
	var best := 0
	for i in int(Game.s["biomes"]):
		if float(D.BIOMES[i]["hp"]) * 5.0 <= dps * 1.5 or won.get(i, false) or (i == int(Game.s["biomes"]) - 1 and runs % 6 == 0):
			best = i
	return best


func _tree_maxed() -> bool:
	for n in D.TREE:
		if Game.lvl(n["id"]) < int(n["m"]):
			return false
	return true


func _want_reforge() -> bool:
	# A player reforges when the reactor is open, progress has stalled and the gain is decent.
	if not Game.reactor_open():
		return false
	if clock - maxf(reforge_at, progress_at) < 2700.0:
		return false
	var g := Game.echo_gain()
	return g >= maxf(3.0, float(Game.s["stats"]["echoes"]) * 0.5)


# ---------------- shopping ----------------

func _shop() -> void:
	if opts["refine"] > 0.0:
		_refine()
	for i in 600:
		var best := {}
		var best_v := INF
		for n in D.TREE:
			if Game.node_visible(n) and Game.lvl(n["id"]) < int(n["m"]):
				var c := Game.node_cost(n)
				if Game.can_pay(c):
					var v := _rel(c)
					if v < best_v:
						best_v = v
						best = {"k": "node", "id": n["id"]}
		if Game.forge_open():
			for m in D.MODULES:
				if Game.unlocked(int(m["b"])):
					var c := Game.mod_cost(m)
					if Game.can_pay(c):
						var v := _rel(c) * 1.5
						if v < best_v:
							best_v = v
							best = {"k": "mod", "id": m["id"]}
		for m in D.MASTERY:
			if Game.unlocked(int(m["b"])):
				var c := Game.mast_cost(m)
				if Game.can_pay(c):
					var v := _rel(c) * 2.0
					if v < best_v:
						best_v = v
						best = {"k": "mast", "id": m["id"]}
		if best.is_empty():
			break
		match best["k"]:
			"node": Game.buy_node(best["id"])
			"mod": Game.buy_module(best["id"])
			"mast": Game.buy_mastery(best["id"])
	_shop_reactor()


func _shop_reactor() -> void:
	for i in 200:
		var bought := false
		var order := D.RESONANCE.duplicate()
		order.sort_custom(func(a, b): return Game.reso_cost(a) < Game.reso_cost(b))
		for r in order:
			if Game.buy_reso(r["id"]):
				bought = true
				break
		if not bought:
			break


## Cost as a share of what the player holds: cheap things first.
func _rel(c: Dictionary) -> float:
	var v := 0.0
	for k in c.keys():
		v = maxf(v, float(c[k]) / maxf(1.0, Game.res(k)))
	return v


## Refine a quarter of each older resource into the next one, as a player topping up would.
func _refine() -> void:
	if not Game.has_flag("refinery"):
		return
	for r in D.RECIPES:
		if Game.unlocked(int(r["b"])) and int(r["b"]) < int(Game.s["biomes"]) - 1:
			Game.refine(r, 0.25)


# ---------------- playing ----------------

func _play(b: int) -> Dictionary:
	var dig := Dig.new()
	var result := {}
	dig.finished.connect(func(r): result = r)
	add_child(dig)
	dig.set_process(false)
	dig.start(b)
	var res_before := {}
	while not dig.over:
		_aim(dig)
		_abilities(dig)
		dig._step(DT)
		dig.pulse = 0.0
		dig.chips.clear()
		dig.sparks.clear()
		dig.texts.clear()
		dig.zaps.clear()
		dig.rings.clear()
		if dig.elapsed > 1500.0:
			dig._end("Sim cap")
	var r := {"time": dig.elapsed, "depth": dig.loop, "bosses": dig.bosses_killed}
	remove_child(dig)
	dig.free()
	return r


func _abilities(dig) -> void:
	var busy: bool = not dig.boss.is_empty() or dig.rocks.size() > 8
	if not busy:
		return
	for id in dig.cds.keys():
		if dig.cds[id] <= 0.0:
			dig._use_ability(id)


func _aim(dig) -> void:
	var tgt: Vector2 = dig.P
	var rocks: Array = dig.rocks
	if not dig.boss.is_empty():
		var o: Dictionary = dig.boss
		var plate := _nearest(dig, func(r): return r["plate"])
		var spl := _nearest(dig, func(r): return r["t"] == "sporeling")
		if o["heat"] >= 0.0 and o["heat"] > 0.4:
			tgt = o["p"] + (dig.P - o["p"]).normalized() * (o["r"] + 230.0)
		elif not plate.is_empty():
			tgt = plate["p"]
		elif o["kind"] == "queen" and not spl.is_empty():
			tgt = spl["p"]
		elif o["kind"] == "sentinel":
			tgt = o["p"] + Vector2.from_angle(o["shield_a"] + PI) * o["r"] * 0.7
		else:
			tgt = o["p"]
		if dig.bat < 4.0:
			var cell := _nearest(dig, func(r): return r["cell"])
			if not cell.is_empty():
				tgt = cell["p"]
	else:
		var pick := _nearest(dig, func(r): return r["cell"] or r["power"] != "")
		if pick.is_empty() or pick["p"].distance_to(dig.P) > 380.0:
			pick = _densest(dig)
		if not pick.is_empty():
			tgt = pick["p"]
	var d: Vector2 = tgt - dig.P
	var step := AIM_SPEED * DT
	dig.P = dig._clampp(dig.P + (d if d.length() <= step else d.normalized() * step))


func _nearest(dig, f: Callable) -> Dictionary:
	var best := {}
	var bd := INF
	for r in dig.rocks:
		if not r["dead"] and f.call(r):
			var dd: float = r["p"].distance_squared_to(dig.P)
			if dd < bd:
				bd = dd
				best = r
	return best


## The rock with the most neighbours within drill reach, nearer ones preferred.
func _densest(dig) -> Dictionary:
	var best := {}
	var bs := -INF
	var reach: float = dig.drill_rad() + 50.0
	for r in dig.rocks:
		if r["dead"] or r["boss"]:
			continue
		var n := 0.0
		for q in dig.rocks:
			if not q["dead"] and q["p"].distance_to(r["p"]) < reach:
				n += 1.0
		var s: float = n - r["p"].distance_to(dig.P) / 400.0
		if s > bs:
			bs = s
			best = r
	return best
