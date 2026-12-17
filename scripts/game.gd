extends Node
## Save data, economy and stat calculation. Autoloaded as "Game".

const D = preload("res://scripts/data.gd")
const SAVE_PATH := "user://save.json"
const VERSION := 1
const BASE := {
	"dmg": 1.0, "rad": 50.0, "speed": 4.0, "bat": 12.0, "drain": 0.02, "res": 1.0, "spawn": 2.4, "cap": 14.0,
	"crit": 0.0, "critm": 3.0, "chain": 0.0, "chain_n": 1.0, "cell": 0.0, "cellsec": 2.0, "cellmax": 5.0,
	"drones": 0.0, "drone_dmg": 50.0, "burn": 0.0, "burn_t": 2.0, "pierce": 0.0, "luck": 0.0, "big": 0.0,
	"power": 0.0, "pdur": 1.0, "pull": 0.0, "combo": 0.0, "boss": 1.0, "slots": 2.0, "offline": 0.0,
	"offline_x": 1.0, "bounty": 1.0, "seismic": 1.0, "od_t": 5.0, "ion_n": 8.0, "stasis": 0.0, "refine": 1.0,
}

signal changed
signal toast(text: String, col: Color)
signal feat_done(feat: Dictionary)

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
		"stats": {"rocks": 0, "bosses": 0, "runs": 0, "combo": 0, "powers": 0, "cells": 0, "reforges": 0,
			"longest": 0.0, "best_rate": 0.0, "time": 0.0, "echoes": 0.0},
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
	_cache.clear()
	_apply_offline()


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
func forge_open() -> bool:
	return int(s["biomes"]) >= 2 or int(s["stats"]["reforges"]) > 0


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
	var base := floorf(sqrt(echo_score() / 20000.0))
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
	var nf := feats_done()
	pct["res"] = float(pct.get("res", 0.0)) + 3.0 * nf
	pct["dmg"] = float(pct.get("dmg", 0.0)) + 2.0 * nf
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
	# Auto-miner remembers your best ore-equivalent earning rate per second.
	var t := maxf(10.0, float(r.get("time", 1.0)))
	var score := 0.0
	var loot: Dictionary = r.get("loot", {})
	for k in loot.keys():
		score += float(loot[k]) * float(res_info(k)["w"])
	st["best_rate"] = max(float(st["best_rate"]), score / t)
	s["last_loot"] = loot
	check_feats()
	_cache.clear()
	save_game()
	changed.emit()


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
