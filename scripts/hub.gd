extends Control
## The base between digs: upgrade tree, forge, reactor, journal and settings.

const D = preload("res://scripts/data.gd")
const U = preload("res://scripts/util.gd")
const PainterC = preload("res://scripts/painter_c.gd")
const TreeView = preload("res://scripts/tree_view.gd")
const CAVE = preload("res://shaders/cave.gdshader")

signal descend(biome: int)
signal replay(key: String)

var page := "tree"
var stack: Control
var pages := {}
var resbar: HFlowContainer
var nav := {}
var tree: Control
var info: PanelContainer
var info_box: VBoxContainer
var biome_card: Control
var scrolls := {}
var bg_mat: ShaderMaterial
var _t := 0.0
var _confirm := {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg_mat = ShaderMaterial.new()
	bg_mat.shader = CAVE
	bg.material = bg_mat
	add_child(bg)
	_set_bg(Game.s["sel"])

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var st := _safe()
	margin.add_theme_constant_override("margin_top", int(st.x) + 10)
	margin.add_theme_constant_override("margin_bottom", int(st.y) + 10)
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	margin.add_child(col)

	var top := PanelContainer.new()
	top.add_theme_stylebox_override("panel", U.box(Color(0.1, 0.06, 0.04, 0.8), U.LINE, 22, 2, 14))
	col.add_child(top)
	resbar = HFlowContainer.new()
	resbar.add_theme_constant_override("h_separation", 18)
	resbar.add_theme_constant_override("v_separation", 6)
	top.add_child(resbar)

	stack = Control.new()
	stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.clip_contents = true
	col.add_child(stack)

	_build_tree_page()
	for p in ["forge", "reactor", "journal", "settings"]:
		var sc := ScrollContainer.new()
		sc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 12)
		sc.add_child(vb)
		stack.add_child(sc)
		pages[p] = vb
		scrolls[p] = sc

	col.add_child(_build_descend())
	col.add_child(_build_nav())
	Game.changed.connect(_on_changed)
	show_page("tree")
	_refresh_all()


func _safe() -> Vector2:
	if not OS.has_feature("mobile"):
		return Vector2.ZERO
	var ws := DisplayServer.window_get_size()
	var sa := DisplayServer.get_display_safe_area()
	var vp := get_viewport_rect().size
	var k := vp.y / maxf(1.0, float(ws.y))
	return Vector2(float(sa.position.y) * k, float(ws.y - sa.end.y) * k)


func _set_bg(b: int) -> void:
	var bgc: Array = D.BIOMES[clampi(b, 0, D.BIOMES.size() - 1)]["bg"]
	bg_mat.set_shader_parameter("c_top", Color(bgc[1]).lerp(Color(bgc[0]), 0.6))
	bg_mat.set_shader_parameter("c_deep", Color(bgc[1]).darkened(0.3))
	bg_mat.set_shader_parameter("c_band", Color(bgc[2]).darkened(0.2))
	bg_mat.set_shader_parameter("c_speck", Color(bgc[3]))
	bg_mat.set_shader_parameter("size", get_viewport_rect().size)


func _process(d: float) -> void:
	_t += d
	bg_mat.set_shader_parameter("scroll", _t * 6.0)
	if biome_card:
		biome_card.queue_redraw()


func _on_changed() -> void:
	call_deferred("_refresh_all")


func _refresh_all() -> void:
	_refresh_resbar()
	_refresh_info()
	if page != "tree":
		_rebuild(page)
	for k in nav.keys():
		nav[k].queue_redraw()


# ---------------- small builders ----------------

func _label(text: String, sz: int = 26, col: Color = U.INK, wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


func _icon(fn: Callable, sz: float) -> Control:
	var c := PainterC.new()
	c.custom_minimum_size = Vector2(sz, sz)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.fn = fn
	return c


func _btn(text: String, cb: Callable, primary: bool = false, enabled: bool = true) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(150, 76)
	b.disabled = not enabled
	if primary:
		b.theme_type_variation = "Primary"
	b.pressed.connect(func(): cb.call())
	return b


func _cost_row(cost: Dictionary) -> HFlowContainer:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 14)
	for k in cost.keys():
		var have := Game.res(k) >= float(cost[k])
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 4)
		var kk: String = k
		h.add_child(_icon(func(ci): U.draw_res(ci, kk, ci.size / 2.0, 11, Game.res_col(kk)), 30))
		h.add_child(_label(U.fmt(cost[k]), 24, U.INK if have else U.BAD))
		row.add_child(h)
	return row


func _card(parent: Control, accent: Color = U.LINE) -> HBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", U.box(U.PANEL, accent, 22, 2, 16))
	parent.add_child(p)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	p.add_child(h)
	return h


func _section(parent: Control, title: String, sub: String = "") -> void:
	var l := _label(title, 38, U.INK)
	parent.add_child(l)
	if sub != "":
		parent.add_child(_label(sub, 22, U.MUT, true))


# ---------------- resource bar ----------------

func _refresh_resbar() -> void:
	for c in resbar.get_children():
		c.queue_free()
	for r in D.RES:
		var id: String = r["id"]
		if not Game.res_seen(id):
			continue
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 6)
		h.add_child(_icon(func(ci): U.draw_res(ci, id, ci.size / 2.0, 13, Game.res_col(id)), 34))
		h.add_child(_label(U.fmt(Game.res(id)), 28, Game.res_col(id)))
		resbar.add_child(h)


# ---------------- pages ----------------

func show_page(p: String) -> void:
	if p == "reactor" and not Game.reactor_open():
		Game.toast.emit("The Reactor opens after you defeat the Cinder Maw.", U.MUT)
		return
	page = p
	pages["tree"].visible = p == "tree"
	for k in scrolls.keys():
		scrolls[k].visible = k == p
	if p != "tree":
		_rebuild(p)
	for k in nav.keys():
		nav[k].queue_redraw()


func _rebuild(p: String) -> void:
	var vb: VBoxContainer = pages[p]
	var sc: ScrollContainer = scrolls[p]
	var keep := sc.scroll_vertical
	for c in vb.get_children():
		vb.remove_child(c)
		c.queue_free()
	match p:
		"forge": _build_forge(vb)
		"reactor": _build_reactor(vb)
		"journal": _build_journal(vb)
		"settings": _build_settings(vb)
	vb.add_child(_label(" ", 20))
	await get_tree().process_frame
	sc.scroll_vertical = keep


# ---- tree ----

func _build_tree_page() -> void:
	var holder := Control.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stack.add_child(holder)
	pages["tree"] = holder
	var frame := PanelContainer.new()
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.add_theme_stylebox_override("panel", U.box(Color(0.08, 0.05, 0.03, 0.55), U.LINE, 26, 2, 0))
	holder.add_child(frame)
	tree = TreeView.new()
	frame.add_child(tree)
	tree.picked.connect(func(_id): _refresh_info())
	info = PanelContainer.new()
	info.add_theme_stylebox_override("panel", U.box(Color(0.13, 0.08, 0.06, 0.96), U.LINE, 24, 2, 18))
	info.anchor_left = 0.0
	info.anchor_right = 1.0
	info.anchor_top = 1.0
	info.anchor_bottom = 1.0
	info.offset_left = 10
	info.offset_right = -10
	info.offset_bottom = -10
	info.offset_top = -10
	info.grow_vertical = Control.GROW_DIRECTION_BEGIN
	holder.add_child(info)
	info_box = VBoxContainer.new()
	info_box.add_theme_constant_override("separation", 6)
	info.add_child(info_box)
	await get_tree().process_frame
	tree.center_on("core")


func _refresh_info() -> void:
	if info_box == null:
		return
	for c in info_box.get_children():
		info_box.remove_child(c)
		c.queue_free()
	var n := Game.node(tree.sel)
	if n.is_empty():
		return
	var l := Game.lvl(n["id"])
	var mx := int(n["m"])
	var maxed := l >= mx
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	var g: String = n["i"]
	head.add_child(_icon(func(ci):
		ci.draw_circle(ci.size / 2.0, 30, U.PANEL2)
		U.draw_glyph(ci, g, ci.size / 2.0, 18, U.AC), 64))
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", 0)
	tv.add_child(_label(n["n"], 32, U.INK))
	tv.add_child(_label(("Level %d of %d" % [l, mx]) if mx > 1 else ("Unlocked" if maxed else "Not unlocked"), 22, U.MUT))
	head.add_child(tv)
	info_box.add_child(head)
	info_box.add_child(_label(n["d"], 24, U.INK, true))
	# Stat preview: what the next level changes.
	var lines := []
	if not maxed:
		var now := Game.stats().duplicate()
		Game.s["up"][n["id"]] = l + 1
		Game._cache.clear()
		var nxt := Game.stats().duplicate()
		if l == 0:
			Game.s["up"].erase(n["id"])
		else:
			Game.s["up"][n["id"]] = l
		Game._cache.clear()
		for e in n["fx"]:
			var k: String = e[0]
			if e[1] == "=" or not U.STAT_NAMES.has(k):
				continue
			lines.append("%s  %s  >  %s" % [U.STAT_NAMES[k], U.stat_text(k, float(now.get(k, 0.0))), U.stat_text(k, float(nxt.get(k, 0.0)))])
	if lines.size() > 0:
		info_box.add_child(_label("\n".join(lines), 24, U.AC, true))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	if maxed:
		row.add_child(_label("Fully upgraded", 24, U.GOOD))
	else:
		var cost := Game.node_cost(n)
		var cr := _cost_row(cost)
		cr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(cr)
		var id: String = n["id"]
		if mx > 1:
			row.add_child(_btn("Max", func(): _buy_max(id), false, Game.can_pay(cost)))
		row.add_child(_btn("Buy", func(): _buy(id), true, Game.can_pay(cost)))
	info_box.add_child(row)


func _buy(id: String) -> void:
	if Game.buy_node(id):
		Sfx.play("buy")
		Sfx.vibrate(20)


func _buy_max(id: String) -> void:
	var n := 0
	while Game.buy_node(id) and n < 100:
		n += 1
	if n > 0:
		Sfx.play("buy", 1.2)
		Sfx.vibrate(30)


# ---- forge ----

func _build_forge(vb: VBoxContainer) -> void:
	_section(vb, "Modules", "Craft parts once, then upgrade them forever. Equipped modules work in every dig. Slots used: %d of %d." % [Game.s["equip"].size(), Game.slots()])
	var any := false
	for m in D.MODULES:
		if not Game.unlocked(int(m["b"])):
			continue
		any = true
		var id: String = m["id"]
		var l := Game.modlvl(id)
		var eq: bool = id in Game.s["equip"]
		var h := _card(vb, U.AC if eq else U.LINE)
		var g: String = m["i"]
		h.add_child(_icon(func(ci):
			ci.draw_circle(ci.size / 2.0, 34, U.PANEL2)
			U.draw_glyph(ci, g, ci.size / 2.0, 20, U.AC if eq else U.MUT), 72))
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(_label(m["n"] + ("  ·  level %d" % l if l > 0 else ""), 28))
		v.add_child(_label(m["d"], 22, U.MUT, true))
		var cost := Game.mod_cost(m)
		v.add_child(_cost_row(cost))
		h.add_child(v)
		var bv := VBoxContainer.new()
		bv.add_child(_btn("Craft" if l == 0 else "Upgrade", func():
			if Game.buy_module(id):
				Sfx.play("buy"), l == 0, Game.can_pay(cost)))
		if l > 0:
			bv.add_child(_btn("Unequip" if eq else "Equip", func():
				Sfx.play("ui")
				Game.toggle_equip(id)))
		h.add_child(bv)
	if not any:
		vb.add_child(_label("Modules unlock once you reach Rustveins. Defeat the Bedrock Warden.", 24, U.MUT, true))

	_section(vb, "Mastery", "Upgrades with no limit, one for each resource. Spend what you no longer need here.")
	for m in D.MASTERY:
		if not Game.unlocked(int(m["b"])) and not Game.res_seen(m["res"]):
			continue
		var id: String = m["id"]
		var rid: String = m["res"]
		var h := _card(vb)
		h.add_child(_icon(func(ci):
			ci.draw_circle(ci.size / 2.0, 34, U.PANEL2)
			U.draw_res(ci, rid, ci.size / 2.0, 18, Game.res_col(rid)), 72))
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(_label("%s  ·  level %d" % [m["n"], Game.mlvl(id)], 28))
		v.add_child(_label(m["d"], 22, U.MUT, true))
		var cost := Game.mast_cost(m)
		v.add_child(_cost_row(cost))
		h.add_child(v)
		var bv := VBoxContainer.new()
		bv.add_child(_btn("Buy", func():
			if Game.buy_mastery(id):
				Sfx.play("buy"), true, Game.can_pay(cost)))
		bv.add_child(_btn("Max", func():
			var k := 0
			while Game.buy_mastery(id) and k < 500:
				k += 1
			if k > 0:
				Sfx.play("buy", 1.2), false, Game.can_pay(cost)))
		h.add_child(bv)

	_section(vb, "Refinery", "Turn older resources into newer ones.")
	if not Game.has_flag("refinery"):
		vb.add_child(_label("Buy the Refinery upgrade in the tree to use this.", 24, U.MUT, true))
		return
	for r in D.RECIPES:
		if not Game.unlocked(int(r["b"])):
			continue
		var rate := Game.refine_rate(r)
		var fr: String = r["from"]
		var to: String = r["to"]
		var h := _card(vb)
		h.add_child(_icon(func(ci):
			U.draw_res(ci, fr, Vector2(20, ci.size.y / 2.0), 13, Game.res_col(fr))
			U.draw_glyph(ci, "arrow", Vector2(52, ci.size.y / 2.0), 10, U.MUT)
			U.draw_res(ci, to, Vector2(86, ci.size.y / 2.0), 13, Game.res_col(to)), 106))
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(_label("%s %s  >  1 %s" % [U.fmt(rate), Game.res_info(fr)["name"].to_lower(), Game.res_info(to)["name"].to_lower()], 26))
		v.add_child(_label("You could make %s now." % U.fmt(floorf(Game.res(fr) / rate)), 22, U.MUT))
		h.add_child(v)
		var rr: Dictionary = r
		var bv := HBoxContainer.new()
		for frac in [0.5, 1.0]:
			var f: float = frac
			var b := _btn("Half" if f < 1.0 else "All", func():
				var got := Game.refine(rr, f)
				if got > 0.0:
					Sfx.play("buy")
					Game.toast.emit("Made %s %s" % [U.fmt(got), Game.res_info(to)["name"].to_lower()], Game.res_col(to)), f >= 1.0, Game.res(fr) >= rate)
			b.custom_minimum_size = Vector2(110, 76)
			bv.add_child(b)
		h.add_child(bv)


# ---- reactor ----

func _build_reactor(vb: VBoxContainer) -> void:
	_section(vb, "Reactor", "Reforge the rig to turn everything mined since your last reforge into Echoes. Your tree upgrades, masteries and resources reset. Modules, feats, Echoes, Heartshards and unlocked layers stay.")
	var gain := Game.echo_gain()
	var h := _card(vb, Game.res_col("echo"))
	h.add_child(_icon(func(ci): U.draw_glyph(ci, "reactor", ci.size / 2.0, 30, Game.res_col("echo")), 84))
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(_label("Reforge now for %s Echoes" % U.fmt(gain), 30, Game.res_col("echo")))
	v.add_child(_label("Mining newer resources counts for far more. Reforges so far: %d." % int(Game.s["stats"]["reforges"]), 22, U.MUT, true))
	h.add_child(v)
	var armed: bool = _confirm.get("reforge", false)
	h.add_child(_btn("Tap again" if armed else "Reforge", func():
		if not _confirm.get("reforge", false):
			_confirm["reforge"] = true
			_rebuild("reactor")
			return
		_confirm["reforge"] = false
		var got := Game.reforge()
		if got > 0.0:
			Sfx.play("win")
			Game.toast.emit("Reforged. +%s Echoes" % U.fmt(got), Game.res_col("echo"))
			if not Game.seen("first_reforge"):
				replay.emit("first_reforge")
		_rebuild("reactor"), true, gain >= 1.0))

	_section(vb, "Resonance", "Permanent upgrades paid in Echoes. They survive every reforge.")
	for r in D.RESONANCE:
		var id: String = r["id"]
		var l := Game.rlvl(id)
		var mx := int(r["m"])
		var c := _card(vb)
		var v2 := VBoxContainer.new()
		v2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v2.add_child(_label("%s  ·  level %d%s" % [r["n"], l, (" of %d" % mx) if mx > 0 else ""], 28))
		v2.add_child(_label(r["d"], 22, U.MUT, true))
		var maxed := mx > 0 and l >= mx
		if not maxed:
			v2.add_child(_cost_row({"echo": Game.reso_cost(r)}))
		c.add_child(v2)
		c.add_child(_btn("Done" if maxed else "Buy", func():
			if Game.buy_reso(id):
				Sfx.play("buy"), true, not maxed and Game.res("echo") >= Game.reso_cost(r)))


# ---- journal ----

func _build_journal(vb: VBoxContainer) -> void:
	_section(vb, "Story", "Tap a chapter to hear it again.")
	var order := ["intro", "first_return", "b1", "b2", "b3", "b4", "first_reforge", "b5", "b6", "b7", "ending", "abyss5"]
	var n := 0
	for key in order:
		if not Game.seen(key):
			continue
		n += 1
		var k: String = key
		var b := _btn("%d.  %s" % [n, D.STORY[key]["t"]], func(): replay.emit(k))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		vb.add_child(b)
	if n < order.size():
		vb.add_child(_label("More chapters unlock as you dig deeper.", 22, U.MUT))

	_section(vb, "Feats", "Each feat gives +3%% resources and +2%% damage for good. Done: %d of %d." % [Game.feats_done(), D.FEATS.size()])
	for f in D.FEATS:
		var done: bool = f["id"] in Game.s["feats"]
		var c := _card(vb, U.GOLD if done else U.LINE)
		c.add_child(_icon(func(ci):
			if done:
				U.draw_glyph(ci, "star", ci.size / 2.0, 20, U.GOLD)
			else:
				U.ring(ci, ci.size / 2.0, 16, U.LINE, 3.0), 56))
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(_label(f["n"], 26, U.GOLD if done else U.INK))
		var prog := ""
		if not done:
			prog = "  (%s / %s)" % [U.fmt(Game.feat_value(f["k"])), U.fmt(float(f["v"]))]
		v.add_child(_label(f["d"] + prog, 22, U.MUT, true))
		c.add_child(v)

	_section(vb, "Records")
	var st: Dictionary = Game.s["stats"]
	var rows := [
		["Digs", U.fmt(float(st["runs"]))], ["Rocks broken", U.fmt(float(st["rocks"]))], ["Bosses defeated", U.fmt(float(st["bosses"]))],
		["Best combo", str(int(st["combo"]))], ["Longest dig", U.fmt_time(float(st["longest"]))], ["Reforges", str(int(st["reforges"]))],
		["Deepest Abyss", str(int(Game.s["abyss"]))], ["Time played", U.fmt_time(float(st["time"]))]]
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 30)
	for r in rows:
		grid.add_child(_label(r[0], 24, U.MUT))
		grid.add_child(_label(r[1], 24, U.INK))
	vb.add_child(grid)


# ---- settings ----

func _build_settings(vb: VBoxContainer) -> void:
	_section(vb, "Settings")
	var opts := [["sfx", "Sound effects"], ["music", "Music"], ["vib", "Vibration"], ["offset", "Drill sits above your finger"], ["nums", "Damage numbers"], ["shake", "Screen shake"]]
	for o in opts:
		var k: String = o[0]
		var on := Game.setting(k)
		var c := _card(vb)
		var l := _label(o[1], 28)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.add_child(l)
		c.add_child(_btn("On" if on else "Off", func():
			Game.set_setting(k, not Game.setting(k))
			Sfx.play("ui")
			_rebuild("settings"), on))
	vb.add_child(_btn("Replay the intro", func(): replay.emit("intro")))
	var armed: bool = _confirm.get("wipe", false)
	var wipe := _btn("Tap again to erase everything" if armed else "Erase all progress", func():
		if not _confirm.get("wipe", false):
			_confirm["wipe"] = true
			_rebuild("settings")
			return
		_confirm["wipe"] = false
		Game.wipe()
		tree.sel = "core"
		replay.emit("intro"))
	wipe.add_theme_color_override("font_color", U.BAD)
	vb.add_child(wipe)
	vb.add_child(_label("Deepdrill 1.0  ·  Made with Godot Engine", 20, U.MUT))


# ---------------- descend + nav ----------------

func _build_descend() -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", U.box(Color(0.1, 0.06, 0.04, 0.85), U.LINE, 26, 2, 12))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	v.add_child(h)
	var prev := _btn("<", func(): _pick_biome(-1))
	prev.custom_minimum_size = Vector2(80, 110)
	h.add_child(prev)
	biome_card = PainterC.new()
	biome_card.custom_minimum_size = Vector2(0, 110)
	biome_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	biome_card.fn = _draw_biome_card
	h.add_child(biome_card)
	var nxt := _btn(">", func(): _pick_biome(1))
	nxt.custom_minimum_size = Vector2(80, 110)
	h.add_child(nxt)
	var go := _btn("Descend", func(): descend.emit(int(Game.s["sel"])), true)
	go.custom_minimum_size = Vector2(0, 100)
	go.add_theme_font_size_override("font_size", 40)
	v.add_child(go)
	return p


func _pick_biome(d: int) -> void:
	var n := int(Game.s["biomes"])
	Game.s["sel"] = posmod(int(Game.s["sel"]) + d, n)
	Sfx.play("ui")
	_set_bg(int(Game.s["sel"]))


func _draw_biome_card(ci: Control) -> void:
	var b := int(Game.s["sel"])
	var bd: Dictionary = D.BIOMES[b]
	var r := Rect2(Vector2.ZERO, ci.size)
	var sb := U.box(Color(bd["bg"][1]), Color(bd["accent"]), 20, 3, 0)
	ci.draw_style_box(sb, r)
	# little strata stripes for flavour
	for i in 4:
		var y := ci.size.y * (0.25 + i * 0.2)
		ci.draw_line(Vector2(14, y), Vector2(ci.size.x - 14, y + sin(_t + i) * 4.0), Color(Color(bd["bg"][2]), 0.6), 6.0, true)
	var font := ThemeDB.fallback_font
	var title: String = bd["name"]
	var sub := "Layer %d of %d unlocked" % [b + 1, int(Game.s["biomes"])]
	if b == 8:
		sub = "Deepest depth reached: %d" % int(Game.s["abyss"])
	ci.draw_string_outline(font, Vector2(76, 50), title, HORIZONTAL_ALIGNMENT_LEFT, ci.size.x - 90, 34, 6, Color(0, 0, 0, 0.7))
	ci.draw_string(font, Vector2(76, 50), title, HORIZONTAL_ALIGNMENT_LEFT, ci.size.x - 90, 34, Color(bd["accent"]))
	ci.draw_string_outline(font, Vector2(76, 86), sub, HORIZONTAL_ALIGNMENT_LEFT, ci.size.x - 90, 22, 5, Color(0, 0, 0, 0.7))
	ci.draw_string(font, Vector2(76, 86), sub, HORIZONTAL_ALIGNMENT_LEFT, ci.size.x - 90, 22, U.INK)
	ci.draw_circle(Vector2(40, ci.size.y / 2.0), 26, Color(0, 0, 0, 0.4))
	U.draw_res(ci, bd["res"], Vector2(40, ci.size.y / 2.0), 16, Game.res_col(bd["res"]))


func _build_nav() -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	var items := [["tree", "Tree", "tree"], ["forge", "Forge", "anvil"], ["reactor", "Reactor", "reactor"], ["journal", "Journal", "book"], ["settings", "Settings", "gear"]]
	for it in items:
		var id: String = it[0]
		var lab: String = it[1]
		var g: String = it[2]
		var c := PainterC.new()
		c.custom_minimum_size = Vector2(0, 96)
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.fn = func(ci):
			var on := page == id
			var locked := id == "reactor" and not Game.reactor_open()
			ci.draw_style_box(U.box(U.PANEL2 if on else Color(0.1, 0.06, 0.04, 0.85), U.AC if on else U.LINE, 20, 2, 0), Rect2(Vector2.ZERO, ci.size))
			var col := U.AC if on else (U.LINE if locked else U.MUT)
			U.draw_glyph(ci, g, Vector2(ci.size.x / 2.0, 36), 18, col)
			ci.draw_string(ThemeDB.fallback_font, Vector2(0, 82), lab, HORIZONTAL_ALIGNMENT_CENTER, ci.size.x, 20, col)
			if id == "reactor" and Game.reactor_open() and Game.echo_gain() >= 1.0:
				ci.draw_circle(Vector2(ci.size.x - 18, 16), 7, Game.res_col("echo"))
		c.on_tap = func():
			Sfx.play("ui")
			show_page(id)
		h.add_child(c)
		nav[id] = c
	return h
