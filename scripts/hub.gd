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
	var tsb := U.glass(30, 16, 0.8)
	tsb.content_margin_top = 8
	tsb.content_margin_bottom = 8
	top.add_theme_stylebox_override("panel", tsb)
	col.add_child(top)
	resbar = HFlowContainer.new()
	resbar.add_theme_constant_override("h_separation", 20)
	resbar.add_theme_constant_override("v_separation", 6)
	top.add_child(resbar)

	stack = Control.new()
	stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.clip_contents = true
	col.add_child(stack)

	_build_tree_page()
	for p in ["forge", "workshop", "vault", "reactor", "journal", "settings"]:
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
	Game.level_up.connect(_on_level)
	Game.ensure_contracts()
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
	bg_mat.set_shader_parameter("dim", 0.62)
	bg_mat.set_shader_parameter("light_col", Color(D.BIOMES[clampi(b, 0, D.BIOMES.size() - 1)]["accent"]))
	bg_mat.set_shader_parameter("light_r", get_viewport_rect().size.y * 0.75)
	bg_mat.set_shader_parameter("light_e", 0.55)


func _process(d: float) -> void:
	_t += d
	bg_mat.set_shader_parameter("scroll", _t * 6.0)
	bg_mat.set_shader_parameter("time", _t)
	var vs := get_viewport_rect().size
	bg_mat.set_shader_parameter("light_pos", Vector2(vs.x * (0.5 + 0.25 * sin(_t * 0.3)), vs.y * 0.42))
	if biome_card:
		biome_card.queue_redraw()


func _on_level(l: int) -> void:
	Sfx.play("feat")
	Game.toast.emit("Rig level %d  ·  +%d%% damage, +%d%% resources" % [l, int(D.LVL_DMG), int(D.LVL_RES)], U.GOLD)


## Many changes in one frame (a Max button buys hundreds of levels) must only
## rebuild the page once, or the phone stalls and the app gets killed.
var refresh_queued := false


func _on_changed() -> void:
	if refresh_queued:
		return
	refresh_queued = true
	call_deferred("_refresh_all")


func _refresh_all() -> void:
	refresh_queued = false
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
	if sz >= 26:
		l.add_theme_font_override("font", U.font("semi"))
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


func _res_icon(id: String, sz: float) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = U.res_tex(id)
	tr.custom_minimum_size = Vector2(sz, sz)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


## Rounded icon tile: tinted square with a line icon or a resource gem.
func _tile(ic: String, col: Color, sz: float = 76.0, res: String = "") -> Control:
	return _icon(func(ci):
		var r := Rect2(Vector2(4, 4), ci.size - Vector2(8, 8))
		var sb := U.box(Color(col, 0.13), Color(col, 0.35), 22, 2, 0)
		ci.draw_style_box(sb, r)
		if res != "":
			U.draw_res(ci, res, ci.size / 2.0, ci.size.x * 0.3)
		else:
			U.draw_icon(ci, ic, ci.size / 2.0, ci.size.x * 0.46, col), sz)


func _btn(text: String, cb: Callable, primary: bool = false, enabled: bool = true) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(150, 76)
	b.disabled = not enabled
	if primary:
		b.theme_type_variation = "Primary"
	b.button_down.connect(func(): press_scroll = _page_scroll())
	b.pressed.connect(func():
		if press_scroll >= 0 and absi(_page_scroll() - press_scroll) > 12:
			return
		cb.call())
	return b


func _cost_row(cost: Dictionary, reward: bool = false) -> HFlowContainer:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 14)
	for k in cost.keys():
		var have := reward or Game.res(k) >= float(cost[k])
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 4)
		var kk: String = k
		h.add_child(_res_icon(kk, 34))
		var l := _label(U.fmt(cost[k]), 24, U.INK if have else U.BAD)
		l.add_theme_font_override("font", U.font("semi"))
		h.add_child(l)
		row.add_child(h)
	return row


func _card(parent: Control, accent: Color = U.LINE) -> HBoxContainer:
	var p := PanelContainer.new()
	var sb := U.glass(28, 18, 0.82, accent)
	sb.shadow_size = 8
	p.add_theme_stylebox_override("panel", sb)
	parent.add_child(p)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	p.add_child(h)
	return h


func _section(parent: Control, title: String, sub: String = "") -> void:
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 6)
	parent.add_child(sp)
	var l := _label(title.to_upper(), 28, U.INK)
	l.add_theme_font_override("font", U.font("display"))
	parent.add_child(l)
	if sub != "":
		parent.add_child(_label(sub, 22, U.MUT, true))


# ---------------- resource bar ----------------

func _refresh_resbar() -> void:
	for c in resbar.get_children():
		c.queue_free()
	if Game.vault_open():
		resbar.add_child(_level_chip())
	for r in D.RES:
		var id: String = r["id"]
		if not Game.res_seen(id):
			continue
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 4)
		h.add_child(_res_icon(id, 40))
		var l := _label(U.fmt(Game.res(id)), 26, U.INK)
		l.add_theme_font_override("font", U.font("bold"))
		h.add_child(l)
		resbar.add_child(h)


# ---------------- pages ----------------

func show_page(p: String) -> void:
	if (p == "reactor" and not Game.reactor_open()) or (p == "forge" and not Game.forge_open()) or (p == "vault" and not Game.vault_open()) or (p == "workshop" and not Game.workshop_open()):
		return
	if p != "tree":
		Game.mark_seen("tab_" + p)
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
		"workshop": _build_workshop(vb)
		"vault": _build_vault(vb)
		"reactor": _build_reactor(vb)
		"journal": _build_journal(vb)
		"settings": _build_settings(vb)
	vb.add_child(_label(" ", 20))
	_let_scroll(vb)
	_fit_width(vb, stack.size.x)
	await get_tree().process_frame
	sc.scroll_vertical = keep


## Safety net: while the page is wider than the screen, find the single-line
## text that forces it and let it wrap (or shrink it if it can't wrap).
func _fit_width(vb: Control, width: float) -> void:
	if width <= 0.0:
		return
	for i in 40:
		if vb.get_combined_minimum_size().x <= width:
			return
		var n: Control = vb
		while true:
			var best: Control = null
			for k in n.get_children():
				if k is Control and k.visible and (best == null or k.get_combined_minimum_size().x > best.get_combined_minimum_size().x):
					best = k
			if best == null:
				break
			n = best
		if n is Label and n.autowrap_mode == TextServer.AUTOWRAP_OFF:
			n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			n.custom_minimum_size.x = minf(n.custom_minimum_size.x, 120.0)
		elif n is Label:
			var fs := n.get_theme_font_size("font_size")
			n.add_theme_font_size_override("font_size", maxi(14, fs - 2))
		elif n is Button:
			n.custom_minimum_size.x = maxf(80.0, n.custom_minimum_size.x - 20.0)
			n.clip_text = true
		else:
			return


## Cards and buttons swallow touches by default, which stops the page from
## scrolling when a drag starts on them. Let the drag through to the scroller.
func _let_scroll(n: Node) -> void:
	for c in n.get_children():
		if c is Control and not (c is ScrollContainer or c is Range):
			if c.mouse_filter == Control.MOUSE_FILTER_STOP:
				c.mouse_filter = Control.MOUSE_FILTER_PASS
		# Text in a column wraps instead of pushing the card off the screen
		# when numbers get long. The column then takes the spare width.
		if c is Label and c.get_parent() is VBoxContainer and c.autowrap_mode == TextServer.AUTOWRAP_OFF:
			c.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			var col: Control = c.get_parent()
			if col.get_parent() is HBoxContainer:
				col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_let_scroll(c)


## Where the page was scrolled when a button went down. A tap only counts
## as a press if the page didn't move (so scrolling never buys things).
var press_scroll := -1


func _page_scroll() -> int:
	if scrolls.has(page):
		return scrolls[page].scroll_vertical
	return 0


# ---- tree ----

func _build_tree_page() -> void:
	var holder := Control.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stack.add_child(holder)
	pages["tree"] = holder
	var frame := PanelContainer.new()
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.add_theme_stylebox_override("panel", U.box(Color(0.02, 0.03, 0.06, 0.35), Color(1, 1, 1, 0.06), 30, 2, 0))
	holder.add_child(frame)
	tree = TreeView.new()
	frame.add_child(tree)
	tree.picked.connect(func(_id): _refresh_info())
	info = PanelContainer.new()
	info.add_theme_stylebox_override("panel", U.glass(28, 22, 0.93, Color(1, 1, 1, 0.12)))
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
	var cost0 := Game.node_cost(n)
	var tint := Game.res_col(cost0.keys()[0]) if cost0.size() > 0 else U.AC
	head.add_child(_tile(g, tint, 72))
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", 0)
	var nl := _label(n["n"], 30, U.INK)
	nl.add_theme_font_override("font", U.font("bold"))
	tv.add_child(nl)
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
		h.add_child(_tile(g, U.AC if eq else U.MUT, 80))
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
		h.add_child(_tile("", Game.res_col(rid), 80, rid))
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
			U.draw_res(ci, fr, Vector2(24, ci.size.y / 2.0), 17)
			U.draw_icon(ci, "chevron-right", Vector2(58, ci.size.y / 2.0), 24, U.MUT)
			U.draw_res(ci, to, Vector2(92, ci.size.y / 2.0), 17), 116))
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
	h.add_child(_tile("", Game.res_col("echo"), 88, "echo"))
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
	var order := ["intro", "first_return", "b1", "vault", "b2", "b3", "b4", "first_reforge", "b5", "b6", "b7", "ending", "act2",
		"b9", "b10", "b11", "b12", "b13", "b14", "b15", "finale", "abyss5"]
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
		c.add_child(_tile("trophy" if done else "lock", U.GOLD if done else U.DIM, 64))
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


# ---- workshop ----

func _ws_effect(w: Dictionary, power: float) -> String:
	var k: String = w["fx"][0][0]
	var v := float(w["fx"][0][2]) * power
	if w["fx"][0][1] == "%":
		return "+" + U.fmt(v) + "%"
	match k:
		"critm":
			return "+%sx crit damage" % ("%.2f" % v if v < 100.0 else U.fmt(v))
		"bat", "cellsec", "od_t":
			return "+" + ("%.1f" % v if v < 100.0 else U.fmt(v)) + "s"
	return "+" + U.fmt(v) + "%"


func _ws_affordable() -> int:
	var n := 0
	for w in D.WORKSHOP:
		if Game.res_seen(w["res"]) and Game.res(w["res"]) >= Game.ws_cost(w):
			n += 1
	return n


func _build_workshop(vb: VBoxContainer) -> void:
	_section(vb, "Workshop", "Six upgrades for every resource, and none of them ever max out. Most effects double every %d levels." % D.WS_MILESTONE)
	var ids: Array = []
	for r in D.RES:
		if r["id"] != "echo" and Game.res_seen(r["id"]):
			ids.append(r["id"])
	ids.reverse()  # newest resource first: that's where most of your haul is
	for rid in ids:
		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 10)
		head.add_child(_res_icon(rid, 46))
		var hv := VBoxContainer.new()
		hv.add_theme_constant_override("separation", -4)
		hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var hl := _label(Game.res_info(rid)["name"].to_upper() + " BENCH", 26, Game.res_col(rid))
		hl.add_theme_font_override("font", U.font("display"))
		hv.add_child(hl)
		hv.add_child(_label("You have " + U.fmt(Game.res(rid)), 21, U.MUT))
		head.add_child(hv)
		var r_id: String = rid
		head.add_child(_btn("Max all", func():
			var got := Game.buy_ws_all(r_id)
			if got > 0:
				Sfx.play("buy")
				Game.toast.emit("Workshop: +%d levels" % got, Game.res_col(r_id))))
		var sp := Control.new()
		sp.custom_minimum_size = Vector2(0, 8)
		vb.add_child(sp)
		vb.add_child(head)
		for w in D.WORKSHOP:
			if w["res"] != rid:
				continue
			var id: String = w["id"]
			var l := Game.ws_lvl(id)
			var cost := Game.ws_cost(w)
			var can := Game.res(rid) >= cost
			var h := _card(vb, Color(Game.res_col(rid), 0.5) if can else U.LINE)
			h.add_child(_tile(w["i"], Game.res_col(rid) if l > 0 else U.MUT, 72))
			var v := VBoxContainer.new()
			v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			v.add_theme_constant_override("separation", 0)
			v.add_child(_label("%s  ·  level %d" % [w["n"], l], 25, U.INK, true))
			var dbl: bool = w["fx"][0][0] in Game.WS_DOUBLES
			var desc: String = w["d"]
			if dbl:
				var nxt := (int(l / D.WS_MILESTONE) + 1) * D.WS_MILESTONE
				desc += " Doubles at level %d." % nxt
			v.add_child(_label(desc, 20, U.MUT, true))
			if l > 0:
				v.add_child(_label("Now: " + _ws_effect(w, Game.ws_power(w)), 21, Game.res_col(rid)))
			v.add_child(_cost_row({rid: cost}))
			h.add_child(v)
			var bv := VBoxContainer.new()
			var wid: String = id
			bv.add_child(_btn("Buy", func():
				if Game.buy_ws(wid) > 0:
					Sfx.play("buy"), true, can))
			bv.add_child(_btn("Max", func():
				var n := Game.buy_ws(wid, true)
				if n > 0:
					Sfx.play("buy")
					Game.toast.emit("%s: +%d levels" % [w["n"], n], Game.res_col(rid)), false, can))
			h.add_child(bv)


# ---- vault ----

## Small "LV 12" badge with an experience ring, shown first in the resource bar.
func _level_chip() -> Control:
	return _icon(func(ci):
		var c: Vector2 = ci.size / 2.0
		var k := clampf(float(Game.s["xp"]) / Game.xp_need(), 0.0, 1.0)
		ci.draw_circle(c, 19, Color(U.GOLD, 0.12))
		ci.draw_arc(c, 19, -PI / 2.0, -PI / 2.0 + TAU, 40, Color(1, 1, 1, 0.1), 3.0, true)
		ci.draw_arc(c, 19, -PI / 2.0, -PI / 2.0 + TAU * k, 40, U.GOLD, 3.0, true)
		U.text_c(ci, U.font("bold"), str(int(Game.s["lvl"])), c + Vector2(0, 7), 18, U.GOLD), 44)


func _bar_ctrl(k: float, col: Color, h: float = 14.0) -> Control:
	var c := _icon(func(ci):
		var r := Rect2(Vector2.ZERO, Vector2(ci.size.x, h))
		ci.draw_style_box(U.box(Color(1, 1, 1, 0.07), Color(0, 0, 0, 0), int(h / 2.0), 0, 0), r)
		if k > 0.0:
			ci.draw_style_box(U.box(col, Color(0, 0, 0, 0), int(h / 2.0), 0, 0), Rect2(Vector2.ZERO, Vector2(maxf(h, ci.size.x * clampf(k, 0.0, 1.0)), h))), h)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.custom_minimum_size = Vector2(0, h)
	return c


func _build_vault(vb: VBoxContainer) -> void:
	# Rig level.
	var lv := int(Game.s["lvl"])
	_section(vb, "Rig level %d" % lv, "Everything you break earns experience. Each level adds +%d%% damage and +%d%% resources, for good." % [int(D.LVL_DMG), int(D.LVL_RES)])
	var lc := _card(vb, U.GOLD)
	lc.add_child(_tile("trending-up", U.GOLD, 80))
	var lvv := VBoxContainer.new()
	lvv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lvv.add_child(_label("Now: +%d%% damage, +%d%% resources" % [int(D.LVL_DMG * lv), int(D.LVL_RES * lv)], 26))
	lvv.add_child(_bar_ctrl(float(Game.s["xp"]) / Game.xp_need(), U.GOLD))
	lvv.add_child(_label("%s / %s experience to level %d" % [U.fmt(float(Game.s["xp"])), U.fmt(Game.xp_need()), lv + 1], 22, U.MUT))
	lc.add_child(lvv)

	# Contracts.
	_section(vb, "Contracts", "Work orders from Ada. Progress counts in any dig. You can swap one for free after each dig.")
	Game.ensure_contracts()
	for i in Game.s["contracts"].size():
		var c: Dictionary = Game.s["contracts"][i]
		var done: bool = float(c["prog"]) >= float(c["target"])
		var h := _card(vb, U.GOLD if done else U.LINE)
		var ic: String = c["i"]
		h.add_child(_tile(ic, U.GOLD if done else U.AC, 76))
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(_label(c["text"], 26, U.INK, true))
		v.add_child(_bar_ctrl(float(c["prog"]) / float(c["target"]), U.GOLD if done else U.AC, 10))
		var pr := "%s / %s" % [U.fmt(float(c["prog"])), U.fmt(float(c["target"]))]
		if c["k"] == "time":
			pr = "%s / %s" % [U.fmt_time(float(c["prog"])), U.fmt_time(float(c["target"]))]
		v.add_child(_label(pr, 20, U.MUT))
		var rw := _cost_row(c["reward"], true)
		rw.add_child(_label("+%s xp" % U.fmt(float(c["xp"])), 22, U.GOLD))
		v.add_child(rw)
		h.add_child(v)
		var idx: int = i
		var bv := VBoxContainer.new()
		bv.add_child(_btn("Claim", func():
			var got := Game.claim_contract(idx)
			if got.is_empty():
				return
			Sfx.play("win")
			var k: String = got["reward"].keys()[0]
			Game.toast.emit("Contract done: +%s %s" % [U.fmt(got["reward"][k]), Game.res_info(k)["name"].to_lower()], U.GOLD)
			if not got["art"].is_empty():
				_art_toast(got["art"]), true, done))
		if not done:
			bv.add_child(_btn("Swap", func():
				if Game.reroll_contract(idx):
					Sfx.play("ui"), false, not bool(Game.s.get("rerolled", false))))
		h.add_child(bv)

	# Artifacts.
	_section(vb, "Artifacts", "Bosses drop artifacts: always the first time you beat one, and often after. A duplicate adds a star, and each star repeats the effect. Found %d of %d." % [Game.s["arts"].size(), D.ARTIFACTS.size()])
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	vb.add_child(grid)
	for rar in ["legendary", "epic", "rare", "common"]:
		for a in D.ARTIFACTS:
			if a["r"] != rar:
				continue
			var st := Game.art_stars(a["id"])
			var col := Color(D.RARITY[rar]["c"])
			var p := PanelContainer.new()
			p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			p.add_theme_stylebox_override("panel", U.glass(24, 14, 0.82, Color(col, 0.5) if st > 0 else U.LINE))
			var v := VBoxContainer.new()
			v.add_theme_constant_override("separation", 2)
			p.add_child(v)
			var top := HBoxContainer.new()
			top.add_theme_constant_override("separation", 8)
			top.add_child(_tile(a["i"] if st > 0 else "lock", col if st > 0 else U.DIM, 58))
			var nv := VBoxContainer.new()
			nv.add_theme_constant_override("separation", -2)
			nv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var nm := _label(a["n"] if st > 0 else "Unknown", 22, col if st > 0 else U.DIM, true)
			nm.add_theme_font_override("font", U.font("bold"))
			nv.add_child(nm)
			var stars := st
			nv.add_child(_icon(func(ci):
				for j in D.ART_STARS:
					U.draw_icon(ci, "star", Vector2(10 + j * 22, 11), 18, U.GOLD if j < stars else Color(1, 1, 1, 0.14)), 22))
			top.add_child(nv)
			v.add_child(top)
			v.add_child(_label(a["d"] if st > 0 else D.RARITY[rar]["n"], 19, U.MUT, true))
			grid.add_child(p)


func _art_toast(got: Dictionary) -> void:
	var a := Game.artifact(got["id"])
	var col := Color(D.RARITY[a["r"]]["c"])
	if not got["melt"].is_empty():
		Game.toast.emit("%s was already perfect, so it melted into resources" % a["n"], col)
	elif got["new"]:
		Game.toast.emit("New artifact: %s" % a["n"], col)
	else:
		Game.toast.emit("%s: %d of %d stars" % [a["n"], int(got["stars"]), D.ART_STARS], col)


# ---- settings ----

func _build_settings(vb: VBoxContainer) -> void:
	_section(vb, "Settings")
	var opts := [["sfx", "Sound effects"], ["music", "Music"], ["vib", "Vibration"], ["lift", "Lift drill above finger"], ["nums", "Damage numbers"], ["shake", "Screen shake"]]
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
	vb.add_child(_label("Deepdrill 1.3  ·  Made with Godot Engine", 20, U.MUT))


# ---------------- descend + nav ----------------

func _round_btn(ic: String, cb: Callable) -> Control:
	var c := PainterC.new()
	c.custom_minimum_size = Vector2(76, 116)
	c.fn = func(ci):
		var ctr: Vector2 = ci.size / 2.0
		ci.draw_circle(ctr, 34, Color(1, 1, 1, 0.06))
		U.ring(ci, ctr, 34, Color(1, 1, 1, 0.12), 2.0)
		U.draw_icon(ci, ic, ctr, 34, U.INK)
	c.on_tap = cb
	return c


func _build_descend() -> Control:
	var p := PanelContainer.new()
	var dsb := U.glass(32, 14, 0.84)
	dsb.content_margin_top = 14
	dsb.content_margin_bottom = 14
	p.add_theme_stylebox_override("panel", dsb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	v.add_child(h)
	var multi := int(Game.s["biomes"]) > 1
	var lb := _round_btn("chevron-left", func(): _pick_biome(-1))
	lb.visible = multi
	h.add_child(lb)
	biome_card = PainterC.new()
	biome_card.custom_minimum_size = Vector2(0, 116)
	biome_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	biome_card.fn = _draw_biome_card
	h.add_child(biome_card)
	var rb := _round_btn("chevron-right", func(): _pick_biome(1))
	rb.visible = multi
	h.add_child(rb)
	var go := _btn("DESCEND", func(): descend.emit(int(Game.s["sel"])), true)
	go.custom_minimum_size = Vector2(0, 104)
	go.add_theme_font_override("font", U.font("display"))
	go.add_theme_font_size_override("font_size", 34)
	go.icon = U.icon("arrow-down")
	go.expand_icon = false
	go.add_theme_constant_override("icon_max_width", 34)
	go.add_theme_color_override("icon_normal_color", Color("03131a"))
	go.add_theme_color_override("icon_hover_color", Color("03131a"))
	go.add_theme_color_override("icon_pressed_color", Color("03131a"))
	v.add_child(go)
	return p


func _pick_biome(d: int) -> void:
	var n := int(Game.s["biomes"])
	Game.s["sel"] = posmod(int(Game.s["sel"]) + d, n)
	Sfx.play("ui")
	_set_bg(int(Game.s["sel"]))
	Sfx.set_mood(int(Game.s["sel"]))


func _draw_biome_card(ci: Control) -> void:
	var b := int(Game.s["sel"])
	var bd: Dictionary = D.BIOMES[b]
	var acc := Color(bd["accent"])
	var r := Rect2(Vector2.ZERO, ci.size)
	ci.draw_style_box(U.box(Color(bd["bg"][1]).darkened(0.2), Color(acc, 0.55), 26, 2, 0), r)
	ci.draw_texture_rect(U.glow(), Rect2(Vector2(-40, -60), Vector2(220, 240)), false, Color(acc, 0.28))
	var res: String = bd["res"]
	var bob := sin(_t * 2.0) * 3.0
	U.draw_res(ci, res, Vector2(58, ci.size.y / 2.0 + bob), 30)
	var fd := U.font("display")
	var fb := U.font("semi")
	var title: String = bd["name"].to_upper()
	var fs := 26
	while fd.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > ci.size.x - 130 and fs > 16:
		fs -= 2
	ci.draw_string(fd, Vector2(114, 52), title, HORIZONTAL_ALIGNMENT_LEFT, ci.size.x - 124, fs, acc)
	var sub := "Layer %d  ·  %d unlocked" % [b + 1, int(Game.s["biomes"])]
	if b == D.ABYSS:
		sub = "Deepest depth: %d" % int(Game.s["abyss"])
	elif b >= D.ACT2:
		sub = "Act II  ·  layer %d  ·  %d unlocked" % [b + 1, int(Game.s["biomes"])]
	var nk := int(Game.s["biomes"])
	if b == nk - 1 and nk < D.BIOMES.size() and Game.star_gate(nk) > Game.total_stars():
		sub = "Next layer needs %d stars (you have %d)" % [Game.star_gate(nk), Game.total_stars()]
	ci.draw_string(fb, Vector2(114, 86), sub, HORIZONTAL_ALIGNMENT_LEFT, ci.size.x - 124, 21, U.MUT)
	# Page dots: which layers are open.
	var n := int(Game.s["biomes"])
	var dx := 114.0
	var sx := ci.size.x - 112.0
	var step := minf(16.0, (sx - dx - 10.0) / maxf(1.0, n))
	for i in (n if n > 1 else 0):
		ci.draw_circle(Vector2(dx + i * step, 104), 4.0 if i == b else 3.0, acc if i == b else Color(1, 1, 1, 0.22))
	# Depth stars for this layer (bosses beaten in one dig).
	var stn := Game.stars(b)
	for i in 5:
		U.draw_icon(ci, "star", Vector2(sx + 10 + i * 19, 103), 17, U.GOLD if i < stn else Color(1, 1, 1, 0.16))


func _build_nav() -> Control:
	var bar := PanelContainer.new()
	var nsb := U.glass(34, 8, 0.88)
	nsb.content_margin_top = 8
	nsb.content_margin_bottom = 8
	bar.add_theme_stylebox_override("panel", nsb)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	bar.add_child(h)
	var items := [["tree", "Upgrades", "network"], ["forge", "Forge", "anvil"], ["workshop", "Workshop", "hammer"], ["vault", "Vault", "gem"], ["reactor", "Reactor", "atom"], ["journal", "Journal", "book-open"], ["settings", "Settings", "settings"]]
	for it in items:
		var id: String = it[0]
		if (id == "forge" and not Game.forge_open()) or (id == "reactor" and not Game.reactor_open()) or (id == "vault" and not Game.vault_open()) or (id == "workshop" and not Game.workshop_open()):
			continue
		var lab: String = it[1]
		var g: String = it[2]
		var c := PainterC.new()
		c.custom_minimum_size = Vector2(0, 86)
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.fn = func(ci):
			var on := page == id
			var locked := false
			if on:
				ci.draw_style_box(U.box(Color(U.AC, 0.13), Color(U.AC, 0.35), 26, 2, 0), Rect2(Vector2(2, 2), ci.size - Vector2(4, 4)))
			var col := U.AC if on else (U.DIM if locked else U.MUT)
			U.draw_icon(ci, "lock" if locked else g, Vector2(ci.size.x / 2.0, 32), 32, col)
			U.text_c(ci, U.font("semi"), lab, Vector2(ci.size.x / 2.0, 66), 18 if ci.size.x > 96.0 else 15, col)
			if id == "reactor" and Game.echo_gain() >= 1.0:
				ci.draw_circle(Vector2(ci.size.x / 2.0 + 20, 14), 6, Game.res_col("echo"))
			elif id == "vault" and Game.contracts_ready() > 0:
				ci.draw_circle(Vector2(ci.size.x / 2.0 + 20, 14), 7, U.GOLD)
			elif id == "workshop" and _ws_affordable() > 0 and Game.seen("tab_workshop"):
				ci.draw_circle(Vector2(ci.size.x / 2.0 + 20, 14), 6, U.AC)
			elif (id == "forge" or id == "reactor" or id == "vault" or id == "workshop") and not Game.seen("tab_" + id):
				ci.draw_circle(Vector2(ci.size.x / 2.0 + 20, 14), 6, U.AC)
		c.on_tap = func():
			Sfx.play("ui")
			show_page(id)
		h.add_child(c)
		nav[id] = c
	return bar
