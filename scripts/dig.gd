extends Control
## The dig: one timed run in a cave layer.

const D = preload("res://scripts/data.gd")
const U = preload("res://scripts/util.gd")
const Painter = preload("res://scripts/painter.gd")
const PainterC = preload("res://scripts/painter_c.gd")
const CAVE = preload("res://shaders/cave.gdshader")
const FROST = preload("res://shaders/frost.gdshader")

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
var f_bold: Font
var f_disp: Font
var sat := 0.0
var trail: Array = []
var _sb := StyleBoxFlat.new()
var banner_in := 0.0
var kinds := {}
var jackpots := 0
var arts_found: Array = []
var levels := 0
var strikes: Array = []
var storm_t := 0.0
var thorn_t := 0.0
var sealed_shown := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	font = U.font("semi")
	f_bold = U.font("bold")
	f_disp = U.font("display")
	glow_tex = U.glow()
	_sb.anti_aliasing = true
	_sb.corner_detail = 10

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
	pause_btn.size = Vector2(84, 84)
	pause_btn.fn = func(ci):
		var c: Vector2 = ci.size / 2.0
		ci.draw_circle(c, 38, Color(U.PANEL, 0.82))
		U.ring(ci, c, 38, Color(1, 1, 1, 0.12), 2.0)
		U.draw_icon(ci, "pause", c, 32, U.INK)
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
	bg_mat.set_shader_parameter("light_col", U.AC)
	bg_mat.set_shader_parameter("light2_col", Color(B["accent"]))
	sat = U.safe(self).x
	pause_btn.position = Vector2(W - 100, 16 + sat)
	_build_abilities()
	for i in 46:
		motes.append({"p": Vector2(randf() * W, randf() * H), "v": Vector2(randf_range(-6, 6), randf_range(-16, -4)), "s": randf_range(1.0, 3.2), "ph": randf() * TAU})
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
		btn.position = Vector2(W / 2.0 - n * 60.0 + i * 120.0 + 8.0, H - 132 - U.safe(self).y)
		btn.fn = func(ci): _draw_ability(ci, id)
		btn.on_tap = func(): _use_ability(id)
		add_child(btn)
		ab_btns[id] = btn
		cds[id] = 0.0


# ---------------- input ----------------

func _input(e: InputEvent) -> void:
	if over or paused:
		return
	var off := Vector2(0, -110) if Game.setting("lift") else Vector2.ZERO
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
	return base * loop_hp() * (1.0 + 0.6 * progress / goal)


## Health multiplier for this point in the dig. Each boss you beat makes the
## next round tougher, and the steps get bigger the deeper you push.
func loop_hp() -> float:
	var ramp := pow(1.12, loop * loop)
	if biome == D.ABYSS:
		return pow(2.2, abyss_depth + loop) * ramp
	return pow(3.0, loop) * ramp


func drop_scale() -> float:
	if biome == D.ABYSS:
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
	var drift := Vector2.ZERO
	if t.has("drift"):
		drift = Vector2.from_angle(randf() * TAU) * randf_range(40.0, 70.0) * float(t["drift"])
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
		"explode": t.has("explode"), "split": int(t.get("split", 0)), "cell": t.has("cell"), "dead": false, "plate": false, "var": randi() % 3,
		"drift": drift, "blink": t.has("blink"), "thorn": t.has("thorn"), "jackpot": t.has("jackpot"), "child": t.get("child", "sporeling")}


func _free_spot(rad: float) -> Vector2:
	var pos := Vector2(W / 2.0, H / 2.0)
	for k in 14:
		pos = Vector2(randf_range(44, W - 44), randf_range(290 + sat, H - 180))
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
	elif biome > 0 and randf() * 100.0 < float(S["jack"]):
		type = "jackpot"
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
	var big := type != "cell" and type != "capsule" and type != "jackpot" and randf() * 100.0 < float(S["big"])
	var rk := make_rock(type, Vector2.ZERO, big)
	rk["p"] = _free_spot(rk["r"])
	if type == "capsule":
		var opts := ["overclock", "megabit", "goldrush"]
		for k in ["warp", "shock", "swarm", "nova", "storm", "prismatic", "blackhole"]:
			if float(S.get("pw_" + k, 0.0)) > 0.0:
				opts.append(k)
		rk["power"] = opts[randi() % opts.size()]
		rk["c"] = Color(D.POWERS[rk["power"]]["c"])
		rk["h"] = rk["c"].lightened(0.5)
	rocks.append(rk)


func _spawn_boss() -> void:
	var kind: String = B["boss"]
	var bd: Dictionary = D.BOSSES[kind]
	var hp := float(bd["hp"]) * float(B["hp"]) * loop_hp()
	var pts := PackedVector2Array()
	for i in 18:
		pts.append(Vector2.from_angle(TAU * i / 18.0) * randf_range(0.9, 1.02))
	boss = {"t": "boss", "kind": kind, "p": Vector2(W / 2.0, H * 0.38), "r": float(bd["r"]), "hp": hp, "max": hp, "mult": drop_scale(), "big": false,
		"rot": 0.0, "born": 0.0, "hit": 0.0, "burn": 0.0, "bdps": 0.0, "armor": 0.0, "regen": 0.0, "shape": "orb",
		"c": Color(bd["c"]), "h": Color(bd["h"]), "f": Color(bd["h"]), "hasf": false, "drop": {}, "v": Vector2.ZERO, "boss": true,
		"power": "", "pts": pts, "cracks": [], "fl": [], "explode": false, "split": 0, "cell": false, "dead": false, "plate": false,
		"timer": 0.0, "timer2": 0.0, "shield_a": 0.0, "phase": 0, "tele_at": 0.8, "heat": -1.0, "name": bd["name"],
		"drift": Vector2.ZERO, "blink": false, "thorn": false, "jackpot": false, "child": "", "var": 0}
	# Enraged: repeat bosses borrow mechanics from the Abyss as you go deeper.
	var extra := 0
	if kind == "abyss":
		extra = mini(2 + int((abyss_depth + loop) / 6), 4)
	elif loop >= 2:
		extra = mini(1 + int((loop - 2) / 4), 3)
	var pool: Array = D.ABYSS_MODS.filter(func(m): return not _mech(boss, m))
	pool.shuffle()
	boss["mods"] = pool.slice(0, extra)
	rocks.append(boss)
	if kind == "colossus" or "plates" in boss["mods"]:
		_add_plates(4, 0.07)
	elif kind == "constellation":
		_add_plates(3, 0.05, "comet", 60.0)
	elif kind == "firstkindler":
		_add_plates(4, 0.04, "kindlestone")
	var line: String = bd["line"]
	if kind != "abyss" and not boss["mods"].is_empty():
		line = "Enraged: " + ", ".join(boss["mods"].map(func(m): return MOD_NAMES[m]))
	show_banner(bd["name"] if loop == 0 else "%s  ·  round %d" % [bd["name"], loop + 1], line, Color(bd["h"]))
	Sfx.play("boss")
	Sfx.vibrate(120)
	shake = 14.0


func _add_plates(n: int, frac: float, look: String = "plate", gap: float = 34.0) -> void:
	for i in n:
		var pl := make_rock("magnetite", boss["p"], false)
		pl["plate"] = true
		pl["t"] = "plate"
		pl["look"] = look
		pl["gap"] = gap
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
	bg_mat.set_shader_parameter("time", elapsed)
	bg_mat.set_shader_parameter("glow", pulse * 0.4 + (0.3 if not boss.is_empty() else 0.0))
	bg_mat.set_shader_parameter("light_pos", P)
	bg_mat.set_shader_parameter("light_r", drill_rad() * 7.0 + 160.0)
	bg_mat.set_shader_parameter("light_e", 0.0 if over else 0.85 + pulse * 0.35 + (0.4 if od > 0.0 else 0.0))
	if not boss.is_empty():
		bg_mat.set_shader_parameter("light2_pos", boss["p"])
		bg_mat.set_shader_parameter("light2_col", boss["h"])
		bg_mat.set_shader_parameter("light2_e", 0.7 + 0.25 * sin(elapsed * 3.0))
	else:
		bg_mat.set_shader_parameter("light2_e", 0.0)
	if not over:
		trail.push_front(P)
		if trail.size() > 14:
			trail.pop_back()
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
	# Thorns: grinding a thorn rock (or standing in a boss's pull core) drains faster.
	var rad0 := drill_rad()
	var thorny := false
	for o in rocks:
		if o["thorn"] and not o["dead"] and o["p"].distance_to(P) < rad0 + o["r"] * 0.6:
			thorny = true
			break
	if thorny:
		drain *= 2.5
		thorn_t -= dt
		if thorn_t <= 0.0:
			thorn_t = 0.8
			_text(P + Vector2(0, -rad0 - 24), "Thorns", Color("ff6ad5"), 22)
	if not boss.is_empty() and _mech(boss, "pull") and boss["p"].distance_to(P) < boss["r"] * 0.9:
		drain *= 2.0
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

	# Thunderhead: lightning strikes a random rock every quarter second.
	if active.has("storm"):
		storm_t -= dt
		if storm_t <= 0.0 and rocks.size() > 0:
			storm_t = 0.25
			var r: Dictionary = rocks[randi() % rocks.size()]
			if not r["dead"]:
				zaps.append({"a": Vector2(r["p"].x + randf_range(-80, 80), 0), "b": r["p"], "life": 0.25, "max": 0.25, "c": Color("9fd6ff")})
				damage(r, float(S["dmg"]) * 6.0, "ability")

	# Rocks: growth, burning, regen, pull, plates, drifting.
	var pull := float(S["pull"])
	var hole := active.has("blackhole")
	for o in rocks.duplicate():
		if o["dead"]:
			continue
		o["born"] = minf(1.0, o["born"] + dt * 4.0)
		o["hit"] = maxf(0.0, o["hit"] - dt)
		if o["drift"] != Vector2.ZERO:
			o["p"] += o["drift"] * dt
			if o["p"].x < 30.0 or o["p"].x > W - 30.0:
				o["drift"].x *= -1.0
			if o["p"].y < 200.0 + sat or o["p"].y > H - 160.0:
				o["drift"].y *= -1.0
			o["p"] = Vector2(clampf(o["p"].x, 30.0, W - 30.0), clampf(o["p"].y, 200.0 + sat, H - 160.0))
		if o["v"] != Vector2.ZERO:
			o["p"] += o["v"] * dt
			o["v"] *= pow(0.08, dt)
			if o["v"].length() < 2.0:
				o["v"] = Vector2.ZERO
			o["p"] = Vector2(clampf(o["p"].x, 20, W - 20), clampf(o["p"].y, 170, H - 150))
		if hole and not o["boss"] and not o["plate"]:
			var dh: Vector2 = P - o["p"]
			if dh.length() > 6.0:
				o["p"] += dh.normalized() * minf(dh.length(), 320.0 * dt)
		if not boss.is_empty() and _mech(boss, "pull") and not o["boss"] and not o["plate"]:
			var db: Vector2 = boss["p"] - o["p"]
			if db.length() > boss["r"]:
				o["p"] += db.normalized() * 45.0 * dt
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
			o["p"] = boss["p"] + Vector2.from_angle(o["orbit"]) * (boss["r"] + float(o.get("gap", 34.0)))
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
		if _reflecting(o) and (src == "drill" or src == "drone"):
			# Prism shine: hits bounce back into the battery.
			if src == "drill":
				bat = maxf(0.1, bat - 0.06)
				if randf() < 0.12:
					_text(o["p"] + Vector2(0, -o["r"] - 22), "Reflected", Color("aaffd6"), 20)
			return
		d *= float(S["boss"])
		d *= _boss_shield(o, src)
		if d <= 0.0:
			return
	elif o["blink"] and src != "burn":
		# Void pods jump away the first time they are touched.
		o["blink"] = false
		rings.append({"p": o["p"], "r": o["r"], "to": o["r"] * 2.0, "life": 0.3, "max": 0.3, "c": o["h"], "w": 4.0})
		o["p"] = _free_spot(o["r"])
		o["born"] = 0.4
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
		if o["boss"] and _mech(o, "revive") and not o.get("revived", false):
			o["revived"] = true
			o["hp"] = o["max"] * 0.5
			o["born"] = 0.3
			shake = 18.0
			Sfx.play("boss", 0.8)
			rings.append({"p": o["p"], "r": o["r"], "to": o["r"] * 3.0, "life": 0.6, "max": 0.6, "c": o["h"], "w": 10.0})
			show_banner("It rises again", "Half its strength returns. Finish it.", o["h"])
			return
		_break(o, src)


## Which mechanics a boss uses. Act II bosses each add one; the First Kindler
## cycles through them by phase, and Abyss bosses roll two at random.
const MOD_NAMES := {"plates": "guard plates", "heat": "blast rings", "regen": "healing", "windows": "armour",
	"reflect": "mirror shine", "pull": "gravity", "revive": "second life", "thorns": "thorns", "strike": "lightning",
	"minions": "bone minions", "roam": "roaming"}


func _mech(o: Dictionary, m: String) -> bool:
	if m in o.get("mods", []):
		return true
	match o.get("kind", ""):
		"maw", "heart":
			return m == "heat"
		"titan":
			return m == "windows"
		"thornmother":
			return m == "thorns"
		"leviathan":
			return m == "strike" or m == "roam"
		"ossuary":
			return m == "revive" or m == "minions"
		"archon":
			return m == "reflect"
		"singularity":
			return m == "pull"
		"firstkindler":
			var ph := int(o.get("phase", 0))
			if m == "revive":
				return true
			if ph == 0:
				return m == "heat"
			if ph == 1:
				return m == "windows" or m == "thorns"
			return m == "reflect" or m == "strike"
		"abyss":
			return m in o.get("mods", [])
	return false


## Titan armour opens for 2.2s out of every 5.2s.
func _open(o: Dictionary) -> bool:
	return fmod(float(o["timer2"]), 5.2) > 3.0


## Archon shines for 2s out of every 7s (with a 0.7s warning before).
func _reflecting(o: Dictionary) -> bool:
	return _mech(o, "reflect") and fmod(float(o["timer"]), 7.0) > 5.0


func _boss_shield(o: Dictionary, src: String) -> float:
	var kind: String = o["kind"]
	var mods: Array = o.get("mods", [])
	if _mech(o, "windows") and not _open(o):
		if (src == "drill" or src == "drone") and randf() < 0.08:
			_text(o["p"] + Vector2(0, -o["r"] - 20), "Armoured. Wait for it to open", U.MUT, 18)
		return 0.0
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
	kinds[o["t"]] = int(kinds.get(o["t"], 0)) + 1
	progress += 3.0 if big else 1.0
	_xp((3.0 if big else 1.0) * (1.0 + biome * 0.5))
	var m: float = o["mult"] * float(S["res"]) * (1.0 + minf(combo * 0.5, float(S["combo"])) / 100.0)
	if active.has("goldrush"):
		m *= 3.0
	if active.has("prismatic"):
		m *= 5.0
	if o["jackpot"]:
		_jackpot(o, m)
		return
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
			var c := make_rock(o["child"], o["p"] + Vector2.from_angle(TAU * i / o["split"]) * o["r"], false)
			c["v"] = Vector2.from_angle(TAU * i / o["split"]) * 120.0
			rocks.append(c)
	if src != "zap" and float(S["chain"]) > 0.0:
		_chain(o["p"], int(S["chain_n"]))


## Jackpot: the layer's whole rock table pays out at once, many times over.
func _jackpot(o: Dictionary, m: float) -> void:
	jackpots += 1
	var pay := {}
	for r in B["rocks"]:
		for k in D.ROCKS[r[0]]["drop"].keys():
			pay[k] = float(pay.get(k, 0.0)) + float(D.ROCKS[r[0]]["drop"][k]) * m * 12.0
	var y := -10.0
	for k in pay.keys():
		_gain(k, pay[k])
		_text(o["p"] + Vector2(0, y), "+" + U.fmt(pay[k]), Game.res_col(k), 24)
		y -= 26.0
	_text(o["p"] + Vector2(0, y - 10.0), "JACKPOT", U.GOLD, 40)
	_xp(25.0 * (1.0 + biome * 0.5))
	shake = maxf(shake, 12.0)
	Sfx.play("win", 1.3)
	Sfx.vibrate(90)
	for i in 3:
		rings.append({"p": o["p"], "r": 10.0 + i * 20.0, "to": 220.0 + i * 60.0, "life": 0.5 + i * 0.15, "max": 0.5 + i * 0.15, "c": U.GOLD, "w": 6.0})
	for i in 40:
		chips.append({"p": o["p"], "v": Vector2.from_angle(randf() * TAU) * randf_range(150, 420) + Vector2(0, -120), "life": randf_range(0.6, 1.1), "max": 1.1,
			"c": U.GOLD if randf() < 0.6 else Color("fff2b0"), "s": randf_range(4, 8), "rot": randf() * TAU})


## Rig experience. Levelling up mid-dig applies straight away.
func _xp(a: float) -> void:
	var ups := Game.add_xp(a)
	if ups > 0:
		levels += ups
		var keep_bat := bat
		S = Game.stats().duplicate()
		bat = keep_bat
		show_banner("Rig level %d" % int(Game.s["lvl"]), "+%d%% damage, +%d%% resources" % [int(D.LVL_DMG), int(D.LVL_RES)], U.GOLD)
		Sfx.play("feat")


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
		"constellation":
			var ph := 2 - int(o["hp"] / o["max"] * 3.0)
			if ph > o["phase"]:
				o["phase"] = ph
				_add_plates(3, 0.05, "comet", 60.0)
				show_banner("New stars ignite", "Put them out to reach the core.", o["h"])
		"firstkindler":
			var ph := clampi(2 - int(o["hp"] / o["max"] * 3.0), 0, 2)
			if ph > o["phase"]:
				o["phase"] = ph
				_add_plates(3, 0.04, "kindlestone")
				show_banner("The First Kindler shifts", ["", "Armour and thorns. Strike when it opens.", "It reflects and calls the storm."][ph], o["h"])
	if not o.has("timer2"):
		o["timer2"] = 0.0
	if _mech(o, "windows") and not _mech(o, "heat"):
		o["timer2"] += dt
	if _mech(o, "heat"):
		_heat(o, dt)
	if "regen" in mods and o["burn"] <= 0.0:
		o["hp"] = minf(o["max"], o["hp"] + o["max"] * 0.02 * dt)
	if _mech(o, "roam"):
		var tt: float = o["timer"]
		o["p"] = Vector2(W / 2.0 + sin(tt * 0.55) * W * 0.3, H * 0.42 + sin(tt * 0.9) * H * 0.14)
	if _mech(o, "pull"):
		var dp: Vector2 = o["p"] - P
		if dp.length() > 8.0:
			P = _clampp(P + dp.normalized() * minf(dp.length(), 130.0 * dt))
	if _mech(o, "thorns") or _mech(o, "minions"):
		o["spawn_t"] = float(o.get("spawn_t", 0.0)) + dt
		if o["spawn_t"] > 2.6:
			o["spawn_t"] = 0.0
			var kind2 := "thorn" if _mech(o, "thorns") else "bonelet"
			var n := 0
			for r in rocks:
				if r["t"] == kind2:
					n += 1
			if n < 10:
				for i in 2:
					var c := make_rock(kind2, o["p"] + Vector2.from_angle(randf() * TAU) * (o["r"] + 40.0), false)
					c["v"] = Vector2.from_angle(randf() * TAU) * 180.0
					rocks.append(c)
	if _mech(o, "strike"):
		o["strike_t"] = float(o.get("strike_t", 0.0)) + dt
		if o["strike_t"] > 3.4:
			o["strike_t"] = 0.0
			strikes.append({"p": P, "t": 1.1, "max": 1.1})
			Sfx.play("alarm", 1.4, -4.0)
	for st in strikes.duplicate():
		st["t"] -= dt
		if st["t"] <= 0.0:
			strikes.erase(st)
			zaps.append({"a": Vector2(st["p"].x + randf_range(-40, 40), 0), "b": st["p"], "life": 0.35, "max": 0.35, "c": Color("bfe6ff")})
			rings.append({"p": st["p"], "r": 10.0, "to": 110.0, "life": 0.35, "max": 0.35, "c": Color("9fd6ff"), "w": 8.0})
			Sfx.play("zap", 0.6)
			shake = maxf(shake, 8.0)
			if P.distance_to(st["p"]) < 100.0:
				bat = maxf(0.1, bat - 2.5)
				_text(P + Vector2(0, -60), "-2.5s", U.BAD, 30)
				Sfx.vibrate(100)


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
	strikes.clear()
	for r in rocks.duplicate():
		if r["t"] == "thorn" and biome != 10 or r["t"] == "bonelet":
			rocks.erase(r)
	_xp(30.0 * (1.0 + biome * 0.8) * (1.0 + loop * 0.25))
	var st: Dictionary = Game.s["stats"]
	st["enraged"] = maxi(int(st.get("enraged", 0)), o.get("mods", []).size() if o["kind"] != "abyss" else 0)
	var new_stars := Game.record_depth(biome, bosses_killed)
	if new_stars > 0:
		var ns := Game.stars(biome)
		_text(o["p"] + Vector2(0, -70), "Depth star %d of 5" % ns, U.GOLD, 34)
		Sfx.play("feat", 1.2)
	var times := int(Game.s["bosses"].get(o["kind"], 0))
	Game.s["bosses"][o["kind"]] = times + 1
	if times == 0 or randf() * 100.0 < 30.0 + float(S["art"]) + (10.0 if biome == D.ABYSS else 0.0):
		_artifact_drop(o)
	if biome == D.ABYSS:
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
		var top := int(Game.s["biomes"]) - 1
		if Game.gate_ready() and Game.unlock_next_biome(top):
			var nxt: Dictionary = D.BIOMES[top + 1]
			new_layer = nxt["name"]
			if top == D.HEART:
				story_keys.append("ending")
			elif top == D.FINAL:
				story_keys.append("finale")
			else:
				story_keys.append("b%d" % (top + 1))
			if top == 0:
				story_keys.append("vault")
			show_banner("New layer: " + nxt["name"], "Choose it before your next dig.", Color(nxt["accent"]))
		elif biome == top and top + 1 < D.BIOMES.size() and not sealed_shown:
			sealed_shown = true
			var nxt2: Dictionary = D.BIOMES[top + 1]
			show_banner(nxt2["name"] + " is sealed", "Needs %d depth stars. You have %d." % [Game.star_gate(top + 1), Game.total_stars()], Color(nxt2["accent"]))
		else:
			show_banner("Depth %d" % (loop + 1), "The rock gets tougher and richer.", Color(B["accent"]))
	_text(o["p"], bd["name"] + " defeated", Color(bd["h"]), 30)


func _artifact_drop(o: Dictionary) -> void:
	var got := Game.roll_artifact()
	arts_found.append(got)
	var a := Game.artifact(got["id"])
	var col := Color(D.RARITY[a["r"]]["c"])
	var what := "New artifact" if got["new"] else ("Melted down" if not got["melt"].is_empty() else "Artifact +1 star")
	_text(o["p"] + Vector2(0, 40), "%s: %s" % [what, a["n"]], col, 26)
	rings.append({"p": o["p"], "r": 20.0, "to": 260.0, "life": 0.7, "max": 0.7, "c": col, "w": 6.0})
	Sfx.play("feat")


# ---------------- ending ----------------

func _end(reason: String) -> void:
	if over:
		return
	over = true
	var result := {"biome": biome, "loot": loot, "rocks": broke, "bosses": bosses_killed, "powers": powers_n, "cells": cells_n,
		"combo": best_combo, "time": elapsed, "reason": reason, "story": story_keys, "new_layer": new_layer, "depth": loop,
		"kinds": kinds, "jackpots": jackpots, "arts": arts_found, "levels": levels}
	Game.record_run(result)
	_show_results(result)


func _open_pause() -> void:
	if over or paused:
		return
	paused = true
	overlay = _panel_overlay("Paused", "Battery left %.1fs  ·  %s" % [bat, B["name"]])
	var box: VBoxContainer = overlay.get_meta("box")
	_add_btn(box, "Resume", _resume, true)
	_add_btn(box, "End dig and keep loot", _end_early, false)


func _resume() -> void:
	paused = false
	if is_instance_valid(overlay):
		overlay.queue_free()


func _end_early() -> void:
	_resume()
	_end("Dig ended")


func _panel_overlay(title: String, sub: String = "") -> Control:
	var dim := ColorRect.new()
	dim.color = Color.WHITE
	var fm := ShaderMaterial.new()
	fm.shader = FROST
	dim.material = fm
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(minf(600, W - 48), 0)
	var sb := U.glass(36, 34, 0.9, Color(1, 1, 1, 0.12))
	sb.content_margin_top = 34
	sb.content_margin_bottom = 30
	panel.add_theme_stylebox_override("panel", sb)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	panel.add_child(box)
	var t := Label.new()
	t.text = title.to_upper()
	t.add_theme_font_override("font", f_disp)
	t.add_theme_font_size_override("font_size", 40)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)
	if sub != "":
		var s := Label.new()
		s.text = sub
		s.add_theme_color_override("font_color", U.MUT)
		s.add_theme_font_size_override("font_size", 24)
		s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(s)
	dim.set_meta("box", box)
	dim.modulate.a = 0.0
	panel.pivot_offset = Vector2(panel.custom_minimum_size.x / 2.0, 200)
	panel.scale = Vector2(0.94, 0.94)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(dim, "modulate:a", 1.0, 0.2)
	tw.tween_property(panel, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return dim


func _add_btn(box: Container, text: String, cb: Callable, primary: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 96)
	if primary:
		b.theme_type_variation = "Primary"
		b.add_theme_font_size_override("font_size", 32)
	b.pressed.connect(func(): Sfx.play("ui"); cb.call())
	box.add_child(b)
	return b


## Artifacts found this dig, one compact chip per artifact (duplicates merged).
func _artifact_list(box: VBoxContainer, arts: Array) -> void:
	var order: Array = []
	var info := {}
	var melted := {}
	for got in arts:
		var id: String = got["id"]
		if not info.has(id):
			order.append(id)
			info[id] = {"n": 0, "new": false, "stars": 0}
		info[id]["n"] += 1
		info[id]["new"] = info[id]["new"] or got["new"]
		info[id]["stars"] = maxi(int(info[id]["stars"]), int(got["stars"]))
		for k in got["melt"].keys():
			melted[k] = float(melted.get(k, 0.0)) + float(got["melt"][k])
	var rank := {"legendary": 0, "epic": 1, "rare": 2, "common": 3}
	order.sort_custom(func(x, y): return rank[Game.artifact(x)["r"]] < rank[Game.artifact(y)["r"]])
	var head := Label.new()
	head.text = "%d artifact%s found" % [arts.size(), "" if arts.size() == 1 else "s"]
	head.add_theme_font_override("font", f_bold)
	head.add_theme_font_size_override("font_size", 26)
	head.add_theme_color_override("font_color", U.GOLD)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(head)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for id in order:
		var a := Game.artifact(id)
		var col := Color(D.RARITY[a["r"]]["c"])
		var it: Dictionary = info[id]
		var ap := PanelContainer.new()
		ap.mouse_filter = Control.MOUSE_FILTER_PASS
		ap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ap.add_theme_stylebox_override("panel", U.box(Color(col, 0.1), Color(col, 0.45), 16, 2, 8))
		var ah := HBoxContainer.new()
		ah.add_theme_constant_override("separation", 8)
		ap.add_child(ah)
		var ai := TextureRect.new()
		ai.texture = U.icon(a["i"])
		ai.custom_minimum_size = Vector2(30, 30)
		ai.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ai.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ai.modulate = col
		ah.add_child(ai)
		var av := VBoxContainer.new()
		av.add_theme_constant_override("separation", -4)
		av.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var an := Label.new()
		an.text = a["n"] + ("  x%d" % it["n"] if it["n"] > 1 else "")
		an.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		an.clip_text = true
		an.add_theme_font_override("font", f_bold)
		an.add_theme_font_size_override("font_size", 20)
		an.add_theme_color_override("font_color", col)
		av.add_child(an)
		var sub := Label.new()
		sub.text = ("New · " if it["new"] else "") + "%d/%d stars" % [int(it["stars"]), D.ART_STARS]
		sub.add_theme_font_size_override("font_size", 17)
		sub.add_theme_color_override("font_color", U.MUT)
		av.add_child(sub)
		ah.add_child(av)
		grid.add_child(ap)
	box.add_child(grid)
	if not melted.is_empty():
		var parts := []
		for k in melted.keys():
			parts.append("%s %s" % [U.fmt(melted[k]), Game.res_info(k)["name"].to_lower()])
		var ml := Label.new()
		ml.text = "Already perfect ones melted into " + ", ".join(parts)
		ml.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ml.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ml.add_theme_font_size_override("font_size", 19)
		ml.add_theme_color_override("font_color", U.MUT)
		box.add_child(ml)


func _fit_scroll(sc: ScrollContainer, body: Control) -> void:
	sc.custom_minimum_size.y = minf(body.get_combined_minimum_size().y, H - 430.0)
	for c in body.find_children("*", "Control", true, false):
		if c.mouse_filter == Control.MOUSE_FILTER_STOP:
			c.mouse_filter = Control.MOUSE_FILTER_PASS


func _stat_chip(parent: Container, ic: String, text: String, col: Color) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", U.box(Color(1, 1, 1, 0.05), Color(1, 1, 1, 0.07), 20, 1, 14))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	p.add_child(h)
	var tr := TextureRect.new()
	tr.texture = U.icon(ic)
	tr.custom_minimum_size = Vector2(28, 28)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.modulate = col
	h.add_child(tr)
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 23)
	h.add_child(l)
	parent.add_child(p)


func _show_results(r: Dictionary) -> void:
	await get_tree().create_timer(0.6).timeout
	var ov := _panel_overlay(r["reason"], "%s  ·  %s" % [B["name"], U.fmt_time(r["time"])])
	var outer: VBoxContainer = ov.get_meta("box")
	# Everything between the title and the Back button scrolls, so the button
	# is always on screen however much a dig found.
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(sc)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(box)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 12)
	var any := false
	for res in D.RES:
		var k: String = res["id"]
		if loot.has(k) and float(loot[k]) > 0.0:
			any = true
			var p := PanelContainer.new()
			p.add_theme_stylebox_override("panel", U.box(Color(Game.res_col(k), 0.08), Color(Game.res_col(k), 0.3), 22, 2, 12))
			p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 8)
			p.add_child(row)
			var ic := TextureRect.new()
			ic.texture = U.res_tex(k)
			ic.custom_minimum_size = Vector2(54, 54)
			ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			row.add_child(ic)
			var v := VBoxContainer.new()
			v.add_theme_constant_override("separation", -4)
			var l := Label.new()
			l.text = "+" + U.fmt(loot[k])
			l.add_theme_font_override("font", f_bold)
			l.add_theme_font_size_override("font_size", 32)
			l.add_theme_color_override("font_color", Game.res_col(k))
			v.add_child(l)
			var n := Label.new()
			n.text = res["name"]
			n.add_theme_font_size_override("font_size", 19)
			n.add_theme_color_override("font_color", U.MUT)
			v.add_child(n)
			row.add_child(v)
			grid.add_child(p)
	if any:
		box.add_child(grid)
	var chips := HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 10)
	chips.add_theme_constant_override("v_separation", 10)
	chips.alignment = FlowContainer.ALIGNMENT_CENTER
	_stat_chip(chips, "pickaxe", "%d rocks" % r["rocks"], U.INK)
	_stat_chip(chips, "zap", "Combo %d" % r["combo"], U.GOLD)
	if r["bosses"] > 0:
		_stat_chip(chips, "skull", "%d boss%s" % [r["bosses"], "es" if r["bosses"] > 1 else ""], U.BAD)
	if r["cells"] > 0:
		_stat_chip(chips, "battery-plus", "%d cells" % r["cells"], U.GOOD)
	if r["jackpots"] > 0:
		_stat_chip(chips, "coins", "%d jackpot%s" % [r["jackpots"], "s" if r["jackpots"] > 1 else ""], U.GOLD)
	if r["levels"] > 0:
		_stat_chip(chips, "trending-up", "Rig level %d" % int(Game.s["lvl"]), U.GOLD)
	box.add_child(chips)
	if not r["arts"].is_empty():
		_artifact_list(box, r["arts"])
	if r["new_layer"] != "":
		var nl := Label.new()
		nl.text = "New layer unlocked: " + r["new_layer"]
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nl.add_theme_color_override("font_color", U.GOLD)
		nl.add_theme_font_override("font", f_bold)
		nl.add_theme_font_size_override("font_size", 28)
		nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(nl)
	_fit_scroll.call_deferred(sc, box)
	var back := _add_btn(outer, "Back to base", func(): pass, true)
	back.pressed.connect(func():
		back.disabled = true
		finished.emit(r))


# ---------------- effects ----------------

func _text(p: Vector2, t: String, c: Color, sz: int) -> void:
	if texts.size() > 60:
		texts.pop_front()
	texts.append({"p": p, "t": t, "c": c, "s": sz, "life": 0.9, "max": 0.9})


func show_banner(t: String, s: String, c: Color) -> void:
	banner = {"t": t, "s": s, "life": 3.0, "col": c}
	banner_in = 0.0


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


	banner_in += dt


# ---------------- drawing ----------------

const GLOW_TYPES := ["crystal", "ember", "magma", "frost", "heartstone", "spore", "relic", "geode", "vein", "sporeling", "glacite", "quartz"]


func _half(o: Dictionary) -> float:
	if o["boss"]:
		return o["r"] * 1.32
	if o["plate"]:
		return 30.0
	return o["r"] * 1.32


func _tex_of(o: Dictionary) -> Texture2D:
	if o["boss"]:
		return U.boss_tex(o["kind"])
	if o["plate"]:
		return U.rock_tex(o.get("look", "plate"), 0)
	return U.rock_tex(o["t"], int(o.get("var", 0)))


func _draw_pos(o: Dictionary) -> Vector2:
	if o["boss"]:
		return o["p"] + Vector2(0, sin(elapsed * 1.6) * 5.0)
	return o["p"]


func _rbox(ci: CanvasItem, r: Rect2, col: Color, rad: float, border: Color = Color(0, 0, 0, 0), bw: int = 0) -> void:
	_sb.bg_color = col
	_sb.border_color = border
	_sb.set_border_width_all(bw)
	_sb.set_corner_radius_all(int(rad))
	_sb.shadow_size = 0
	ci.draw_style_box(_sb, r)


func _bar(ci: CanvasItem, r: Rect2, frac: float, col: Color) -> void:
	_rbox(ci, r, Color(0, 0, 0, 0.5), r.size.y / 2.0)
	if frac > 0.0:
		var w := maxf(r.size.y, r.size.x * clampf(frac, 0.0, 1.0))
		_rbox(ci, Rect2(r.position, Vector2(w, r.size.y)), col, r.size.y / 2.0)
		_rbox(ci, Rect2(r.position + Vector2(2, 1), Vector2(maxf(0.0, w - 4), r.size.y * 0.35)), Color(1, 1, 1, 0.25), r.size.y * 0.2)


func _draw_rocks(ci: CanvasItem) -> void:
	if S.is_empty():
		return
	# Soft contact shadows first, so no rock's shadow lands on another rock.
	for o in rocks:
		var k: float = ease(o["born"], 0.4)
		var h := _half(o) * k
		var p := _draw_pos(o)
		ci.draw_texture_rect(glow_tex, Rect2(p + Vector2(-h * 0.95, -h * 0.15 + h * 0.35), Vector2(h * 1.9, h * 1.25)), false, Color(0, 0, 0, 0.6))
	for o in rocks:
		_draw_rock(ci, o)
	var ct := U.rock_tex("chunk", 0)
	for c in chips:
		var a := clampf(c["life"] / c["max"] * 2.0, 0.0, 1.0)
		var s: float = c["s"] * 1.5
		ci.draw_set_transform(c["p"], c["rot"], Vector2.ONE)
		ci.draw_texture_rect(ct, Rect2(-s, -s, s * 2.0, s * 2.0), false, Color(c["c"].lightened(0.15), a))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if not over:
		_draw_drill(ci)


func _draw_rock(ci: CanvasItem, o: Dictionary) -> void:
	var k: float = ease(o["born"], 0.4)
	var pos := _draw_pos(o)
	var hk: float = clampf(o["hit"] / 0.12, 0.0, 1.0)
	var sq := 1.0 + hk * 0.09
	var h := _half(o) * k
	var tex := _tex_of(o)
	var mod := Color.WHITE
	if o["power"] != "":
		mod = Color(o["c"]).lerp(Color.WHITE, 0.3)
	elif o["plate"]:
		mod = Color(o["h"]).lerp(Color.WHITE, 0.55)
	if o["burn"] > 0.0:
		mod *= Color(1.0, 0.78, 0.66)
	var sz := Vector2(h * 2.0 * sq, h * 2.0 / sq)
	if tex:
		ci.draw_texture_rect(tex, Rect2(pos - sz / 2.0, sz), false, mod)
	else:
		ci.draw_circle(pos, h * 0.7, o["c"])
	if o["boss"]:
		_draw_boss(ci, o)
	elif o["power"] != "":
		var ic := {"overclock": "refresh-cw", "megabit": "circle-dot", "goldrush": "coins", "warp": "hourglass", "shock": "activity", "swarm": "orbit", "nova": "sparkles"}
		U.draw_icon(ci, ic.get(o["power"], "sparkles"), pos, h * 0.72, Color(1, 1, 1, 0.95))
	if (o["big"] or o["plate"]) and o["hp"] < o["max"]:
		var w: float = maxf(48.0, o["r"] * 1.5)
		_bar(ci, Rect2(pos.x - w / 2.0, pos.y + h * 0.8, w, 7), o["hp"] / o["max"], o["h"])


func _draw_boss(ci: CanvasItem, o: Dictionary) -> void:
	var pos := _draw_pos(o)
	var r: float = o["r"] * ease(o["born"], 0.4)
	if o["kind"] == "sentinel":
		var a0: float = o["shield_a"]
		ci.draw_arc(pos, r + 26.0, a0 - 1.2, a0 + 1.2, 40, Color("f2d9a0"), 12.0, true)
		ci.draw_arc(pos, r + 40.0, a0 - 1.0, a0 + 1.0, 40, Color("f2d9a0", 0.5), 3.0, true)
	if _mech(o, "windows"):
		var open := _open(o)
		var segs := 8
		var spin: float = elapsed * (0.2 if open else 0.6)
		for i in segs:
			var a := spin + TAU * i / segs
			var gapw := 0.18 if open else 0.04
			ci.draw_arc(pos, r + 20.0, a + gapw, a + TAU / segs - gapw, 12, Color("f0c860") if open else Color("6a6458"), 9.0 if open else 14.0, true)
		if open:
			ci.draw_arc(pos, r + 34.0, 0, TAU, 64, Color("ffe08a", 0.5 + 0.3 * sin(elapsed * 12.0)), 3.0, true)
	if _mech(o, "reflect"):
		var t := fmod(float(o["timer"]), 7.0)
		if t > 4.3:
			var on := t > 5.0
			var k2 := 1.0 if on else (t - 4.3) / 0.7
			for i in 6:
				var a := elapsed * 1.5 + TAU * i / 6.0
				ci.draw_arc(pos, r + 18.0 + 8.0 * sin(elapsed * 8.0 + i), a, a + 0.7, 10, Color("e8fff6", 0.35 + 0.6 * k2), 8.0 if on else 3.0, true)
	if _mech(o, "pull"):
		for i in 4:
			var rr := fmod(elapsed * 90.0 + i * 70.0, 280.0)
			ci.draw_arc(pos, r + 280.0 - rr, 0, TAU, 64, Color("8a6cff", 0.25 * rr / 280.0), 2.0, true)
	if o["heat"] >= 0.0:
		var k: float = o["heat"] / 1.3
		var rr: float = o["r"] + 170.0
		var dash := 36
		for i in dash:
			var a := TAU * i / dash + elapsed
			ci.draw_arc(pos, rr, a, a + TAU / dash * 0.55, 4, Color(1, 0.4, 0.2, 0.35 + 0.55 * k), 3.0 + 5.0 * k, true)
		ci.draw_circle(pos, rr * k, Color(1, 0.35, 0.15, 0.1))


func _draw_drill(ci: CanvasItem) -> void:
	var rr := drill_rad() * (1.0 + pulse * 0.06)
	var col := U.AC if od <= 0.0 else Color("b8fff6")
	ci.draw_circle(P, rr, Color(col, 0.05 + pulse * 0.04))
	for i in 6:
		var a0 := ang * 0.5 + TAU * i / 6.0
		ci.draw_arc(P, rr, a0, a0 + TAU / 6.0 * 0.72, 18, Color(col, 0.9), 3.0, true)
	for i in 36:
		var a := -ang * 0.35 + TAU * i / 36.0
		var d := Vector2.from_angle(a)
		var long := i % 9 == 0
		ci.draw_line(P + d * (rr - 7.0 - (5.0 if long else 0.0)), P + d * (rr - 4.0), Color(col, 0.6 if long else 0.25), 2.0, true)
	var dt := U.art("res://art/ui/drill.png")
	var hs := clampf(rr * 0.6, 24.0, 52.0)
	ci.draw_set_transform(P, ang * 2.2, Vector2.ONE)
	if dt:
		ci.draw_texture_rect(dt, Rect2(-hs, -hs, hs * 2.0, hs * 2.0), false)
	var drt := U.art("res://art/ui/drone.png")
	for dp in drone_pos():
		ci.draw_set_transform(dp, ang * 3.0, Vector2.ONE)
		if drt:
			ci.draw_texture_rect(drt, Rect2(-19, -19, 38, 38), false)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_glow(ci: CanvasItem) -> void:
	if S.is_empty():
		return
	var acc := Color(B["accent"])
	# Lightning strike markers: shrinking ring where the bolt will land.
	for st in strikes:
		var k: float = 1.0 - st["t"] / st["max"]
		ci.draw_arc(st["p"], 100.0, 0, TAU, 48, Color(0.6, 0.85, 1.0, 0.25 + 0.5 * k), 3.0 + 4.0 * k, true)
		ci.draw_circle(st["p"], 100.0 * k, Color(0.5, 0.8, 1.0, 0.08 + 0.12 * k))
	for o in rocks:
		if o["jackpot"] and not o["dead"]:
			var gp := _draw_pos(o)
			var gr: float = o["r"] * (2.6 + 0.3 * sin(elapsed * 5.0))
			ci.draw_texture_rect(glow_tex, Rect2(gp - Vector2(gr, gr), Vector2(gr, gr) * 2.0), false, Color(1.0, 0.85, 0.3, 0.55))
	for m in motes:
		var tw := 0.5 + 0.5 * sin(elapsed * 2.0 + m["ph"])
		var s: float = m["s"] * 3.0
		ci.draw_texture_rect(glow_tex, Rect2(m["p"] - Vector2(s, s), Vector2(s, s) * 2.0), false, Color(acc, 0.12 + 0.18 * tw))
	if not over:
		for i in range(trail.size() - 1):
			var a := 1.0 - float(i) / trail.size()
			ci.draw_line(trail[i], trail[i + 1], Color(U.AC, 0.22 * a), drill_rad() * 0.5 * a + 2.0, true)
		var rr := drill_rad() * 2.6
		ci.draw_texture_rect(glow_tex, Rect2(P - Vector2(rr, rr), Vector2(rr, rr) * 2.0), false, Color(U.AC, 0.22 + pulse * 0.2 + (0.2 if od > 0.0 else 0.0)))
		ci.draw_texture_rect(glow_tex, Rect2(P - Vector2(26, 26), Vector2(52, 52)), false, Color(0.7, 1, 0.97, 0.5))
		for dp in drone_pos():
			ci.draw_texture_rect(glow_tex, Rect2(dp - Vector2(22, 22), Vector2(44, 44)), false, Color(U.AC2, 0.45))
	for o in rocks:
		var pos := _draw_pos(o)
		var h := _half(o) * float(o["born"])
		var gc := Color(0, 0, 0, 0)
		var gs := 1.5
		if o["boss"]:
			gc = Color(o["h"], 0.35 + 0.12 * sin(elapsed * 3.0))
			gs = 1.6
		elif o["power"] != "" or o["cell"]:
			gc = Color(o["c"], 0.5 + 0.25 * sin(elapsed * 6.0))
			gs = 1.8
		elif o["t"] in GLOW_TYPES:
			gc = Color(o["h"], 0.2)
		if o["burn"] > 0.0:
			gc = Color(1, 0.45, 0.15, 0.45)
		if gc.a > 0.0:
			var s := h * gs
			ci.draw_texture_rect(glow_tex, Rect2(pos - Vector2(s, s), Vector2(s, s) * 2.0), false, gc)
		if o["armor"] > 0.0:
			U.ring(ci, pos, h * 0.82, Color(0.7, 0.9, 1.0, 0.18), 2.0)
		var hk: float = clampf(o["hit"] / 0.12, 0.0, 1.0)
		if hk > 0.0:
			var tex := _tex_of(o)
			var sq := 1.0 + hk * 0.09
			var sz := Vector2(h * 2.0 * sq, h * 2.0 / sq)
			if tex:
				ci.draw_texture_rect(tex, Rect2(pos - sz / 2.0, sz), false, Color(1, 1, 1, hk * 0.45))
		if o["boss"] and o["heat"] >= 0.0:
			var k: float = o["heat"] / 1.3
			var rr2: float = o["r"] + 170.0
			ci.draw_texture_rect(glow_tex, Rect2(pos - Vector2(rr2, rr2), Vector2(rr2, rr2) * 2.0), false, Color(1, 0.35, 0.1, 0.12 + 0.2 * k))
	for c in sparks:
		var a: float = c["life"] / c["max"]
		var s: float = c["s"] * a * 1.3
		ci.draw_texture_rect(glow_tex, Rect2(c["p"] - Vector2(s, s), Vector2(s, s) * 2.0), false, Color(c["c"], a))
	for z in zaps:
		var a: float = z["life"] / z["max"]
		var pts := PackedVector2Array([z["a"]])
		for i in range(1, 8):
			var k := i / 8.0
			pts.append(z["a"].lerp(z["b"], k) + Vector2(randf_range(-13, 13), randf_range(-13, 13)))
		pts.append(z["b"])
		ci.draw_polyline(pts, Color(z["c"], a * 0.25), 12.0, true)
		ci.draw_polyline(pts, Color(z["c"], a), 3.5, true)
		ci.draw_polyline(pts, Color(1, 1, 1, a), 1.5, true)
		ci.draw_texture_rect(glow_tex, Rect2(z["b"] - Vector2(28, 28), Vector2(56, 56)), false, Color(z["c"], a * 0.8))
	for r in rings:
		var k: float = 1.0 - r["life"] / r["max"]
		var rad: float = lerpf(r["r"], r["to"], ease(k, 0.4))
		ci.draw_arc(r["p"], rad, 0, TAU, 72, Color(r["c"], (1.0 - k) * 0.9), r["w"] * (1.0 - k * 0.5), true)
		ci.draw_arc(r["p"], rad * 0.96, 0, TAU, 72, Color(r["c"], (1.0 - k) * 0.25), r["w"] * 3.0 * (1.0 - k), true)


func _draw_text(ci: CanvasItem) -> void:
	if S.is_empty():
		return
	for t in texts:
		var life: float = t["life"] / t["max"]
		var a := clampf(life * 2.0, 0.0, 1.0)
		var pop := 1.0 + maxf(0.0, (life - 0.8) * 2.0)
		var sz := int(float(t["s"]) * pop)
		var w := f_bold.get_string_size(t["t"], HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
		var p: Vector2 = t["p"] - Vector2(w / 2.0, 0)
		ci.draw_string_outline(f_bold, p, t["t"], HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 7, Color(0.02, 0.03, 0.06, a * 0.85))
		ci.draw_string(f_bold, p, t["t"], HORIZONTAL_ALIGNMENT_LEFT, -1, sz, Color(t["c"], a))


func _draw_hud(ci: CanvasItem) -> void:
	if S.is_empty():
		return
	var top := 16.0 + sat
	var x := 16.0
	var cw := W - 32.0 - 96.0
	# Battery card.
	var frac := clampf(bat / maxf(bat_max, 0.01), 0.0, 1.0)
	var low := bat <= 3.0
	var bcol := U.AC if not low else U.BAD.lerp(Color.WHITE, 0.35 + 0.35 * sin(elapsed * 14.0))
	_rbox(ci, Rect2(x, top, cw, 84), Color(U.PANEL, 0.78), 26, Color(1, 1, 1, 0.1), 2)
	U.draw_icon(ci, "battery-charging", Vector2(x + 38, top + 34), 32, bcol)
	var bt := "%.1f" % bat
	ci.draw_string(f_disp, Vector2(x + 66, top + 48), bt, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, U.INK)
	var bw := f_disp.get_string_size(bt, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x
	ci.draw_string(font, Vector2(x + 70 + bw, top + 47), "s", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, U.MUT)
	var drain := 1.0 + elapsed * float(S["drain"])
	var dlab := "TIME WARP" if active.has("warp") else ("STASIS" if elapsed < float(S["stasis"]) else "DRAIN x%.1f" % drain)
	var dcol := U.GOOD if dlab != "DRAIN x%.1f" % drain else (U.MUT if drain < 2.0 else U.BAD)
	ci.draw_string(f_bold, Vector2(x, top + 44), dlab, HORIZONTAL_ALIGNMENT_RIGHT, cw - 22, 19, dcol)
	_bar(ci, Rect2(x + 22, top + 62, cw - 44, 9), frac, bcol)
	# Depth or boss.
	var y := top + 104.0
	if boss.is_empty():
		var pf := clampf(progress / goal, 0.0, 1.0)
		var lab := ("ABYSS DEPTH %d" % (abyss_depth + 1)) if biome == D.ABYSS else ("DEPTH %d" % (loop + 1))
		ci.draw_string(f_bold, Vector2(x + 6, y + 6), lab, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, U.INK)
		if pf > 0.75:
			var a := 0.55 + 0.45 * sin(elapsed * 6.0)
			ci.draw_string(f_bold, Vector2(x, y + 6), "GUARDIAN NEAR", HORIZONTAL_ALIGNMENT_RIGHT, W - 2.0 * x - 6.0, 19, Color(U.BAD, a))
		_bar(ci, Rect2(x + 6, y + 16, W - 2.0 * x - 12.0, 7), pf, Color(B["accent"]))
	else:
		var bf: float = clampf(boss["hp"] / boss["max"], 0.0, 1.0)
		ci.draw_string(f_bold, Vector2(x + 6, y + 6), str(boss["name"]).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, boss["h"])
		ci.draw_string(f_bold, Vector2(x, y + 6), "%d%%" % int(ceil(bf * 100.0)), HORIZONTAL_ALIGNMENT_RIGHT, W - 2.0 * x - 6.0, 19, U.INK)
		_bar(ci, Rect2(x + 6, y + 16, W - 2.0 * x - 12.0, 12), bf, boss["h"])
	# Loot pills.
	var lx := x
	y = top + 146.0
	for res in D.RES:
		var k: String = res["id"]
		if loot.has(k):
			var t := U.fmt(loot[k])
			var tw := f_bold.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
			var pw := tw + 58.0
			if lx + pw > W - 140.0:
				break
			_rbox(ci, Rect2(lx, y, pw, 42), Color(U.PANEL, 0.7), 21, Color(1, 1, 1, 0.07), 1)
			U.draw_res(ci, k, Vector2(lx + 23, y + 21), 13)
			ci.draw_string(f_bold, Vector2(lx + 42, y + 29), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Game.res_col(k))
			lx += pw + 8.0
	# Active power-ups.
	var px := x
	y = top + 198.0
	for k in active.keys():
		var pd: Dictionary = D.POWERS[k]
		var pc := Color(pd["c"])
		var t: String = pd["name"]
		var tw := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 64.0
		if px > x and px + tw > W - 16.0:
			# Out of room: start a new row underneath.
			px = x
			y += 48.0
		_rbox(ci, Rect2(px, y, tw, 40), Color(pc, 0.16), 20, Color(pc, 0.5), 2)
		var dur := float(pd["dur"]) * float(S["pdur"])
		var c := Vector2(px + 21, y + 20)
		ci.draw_arc(c, 11, -PI / 2.0, -PI / 2.0 + TAU * clampf(active[k] / maxf(dur, 0.01), 0.0, 1.0), 24, pc, 4.0, true)
		ci.draw_string(font, Vector2(px + 42, y + 27), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, U.INK)
		px += tw + 8.0
	if od > 0.0:
		var t := "Overdrive %.0fs" % od
		var tw := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 30.0
		if px > x and px + tw > W - 16.0:
			px = x
			y += 48.0
		_rbox(ci, Rect2(px, y, tw, 40), Color(U.AC, 0.16), 20, Color(U.AC, 0.5), 2)
		ci.draw_string(font, Vector2(px + 15, y + 27), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, U.INK)
	# Combo.
	if combo >= 5:
		var a := clampf(combo_t / 1.6 * 2.0, 0.25, 1.0)
		var cs := 40 + mini(combo, 120) / 6
		var ct := "x%d" % combo
		var cwid := f_disp.get_string_size(ct, HORIZONTAL_ALIGNMENT_LEFT, -1, cs).x
		var cx := W - 24.0 - cwid
		ci.draw_string_outline(f_disp, Vector2(cx, top + 150 + cs * 0.75), ct, HORIZONTAL_ALIGNMENT_LEFT, -1, cs, 8, Color(0.02, 0.03, 0.06, a * 0.7))
		ci.draw_string(f_disp, Vector2(cx, top + 150 + cs * 0.75), ct, HORIZONTAL_ALIGNMENT_LEFT, -1, cs, Color(U.GOLD, a))
		ci.draw_string(f_bold, Vector2(W - 24.0 - 80.0, top + 150 + cs * 0.75 + 24), "COMBO", HORIZONTAL_ALIGNMENT_RIGHT, 80, 17, Color(U.MUT, a))
	# Banner.
	if banner["life"] > 0.0:
		var a := clampf(minf(banner["life"], banner_in * 4.0), 0.0, 1.0)
		var by := H * 0.56 + (1.0 - a) * 16.0
		var bc: Color = banner["col"]
		var tt: String = str(banner["t"]).to_upper()
		var fs := 36
		var tw := f_disp.get_string_size(tt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		while tw > W - 90.0 and fs > 20:
			fs -= 2
			tw = f_disp.get_string_size(tt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var bwid := maxf(tw, font.get_string_size(banner["s"], HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x) + 70.0
		bwid = minf(bwid, W - 32.0)
		_rbox(ci, Rect2((W - bwid) / 2.0, by - 56, bwid, 112), Color(U.PANEL, 0.82 * a), 30, Color(bc, 0.45 * a), 2)
		_rbox(ci, Rect2(W / 2.0 - 30, by - 56, 60, 4), Color(bc, a), 2)
		ci.draw_string(f_disp, Vector2((W - tw) / 2.0, by + 2), tt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(bc, a))
		ci.draw_string(font, Vector2((W - bwid) / 2.0, by + 36), banner["s"], HORIZONTAL_ALIGNMENT_CENTER, bwid, 22, Color(U.INK, a * 0.85))


func _draw_ability(ci: Control, id: String) -> void:
	var c := ci.size / 2.0
	var col := Color(D.ABILITIES[id]["c"])
	var cd: float = cds.get(id, 0.0)
	var mx := float(D.ABILITIES[id]["cd"])
	var ic: String = {"seismic": "bomb", "overdrive": "gauge", "ion": "zap"}[id]
	ci.draw_texture_rect(glow_tex, Rect2(c - Vector2(70, 70), Vector2(140, 140)), false, Color(0, 0, 0, 0.5))
	ci.draw_circle(c, 48, Color(U.PANEL, 0.85))
	if cd > 0.0:
		U.ring(ci, c, 44, Color(1, 1, 1, 0.08), 6.0)
		ci.draw_arc(c, 44, -PI / 2.0, -PI / 2.0 + TAU * (1.0 - cd / mx), 48, Color(col, 0.75), 6.0, true)
		U.draw_icon(ci, ic, c + Vector2(0, -8), 30, Color(col, 0.35))
		U.text_c(ci, f_bold, "%d" % ceili(cd), c + Vector2(0, 22), 22, U.INK)
	else:
		var pul := 0.5 + 0.5 * sin(elapsed * 4.0)
		ci.draw_circle(c, 48, Color(col, 0.1 + 0.08 * pul))
		U.ring(ci, c, 46, col, 3.5)
		U.draw_icon(ci, ic, c, 44, col)
