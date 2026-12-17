extends Node
## Save data, economy and stat calculation. Autoloaded as "Game".

const D = preload("res://scripts/data.gd")
const U = preload("res://scripts/util.gd")
const SAVE_PATH := "user://save.json"
const VERSION := 2
const BASE := {
	"dmg": 1.0, "rad": 50.0, "speed": 4.0, "bat": 12.0, "drain": 0.02, "res": 1.0, "spawn": 2.4, "cap": 14.0,
	"crit": 0.0, "critm": 3.0, "chain": 0.0, "chain_n": 1.0, "cell": 0.0, "cellsec": 2.0, "cellmax": 5.0,
	"drones": 0.0, "drone_dmg": 50.0, "burn": 0.0, "burn_t": 2.0, "pierce": 0.0, "luck": 0.0, "big": 0.0,
	"power": 0.0, "pdur": 1.0, "pull": 0.0, "combo": 0.0, "boss": 1.0, "slots": 2.0, "offline": 0.0,
	"offline_x": 1.0, "bounty": 1.0, "seismic": 1.0, "od_t": 5.0, "ion_n": 8.0, "stasis": 0.0, "refine": 1.0,
	"jack": 0.6, "art": 0.0, "xp": 1.0,
}

signal changed
signal toast(text: String, col: Color)
signal feat_done(feat: Dictionary)
signal level_up(level: int)

var s: Dictionary = {}
var _cache: Dictionary = {}
var _save_t := 0.0
var offline_report: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_game()


func _process(delta: float) -> void:
	s["stats"]["time"] = float(s["stats"]["time"]) + delta
	_save_t += delta
	if _save_t > 15.0:
		save_game()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_GO_BACK_REQUEST:
		save_game()


# ---------------- save / load ----------------

func fresh() -> Dictionary:
	var res := {}
	for r in D.RES:
		res[r["id"]] = 0.0
	return {
		"v": VERSION, "res": res, "life": res.duplicate(), "cycle": res.duplicate(),
		"up": {}, "mast": {}, "mods": {}, "equip": [], "reso": {}, "feats": [],
		"biomes": 1, "bosses": {}, "story": [], "abyss": 0, "sel": 0,
		"arts": {}, "xp": 0.0, "lvl": 0, "contracts": [], "pending": [], "ws": {}, "best": {},
		"stats": {"rocks": 0, "bosses": 0, "runs": 0, "combo": 0, "powers": 0, "cells": 0, "reforges": 0,
			"longest": 0.0, "best_rate": 0.0, "time": 0.0, "echoes": 0.0, "jackpots": 0, "contracts": 0},
		"set": {"sfx": true, "music": true, "vib": true, "lift": false, "nums": true, "shake": true},
		"last": Time.get_unix_time_from_system(),
	}


func _read_save(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var data = JSON.parse_string(f.get_as_text())
	return data if data is Dictionary else null


func load_game() -> void:
	s = fresh()
	var data = _read_save(SAVE_PATH)
	if data == null:
		data = _read_save(SAVE_PATH + ".bak")
	if data is Dictionary:
		for k in data.keys():
			if s.has(k) and s[k] is Dictionary and data[k] is Dictionary:
				for k2 in data[k].keys():
					s[k][k2] = data[k][k2]
			elif s.has(k) and s[k] is Array and not data[k] is Array:
				continue
			else:
				s[k] = data[k]
	_migrate()
	_cache.clear()
	_apply_offline()


## Old saves: version 1 had the Abyss right below the Heart. Act II now sits between
## them, so a player who had reached the Abyss lands in Act II and hears why.
## Reforging takes away the rack upgrades, so drop modules that no longer have a slot.
func trim_equip() -> void:
	_cache.clear()
	var n := slots()
	while s["equip"].size() > n:
		s["equip"].pop_back()
	_cache.clear()


func _migrate() -> void:
	trim_equip.call_deferred()
	if int(s.get("v", 1)) < 2:
		if int(s["biomes"]) >= 9 and seen("ending") and not seen("act2"):
			s["pending"].append("act2")
		s["v"] = VERSION
	s["biomes"] = clampi(int(s["biomes"]), 1, D.BIOMES.size())
	s["sel"] = clampi(int(s["sel"]), 0, int(s["biomes"]) - 1)


## Writes to a temp file first, then swaps it in, keeping the last good save
## as a backup. A crash mid-write can no longer wipe progress.
func save_game() -> void:
	_save_t = 0.0
	s["last"] = Time.get_unix_time_from_system()
	var tmp := SAVE_PATH + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(s))
	f.close()
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH + ".bak")
		DirAccess.rename_absolute(SAVE_PATH, SAVE_PATH + ".bak")
	DirAccess.rename_absolute(tmp, SAVE_PATH)


## Called when the app comes back from the background.
func on_resume() -> void:
	_apply_offline()


func wipe() -> void:
	var keep_set = s["set"].duplicate()
	s = fresh()
	s["set"] = keep_set
	_cache.clear()
	save_game()
	changed.emit()


func setting(k: String) -> bool:
	return bool(s["set"].get(k, true))


func set_setting(k: String, v: bool) -> void:
	s["set"][k] = v
	save_game()


# ---------------- resources ----------------

func res(id: String) -> float:
	return float(s["res"].get(id, 0.0))


func add_res(id: String, amt: float) -> void:
	if amt <= 0.0:
		return
	s["res"][id] = res(id) + amt
	s["life"][id] = float(s["life"].get(id, 0.0)) + amt
	s["cycle"][id] = float(s["cycle"].get(id, 0.0)) + amt


func can_pay(cost: Dictionary) -> bool:
	for k in cost.keys():
		if res(k) + 0.0001 < float(cost[k]):
			return false
	return true


func pay(cost: Dictionary) -> void:
	for k in cost.keys():
		s["res"][k] = max(0.0, res(k) - float(cost[k]))


func res_info(id: String) -> Dictionary:
	for r in D.RES:
		if r["id"] == id:
			return r
	return D.RES[0]


func res_col(id: String) -> Color:
	return Color(res_info(id)["col"])


func res_seen(id: String) -> bool:
	if id == "ore":
		return true
	if id == "echo":
		return float(s["life"].get("echo", 0.0)) > 0.0 or reactor_open()
	if id == "heart":
		return float(s["life"].get("heart", 0.0)) > 0.0
	for i in D.BIOMES.size():
		if D.BIOMES[i]["res"] == id:
			return unlocked(i) or float(s["life"].get(id, 0.0)) > 0.0
	return false


# ---------------- progression ----------------

func unlocked(biome: int) -> bool:
	return biome < int(s["biomes"])


## The Forge appears once Rustveins (layer 2) is reached: that's when the first module unlocks.
func workshop_open() -> bool:
	return forge_open()


# ---------------- workshop ----------------

## Stats whose Workshop effect doubles at every milestone. The rest (battery,
## durations, crit size) grow in a straight line so they can't run away.
const WS_DOUBLES := ["dmg", "res", "boss", "bounty", "drone_dmg", "seismic", "burn", "xp", "offline_x", "refine"]


func ws_lvl(id: String) -> int:
	return int(s["ws"].get(id, 0))


func ws_item(id: String) -> Dictionary:
	for w in D.WORKSHOP:
		if w["id"] == id:
			return w
	return {}


## Levels times the milestone doubling (x2 at 25, x4 at 50, ...), if it applies.
func ws_power(w: Dictionary) -> float:
	var l := ws_lvl(w["id"])
	if l <= 0:
		return 0.0
	if w["fx"][0][0] in WS_DOUBLES:
		return l * pow(2.0, floorf(l / float(D.WS_MILESTONE)))
	return float(l)


func ws_cost(w: Dictionary, l: int = -1) -> float:
	if l < 0:
		l = ws_lvl(w["id"])
	return ceilf(float(w["base"]) * pow(float(w["g"]), l))


## Buys one level, or as many as you can afford with max_out. Returns levels bought.
func buy_ws(id: String, max_out: bool = false) -> int:
	var w := ws_item(id)
	if w.is_empty():
		return 0
	var r: String = w["res"]
	var n := 0
	while n < (2000 if max_out else 1):
		var c := ws_cost(w)
		if res(r) < c:
			break
		s["res"][r] = res(r) - c
		s["ws"][id] = ws_lvl(id) + 1
		n += 1
	if n > 0:
		_cache.clear()
		check_feats()
		changed.emit()
	return n


## Spends a resource on its Workshop bench, always buying the cheapest next
## level, until nothing is affordable. Returns levels bought.
func buy_ws_all(r: String) -> int:
	var bench := D.WORKSHOP.filter(func(w): return w["res"] == r)
	var n := 0
	while n < 20000:
		var best := {}
		var bc := INF
		for w in bench:
			var c := ws_cost(w)
			if c < bc:
				bc = c
				best = w
		if best.is_empty() or res(r) < bc:
			break
		s["res"][r] = res(r) - bc
		s["ws"][best["id"]] = ws_lvl(best["id"]) + 1
		n += 1
	if n > 0:
		_cache.clear()
		check_feats()
		changed.emit()
	return n


# ---------------- depth records ----------------

func best_depth(b: int) -> int:
	return int(s["best"].get(str(b), 0))


func stars(b: int) -> int:
	var n := 0
	for t in D.DEPTH_STARS:
		if best_depth(b) >= t:
			n += 1
	return n


func total_stars() -> int:
	var n := 0
	for b in D.BIOMES.size():
		n += stars(b)
	return n


## Records bosses beaten in one dig. Returns how many new stars that earned.
func record_depth(b: int, bosses: int) -> int:
	var before := stars(b)
	if bosses > best_depth(b):
		s["best"][str(b)] = bosses
		_cache.clear()
	return stars(b) - before


func forge_open() -> bool:
	return int(s["biomes"]) >= 2 or int(s["stats"]["reforges"]) > 0


## The Vault (artifacts, contracts, rig level) opens with the first boss kill.
func vault_open() -> bool:
	return int(s["biomes"]) >= 2 or s["arts"].size() > 0


func reactor_open() -> bool:
	return int(s["biomes"]) >= 5 or int(s["stats"]["reforges"]) > 0


func lvl(id: String) -> int:
	return int(s["up"].get(id, 0))


func mlvl(id: String) -> int:
	return int(s["mast"].get(id, 0))


func rlvl(id: String) -> int:
	return int(s["reso"].get(id, 0))


func modlvl(id: String) -> int:
	return int(s["mods"].get(id, 0))


func node(id: String) -> Dictionary:
	for n in D.TREE:
		if n["id"] == id:
			return n
	return {}


func node_visible(n: Dictionary) -> bool:
	if n.has("b") and not unlocked(int(n["b"])):
		return false
	return n["p"] == "" or lvl(n["p"]) > 0


func node_cost(n: Dictionary) -> Dictionary:
	var l := lvl(n["id"])
	var out := {}
	for k in n["c"].keys():
		out[k] = ceil(float(n["c"][k]) * pow(float(n["g"]), l))
	return out


func buy_node(id: String) -> bool:
	var n := node(id)
	if n.is_empty() or lvl(id) >= int(n["m"]) or not node_visible(n):
		return false
	var c := node_cost(n)
	if not can_pay(c):
		return false
	pay(c)
	s["up"][id] = lvl(id) + 1
	_cache.clear()
	changed.emit()
	return true


func mast_cost(m: Dictionary) -> Dictionary:
	return {m["res"]: ceil(float(m["base"]) * pow(float(m["g"]), mlvl(m["id"])))}


func buy_mastery(id: String) -> bool:
	for m in D.MASTERY:
		if m["id"] == id:
			var c := mast_cost(m)
			if not can_pay(c):
				return false
			pay(c)
			s["mast"][id] = mlvl(id) + 1
			_cache.clear()
			changed.emit()
			return true
	return false


func module(id: String) -> Dictionary:
	for m in D.MODULES:
		if m["id"] == id:
			return m
	return {}


func mod_cost(m: Dictionary) -> Dictionary:
	var l := modlvl(m["id"])
	if l == 0:
		return m["craft"]
	var out := {}
	for k in m["up"].keys():
		out[k] = ceil(float(m["up"][k]) * pow(float(m["g"]), l - 1))
	return out


func buy_module(id: String) -> bool:
	var m := module(id)
	if m.is_empty():
		return false
	var c := mod_cost(m)
	if not can_pay(c):
		return false
	pay(c)
	var first := modlvl(id) == 0
	s["mods"][id] = modlvl(id) + 1
	if first and s["equip"].size() < slots():
		s["equip"].append(id)
	_cache.clear()
	changed.emit()
	return true


func slots() -> int:
	return int(stats()["slots"])


func toggle_equip(id: String) -> void:
	if modlvl(id) == 0:
		return
	if id in s["equip"]:
		s["equip"].erase(id)
	elif s["equip"].size() < slots():
		s["equip"].append(id)
	else:
		toast.emit("All module slots are full. Unequip one first.", Color("ff6b4a"))
		return
	_cache.clear()
	changed.emit()


func reso_cost(r: Dictionary) -> float:
	return ceil(float(r["base"]) * pow(float(r["g"]), rlvl(r["id"])))


func buy_reso(id: String) -> bool:
	for r in D.RESONANCE:
		if r["id"] == id:
			if int(r["m"]) > 0 and rlvl(id) >= int(r["m"]):
				return false
			var c := reso_cost(r)
			if res("echo") < c:
				return false
			s["res"]["echo"] = res("echo") - c
			s["reso"][id] = rlvl(id) + 1
			_cache.clear()
			changed.emit()
			return true
	return false


# ---------------- refinery ----------------

func refine_rate(r: Dictionary) -> float:
	return max(2.0, float(r["rate"]) * float(stats()["refine"]))


func refine(r: Dictionary, frac: float) -> float:
	var rate := refine_rate(r)
	var have := res(r["from"])
	var out := floorf(have * frac / rate)
	if out < 1.0:
		return 0.0
	s["res"][r["from"]] = have - out * rate
	s["res"][r["to"]] = res(r["to"]) + out
	changed.emit()
	return out


# ---------------- prestige ----------------

func echo_score() -> float:
	var score := 0.0
	for r in D.RES:
		score += float(s["cycle"].get(r["id"], 0.0)) * float(r["w"])
	return score


func echo_gain() -> float:
	var base := floorf(pow(echo_score() / 200000.0, 0.3))
	return floorf(base * (1.0 + 0.2 * rlvl("r_echo")))


func reforge() -> float:
	var gain := echo_gain()
	if gain < 1.0:
		return 0.0
	var keep := 0.05 * rlvl("r_keep")
	for r in D.RES:
		var id: String = r["id"]
		if id == "echo" or id == "heart":
			continue
		s["res"][id] = res(id) * keep
		s["cycle"][id] = 0.0
	s["cycle"]["heart"] = 0.0
	s["up"] = {}
	s["mast"] = {}
	var start := rlvl("r_start")
	if start > 0:
		s["res"]["ore"] = res("ore") + 500.0 * pow(10.0, start)
		s["res"]["iron"] = res("iron") + 20.0 * pow(6.0, start)
		s["res"]["crystal"] = res("crystal") + 10.0 * pow(4.0, start - 1)
	add_res("echo", gain)
	_cache.clear()
	trim_equip()
	s["stats"]["reforges"] = int(s["stats"]["reforges"]) + 1
	s["stats"]["echoes"] = float(s["stats"]["echoes"]) + gain
	_cache.clear()
	check_feats()
	save_game()
	changed.emit()
	return gain


# ---------------- stats ----------------

func stats() -> Dictionary:
	if not _cache.is_empty():
		return _cache
	var flat := {}
	var pct := {}
	var mul := {}
	var add_fx := func(fx: Array, l: int) -> void:
		if l <= 0:
			return
		for e in fx:
			var k: String = e[0]
			var v := float(e[2])
			match e[1]:
				"+", "=":
					flat[k] = float(flat.get(k, 0.0)) + (v if e[1] == "=" else v * l)
				"%":
					pct[k] = float(pct.get(k, 0.0)) + v * l
				"x":
					mul[k] = float(mul.get(k, 1.0)) * pow(v, l)
	for n in D.TREE:
		add_fx.call(n["fx"], lvl(n["id"]))
	for m in D.MASTERY:
		add_fx.call(m["fx"], mlvl(m["id"]))
	for id in s["equip"]:
		var md := module(id)
		if not md.is_empty():
			add_fx.call(md["fx"], modlvl(id))
	for r in D.RESONANCE:
		add_fx.call(r["fx"], rlvl(r["id"]))
	for a in D.ARTIFACTS:
		add_fx.call(a["fx"], art_stars(a["id"]))
	for w in D.WORKSHOP:
		add_fx.call(w["fx"], ws_power(w))
	var st := total_stars()
	pct["dmg"] = float(pct.get("dmg", 0.0)) + D.STAR_DMG * st
	pct["res"] = float(pct.get("res", 0.0)) + D.STAR_RES * st
	var nf := feats_done()
	var lv := int(s["lvl"])
	pct["res"] = float(pct.get("res", 0.0)) + 3.0 * nf + D.LVL_RES * lv
	pct["dmg"] = float(pct.get("dmg", 0.0)) + 2.0 * nf + D.LVL_DMG * lv
	var out := {}
	var keys := BASE.keys()
	for k in flat.keys():
		if not k in keys:
			keys.append(k)
	for k in keys:
		var b := float(BASE.get(k, 0.0))
		out[k] = (b + float(flat.get(k, 0.0))) * (1.0 + float(pct.get(k, 0.0)) / 100.0) * float(mul.get(k, 1.0))
	out["crit"] = min(float(out["crit"]), 100.0)
	_cache = out
	return out


func has_flag(k: String) -> bool:
	return float(stats().get(k, 0.0)) > 0.0


# ---------------- feats ----------------

func feats_done() -> int:
	return s["feats"].size()


func feat_value(k: String) -> float:
	if k.begins_with("life_"):
		return float(s["life"].get(k.substr(5), 0.0))
	if k == "biomes":
		return float(s["biomes"])
	if k == "abyss":
		return float(s["abyss"])
	if k == "arts":
		return float(s["arts"].size())
	if k == "art_max":
		var m := 0
		for id in s["arts"].keys():
			m = maxi(m, int(s["arts"][id]))
		return float(m)
	if k == "level":
		return float(s["lvl"])
	if k == "stars":
		return float(total_stars())
	if k == "ws":
		var n := 0
		for id in s["ws"].keys():
			n += int(s["ws"][id])
		return float(n)
	return float(s["stats"].get(k, 0.0))


func check_feats() -> void:
	for f in D.FEATS:
		if f["id"] in s["feats"]:
			continue
		if feat_value(f["k"]) >= float(f["v"]):
			s["feats"].append(f["id"])
			_cache.clear()
			feat_done.emit(f)


# ---------------- story ----------------

func seen(key: String) -> bool:
	return key in s["story"]


func mark_seen(key: String) -> void:
	if not seen(key):
		s["story"].append(key)
		save_game()


# ---------------- runs ----------------

func record_run(r: Dictionary) -> void:
	var st: Dictionary = s["stats"]
	st["runs"] = int(st["runs"]) + 1
	st["rocks"] = int(st["rocks"]) + int(r.get("rocks", 0))
	st["bosses"] = int(st["bosses"]) + int(r.get("bosses", 0))
	st["powers"] = int(st["powers"]) + int(r.get("powers", 0))
	st["cells"] = int(st["cells"]) + int(r.get("cells", 0))
	st["combo"] = max(int(st["combo"]), int(r.get("combo", 0)))
	st["longest"] = max(float(st["longest"]), float(r.get("time", 0.0)))
	st["jackpots"] = int(st.get("jackpots", 0)) + int(r.get("jackpots", 0))
	_progress_contracts(r)
	# Auto-miner remembers your best ore-equivalent earning rate per second.
	var t := maxf(10.0, float(r.get("time", 1.0)))
	var score := 0.0
	var loot: Dictionary = r.get("loot", {})
	for k in loot.keys():
		score += float(loot[k]) * float(res_info(k)["w"])
	st["best_rate"] = max(float(st["best_rate"]), score / t)
	s["last_loot"] = loot
	s["rerolled"] = false
	ensure_contracts()
	check_feats()
	_cache.clear()
	save_game()
	changed.emit()


func star_gate(k: int) -> int:
	return int(D.STAR_GATE.get(k, 0))


## The next layer opens once the deepest layer's boss is beaten and you have
## enough depth stars for it.
func gate_ready() -> bool:
	var k := int(s["biomes"])
	return k < D.BIOMES.size() and best_depth(k - 1) >= 1 and total_stars() >= star_gate(k)


func unlock_next_biome(b: int) -> bool:
	if b + 1 >= int(s["biomes"]) and b + 1 < D.BIOMES.size():
		s["biomes"] = b + 2
		s["sel"] = b + 1
		_cache.clear()
		check_feats()
		return true
	return false


# ---------------- offline ----------------

func _apply_offline() -> void:
	offline_report = {}
	var lvl_off := float(stats()["offline"])
	if lvl_off <= 0.0:
		return
	var now := Time.get_unix_time_from_system()
	var away := now - float(s.get("last", now))
	if away < 120.0:
		return
	var cap_h := 8.0 + 4.0 * rlvl("r_off")
	away = min(away, cap_h * 3600.0)
	var rate := float(s["stats"]["best_rate"]) * 0.01 * lvl_off * float(stats()["offline_x"])
	if rate <= 0.0:
		return
	# Spread the earned value over the resources of the last dig, by share.
	var loot: Dictionary = s.get("last_loot", {"ore": 1.0})
	var total_w := 0.0
	for k in loot.keys():
		total_w += float(loot[k]) * float(res_info(k)["w"])
	if total_w <= 0.0:
		return
	for k in loot.keys():
		var share := float(loot[k]) * float(res_info(k)["w"]) / total_w
		var amt := rate * away * share / maxf(1.0, float(res_info(k)["w"]))
		if amt > 0.0:
			add_res(k, amt)
			offline_report[k] = amt
	offline_report["_secs"] = away
	save_game()


# ---------------- rig level ----------------

func xp_need(l: int = -1) -> float:
	if l < 0:
		l = int(s["lvl"])
	return ceilf(D.XP_BASE * pow(D.XP_GROWTH, l))


## Adds experience (scaled by the xp stat). Returns how many levels were gained.
func add_xp(amt: float) -> int:
	if amt <= 0.0:
		return 0
	s["xp"] = float(s["xp"]) + amt * float(stats()["xp"])
	var ups := 0
	while float(s["xp"]) >= xp_need() and ups < 500:
		s["xp"] = float(s["xp"]) - xp_need()
		s["lvl"] = int(s["lvl"]) + 1
		ups += 1
	if ups > 0:
		_cache.clear()
		level_up.emit(int(s["lvl"]))
		check_feats()
	return ups


# ---------------- artifacts ----------------

func art_stars(id: String) -> int:
	return int(s["arts"].get(id, 0))


func artifact(id: String) -> Dictionary:
	for a in D.ARTIFACTS:
		if a["id"] == id:
			return a
	return {}


## The newest resource you can mine (never Echoes): rewards are paid in it.
func top_res() -> String:
	var b := mini(int(s["biomes"]) - 1, D.FINAL)
	return D.BIOMES[b]["res"]


## A reward worth about `secs` seconds of your best digging, in the newest resource.
func reward_bundle(secs: float) -> Dictionary:
	var id := top_res()
	var w := maxf(1.0, float(res_info(id)["w"]))
	var rate := maxf(1.0, float(s["stats"]["best_rate"]))
	return {id: maxf(5.0, ceilf(rate * secs / w))}


## Rolls one artifact. A duplicate adds a star; one already at 5 stars melts into resources.
## Returns {"id", "stars", "new", "melt"}.
func roll_artifact() -> Dictionary:
	var total := 0.0
	for k in D.RARITY.keys():
		total += float(D.RARITY[k]["w"])
	var pick := randf() * total
	var rar := "common"
	for k in D.RARITY.keys():
		pick -= float(D.RARITY[k]["w"])
		if pick <= 0.0:
			rar = k
			break
	var pool := []
	for a in D.ARTIFACTS:
		if a["r"] == rar:
			pool.append(a)
	var a: Dictionary = pool[randi() % pool.size()]
	var id: String = a["id"]
	var out := {"id": id, "new": art_stars(id) == 0, "melt": {}}
	if art_stars(id) >= D.ART_STARS:
		var tier := ["common", "rare", "epic", "legendary"].find(rar)
		var bundle := reward_bundle(60.0 * (1.0 + tier * 2.0))
		for k in bundle.keys():
			add_res(k, bundle[k])
		out["melt"] = bundle
	else:
		s["arts"][id] = art_stars(id) + 1
		_cache.clear()
		check_feats()
	out["stars"] = art_stars(id)
	return out


# ---------------- contracts ----------------

func _unlocked_rock_types() -> Array:
	var out := []
	for i in mini(int(s["biomes"]), D.FINAL + 1):
		for r in D.BIOMES[i]["rocks"]:
			if not r[0] in out:
				out.append(r[0])
	return out


func make_contract() -> Dictionary:
	var t := float(s["stats"].get("contracts", 0))
	var st := stats()
	var opts := []
	for c in D.CONTRACTS:
		var k: String = c["k"]
		if k == "powers" and float(st["power"]) <= 0.0:
			continue
		if k == "cells" and float(st["cell"]) <= 0.0:
			continue
		if k == "jackpots" and int(s["biomes"]) < 3:
			continue
		var taken := false
		for o in s["contracts"]:
			if o["k"] == k:
				taken = true
		if not taken:
			opts.append(c)
	if opts.is_empty():
		opts = D.CONTRACTS.duplicate()
	var c: Dictionary = opts[randi() % opts.size()]
	var k: String = c["k"]
	var depth := 1.0 + 0.35 * (int(s["biomes"]) - 1)
	var target := 1.0
	var what := ""
	var text := ""
	match k:
		"rocks":
			target = roundf(float(c["base"]) * depth * (1.0 + 0.2 * t) / 10.0) * 10.0
			text = c["n"] % U.fmt(target)
		"kind":
			var kinds := _unlocked_rock_types()
			what = kinds[randi() % kinds.size()]
			target = roundf(float(c["base"]) * (1.0 + 0.15 * t) / 5.0) * 5.0
			text = c["n"] % [U.fmt(target), what.capitalize()]
		"bosses":
			target = floorf(float(c["base"]) + t * 0.12)
			text = c["n"] % U.fmt(target)
		"combo":
			target = minf(2000.0, roundf((float(c["base"]) + 8.0 * t) * depth / 5.0) * 5.0)
			text = c["n"] % U.fmt(target)
		"powers":
			target = floorf(float(c["base"]) + t * 0.4)
			text = c["n"] % U.fmt(target)
		"res":
			what = top_res()
			var w := maxf(1.0, float(res_info(what)["w"]))
			target = maxf(10.0, ceilf(maxf(1.0, float(s["stats"]["best_rate"])) * 150.0 / w))
			text = c["n"] % [U.fmt(target), res_info(what)["name"].to_lower()]
		"jackpots":
			target = floorf(float(c["base"]) + t * 0.08)
			text = c["n"] % U.fmt(target)
		"time":
			target = minf(300.0, float(c["base"]) + 4.0 * t)
			text = c["n"] % ("%d seconds" % int(target))
		"cells":
			target = floorf(float(c["base"]) + t * 0.5)
			text = c["n"] % U.fmt(target)
	return {"k": k, "what": what, "target": target, "prog": 0.0, "text": text, "i": c["i"],
		"reward": reward_bundle(120.0 * (1.0 + 0.05 * t)), "xp": ceilf(xp_need() * 0.4)}


func ensure_contracts() -> void:
	if not vault_open():
		return
	while s["contracts"].size() < 3:
		s["contracts"].append(make_contract())


func _progress_contracts(r: Dictionary) -> void:
	for c in s["contracts"]:
		var p := float(c["prog"])
		match c["k"]:
			"rocks": p += float(r.get("rocks", 0))
			"kind": p += float(r.get("kinds", {}).get(c["what"], 0))
			"bosses": p += float(r.get("bosses", 0))
			"combo": p = maxf(p, float(r.get("combo", 0)))
			"powers": p += float(r.get("powers", 0))
			"res": p += float(r.get("loot", {}).get(c["what"], 0.0))
			"jackpots": p += float(r.get("jackpots", 0))
			"time": p = maxf(p, float(r.get("time", 0.0)))
			"cells": p += float(r.get("cells", 0))
		c["prog"] = minf(p, float(c["target"]))


func contracts_ready() -> int:
	var n := 0
	for c in s["contracts"]:
		if float(c["prog"]) >= float(c["target"]):
			n += 1
	return n


## Pays out a finished contract and posts a new one. 1 in 4 also rolls an artifact.
func claim_contract(i: int) -> Dictionary:
	if i < 0 or i >= s["contracts"].size():
		return {}
	var c: Dictionary = s["contracts"][i]
	if float(c["prog"]) < float(c["target"]):
		return {}
	for k in c["reward"].keys():
		add_res(k, float(c["reward"][k]))
	s["stats"]["contracts"] = int(s["stats"].get("contracts", 0)) + 1
	var out := {"reward": c["reward"], "art": {}}
	add_xp(float(c["xp"]))
	if randf() < 0.25:
		out["art"] = roll_artifact()
	s["contracts"].remove_at(i)
	ensure_contracts()
	check_feats()
	save_game()
	changed.emit()
	return out


## Swaps one contract for a new one. Free, once per dig.
func reroll_contract(i: int) -> bool:
	if i < 0 or i >= s["contracts"].size() or bool(s.get("rerolled", false)):
		return false
	s["contracts"][i] = make_contract()
	s["rerolled"] = true
	changed.emit()
	return true
