extends Control
## The dig: one timed run in a cave layer.

const D = preload("res://scripts/data.gd")
const U = preload("res://scripts/util.gd")
const Painter = preload("res://scripts/painter.gd")
const PainterC = preload("res://scripts/painter_c.gd")
const CAVE = preload("res://shaders/cave.gdshader")

signal finished(result: Dictionary)

var biome := 0
var B: Dictionary
var S: Dictionary
var goal := 50.0
var rocks: Array = []
var chips: Array = []
var sparks: Array = []
var texts: Array = []
var zaps: Array = []
var rings: Array = []
var motes: Array = []
var P := Vector2.ZERO
var W := 720.0
var H := 1280.0
var bat := 10.0
var bat_max := 10.0
var elapsed := 0.0
var tick_acc := 0.0
var spawn_acc := 0.0
var drone_acc := 0.0
var ang := 0.0
var pulse := 0.0
var progress := 0.0
var loop := 0
var boss: Dictionary = {}
var loot := {}
var broke := 0
var bosses_killed := 0
var powers_n := 0
var cells_n := 0
var combo := 0
var combo_t := 0.0
var best_combo := 0
var active := {}
var cds := {}
var od := 0.0
var over := false
var paused := false
var shake := 0.0
var scroll := 0.0
var story_keys: Array = []
var new_layer := ""
var banner := {"t": "", "s": "", "life": 0.0, "col": Color.WHITE}
var touch_idx := -1
var glow_tex: Texture2D
var font: Font
var bg: ColorRect
var bg_mat: ShaderMaterial
var world: Node2D
var l_rock: Node2D
var l_glow: Node2D
var l_text: Node2D
var hud: Control
var ab_btns := {}
var pause_btn: Control
var overlay: Control
var bars := {}
var abyss_depth := 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	font = ThemeDB.fallback_font
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.35, Color(1, 1, 1, 0.45))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 64
	gt.height = 64
	glow_tex = gt

	bg = ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg_mat = ShaderMaterial.new()
	bg_mat.shader = CAVE
	bg.material = bg_mat
	add_child(bg)

	world = Node2D.new()
	add_child(world)
	l_rock = Painter.new()
	l_rock.fn = _draw_rocks
	world.add_child(l_rock)
	l_glow = Painter.new()
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	l_glow.material = m
	l_glow.fn = _draw_glow
	world.add_child(l_glow)
	l_text = Painter.new()
	l_text.fn = _draw_text
	world.add_child(l_text)

	hud = PainterC.new()
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.fn = _draw_hud
	add_child(hud)

	pause_btn = PainterC.new()
	pause_btn.size = Vector2(76, 76)
	pause_btn.fn = func(ci):
		ci.draw_circle(ci.size / 2.0, 34, Color(0, 0, 0, 0.45))
		U.draw_glyph(ci, "pause", ci.size / 2.0, 16, U.INK)
	pause_btn.on_tap = _open_pause
	add_child(pause_btn)


func start(b: int) -> void:
	biome = b
	B = D.BIOMES[b]
	S = Game.stats().duplicate()
	goal = float(B["goal"])
	abyss_depth = int(Game.s["abyss"])
	bat_max = float(S["bat"])
	bat = bat_max
	W = get_viewport_rect().size.x
	H = get_viewport_rect().size.y
	P = Vector2(W / 2.0, H * 0.55)
	var bgc: Array = B["bg"]
	bg_mat.set_shader_parameter("c_top", Color(bgc[0]))
	bg_mat.set_shader_parameter("c_deep", Color(bgc[1]))
	bg_mat.set_shader_parameter("c_band", Color(bgc[2]))
	bg_mat.set_shader_parameter("c_speck", Color(bgc[3]))
	bg_mat.set_shader_parameter("size", Vector2(W, H))
	pause_btn.position = Vector2(W - 92, 22)
	_build_abilities()
	for i in 40:
		motes.append({"p": Vector2(randf() * W, randf() * H), "v": Vector2(randf_range(-6, 6), randf_range(-14, -4)), "s": randf_range(1.0, 3.0)})
	for i in 7:
		_spawn()
	Sfx.set_mood(b)
	show_banner(B["name"], B["sub"], Color(B["accent"]))


func _build_abilities() -> void:
	var ids := []
	for k in ["seismic", "overdrive", "ion"]:
		if float(S.get("ab_" + k, 0.0)) > 0.0:
			ids.append(k)
	var n := ids.size()
	for i in n:
		var id: String = ids[i]
		var btn := PainterC.new()
		btn.size = Vector2(104, 104)
		btn.position = Vector2(W / 2.0 - n * 60.0 + i * 120.0 + 8.0, H - 132)
		btn.fn = func(ci): _draw_ability(ci, id)
		btn.on_tap = func(): _use_ability(id)
		add_child(btn)
		ab_btns[id] = btn
		cds[id] = 0.0


# ---------------- input ----------------

func _input(e: InputEvent) -> void:
	if over or paused:
		return
	var off := Vector2(0, -110) if Game.setting("offset") else Vector2.ZERO
	if e is InputEventScreenTouch:
		if e.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if e.pressed and _on_button(e.position):
			return
		if e.pressed and (touch_idx == -1 or touch_idx == e.index):
			touch_idx = e.index
			P = _clampp(e.position + off)
		elif not e.pressed and e.index == touch_idx:
			touch_idx = -1
	elif e is InputEventScreenDrag:
		if e.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if e.index == touch_idx or touch_idx == -1:
			touch_idx = e.index
			P = _clampp(e.position + off)
	elif e is InputEventMouseMotion:
		if e.device == InputEvent.DEVICE_ID_EMULATION:
			return
		P = _clampp(e.position)
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_1: _use_ability("seismic")
			KEY_2: _use_ability("overdrive")
			KEY_3: _use_ability("ion")
			KEY_ESCAPE: _open_pause()


func _on_button(pos: Vector2) -> bool:
	if Rect2(pause_btn.position, pause_btn.size).has_point(pos):
		return true
	for b in ab_btns.values():
		if Rect2(b.position, b.size).has_point(pos):
			return true
	return false


func _clampp(p: Vector2) -> Vector2:
	return Vector2(clampf(p.x, 0, W), clampf(p.y, 120, H - 20))


# ---------------- spawning ----------------

func hp_scale() -> float:
	var base := float(B["hp"])
	if biome == 8:
		base *= pow(2.2, abyss_depth + loop)
	else:
		base *= pow(3.0, loop)
	return base * (1.0 + 0.6 * progress / goal)


func drop_scale() -> float:
	if biome == 8:
		return pow(1.7, abyss_depth + loop)
	return pow(2.2, loop)


func _shape_pts(shape: String) -> PackedVector2Array:
	var p := PackedVector2Array()
	match shape:
		"hex":
			var o := randf() * TAU
			for i in 6:
				p.append(Vector2.from_angle(o + TAU * i / 6.0) * randf_range(0.93, 1.03))
		"block":
			for v in [Vector2(-1, -0.6), Vector2(-0.7, -0.85), Vector2(0.75, -0.85), Vector2(1, -0.55), Vector2(1, 0.65), Vector2(0.7, 0.85), Vector2(-0.75, 0.85), Vector2(-1, 0.6)]:
				p.append(v * randf_range(0.95, 1.03))
		"shard":
			for v in [Vector2(0, -1.3), Vector2(0.62, -0.35), Vector2(0.45, 0.95), Vector2(-0.45, 0.95), Vector2(-0.62, -0.35)]:
				p.append(v)
		"orb":
			for i in 14:
				p.append(Vector2.from_angle(TAU * i / 14.0) * randf_range(0.96, 1.0))
		"mush":
			for i in 9:
				var a := PI + PI * i / 8.0
				p.append(Vector2(cos(a), sin(a) * 0.8))
			for v in [Vector2(0.95, 0.15), Vector2(0.35, 0.15), Vector2(0.3, 0.9), Vector2(-0.3, 0.9), Vector2(-0.35, 0.15), Vector2(-0.95, 0.15)]:
				p.append(v)
		"cell":
			for v in [Vector2(-0.65, -0.85), Vector2(-0.5, -1), Vector2(0.5, -1), Vector2(0.65, -0.85), Vector2(0.65, 0.85), Vector2(0.5, 1), Vector2(-0.5, 1), Vector2(-0.65, 0.85)]:
				p.append(v)
		"capsule":
			for i in 16:
				var a := TAU * i / 16.0
				var c := Vector2(0, -0.45) if sin(a) < 0 else Vector2(0, 0.45)
				p.append(c + Vector2(cos(a), sin(a)) * 0.6)
		_:
			var n := 7 + randi() % 3
			for i in n:
				p.append(Vector2.from_angle(TAU * i / n) * randf_range(0.8, 1.04))
	return p


func make_rock(type: String, pos: Vector2, big: bool = false) -> Dictionary:
	var t: Dictionary = D.ROCKS[type]
	var r := randf_range(float(t["r"][0]), float(t["r"][1])) * 1.35
	var hp := float(t["hp"]) * hp_scale()
	var mult := drop_scale()
	if big:
		r *= 1.8
		hp *= 5.0
		mult *= 8.0
	if type == "cell":
		hp = float(S["dmg"]) * 1.5
	elif type == "capsule":
		hp = float(S["dmg"]) * 0.5
	var cracks := []
	for i in 2:
		var a := randf() * TAU
		cracks.append([Vector2.from_angle(a) * 0.75, Vector2.from_angle(a + 0.4) * 0.3 + Vector2(randf_range(-0.1, 0.1), 0), Vector2(randf_range(-0.12, 0.12), randf_range(-0.12, 0.12))])
	var fl := []
	for i in 4:
		fl.append(Vector2(randf_range(-0.5, 0.5), randf_range(-0.5, 0.5)))
	return {"t": type, "p": pos, "r": r, "hp": hp, "max": hp, "mult": mult, "big": big, "rot": randf() * TAU,
		"born": 0.0, "hit": 0.0, "burn": 0.0, "bdps": 0.0, "armor": float(t.get("armor", 0.0)), "regen": float(t.get("regen", 0.0)),
		"shape": t["shape"], "c": Color(t["c"]), "h": Color(t["h"]), "f": Color(t.get("f", "ffffff")), "hasf": t.has("f"),
		"drop": t["drop"], "v": Vector2.ZERO, "boss": false, "power": "", "pts": _shape_pts(t["shape"]), "cracks": cracks, "fl": fl,
		"explode": t.has("explode"), "split": int(t.get("split", 0)), "cell": t.has("cell"), "dead": false, "plate": false}


func _free_spot(rad: float) -> Vector2:
	var pos := Vector2(W / 2.0, H / 2.0)
	for k in 14:
		pos = Vector2(randf_range(40, W - 40), randf_range(250, H - 170))
		var ok := true
		for o in rocks:
			if o["p"].distance_to(pos) < o["r"] + rad + 16:
				ok = false
				break
		if ok:
			break
	return pos


func _count_regular() -> int:
	var n := 0
	for o in rocks:
		if not o["boss"] and not o["plate"]:
			n += 1
	return n


func _spawn() -> void:
	if _count_regular() >= int(S["cap"]):
		return
	var type := ""
	var cells_on := 0
	for o in rocks:
		if o["cell"]:
			cells_on += 1
	if randf() * 100.0 < float(S["cell"]) and cells_n + cells_on < int(S["cellmax"]):
		type = "cell"
	elif randf() * 100.0 < float(S["power"]):
		type = "capsule"
	else:
		var total := 0.0
		var list: Array = B["rocks"]
		var ws := []
		for i in list.size():
			var w := float(list[i][1]) * (1.0 + float(S["luck"]) / 100.0 if i > 0 else 1.0)
			ws.append(w)
			total += w
		var pick := randf() * total
		for i in list.size():
			pick -= ws[i]
			if pick <= 0.0:
				type = list[i][0]
				break
		if type == "":
			type = list[0][0]
	var big := type != "cell" and type != "capsule" and randf() * 100.0 < float(S["big"])
	var rk := make_rock(type, Vector2.ZERO, big)
	rk["p"] = _free_spot(rk["r"])
	if type == "capsule":
		var opts := ["overclock", "megabit", "goldrush"]
		for k in ["warp", "shock", "swarm", "nova"]:
			if float(S.get("pw_" + k, 0.0)) > 0.0:
				opts.append(k)
		rk["power"] = opts[randi() % opts.size()]
		rk["c"] = Color(D.POWERS[rk["power"]]["c"])
		rk["h"] = rk["c"].lightened(0.5)
	rocks.append(rk)


func _spawn_boss() -> void:
	var kind: String = B["boss"]
	var bd: Dictionary = D.BOSSES[kind]
	var hp := float(bd["hp"]) * float(B["hp"])
	if biome == 8:
		hp *= pow(2.2, abyss_depth + loop)
	else:
		hp *= pow(3.0, loop)
	var pts := PackedVector2Array()
	for i in 18:
		pts.append(Vector2.from_angle(TAU * i / 18.0) * randf_range(0.9, 1.02))
	boss = {"t": "boss", "kind": kind, "p": Vector2(W / 2.0, H * 0.38), "r": float(bd["r"]), "hp": hp, "max": hp, "mult": drop_scale(), "big": false,
		"rot": 0.0, "born": 0.0, "hit": 0.0, "burn": 0.0, "bdps": 0.0, "armor": 0.0, "regen": 0.0, "shape": "orb",
		"c": Color(bd["c"]), "h": Color(bd["h"]), "f": Color(bd["h"]), "hasf": false, "drop": {}, "v": Vector2.ZERO, "boss": true,
		"power": "", "pts": pts, "cracks": [], "fl": [], "explode": false, "split": 0, "cell": false, "dead": false, "plate": false,
		"timer": 0.0, "timer2": 0.0, "shield_a": 0.0, "phase": 0, "tele_at": 0.8, "heat": -1.0, "name": bd["name"]}
	if kind == "abyss":
		boss["mods"] = ["plates", "heat", "regen"]
		boss["mods"].shuffle()
		boss["mods"].resize(2)
	rocks.append(boss)
	if kind == "colossus" or (kind == "abyss" and "plates" in boss["mods"]):
		_add_plates(4, 0.07)
	show_banner(bd["name"], bd["line"], Color(bd["h"]))
	Sfx.play("boss")
	Sfx.vibrate(120)
	shake = 14.0


func _add_plates(n: int, frac: float) -> void:
	for i in n:
		var pl := make_rock("magnetite", boss["p"], false)
		pl["plate"] = true
		pl["hp"] = boss["max"] * frac
		pl["max"] = pl["hp"]
		pl["drop"] = {}
		pl["r"] = 22.0
		pl["orbit"] = TAU * i / n
		pl["c"] = boss["c"].lightened(0.1)
		pl["h"] = boss["h"]
		rocks.append(pl)


# ---------------- loop ----------------

func _process(delta: float) -> void:
	if S.is_empty():
		return
	W = get_viewport_rect().size.x
	H = get_viewport_rect().size.y
	_update_fx(delta)
	if not over and not paused:
		_step(delta)
	scroll += delta * (8.0 + 30.0 * pulse)
	bg_mat.set_shader_parameter("scroll", scroll)
	bg_mat.set_shader_parameter("glow", pulse * 0.6 + (0.4 if not boss.is_empty() else 0.0))
	world.position = Vector2(randf_range(-shake, shake), randf_range(-shake, shake)) if Game.setting("shake") else Vector2.ZERO
	shake = maxf(0.0, shake - delta * 40.0)
	l_rock.queue_redraw()
	l_glow.queue_redraw()
	l_text.queue_redraw()
	hud.queue_redraw()
	for b in ab_btns.values():
		b.queue_redraw()


func _step(dt: float) -> void:
	elapsed += dt
	# Battery: drains faster the longer the dig goes on.
	var drain := 1.0 + elapsed * float(S["drain"])
	if active.has("warp") or elapsed < float(S["stasis"]):
		drain = 0.0
	bat -= dt * drain
	if bat <= 0.0:
		bat = 0.0
		_end("Battery drained")
		return
	if bat < 3.0 and int(bat * 4.0) != int((bat + dt * drain) * 4.0):
		Sfx.play("alarm", 1.0, -6.0)

	for k in active.keys():
		active[k] -= dt
		if active[k] <= 0.0:
			active.erase(k)
	for k in cds.keys():
		cds[k] = maxf(0.0, cds[k] - dt)
	od = maxf(0.0, od - dt)
	combo_t -= dt
	if combo_t <= 0.0:
		combo = 0

	var speed := float(S["speed"])
	if active.has("overclock"):
		speed *= 2.0
	if od > 0.0:
		speed *= 2.5
	if not boss.is_empty() and boss["kind"] == "glacier" and boss["p"].distance_to(P) < boss["r"] + 220.0:
		speed *= 0.7
	ang += dt * (2.0 + speed * 0.6)

	spawn_acc += dt * float(S["spawn"]) * (0.5 if not boss.is_empty() else 1.0)
	while spawn_acc >= 1.0:
		spawn_acc -= 1.0
		_spawn()

	# Drill hits.
	tick_acc += dt
	var tick := 1.0 / speed
	var rad := drill_rad()
	while tick_acc >= tick:
		tick_acc -= tick
		pulse = 1.0
		var hit_any := false
		for o in rocks.duplicate():
			if o["dead"] or o["born"] < 0.5:
				continue
			if o["p"].distance_to(P) < rad + o["r"] * 0.6:
				damage(o, float(S["dmg"]), "drill")
				hit_any = true
		if hit_any:
			Sfx.play("hit", 1.0 + randf() * 0.2, -8.0)

	# Drones.
	var dn := drone_count()
	if dn > 0:
		drone_acc += dt
		if drone_acc >= 0.25:
			drone_acc = 0.0
			for dp in drone_pos():
				for o in rocks.duplicate():
					if not o["dead"] and o["p"].distance_to(dp) < o["r"] + 12.0:
						damage(o, float(S["dmg"]) * float(S["drone_dmg"]) / 100.0, "drone")

	# Rocks: growth, burning, regen, pull, plates.
	var pull := float(S["pull"])
	for o in rocks.duplicate():
		if o["dead"]:
			continue
		o["born"] = minf(1.0, o["born"] + dt * 4.0)
		o["hit"] = maxf(0.0, o["hit"] - dt)
		if o["burn"] > 0.0:
			o["burn"] -= dt
			damage(o, o["bdps"] * dt, "burn")
			if o["dead"]:
				continue
			if randf() < dt * 8.0:
				sparks.append({"p": o["p"] + Vector2(randf_range(-1, 1), randf_range(-1, 1)) * o["r"] * 0.6, "v": Vector2(randf_range(-20, 20), randf_range(-80, -30)), "life": 0.5, "max": 0.5, "c": Color("ff8a3a"), "s": 6.0})
		elif o["regen"] > 0.0 and o["hp"] < o["max"]:
			o["hp"] = minf(o["max"], o["hp"] + o["max"] * o["regen"] * dt)
		if o["plate"] and not boss.is_empty():
			o["orbit"] += dt * 0.9
			o["p"] = boss["p"] + Vector2.from_angle(o["orbit"]) * (boss["r"] + 34.0)
		elif pull > 0.0 and not o["boss"]:
			var d: Vector2 = P - o["p"]
			var dist := d.length()
			if dist < 300.0 and dist > rad * 0.5:
				o["p"] += d / dist * pull * 22.0 * dt
	if not boss.is_empty():
		_boss_update(dt)

	if boss.is_empty() and progress >= goal:
		_spawn_boss()


func drill_rad() -> float:
	var r := float(S["rad"])
	if active.has("megabit"):
		r *= 1.6
	return r


func drone_count() -> int:
	return int(S["drones"]) + (4 if active.has("swarm") else 0)


func drone_pos() -> Array:
	var n := drone_count()
	var out := []
	var rr := drill_rad() + 24.0
	for i in n:
		out.append(P + Vector2.from_angle(ang * 0.8 + TAU * i / n) * rr)
	return out


# ---------------- damage ----------------

func damage(o: Dictionary, d: float, src: String) -> void:
	if o["dead"]:
		return
	var crit := false
	if src == "drill" or src == "ability" or (src == "drone" and float(S.get("drone_crit", 0.0)) > 0.0):
		if active.has("nova") or randf() * 100.0 < float(S["crit"]):
			crit = true
			d *= float(S["critm"]) * (2.0 if active.has("nova") else 1.0)
	if o["armor"] > 0.0 and not crit:
		d *= 1.0 - o["armor"] * (1.0 - clampf(float(S["pierce"]) / 100.0, 0.0, 1.0))
	if o["boss"]:
		d *= float(S["boss"])
		d *= _boss_shield(o, src)
		if d <= 0.0:
			return
	if src != "burn" and float(S["burn"]) > 0.0 and (src == "drill" or src == "drone"):
		o["burn"] = float(S["burn_t"])
		o["bdps"] = maxf(o["bdps"], float(S["dmg"]) * float(S["burn"]) / 100.0 * float(S["speed"]) * 0.5)
	o["hp"] -= d
	if src != "burn":
		o["hit"] = 0.12
		if crit:
			Sfx.play("crit", 1.0, -6.0)
			if Game.setting("nums"):
				_text(o["p"] + Vector2(0, -o["r"] - 8), U.fmt(d) + "!", Color("ffd45a"), 26)
		elif Game.setting("nums") and (o["boss"] or o["big"]):
			_text(o["p"] + Vector2(randf_range(-20, 20), -o["r"]), U.fmt(d), U.INK, 18)
	if o["hp"] <= 0.0:
		_break(o, src)


func _boss_shield(o: Dictionary, src: String) -> float:
	var kind: String = o["kind"]
	var mods: Array = o.get("mods", [])
	for r in rocks:
		if r["plate"] and not r["dead"]:
			if src == "drill" or src == "drone":
				if randf() < 0.1:
					_text(o["p"] + Vector2(0, -o["r"] - 20), "Break the plates", U.MUT, 18)
			return 0.1
	if kind == "queen":
		var n := 0
		for r in rocks:
			if r["t"] == "sporeling":
				n += 1
		return 1.0 / (1.0 + 0.25 * n)
	if kind == "sentinel" and src == "drill":
		var a: float = (P - o["p"]).angle()
		var diff := absf(wrapf(a - o["shield_a"], -PI, PI))
		if diff < 1.2:
			if randf() < 0.15:
				_text(o["p"] + Vector2(0, -o["r"] - 20), "Blocked", U.MUT, 18)
			return 0.0
	return 1.0


func _break(o: Dictionary, src: String) -> void:
	o["dead"] = true
	rocks.erase(o)
	var big: bool = o["big"]
	var n := 26 if big else 10
	if o["boss"]:
		n = 90
	for i in n:
		var a := randf() * TAU
		var sp := randf_range(80, 260) * (2.0 if o["boss"] else 1.0)
		chips.append({"p": o["p"], "v": Vector2.from_angle(a) * sp + Vector2(0, -80), "life": randf_range(0.5, 0.9), "max": 0.9,
			"c": o["c"] if randf() < 0.5 else o["h"], "s": randf_range(3, 7) * (1.6 if big else 1.0), "rot": randf() * TAU})
	for i in 6:
		sparks.append({"p": o["p"], "v": Vector2.from_angle(randf() * TAU) * randf_range(60, 200), "life": 0.35, "max": 0.35, "c": o["h"], "s": 10.0})
	rings.append({"p": o["p"], "r": o["r"] * 0.6, "to": o["r"] * 2.2, "life": 0.3, "max": 0.3, "c": o["h"], "w": 3.0})

	if o["boss"]:
		_boss_killed(o)
		return
	if o["plate"]:
		Sfx.play("break", 0.7)
		return

	if o["cell"]:
		var gain := float(S["cellsec"]) * pow(0.9, cells_n)
		cells_n += 1
		bat += gain
		bat_max = maxf(bat_max, bat)
		_text(o["p"], "+%.1fs" % gain, Color("c4f598"), 26)
		Sfx.play("cell")
		return
	if o["power"] != "":
		_power(o["power"], o["p"])
		return

	combo += 1
	combo_t = 1.6
	best_combo = maxi(best_combo, combo)
	broke += 1
	progress += 3.0 if big else 1.0
	var m: float = o["mult"] * float(S["res"]) * (1.0 + minf(combo * 0.5, float(S["combo"])) / 100.0)
	if active.has("goldrush"):
		m *= 3.0
	var first := true
	for k in o["drop"].keys():
		var amt: float = float(o["drop"][k]) * m
		_gain(k, amt)
		if first:
			_text(o["p"] + Vector2(0, -6), "+" + U.fmt(amt), Game.res_col(k), 22 if big else 18)
			first = false
	Sfx.play("big" if big else "break", randf_range(0.9, 1.2) * (0.8 if big else 1.0), -4.0)
	if big:
		shake = maxf(shake, 6.0)

	if o["explode"]:
		var er: float = 110.0
		rings.append({"p": o["p"], "r": 10.0, "to": er, "life": 0.35, "max": 0.35, "c": Color("ffb35a"), "w": 6.0})
		Sfx.play("blast", 1.3, -6.0)
		for r in rocks.duplicate():
			if not r["dead"] and r["p"].distance_to(o["p"]) < er + r["r"]:
				damage(r, float(S["dmg"]) * 4.0, "zap")
	if o["split"] > 0:
		for i in o["split"]:
			var c := make_rock("sporeling", o["p"] + Vector2.from_angle(TAU * i / o["split"]) * o["r"], false)
			c["v"] = Vector2.from_angle(TAU * i / o["split"]) * 120.0
			rocks.append(c)
	if src != "zap" and float(S["chain"]) > 0.0:
		_chain(o["p"], int(S["chain_n"]))


func _chain(from: Vector2, n: int) -> void:
	var cands := []
	for r in rocks:
		if not r["dead"] and r["p"].distance_to(from) < 220.0:
			cands.append(r)
	cands.sort_custom(func(a, b): return a["p"].distance_to(from) < b["p"].distance_to(from))
	for i in mini(n, cands.size()):
		var r: Dictionary = cands[i]
		zaps.append({"a": from, "b": r["p"], "life": 0.22, "max": 0.22, "c": Color("bff7f0")})
		damage(r, float(S["dmg"]) * float(S["chain"]) / 100.0, "zap")
	if cands.size() > 0:
		Sfx.play("zap", 1.0, -8.0)


func _gain(k: String, amt: float) -> void:
	if amt <= 0.0:
		return
	loot[k] = float(loot.get(k, 0.0)) + amt
	Game.add_res(k, amt)


func _power(id: String, at: Vector2) -> void:
	powers_n += 1
	var pd: Dictionary = D.POWERS[id]
	var col := Color(pd["c"])
	Sfx.play("power")
	Sfx.vibrate(40)
	rings.append({"p": at, "r": 10.0, "to": 160.0, "life": 0.5, "max": 0.5, "c": col, "w": 5.0})
	_text(at + Vector2(0, -20), pd["name"], col, 28)
	if id == "shock":
		shake = 10.0
		for r in rocks.duplicate():
			if not r["dead"]:
				damage(r, float(S["dmg"]) * 10.0, "ability")
		rings.append({"p": at, "r": 10.0, "to": maxf(W, H), "life": 0.6, "max": 0.6, "c": col, "w": 8.0})
	else:
		active[id] = float(pd["dur"]) * float(S["pdur"])


func _use_ability(id: String) -> void:
	if over or paused or not cds.has(id) or cds[id] > 0.0:
		return
	cds[id] = float(D.ABILITIES[id]["cd"])
	var col := Color(D.ABILITIES[id]["c"])
	match id:
		"seismic":
			var rr := drill_rad() * 3.0
			rings.append({"p": P, "r": 10.0, "to": rr, "life": 0.45, "max": 0.45, "c": col, "w": 10.0})
			shake = 16.0
			Sfx.play("blast")
			Sfx.vibrate(80)
			for r in rocks.duplicate():
				if not r["dead"] and r["p"].distance_to(P) < rr + r["r"]:
					damage(r, float(S["dmg"]) * 15.0 * float(S["seismic"]), "ability")
		"overdrive":
			od = float(S["od_t"])
			Sfx.play("power", 1.4)
			_text(P + Vector2(0, -drill_rad() - 20), "Overdrive", col, 28)
		"ion":
			var targets := rocks.duplicate()
			targets.shuffle()
			Sfx.play("zap", 0.7)
			for i in mini(int(S["ion_n"]), targets.size()):
				var r: Dictionary = targets[i]
				zaps.append({"a": Vector2(r["p"].x + randf_range(-60, 60), 0), "b": r["p"], "life": 0.3, "max": 0.3, "c": col})
				damage(r, float(S["dmg"]) * 10.0, "ability")


# ---------------- bosses ----------------

func _boss_update(dt: float) -> void:
	var o := boss
	if o["dead"]:
		return
	var kind: String = o["kind"]
	var mods: Array = o.get("mods", [])
	o["timer"] += dt
	o["rot"] += dt * 0.15
	match kind:
		"warden":
			if o["timer"] > 4.0:
				o["timer"] = 0.0
				for i in 3:
					var r := make_rock("stone", o["p"] + Vector2.from_angle(randf() * TAU) * (o["r"] + 40), false)
					rocks.append(r)
		"matriarch":
			if o["hp"] < o["max"] * o["tele_at"]:
				o["tele_at"] -= 0.2
				rings.append({"p": o["p"], "r": o["r"], "to": o["r"] * 2.0, "life": 0.4, "max": 0.4, "c": o["h"], "w": 6.0})
				o["p"] = Vector2(randf_range(120, W - 120), randf_range(300, H - 300))
				o["born"] = 0.2
				Sfx.play("zap", 0.6)
		"glacier":
			if o["burn"] <= 0.0:
				o["hp"] = minf(o["max"], o["hp"] + o["max"] * 0.025 * dt)
		"queen":
			if o["timer"] > 2.0:
				o["timer"] = 0.0
				var n := 0
				for r in rocks:
					if r["t"] == "sporeling":
						n += 1
				if n < 12:
					for i in 2:
						var c := make_rock("sporeling", o["p"] + Vector2.from_angle(randf() * TAU) * (o["r"] + 30), false)
						c["v"] = Vector2.from_angle(randf() * TAU) * 160.0
						rocks.append(c)
		"sentinel":
			o["shield_a"] = wrapf(o["shield_a"] + dt * 0.8, -PI, PI)
		"heart":
			var ph := 2 - int(o["hp"] / o["max"] * 3.0)
			if ph > o["phase"]:
				o["phase"] = ph
				_add_plates(3, 0.05)
				show_banner("The Heart stirs", "Its guards are back. Break them.", o["h"])
	if kind == "maw" or kind == "heart" or (kind == "abyss" and "heat" in mods):
		_heat(o, dt)
	if kind == "abyss" and "regen" in mods and o["burn"] <= 0.0:
		o["hp"] = minf(o["max"], o["hp"] + o["max"] * 0.02 * dt)
	for r in rocks:
		if r["v"] != Vector2.ZERO:
			r["p"] += r["v"] * dt
			r["v"] *= 0.92
			r["p"] = Vector2(clampf(r["p"].x, 20, W - 20), clampf(r["p"].y, 170, H - 150))


func _heat(o: Dictionary, dt: float) -> void:
	o["timer2"] += dt
	var period := 5.0
	if o["heat"] < 0.0 and o["timer2"] > period:
		o["heat"] = 0.0
		o["timer2"] = 0.0
		Sfx.play("alarm", 0.6)
	if o["heat"] >= 0.0:
		o["heat"] += dt
		if o["heat"] >= 1.3:
			o["heat"] = -1.0
			var rr: float = o["r"] + 170.0
			rings.append({"p": o["p"], "r": o["r"], "to": rr, "life": 0.4, "max": 0.4, "c": Color("ff7a3d"), "w": 12.0})
			shake = 10.0
			Sfx.play("blast", 0.8)
			if P.distance_to(o["p"]) < rr:
				bat = maxf(0.1, bat - 3.0)
				_text(P + Vector2(0, -60), "-3s", U.BAD, 30)
				Sfx.vibrate(100)


func _boss_killed(o: Dictionary) -> void:
	boss = {}
	bosses_killed += 1
	loop += 1
	progress = 0.0
	shake = 22.0
	Sfx.play("win")
	Sfx.vibrate(200)
	for r in rocks.duplicate():
		if r["plate"]:
			rocks.erase(r)
	var bd: Dictionary = D.BOSSES[o["kind"]]
	var m: float = float(bd["reward"]) * float(S["res"]) * float(S["bounty"]) * o["mult"]
	var key: String = B["res"]
	if biome == 8:
		_gain("echo", (2.0 + abyss_depth) * float(S["bounty"]))
		abyss_depth += 1
		Game.s["abyss"] = maxi(int(Game.s["abyss"]), abyss_depth)
		if abyss_depth >= 5 and not Game.seen("abyss5") and not "abyss5" in story_keys:
			story_keys.append("abyss5")
		show_banner("Abyss depth %d" % abyss_depth, "Deeper. Tougher. Richer.", Color(B["accent"]))
	else:
		_gain(key, 25.0 * m)
		_gain("heart", float(bd["reward"]) * float(S["bounty"]) * (1.0 + loop * 0.5))
		if key != "ore":
			_gain("ore", 200.0 * m * float(B["hp"]))
		if Game.unlock_next_biome(biome):
			var nxt: Dictionary = D.BIOMES[biome + 1]
			new_layer = nxt["name"]
			story_keys.append("ending" if biome == 7 else "b%d" % (biome + 1))
			show_banner("New layer: " + nxt["name"], "Choose it before your next dig.", Color(nxt["accent"]))
		else:
			show_banner("Depth %d" % (loop + 1), "The rock gets tougher and richer.", Color(B["accent"]))
	_text(o["p"], bd["name"] + " defeated", Color(bd["h"]), 30)


# ---------------- ending ----------------

func _end(reason: String) -> void:
	if over:
		return
	over = true
	var result := {"biome": biome, "loot": loot, "rocks": broke, "bosses": bosses_killed, "powers": powers_n, "cells": cells_n,
		"combo": best_combo, "time": elapsed, "reason": reason, "story": story_keys, "new_layer": new_layer, "depth": loop}
	Game.record_run(result)
	_show_results(result)


func _open_pause() -> void:
	if over or paused:
		return
	paused = true
	overlay = _panel_overlay("Paused")
	var box: VBoxContainer = overlay.get_meta("box")
	_add_btn(box, "Resume", _resume, true)
	_add_btn(box, "End dig and keep loot", _end_early, false)
	var hint := Label.new()
	hint.text = "Battery left: %.1fs" % bat
	hint.add_theme_color_override("font_color", U.MUT)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(hint)


func _resume() -> void:
	paused = false
	if is_instance_valid(overlay):
		overlay.queue_free()


func _end_early() -> void:
	_resume()
	_end("Dig ended")


func _panel_overlay(title: String) -> Control:
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.03, 0.02, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(minf(560, W - 48), 0)
	panel.add_theme_stylebox_override("panel", U.box(U.PANEL, U.LINE, 28, 3, 28))
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)
	var t := Label.new()
	t.text = title
	t.add_theme_font_size_override("font_size", 46)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)
	dim.set_meta("box", box)
	return dim


func _add_btn(box: Container, text: String, cb: Callable, primary: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 92)
	if primary:
		b.theme_type_variation = "Primary"
	b.pressed.connect(func(): Sfx.play("ui"); cb.call())
	box.add_child(b)
	return b


func _show_results(r: Dictionary) -> void:
	await get_tree().create_timer(0.6).timeout
	var ov := _panel_overlay(r["reason"])
	var box: VBoxContainer = ov.get_meta("box")
	var sub := Label.new()
	sub.text = "%s  ·  %s" % [B["name"], U.fmt_time(r["time"])]
	sub.add_theme_color_override("font_color", U.MUT)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sub)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 8)
	var any := false
	for res in D.RES:
		var k: String = res["id"]
		if loot.has(k) and float(loot[k]) > 0.0:
			any = true
			var ic := PainterC.new()
			ic.custom_minimum_size = Vector2(44, 44)
			ic.fn = func(ci): U.draw_res(ci, k, ci.size / 2.0, 15, Game.res_col(k))
			var row := HBoxContainer.new()
			row.add_child(ic)
			var l := Label.new()
			l.text = "+" + U.fmt(loot[k]) + " " + res["name"].to_lower()
			l.add_theme_font_size_override("font_size", 30)
			l.add_theme_color_override("font_color", Game.res_col(k))
			row.add_child(l)
			grid.add_child(row)
	if any:
		var cc := CenterContainer.new()
		cc.add_child(grid)
		box.add_child(cc)
	var lines := ["%d rocks broken" % r["rocks"], "Best combo %d" % r["combo"]]
	if r["bosses"] > 0:
		lines.append("%d boss%s defeated" % [r["bosses"], "es" if r["bosses"] > 1 else ""])
	if r["cells"] > 0:
		lines.append("%d cells used" % r["cells"])
	var info := Label.new()
	info.text = "\n".join(lines)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.add_theme_color_override("font_color", U.INK)
	box.add_child(info)
	if r["new_layer"] != "":
		var nl := Label.new()
		nl.text = "New layer unlocked: " + r["new_layer"]
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nl.add_theme_color_override("font_color", U.GOLD)
		nl.add_theme_font_size_override("font_size", 30)
		box.add_child(nl)
	_add_btn(box, "Back to base", func(): finished.emit(r), true)


# ---------------- effects ----------------

func _text(p: Vector2, t: String, c: Color, sz: int) -> void:
	if texts.size() > 60:
		texts.pop_front()
	texts.append({"p": p, "t": t, "c": c, "s": sz, "life": 0.9, "max": 0.9})


func show_banner(t: String, s: String, c: Color) -> void:
	banner = {"t": t, "s": s, "life": 3.0, "col": c}


func _update_fx(dt: float) -> void:
	pulse = maxf(0.0, pulse - dt * 6.0)
	for c in chips:
		c["v"].y += 600.0 * dt
		c["p"] += c["v"] * dt
		c["rot"] += dt * 9.0
		c["life"] -= dt
	chips = chips.filter(func(c): return c["life"] > 0.0)
	if chips.size() > 500:
		chips = chips.slice(chips.size() - 500)
	for c in sparks:
		c["p"] += c["v"] * dt
		c["v"] *= 0.94
		c["life"] -= dt
	sparks = sparks.filter(func(c): return c["life"] > 0.0)
	for t in texts:
		t["p"].y -= 40.0 * dt
		t["life"] -= dt
	texts = texts.filter(func(t): return t["life"] > 0.0)
	for z in zaps:
		z["life"] -= dt
	zaps = zaps.filter(func(z): return z["life"] > 0.0)
	for r in rings:
		r["life"] -= dt
	rings = rings.filter(func(r): return r["life"] > 0.0)
	for m in motes:
		m["p"] += m["v"] * dt
		if m["p"].y < -10:
			m["p"] = Vector2(randf() * W, H + 10)
	banner["life"] -= dt


# ---------------- drawing ----------------

func _draw_rocks(ci: CanvasItem) -> void:
	if S.is_empty():
		return
	for o in rocks:
		_draw_rock(ci, o)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for c in chips:
		var a := clampf(c["life"] / c["max"] * 2.0, 0.0, 1.0)
		ci.draw_set_transform(c["p"], c["rot"], Vector2.ONE)
		var s: float = c["s"]
		ci.draw_rect(Rect2(-s / 2.0, -s / 2.0, s, s), Color(c["c"], a))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# The drill.
	if not over:
		var rr := drill_rad() * (1.0 + pulse * 0.05)
		var col := U.AC if od <= 0.0 else Color("8ffff2")
		ci.draw_circle(P, rr, Color(col, 0.07))
		U.ring(ci, P, rr, Color(col, 0.9), 3.0)
		U.ring(ci, P, rr - 10.0, Color(col, 0.25), 2.0)
		for i in 12:
			var a := ang + TAU * i / 12.0
			var d := Vector2.from_angle(a)
			var t := d.orthogonal()
			ci.draw_colored_polygon(PackedVector2Array([P + d * (rr + 2) + t * 6, P + d * (rr + 2) - t * 6, P + d * (rr - 11)]), col)
		ci.draw_circle(P, 5.0, col)
		for dp in drone_pos():
			ci.draw_circle(dp, 11.0, Color("1a0f0b"))
			U.ring(ci, dp, 11.0, Color("c9a8ff"), 2.5)
			ci.draw_circle(dp, 4.0, Color("c9a8ff"))


func _draw_rock(ci: CanvasItem, o: Dictionary) -> void:
	var k: float = ease(o["born"], 0.4)
	var sc: float = o["r"] * maxf(0.05, k)
	var pos: Vector2 = o["p"]
	var pts: PackedVector2Array = o["pts"]
	var rot: float = o["rot"] if o["shape"] != "cell" and o["shape"] != "capsule" and o["shape"] != "mush" and o["shape"] != "shard" else 0.0
	var lw := 2.4 / sc
	# shadow
	ci.draw_set_transform(pos + Vector2(4, 7), rot, Vector2(sc, sc))
	ci.draw_colored_polygon(pts, Color(0, 0, 0, 0.35))
	ci.draw_set_transform(pos, rot, Vector2(sc, sc))
	var body: Color = o["c"]
	if o["burn"] > 0.0:
		body = body.lerp(Color("ff6a2a"), 0.25 + 0.15 * sin(elapsed * 20.0))
	ci.draw_colored_polygon(pts, body)
	var hl := PackedVector2Array()
	for p in pts:
		hl.append(p * 0.62 + Vector2(-0.14, -0.2))
	ci.draw_colored_polygon(hl, Color(o["h"], 0.5))
	if o["hasf"]:
		for f in o["fl"]:
			ci.draw_circle(f, 0.13, o["f"])
	match o["shape"]:
		"shard":
			ci.draw_line(Vector2(0, -1.3), Vector2(0, 0.95), Color(o["h"], 0.7), lw)
		"cell":
			ci.draw_rect(Rect2(-0.3, -1.25, 0.6, 0.3), o["c"])
			U.draw_glyph(ci, "bolt", Vector2.ZERO, 0.75, Color("1d3310"))
		"capsule":
			if o["power"] != "":
				ci.draw_circle(Vector2.ZERO, 0.42, Color(0, 0, 0, 0.35))
		"mush":
			for f in [Vector2(-0.45, -0.4), Vector2(0.2, -0.55), Vector2(0.5, -0.2)]:
				ci.draw_circle(f, 0.12, Color(o["h"], 0.9))
	var frac: float = o["hp"] / o["max"]
	var cr: Array = o["cracks"]
	if frac < 0.66 and cr.size() > 0:
		ci.draw_polyline(PackedVector2Array(cr[0]), Color(0, 0, 0, 0.6), lw)
	if frac < 0.33 and cr.size() > 1:
		ci.draw_polyline(PackedVector2Array(cr[1]), Color(0, 0, 0, 0.6), lw)
	if o["armor"] > 0.0:
		var ap := pts.duplicate()
		ap.append(pts[0])
		ci.draw_polyline(ap, Color(1, 1, 1, 0.35), lw * 2.2)
	if o["hit"] > 0.0:
		ci.draw_colored_polygon(pts, Color(1, 1, 1, minf(0.6, o["hit"] * 5.0)))
	var op := pts.duplicate()
	op.append(pts[0])
	ci.draw_polyline(op, Color(0.07, 0.04, 0.03, 0.9), lw)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if o["boss"]:
		_draw_boss(ci, o)
	elif o["power"] != "":
		U.draw_glyph(ci, _power_glyph(o["power"]), pos, o["r"] * 0.45, Color.WHITE)
	if (o["big"] or o["boss"] or o["plate"]) and o["hp"] < o["max"]:
		var w: float = maxf(44.0, o["r"] * 1.6)
		var y: float = pos.y + o["r"] + 10
		ci.draw_rect(Rect2(pos.x - w / 2, y, w, 7), Color(0, 0, 0, 0.6))
		ci.draw_rect(Rect2(pos.x - w / 2, y, w * clampf(frac, 0, 1), 7), o["h"])


func _power_glyph(p: String) -> String:
	match p:
		"overclock": return "spin"
		"megabit": return "ring"
		"goldrush": return "coin"
		"warp": return "clock"
		"shock": return "wave"
		"swarm": return "drone"
		"nova": return "star"
	return "star"


func _draw_boss(ci: CanvasItem, o: Dictionary) -> void:
	var pos: Vector2 = o["p"]
	var r: float = o["r"] * ease(o["born"], 0.4)
	var beat := 0.5 + 0.5 * sin(elapsed * 3.0)
	# A glowing eye-core makes the guardians read as machines, not stones.
	ci.draw_circle(pos, r * 0.42, Color(0, 0, 0, 0.55))
	ci.draw_circle(pos, r * (0.26 + 0.04 * beat), o["h"])
	ci.draw_circle(pos + Vector2(-r * 0.06, -r * 0.06), r * 0.09, Color.WHITE)
	for i in 6:
		var a: float = o["rot"] * 2.0 + TAU * i / 6.0
		ci.draw_line(pos + Vector2.from_angle(a) * r * 0.5, pos + Vector2.from_angle(a) * r * 0.85, Color(o["h"], 0.6), 4.0, true)
	if o["kind"] == "sentinel":
		var a0: float = o["shield_a"]
		ci.draw_arc(pos, r + 22.0, a0 - 1.2, a0 + 1.2, 28, Color("f2d9a0"), 10.0, true)
	if o["heat"] >= 0.0:
		var k: float = o["heat"] / 1.3
		var rr: float = o["r"] + 170.0
		ci.draw_arc(pos, rr, 0, TAU, 64, Color(1, 0.4, 0.2, 0.25 + 0.5 * k), 3.0 + 6.0 * k, true)
		ci.draw_circle(pos, rr * k, Color(1, 0.4, 0.2, 0.08))


func _draw_glow(ci: CanvasItem) -> void:
	if S.is_empty():
		return
	for m in motes:
		ci.draw_texture_rect(glow_tex, Rect2(m["p"] - Vector2.ONE * m["s"] * 3, Vector2.ONE * m["s"] * 6), false, Color(B["bg"][3]).lightened(0.3) * Color(1, 1, 1, 0.25))
	if not over:
		var rr := drill_rad() * 2.4
		ci.draw_texture_rect(glow_tex, Rect2(P - Vector2(rr, rr), Vector2(rr, rr) * 2), false, Color(0.15, 0.55, 0.5, 0.35 + pulse * 0.25))
	for o in rocks:
		var gc := Color(0, 0, 0, 0)
		if o["boss"]:
			gc = Color(o["h"], 0.45)
		elif o["power"] != "" or o["cell"]:
			gc = Color(o["c"], 0.6 + 0.3 * sin(elapsed * 6.0))
		elif o["t"] in ["crystal", "ember", "magma", "frost", "heartstone", "spore", "relic", "geode"]:
			gc = Color(o["h"], 0.22)
		if o["burn"] > 0.0:
			gc = Color(1, 0.45, 0.15, 0.5)
		if gc.a > 0.0:
			var s: float = o["r"] * 2.6 * o["born"]
			ci.draw_texture_rect(glow_tex, Rect2(o["p"] - Vector2(s, s), Vector2(s, s) * 2), false, gc)
	for c in sparks:
		var a: float = c["life"] / c["max"]
		var s: float = c["s"] * a
		ci.draw_texture_rect(glow_tex, Rect2(c["p"] - Vector2(s, s), Vector2(s, s) * 2), false, Color(c["c"], a))
	for z in zaps:
		var a: float = z["life"] / z["max"]
		var pts := PackedVector2Array([z["a"]])
		for i in range(1, 7):
			var k := i / 7.0
			pts.append(z["a"].lerp(z["b"], k) + Vector2(randf_range(-14, 14), randf_range(-14, 14)))
		pts.append(z["b"])
		ci.draw_polyline(pts, Color(z["c"], a), 3.0, true)
		ci.draw_polyline(pts, Color(z["c"], a * 0.3), 9.0, true)
	for r in rings:
		var k: float = 1.0 - r["life"] / r["max"]
		var rad: float = lerpf(r["r"], r["to"], ease(k, 0.4))
		ci.draw_arc(r["p"], rad, 0, TAU, 64, Color(r["c"], (1.0 - k) * 0.9), r["w"] * (1.0 - k * 0.5), true)


func _draw_text(ci: CanvasItem) -> void:
	if S.is_empty():
		return
	for t in texts:
		var a := clampf(t["life"] / t["max"] * 2.0, 0.0, 1.0)
		var sz: int = t["s"]
		var w := font.get_string_size(t["t"], HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
		ci.draw_string_outline(font, t["p"] - Vector2(w / 2.0, 0), t["t"], HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 6, Color(0, 0, 0, a * 0.8))
		ci.draw_string(font, t["p"] - Vector2(w / 2.0, 0), t["t"], HORIZONTAL_ALIGNMENT_LEFT, -1, sz, Color(t["c"], a))


func _draw_hud(ci: CanvasItem) -> void:
	if S.is_empty():
		return
	var x := 22.0
	var w := W - 140.0
	# Battery bar
	var frac := clampf(bat / maxf(bat_max, 0.01), 0.0, 1.0)
	var bcol := U.AC if bat > 3.0 else U.BAD.lerp(Color.WHITE, 0.5 + 0.5 * sin(elapsed * 14.0))
	ci.draw_rect(Rect2(x, 30, w, 22), Color(0, 0, 0, 0.55))
	ci.draw_rect(Rect2(x + 3, 33, (w - 6) * frac, 16), bcol)
	var drain := 1.0 + elapsed * float(S["drain"])
	var bt := "Battery %.1fs" % bat
	ci.draw_string_outline(font, Vector2(x, 84), bt, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, 6, Color(0, 0, 0, 0.8))
	ci.draw_string(font, Vector2(x, 84), bt, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, bcol)
	var dt := "Time Warp" if active.has("warp") else ("Stasis" if elapsed < float(S["stasis"]) else "Drain x%.1f" % drain)
	ci.draw_string_outline(font, Vector2(x, 84), dt, HORIZONTAL_ALIGNMENT_RIGHT, w, 22, 5, Color(0, 0, 0, 0.8))
	ci.draw_string(font, Vector2(x, 84), dt, HORIZONTAL_ALIGNMENT_RIGHT, w, 22, U.MUT if drain < 2.0 else U.BAD)
	# Depth / boss bar
	if boss.is_empty():
		var pf := clampf(progress / goal, 0.0, 1.0)
		ci.draw_rect(Rect2(x, 100, w, 10), Color(0, 0, 0, 0.5))
		ci.draw_rect(Rect2(x, 100, w * pf, 10), Color(B["accent"]))
		var lab := ("Abyss depth %d" % (abyss_depth + 1)) if biome == 8 else ("Depth %d · guardian approaching" % (loop + 1) if pf > 0.75 else "Depth %d" % (loop + 1))
		ci.draw_string_outline(font, Vector2(x, 136), lab, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 5, Color(0, 0, 0, 0.7))
		ci.draw_string(font, Vector2(x, 136), lab, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, U.INK)
	else:
		var bf: float = clampf(boss["hp"] / boss["max"], 0.0, 1.0)
		ci.draw_rect(Rect2(x, 98, w, 18), Color(0, 0, 0, 0.6))
		ci.draw_rect(Rect2(x + 2, 100, (w - 4) * bf, 14), boss["h"])
		ci.draw_string_outline(font, Vector2(x, 140), boss["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, 5, Color(0, 0, 0, 0.7))
		ci.draw_string(font, Vector2(x, 140), boss["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, boss["h"])
	# Loot row
	var lx := x
	for res in D.RES:
		var k: String = res["id"]
		if loot.has(k):
			var col := Game.res_col(k)
			U.draw_res(ci, k, Vector2(lx + 10, 170), 10, col)
			var t := U.fmt(loot[k])
			ci.draw_string_outline(font, Vector2(lx + 26, 178), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 5, Color(0, 0, 0, 0.7))
			ci.draw_string(font, Vector2(lx + 26, 178), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, col)
			lx += 40.0 + font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	# Active power-ups
	var px := x
	for k in active.keys():
		var pd: Dictionary = D.POWERS[k]
		var t := "%s %.0fs" % [pd["name"], active[k]]
		var tw := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 24
		ci.draw_rect(Rect2(px, 196, tw, 32), Color(pd["c"]).darkened(0.6))
		ci.draw_string(font, Vector2(px + 12, 219), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(pd["c"]))
		px += tw + 8
	if od > 0.0:
		var t := "Overdrive %.0fs" % od
		ci.draw_string(font, Vector2(px + 4, 219), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, U.AC)
	# Combo
	if combo >= 5:
		var ct := "%d combo" % combo
		var cs := 30 + mini(combo, 100) / 6
		var cw := font.get_string_size(ct, HORIZONTAL_ALIGNMENT_LEFT, -1, cs).x
		var a := clampf(combo_t / 1.6 * 2.0, 0.2, 1.0)
		ci.draw_string_outline(font, Vector2(W - cw - 24, 178), ct, HORIZONTAL_ALIGNMENT_LEFT, -1, cs, 6, Color(0, 0, 0, a * 0.8))
		ci.draw_string(font, Vector2(W - cw - 24, 178), ct, HORIZONTAL_ALIGNMENT_LEFT, -1, cs, Color(U.GOLD, a))
	# Banner
	if banner["life"] > 0.0:
		var a := clampf(banner["life"], 0.0, 1.0)
		var y := H * 0.3
		var tw := font.get_string_size(banner["t"], HORIZONTAL_ALIGNMENT_LEFT, -1, 50).x
		ci.draw_rect(Rect2(0, y - 60, W, 110), Color(0, 0, 0, 0.45 * a))
		ci.draw_string_outline(font, Vector2((W - tw) / 2.0, y), banner["t"], HORIZONTAL_ALIGNMENT_LEFT, -1, 50, 8, Color(0, 0, 0, a))
		ci.draw_string(font, Vector2((W - tw) / 2.0, y), banner["t"], HORIZONTAL_ALIGNMENT_LEFT, -1, 50, Color(banner["col"], a))
		ci.draw_string(font, Vector2(0, y + 38), banner["s"], HORIZONTAL_ALIGNMENT_CENTER, W, 24, Color(U.INK, a))


func _draw_ability(ci: Control, id: String) -> void:
	var c := ci.size / 2.0
	var col := Color(D.ABILITIES[id]["c"])
	var cd: float = cds.get(id, 0.0)
	var mx := float(D.ABILITIES[id]["cd"])
	ci.draw_circle(c, 50, Color(0, 0, 0, 0.55))
	if cd > 0.0:
		ci.draw_arc(c, 46, -PI / 2.0, -PI / 2.0 + TAU * (1.0 - cd / mx), 48, Color(col, 0.6), 6.0, true)
		U.draw_glyph(ci, {"seismic": "bomb", "overdrive": "spin", "ion": "bolt"}[id], c, 26, Color(col, 0.4))
		ci.draw_string(font, c + Vector2(-40, 12), "%d" % ceili(cd), HORIZONTAL_ALIGNMENT_CENTER, 80, 30, U.INK)
	else:
		U.ring(ci, c, 46, col, 5.0)
		U.draw_glyph(ci, {"seismic": "bomb", "overdrive": "spin", "ion": "bolt"}[id], c, 26, col)
