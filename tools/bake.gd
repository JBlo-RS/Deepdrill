extends Node
## Builds low-poly 3D models of every rock, boss and pickup, lights them and
## renders each one into a transparent PNG under res://art/.
## Run with a window (not headless) using the Forward+ renderer:
##   godot --path . res://tools/bake.tscn --rendering-method forward_plus
## Add "-- only=<prefix>" to bake only files whose name starts with <prefix>.

const ROCK_SH = preload("res://tools/rock3d.gdshader")
const GEM_SH = preload("res://tools/gem3d.gdshader")
const VARIANTS := 3

var vp: SubViewport
var stage: Node3D
var cam: Camera3D
var key: DirectionalLight3D
var noise := FastNoiseLite.new()
var rng := RandomNumberGenerator.new()
var only := ""
var made: Array[String] = []


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.substr(5)
	vp = SubViewport.new()
	vp.size = Vector2i(256, 256)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_8X
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	stage = Node3D.new()
	vp.add_child(stage)

	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 2.6
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42, 0.46, 0.6)
	env.ambient_light_energy = 0.55
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.55, 0.65, 0.85)
	sm.sky_horizon_color = Color(0.85, 0.8, 0.75)
	sm.ground_bottom_color = Color(0.12, 0.1, 0.1)
	sm.ground_horizon_color = Color(0.5, 0.45, 0.42)
	sky.sky_material = sm
	env.sky = sky
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.ssao_enabled = true
	env.ssao_intensity = 1.6
	env.ssao_radius = 0.6
	cam.environment = env
	vp.add_child(cam)

	key = _light(Vector3(-4, 7, -2.5), Color(1.0, 0.95, 0.88), 1.55, true)
	_light(Vector3(5, 2.5, 4), Color(0.45, 0.6, 1.0), 0.45, false)
	_light(Vector3(0.5, 1.2, -6), Color(0.85, 0.95, 1.0), 1.35, false)

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://art/rocks"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://art/bosses"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://art/ui"))
	await _bake_all()
	await _contact_sheet()
	print("BAKE DONE ", made.size(), " images")
	get_tree().quit()


func _light(at: Vector3, col: Color, e: float, shadow: bool) -> DirectionalLight3D:
	var l := DirectionalLight3D.new()
	l.light_color = col
	l.light_energy = e
	l.shadow_enabled = shadow
	vp.add_child(l)
	l.position = at
	l.look_at_from_position(at, Vector3.ZERO)
	return l


# ---------------- rendering ----------------

func shot(node: Node3D, path: String, px: int, size: float = 2.6, top: bool = false) -> void:
	var name := path.get_file()
	if only != "" and not Array(only.split(",")).any(func(o): return name.begins_with(o)):
		node.free()
		return
	vp.size = Vector2i(px, px)
	cam.size = size
	if top:
		cam.look_at_from_position(Vector3(0, 10, 0.001), Vector3.ZERO, Vector3(0, 0, -1))
	else:
		cam.look_at_from_position(Vector3(0, 8.0, 3.6), Vector3.ZERO)
	stage.add_child(node)
	for i in 4:
		await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	_fix_alpha(img)
	img.save_png(path)
	made.append(path)
	stage.remove_child(node)
	node.free()


## Viewport output is premultiplied; undo it so edges are not dark.
func _fix_alpha(img: Image) -> void:
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a > 0.0 and c.a < 1.0:
				img.set_pixel(x, y, Color(minf(c.r / c.a, 1.0), minf(c.g / c.a, 1.0), minf(c.b / c.a, 1.0), c.a))


func _contact_sheet() -> void:
	var cell := 128
	var cols := 12
	var rows := ceili(made.size() / float(cols))
	var sheet := Image.create(cols * cell, rows * cell, false, Image.FORMAT_RGBA8)
	sheet.fill(Color("10131c"))
	for i in made.size():
		var img := Image.load_from_file(ProjectSettings.globalize_path(made[i]))
		img.resize(cell, cell, Image.INTERPOLATE_LANCZOS)
		sheet.blend_rect(img, Rect2i(0, 0, cell, cell), Vector2i((i % cols) * cell, (i / cols) * cell))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build"))
	sheet.save_png("res://build/art_sheet.png")


# ---------------- geometry ----------------

func ico(sub: int) -> Dictionary:
	var t := (1.0 + sqrt(5.0)) / 2.0
	var v: Array[Vector3] = [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
		Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
		Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]
	var f := [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
		[3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]
	for i in v.size():
		v[i] = v[i].normalized()
	for s in sub:
		var cache := {}
		var nf := []
		for tri in f:
			var m := []
			for e in 3:
				var a: int = tri[e]
				var b: int = tri[(e + 1) % 3]
				var k := Vector2i(mini(a, b), maxi(a, b))
				if not cache.has(k):
					cache[k] = v.size()
					v.append(((v[a] + v[b]) * 0.5).normalized())
				m.append(cache[k])
			nf.append([tri[0], m[0], m[2]])
			nf.append([tri[1], m[1], m[0]])
			nf.append([tri[2], m[2], m[1]])
			nf.append([m[0], m[1], m[2]])
		f = nf
	return {"v": v, "f": f}


## Faceted mesh: every triangle gets its own normal, pointing away from center.
func flat_mesh(v: Array, f: Array, center: Vector3 = Vector3.ZERO) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for tri in f:
		var a: Vector3 = v[tri[0]]
		var b: Vector3 = v[tri[1]]
		var c: Vector3 = v[tri[2]]
		var n := (b - a).cross(c - a)
		var out := (a + b + c) / 3.0 - center
		if n.dot(out) > 0.0:
			var tmp := b
			b = c
			c = tmp
		n = (b - a).cross(c - a).normalized() * -1.0
		for p in [a, b, c]:
			st.set_normal(n)
			st.add_vertex(p)
	return st.commit()


func rock_mesh(seed: int, sub: int, amp: float, scale: Vector3, cube: float = 0.0, freq: float = 0.9) -> ArrayMesh:
	var d := ico(sub)
	noise.seed = seed
	noise.frequency = freq
	noise.fractal_octaves = 3
	var v: Array = d["v"]
	for i in v.size():
		var p: Vector3 = v[i]
		if cube > 0.0:
			var m := maxf(absf(p.x), maxf(absf(p.y), absf(p.z)))
			p = p.lerp(p / m * 0.82, cube)
		var n := noise.get_noise_3dv(p * 1.7)
		v[i] = p * (1.0 + amp * n) * scale
	return flat_mesh(v, d["f"])


func prism(sides: int, r: float, h: float, tip: float, r_top: float = -1.0) -> ArrayMesh:
	if r_top < 0.0:
		r_top = r
	var v := []
	var f := []
	var o := rng.randf() * TAU
	for i in sides:
		var a := o + TAU * i / sides
		v.append(Vector3(cos(a) * r, 0, sin(a) * r))
	for i in sides:
		var a := o + TAU * i / sides
		v.append(Vector3(cos(a) * r_top, h, sin(a) * r_top))
	var top := v.size()
	v.append(Vector3(0, h + tip, 0))
	var bot := v.size()
	v.append(Vector3.ZERO)
	for i in sides:
		var j := (i + 1) % sides
		f.append([i, j, sides + j])
		f.append([i, sides + j, sides + i])
		f.append([sides + i, sides + j, top])
		f.append([i, bot, j])
	return flat_mesh(v, f, Vector3(0, h * 0.45, 0))


func mi(mesh: Mesh, mat: Material, pos: Vector3 = Vector3.ZERO, up: Vector3 = Vector3.UP, sc: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	var b := Basis(Quaternion(Vector3.UP, up.normalized())) if up.normalized() != Vector3.UP else Basis()
	m.transform = Transform3D(b.scaled_local(sc), pos)
	return m


# ---------------- materials ----------------

func rock_mat(a: String, b: String, vein: String = "000000", vamt: float = 0.0, vemit: float = 0.0, metal: float = 0.0, vmetal: float = 0.0, rough: float = 0.85, nscale: float = 2.6) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = ROCK_SH
	m.set_shader_parameter("col_a", Color(a))
	m.set_shader_parameter("col_b", Color(b))
	m.set_shader_parameter("vein_col", Color(vein))
	m.set_shader_parameter("vein_amt", vamt)
	m.set_shader_parameter("vein_emit", vemit)
	m.set_shader_parameter("metal", metal)
	m.set_shader_parameter("vein_metal", vmetal)
	m.set_shader_parameter("rough", rough)
	m.set_shader_parameter("nscale", nscale)
	m.set_shader_parameter("seed", rng.randf() * 10.0)
	return m


func gem_mat(a: String, b: String, emit: float = 0.5, rough: float = 0.12, metal: float = 0.25) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = GEM_SH
	m.set_shader_parameter("col", Color(a))
	m.set_shader_parameter("col2", Color(b))
	m.set_shader_parameter("emit", emit)
	m.set_shader_parameter("rough", rough)
	m.set_shader_parameter("metal", metal)
	return m


func std(col: String, metal: float = 0.9, rough: float = 0.35, emit: String = "", ee: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col)
	m.metallic = metal
	m.roughness = rough
	m.metallic_specular = 0.7
	if emit != "":
		m.emission_enabled = true
		m.emission = Color(emit)
		m.emission_energy_multiplier = ee
	return m


# ---------------- model parts ----------------

func surface_pt(up_bias: float = 0.4) -> Vector3:
	var p := Vector3(rng.randf_range(-1, 1), rng.randf_range(up_bias - 0.3, 1.0), rng.randf_range(-1, 1))
	return p.normalized()


func nuggets(root: Node3D, mat: Material, n: int, r: float, at: float, s0: float, s1: float) -> void:
	for i in n:
		var p := surface_pt(0.2) * at
		var s := rng.randf_range(s0, s1)
		root.add_child(mi(rock_mesh(rng.randi(), 1, 0.35, Vector3.ONE * s * r), mat, p))


func crystals(root: Node3D, mat: Material, n: int, base: Vector3, spread: float, h0: float, h1: float, r0: float, r1: float, sides: int = 6, up_bias: float = 1.0) -> void:
	for i in n:
		var dir := Vector3(rng.randf_range(-spread, spread), up_bias, rng.randf_range(-spread, spread)).normalized()
		var h := rng.randf_range(h0, h1)
		var r := rng.randf_range(r0, r1)
		var off := Vector3(rng.randf_range(-0.25, 0.25), 0, rng.randf_range(-0.25, 0.25)) * spread
		root.add_child(mi(prism(sides, r, h, r * 1.6, r * 0.92), mat, base + off, dir))


func columns(root: Node3D, mat: Material, n: int, r: float, h0: float, h1: float, spread: float) -> void:
	for i in n:
		var a := TAU * i / n + rng.randf() * 0.5
		var d := 0.0 if i == 0 else spread
		var p := Vector3(cos(a) * d, -0.55, sin(a) * d)
		var tilt := Vector3(rng.randf_range(-0.15, 0.15), 1, rng.randf_range(-0.15, 0.15))
		root.add_child(mi(prism(6, r, rng.randf_range(h0, h1), 0.0, r * 0.97), mat, p, tilt))


func eye(root: Node3D, col: String, at: Vector3, r: float) -> void:
	var face := Vector3(0, 0.85, 0.53)
	root.add_child(mi(torus(r * 0.95, r * 1.35), std("15161e", 0.8, 0.25), at, face))
	root.add_child(mi(SphereMesh.new(), std(col, 0.0, 0.25, col, 6.0), at, Vector3.UP, Vector3.ONE * r * 1.9))


func torus(inner: float, outer: float) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = inner
	t.outer_radius = outer
	t.rings = 48
	t.ring_segments = 16
	return t


func cyl(top: float, bottom: float, h: float, seg: int = 24) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = seg
	return c


# ---------------- models ----------------

func model(kind: String, v: int) -> Node3D:
	rng.seed = hash(kind) + v * 7919
	var R := Node3D.new()
	var s := rng.randi()
	match kind:
		"stone":
			R.add_child(mi(rock_mesh(s, 2, 0.32, Vector3(1, 0.72, 0.95)), rock_mat("8d847b", "57504a")))
		"copper":
			R.add_child(mi(rock_mesh(s, 2, 0.3, Vector3(1, 0.75, 0.95)), rock_mat("6e6158", "443a33", "c46a32", 0.3, 0.4, 0.0, 0.9)))
			nuggets(R, std("e07a3a", 0.95, 0.3, "ff8a3a", 0.25), 5, 1.0, 0.85, 0.13, 0.22)
		"iron":
			R.add_child(mi(rock_mesh(s, 2, 0.28, Vector3(1, 0.78, 0.95)), rock_mat("5d5552", "37312f", "9a4a26", 0.45, 0.1)))
			nuggets(R, std("cfc6c2", 0.95, 0.28), 5, 1.0, 0.82, 0.18, 0.3)
		"magnetite":
			columns(R, rock_mat("3a3944", "1f1e26", "e0904a", 0.35, 1.2, 0.6, 0.8, 0.45), 7, 0.36, 0.9, 1.4, 0.62)
		"quartz":
			R.add_child(mi(rock_mesh(s, 1, 0.3, Vector3(0.8, 0.4, 0.75)), rock_mat("6d6a72", "4a474f"), Vector3(0, -0.45, 0)))
			crystals(R, gem_mat("f6f2ff", "a59cc0", 0.25, 0.08, 0.3), 6, Vector3(0, -0.35, 0), 0.55, 0.8, 1.35, 0.13, 0.2)
		"crystal":
			R.add_child(mi(rock_mesh(s, 1, 0.3, Vector3(0.75, 0.38, 0.7)), rock_mat("3a3348", "221d2c"), Vector3(0, -0.5, 0)))
			crystals(R, gem_mat("c9a2ff", "4b2a9e", 0.75), 6, Vector3(0, -0.4, 0), 0.6, 0.85, 1.45, 0.14, 0.22)
		"geode":
			R.add_child(mi(rock_mesh(s, 2, 0.14, Vector3(1, 0.82, 1)), rock_mat("6b6278", "3f394a", "8e7aa8", 0.3, 0.0)))
			crystals(R, gem_mat("d8b8ff", "5a32b0", 0.6), 9, Vector3(0, 0.35, 0), 0.9, 0.4, 0.65, 0.09, 0.15)
		"basalt":
			columns(R, rock_mat("3a3436", "201c1d", "000000", 0.0, 0.0, 0.0, 0.0, 0.75, 3.0), 7, 0.36, 0.8, 1.2, 0.62)
		"ember":
			R.add_child(mi(rock_mesh(s, 2, 0.3, Vector3(1, 0.75, 0.95)), rock_mat("2e1d18", "15100e", "ff5a10", 0.9, 1.8)))
		"magma":
			R.add_child(mi(rock_mesh(s, 2, 0.18, Vector3(1, 0.85, 1)), rock_mat("2e1812", "1a0d0a", "ff6a10", 1.5, 2.2, 0.0, 0.0, 0.7, 2.0)))
		"ice":
			R.add_child(mi(rock_mesh(s, 1, 0.3, Vector3(1, 0.8, 0.95)), gem_mat("6fb8ec", "123f78", 0.06, 0.12, 0.0)))
		"frost":
			R.add_child(mi(rock_mesh(s, 1, 0.2, Vector3(0.7, 0.35, 0.65)), gem_mat("8fc8e8", "2f5f85", 0.2), Vector3(0, -0.5, 0)))
			crystals(R, gem_mat("f0fcff", "6fc8f0", 0.6, 0.05, 0.1), 4, Vector3(0, -0.4, 0), 0.5, 1.0, 1.5, 0.1, 0.16, 4)
		"glacite":
			R.add_child(mi(rock_mesh(s, 1, 0.32, Vector3(1, 0.85, 1)), gem_mat("8fd2ff", "1d4f7c", 0.35, 0.06, 0.2)))
			crystals(R, gem_mat("e8fbff", "6fc4f0", 0.6), 4, Vector3(0, 0.3, 0), 0.8, 0.4, 0.7, 0.08, 0.13, 4)
		"mycel":
			R.add_child(mi(rock_mesh(s, 1, 0.25, Vector3(0.9, 0.3, 0.85)), rock_mat("4a3a2c", "2c2219"), Vector3(0, -0.6, 0)))
			for i in 3:
				var p := Vector3(rng.randf_range(-0.45, 0.45), -0.55, rng.randf_range(-0.45, 0.45)) if i > 0 else Vector3(0, -0.55, 0)
				var sz := 0.75 if i == 0 else rng.randf_range(0.35, 0.5)
				R.add_child(mi(cyl(0.12 * sz, 0.18 * sz, 1.0 * sz), std("e6dcc0", 0.0, 0.8), p + Vector3(0, 0.5 * sz, 0)))
				var cap := SphereMesh.new()
				cap.is_hemisphere = true
				cap.radial_segments = 14
				cap.rings = 5
				R.add_child(mi(cap, rock_mat("8a6446", "5a3e2a", "e2f59a", 0.45, 1.0, 0.0, 0.0, 0.6), p + Vector3(0, 0.95 * sz, 0), Vector3.UP, Vector3(1.4, 0.8, 1.4) * sz))
		"spore":
			R.add_child(mi(rock_mesh(s, 2, 0.12, Vector3(0.9, 0.85, 0.9)), rock_mat("7ab43a", "3a5e1c", "d8ff7a", 0.5, 1.0, 0.0, 0.0, 0.45)))
		"puffball":
			R.add_child(mi(rock_mesh(s, 2, 0.1, Vector3(1, 0.85, 1)), rock_mat("cfcd9c", "8f8d5c", "e2f08a", 0.35, 0.5, 0.0, 0.0, 0.7)))
			for i in 10:
				var p := surface_pt(0.3) * 0.88
				R.add_child(mi(prism(5, 0.06, 0.12, 0.1), std("e8e6c0", 0.0, 0.7), p, p))
		"sporeling":
			R.add_child(mi(rock_mesh(s, 2, 0.1, Vector3.ONE), rock_mat("b2e060", "5a9028", "f0ffa0", 0.5, 0.9, 0.0, 0.0, 0.4)))
		"masonry":
			R.add_child(mi(rock_mesh(s, 2, 0.08, Vector3(1.05, 0.75, 0.85), 0.92), rock_mat("9a9478", "6a654e", "000000", 0.0, 0.0, 0.0, 0.0, 0.9, 3.5)))
		"relic":
			R.add_child(mi(rock_mesh(s, 2, 0.06, Vector3(0.95, 0.6, 0.8), 0.9), rock_mat("7a6a48", "4d4230", "f2c66a", 0.4, 0.7, 0.0, 0.95)))
			R.add_child(mi(torus(0.32, 0.46), std("f2c66a", 0.95, 0.22), Vector3(0, 0.55, 0), Vector3(0, 1, 0.8)))
			R.add_child(mi(SphereMesh.new(), std("fff2c8", 0.0, 0.3, "ffe9a8", 3.5), Vector3(0, 0.62, 0.05), Vector3.UP, Vector3.ONE * 0.36))
		"statue":
			var m := rock_mat("7a7a68", "4a4a3c", "8fbf6a", 0.35, 0.3, 0.0, 0.0, 0.9, 3.0)
			R.add_child(mi(rock_mesh(s, 2, 0.06, Vector3(0.95, 0.55, 0.85), 0.9), m, Vector3(0, -0.4, 0)))
			R.add_child(mi(rock_mesh(s + 1, 2, 0.06, Vector3(0.62, 0.55, 0.58), 0.9), m, Vector3(0, 0.35, 0)))
			for x in [-0.22, 0.22]:
				R.add_child(mi(SphereMesh.new(), std("ffe9a8", 0.0, 0.3, "ffd27a", 4.0), Vector3(x, 0.5, 0.45), Vector3.UP, Vector3.ONE * 0.16))
		"heartstone":
			R.add_child(mi(rock_mesh(s, 2, 0.28, Vector3(1, 0.7, 0.95)), rock_mat("3a1620", "1f0a10", "ff3a5a", 0.3, 1.0)))
			crystals(R, gem_mat("ff5a7a", "7a0a24", 0.85, 0.08, 0.3), 4, Vector3(0, 0.2, 0), 0.8, 0.45, 0.8, 0.12, 0.2, 5)
		"vein":
			R.add_child(mi(rock_mesh(s, 2, 0.3, Vector3(1, 0.75, 0.95)), rock_mat("4a1622", "250a10", "ff4060", 0.7, 1.3)))
		"cell":
			var body := Node3D.new()
			body.add_child(mi(cyl(0.42, 0.42, 1.2), gem_mat("b8ff7a", "3f9a2a", 1.4, 0.1, 0.0)))
			body.add_child(mi(cyl(0.47, 0.47, 0.3), std("d8dde6", 0.95, 0.25), Vector3(0, 0.62, 0)))
			body.add_child(mi(cyl(0.47, 0.47, 0.3), std("d8dde6", 0.95, 0.25), Vector3(0, -0.62, 0)))
			body.add_child(mi(cyl(0.18, 0.18, 0.18), std("d8dde6", 0.95, 0.25), Vector3(0, 0.84, 0)))
			body.add_child(mi(torus(0.43, 0.5), std("2a2e38", 0.8, 0.3), Vector3(0, 0.0, 0)))
			body.rotation = Vector3(0.0, 0.0, -0.75)
			R.add_child(body)
		"capsule":
			var g := SphereMesh.new()
			g.radial_segments = 48
			g.rings = 24
			R.add_child(mi(g, gem_mat("ffffff", "9aa3b5", 0.35, 0.05, 0.4), Vector3.ZERO, Vector3.UP, Vector3.ONE * 1.6))
			R.add_child(mi(torus(0.8, 0.92), std("e6ebf2", 0.95, 0.2), Vector3.ZERO, Vector3(0, 0.5, 1)))
		"plate":
			R.add_child(mi(rock_mesh(s, 2, 0.06, Vector3(1, 0.45, 0.8), 0.85), rock_mat("9aa0ad", "5a606e", "ffffff", 0.0, 0.0, 0.85, 0.0, 0.35, 4.0)))
			for p in [Vector3(-0.55, 0.38, -0.4), Vector3(0.55, 0.38, -0.4), Vector3(-0.55, 0.38, 0.4), Vector3(0.55, 0.38, 0.4)]:
				R.add_child(mi(SphereMesh.new(), std("d8dde6", 0.95, 0.2), p, Vector3.UP, Vector3.ONE * 0.16))
		# ---- Act II ----
		"starrock":
			R.add_child(mi(rock_mesh(s, 2, 0.28, Vector3(1, 0.75, 0.95)), rock_mat("2c2f52", "15172e", "b8c4ff", 0.35, 1.6, 0.0, 0.0, 0.6)))
			for i in 6:
				var p := surface_pt(0.3) * 0.86
				R.add_child(mi(SphereMesh.new(), std("ffffff", 0.0, 0.2, "c8d4ff", 5.0), p, Vector3.UP, Vector3.ONE * rng.randf_range(0.07, 0.13)))
		"nebula":
			R.add_child(mi(rock_mesh(s, 2, 0.16, Vector3(0.95, 0.85, 0.95)), gem_mat("8a6cff", "2a1a6a", 0.9, 0.1, 0.2)))
			R.add_child(mi(torus(0.85, 1.0), gem_mat("ff9ae8", "6a1a6a", 1.2, 0.1, 0.0), Vector3.ZERO, Vector3(0.3, 1, 0.6)))
		"comet":
			R.add_child(mi(rock_mesh(s, 2, 0.22, Vector3(0.8, 0.75, 0.8)), gem_mat("cfe6ff", "3a5aa0", 0.8, 0.08, 0.1), Vector3(0.25, 0.1, 0.1)))
			for i in 4:
				R.add_child(mi(prism(5, 0.22 - i * 0.04, 0.9, 0.3, 0.02), gem_mat("e8f4ff", "6a8ac8", 1.4, 0.1, 0.0), Vector3(-0.2, 0, 0), Vector3(-1, rng.randf_range(-0.25, 0.25), rng.randf_range(-0.2, 0.2))))
		"cog":
			var brass := std("d4a63a", 1.0, 0.3)
			R.add_child(mi(cyl(0.72, 0.72, 0.42, 40), brass, Vector3.ZERO, Vector3(0, 1, 0.9)))
			for i in 10:
				var a := TAU * i / 10.0
				var dir := Vector3(cos(a), sin(a) * 0.74, sin(a) * -0.67)
				R.add_child(mi(BoxMesh.new(), brass, dir * 0.82, dir, Vector3(0.22, 0.3, 0.38)))
			R.add_child(mi(cyl(0.22, 0.22, 0.5, 24), std("3a3228", 0.9, 0.4), Vector3.ZERO, Vector3(0, 1, 0.9)))
		"piston":
			R.add_child(mi(cyl(0.48, 0.52, 0.9, 32), std("8a7a5a", 0.95, 0.35), Vector3(0, -0.25, 0)))
			R.add_child(mi(cyl(0.26, 0.26, 0.9, 24), std("e0e4ea", 1.0, 0.15), Vector3(0, 0.45, 0)))
			R.add_child(mi(cyl(0.42, 0.42, 0.18, 32), std("d4a63a", 1.0, 0.3), Vector3(0, 0.9, 0)))
			for y in [-0.55, -0.25, 0.05]:
				R.add_child(mi(torus(0.5, 0.58), std("d4a63a", 1.0, 0.3), Vector3(0, y, 0)))
		"spring":
			for i in 7:
				R.add_child(mi(torus(0.42, 0.55), std("e0b040", 1.0, 0.25), Vector3(0, -0.6 + i * 0.2, 0), Vector3(0.12 * (1 if i % 2 == 0 else -1), 1, 0)))
			R.add_child(mi(SphereMesh.new(), std("fff2b0", 0.0, 0.2, "ffd870", 3.0), Vector3.ZERO, Vector3.UP, Vector3.ONE * 0.35))
		"voidpod":
			R.add_child(mi(rock_mesh(s, 2, 0.08, Vector3(0.75, 1.0, 0.75)), rock_mat("2a0a3a", "10041a", "ff6ad5", 0.8, 2.0, 0.0, 0.0, 0.3)))
			for i in 5:
				var a := TAU * i / 5.0
				var dir := Vector3(cos(a) * 0.6, -0.4, sin(a) * 0.6)
				R.add_child(mi(prism(5, 0.12, 0.6, 0.15, 0.06), rock_mat("3a1a4a", "1a0a2a"), dir * 0.6, Vector3(cos(a), 0.3, sin(a))))
		"blossom":
			R.add_child(mi(SphereMesh.new(), std("ffe0f6", 0.0, 0.3, "ffa8ee", 2.5), Vector3(0, 0.2, 0), Vector3.UP, Vector3.ONE * 0.6))
			for i in 7:
				var a := TAU * i / 7.0
				var dir := Vector3(cos(a), 0.35, sin(a))
				R.add_child(mi(SphereMesh.new(), gem_mat("ff8ae0", "8a2a7a", 0.6, 0.2, 0.0), dir * 0.62 + Vector3(0, 0.05, 0), dir, Vector3(0.36, 0.12, 0.6)))
		"petal":
			R.add_child(mi(SphereMesh.new(), gem_mat("ffb0ee", "c04aa0", 0.8, 0.2, 0.0), Vector3.ZERO, Vector3(0.3, 1, 0.2), Vector3(0.7, 0.3, 1.1)))
		"thorn":
			R.add_child(mi(rock_mesh(s, 1, 0.2, Vector3(0.6, 0.55, 0.6)), rock_mat("4a1a3a", "200a1a", "ff6ad5", 0.4, 1.0)))
			for i in 9:
				var dir := surface_pt(-0.2)
				R.add_child(mi(prism(4, 0.09, 0.55, 0.35, 0.02), std("2a0a20", 0.3, 0.5, "ff3ab0", 0.4), dir * 0.45, dir))
		"stormglass":
			R.add_child(mi(rock_mesh(s, 1, 0.3, Vector3(0.9, 0.85, 0.9)), rock_mat("1a2a4a", "0a1226", "6ac8ff", 0.7, 2.2, 0.0, 0.0, 0.3, 2.0)))
		"coral":
			R.add_child(mi(rock_mesh(s, 1, 0.25, Vector3(0.9, 0.35, 0.85)), rock_mat("2a4a6a", "14243a"), Vector3(0, -0.55, 0)))
			for i in 7:
				var dir := Vector3(rng.randf_range(-0.6, 0.6), 1, rng.randf_range(-0.6, 0.6))
				R.add_child(mi(cyl(0.05, 0.11, rng.randf_range(0.7, 1.2), 10), std("4aa8ff", 0.2, 0.4, "4aa8ff", 1.2), Vector3(rng.randf_range(-0.35, 0.35), -0.1, rng.randf_range(-0.35, 0.35)), dir))
		"eel":
			for i in 6:
				var t := i / 5.0
				R.add_child(mi(SphereMesh.new(), gem_mat("6ac8ff", "14407a", 0.7 + t * 0.6, 0.15, 0.3), Vector3(-0.8 + t * 1.6, sin(t * 6.0) * 0.25, 0), Vector3.UP, Vector3.ONE * (0.32 + 0.22 * sin(t * PI))))
			eye(R, "e8ff6a", Vector3(0.8, 0.15, 0.15), 0.12)
		"fossil":
			R.add_child(mi(rock_mesh(s, 2, 0.1, Vector3(1, 0.7, 0.9)), rock_mat("a89a80", "6a5e4a", "f4ead4", 0.5, 0.3, 0.0, 0.0, 0.9, 3.2)))
			for i in 4:
				R.add_child(mi(torus(0.3 + i * 0.12, 0.36 + i * 0.12), std("f4ead4", 0.0, 0.7), Vector3(0, 0.62 - i * 0.03, 0), Vector3(0, 1, 0.3)))
		"skull":
			var bone := std("efe6d2", 0.0, 0.65)
			R.add_child(mi(SphereMesh.new(), bone, Vector3(0, 0.15, 0), Vector3.UP, Vector3(1.6, 1.4, 1.5)))
			R.add_child(mi(BoxMesh.new(), bone, Vector3(0, -0.5, 0.25), Vector3.UP, Vector3(0.9, 0.4, 0.7)))
			for x in [-0.3, 0.3]:
				R.add_child(mi(SphereMesh.new(), std("1a120a", 0.0, 0.9, "ff7a3a", 1.5), Vector3(x, 0.15, 0.68), Vector3.UP, Vector3.ONE * 0.38))
		"amber":
			R.add_child(mi(rock_mesh(s, 2, 0.12, Vector3(1, 0.85, 0.9)), gem_mat("ffb84a", "8a4a0a", 0.7, 0.06, 0.1)))
			R.add_child(mi(prism(6, 0.08, 0.6, 0.0, 0.08), std("3a2a1a", 0.0, 0.8), Vector3(0, -0.3, 0), Vector3(0.4, 1, 0.2)))
		"bonelet":
			R.add_child(mi(cyl(0.12, 0.12, 1.2, 10), std("efe6d2", 0.0, 0.6), Vector3.ZERO, Vector3(1, 0.4, 0)))
			for x in [-0.6, 0.6]:
				R.add_child(mi(SphereMesh.new(), std("efe6d2", 0.0, 0.6), Vector3(x, x * 0.4, 0), Vector3.UP, Vector3.ONE * 0.42))
		"prismshard":
			R.add_child(mi(rock_mesh(s, 1, 0.25, Vector3(0.8, 0.4, 0.75)), rock_mat("2a3a3a", "141c1c", "aaffd6", 0.3, 0.8), Vector3(0, -0.45, 0)))
			R.add_child(mi(prism(3, 0.42, 1.0, 0.45, 0.3), gem_mat("caffea", "1a8a6a", 0.8, 0.04, 0.4), Vector3(0, -0.4, 0.1), Vector3(0.2, 1, 0.6)))
			crystals(R, gem_mat("ffd0ff", "8a3aa0", 0.7, 0.04, 0.4), 4, Vector3(0, -0.4, 0), 0.9, 0.5, 0.9, 0.14, 0.22, 3, 0.7)
		"mirror":
			R.add_child(mi(cyl(0.85, 0.85, 0.16, 6), std("eefaf6", 1.0, 0.04), Vector3.ZERO, Vector3(0, 1, 0.9)))
			R.add_child(mi(torus(0.82, 0.95), std("aaffd6", 0.6, 0.2, "aaffd6", 1.2), Vector3.ZERO, Vector3(0, 1, 0.9)))
		"lens":
			R.add_child(mi(SphereMesh.new(), gem_mat("e8fff8", "6ac8b0", 0.5, 0.02, 0.1), Vector3.ZERO, Vector3(0, 1, 0.9), Vector3(1.7, 0.5, 1.7)))
			R.add_child(mi(torus(0.8, 0.92), std("d4a63a", 1.0, 0.25), Vector3.ZERO, Vector3(0, 1, 0.9)))
		"darkstone":
			R.add_child(mi(rock_mesh(s, 2, 0.3, Vector3(1, 0.75, 0.95)), rock_mat("1a1628", "08060e", "8a6cff", 0.4, 1.4, 0.3, 0.0, 0.4)))
		"gravorb":
			R.add_child(mi(SphereMesh.new(), std("0a0812", 0.6, 0.15), Vector3.ZERO, Vector3.UP, Vector3.ONE * 1.3))
			R.add_child(mi(torus(0.85, 1.0), std("b8a0ff", 0.2, 0.3, "8a6cff", 3.0), Vector3.ZERO, Vector3(0.4, 1, 0.5)))
		"pulsar":
			R.add_child(mi(SphereMesh.new(), std("ffffff", 0.0, 0.2, "c0b0ff", 5.0), Vector3.ZERO, Vector3.UP, Vector3.ONE * 0.8))
			for d in [Vector3(0.3, 1, 0.2), Vector3(-0.3, -1, -0.2)]:
				R.add_child(mi(prism(6, 0.18, 0.9, 0.2, 0.02), gem_mat("d0c8ff", "4a3aa0", 1.4, 0.05, 0.0), d * 0.3, d))
			R.add_child(mi(torus(0.6, 0.7), std("8a6cff", 0.5, 0.3, "8a6cff", 2.0), Vector3.ZERO, Vector3(1, 0.3, 0.5)))
		"kindlestone":
			R.add_child(mi(rock_mesh(s, 2, 0.26, Vector3(1, 0.75, 0.95)), rock_mat("3a2a1a", "1a120a", "fff6c8", 0.6, 2.4, 0.0, 0.5, 0.6)))
		"slag":
			R.add_child(mi(rock_mesh(s, 2, 0.4, Vector3(1, 0.6, 0.95)), rock_mat("3a2a1a", "1a120a", "ff8a3a", 0.25, 0.8, 0.5, 0.0, 0.6, 3.4)))
		"aethercore":
			R.add_child(mi(rock_mesh(s, 1, 0.25, Vector3(0.75, 0.38, 0.7)), rock_mat("3a2a1a", "1a120a"), Vector3(0, -0.5, 0)))
			R.add_child(mi(SphereMesh.new(), std("ffffff", 0.0, 0.2, "fff2b0", 6.0), Vector3(0, 0.2, 0), Vector3.UP, Vector3.ONE * 0.75))
			R.add_child(mi(torus(0.55, 0.65), std("fff6c8", 1.0, 0.2), Vector3(0, 0.2, 0), Vector3(0.6, 1, 0.3)))
			R.add_child(mi(torus(0.7, 0.78), std("fff6c8", 1.0, 0.2), Vector3(0, 0.2, 0), Vector3(-0.5, 1, 0.6)))
		"jackpot":
			var gold := std("ffd24a", 1.0, 0.18, "ffb020", 0.4)
			for i in 7:
				var p := Vector3(rng.randf_range(-0.5, 0.5), -0.5 + i * 0.13, rng.randf_range(-0.3, 0.3))
				R.add_child(mi(cyl(0.38, 0.38, 0.1, 32), gold, p, Vector3(rng.randf_range(-0.3, 0.3), 1, rng.randf_range(-0.3, 0.3))))
			R.add_child(mi(prism(8, 0.3, 0.5, 0.35, 0.25), gem_mat("fff6c8", "e0a020", 1.4, 0.04, 0.5), Vector3(0, 0.45, 0.1)))
		"chunk":
			R.add_child(mi(rock_mesh(s, 1, 0.4, Vector3(1, 0.7, 0.85)), rock_mat("e6e6e6", "a8a8a8", "000000", 0.0, 0.0, 0.0, 0.0, 0.7)))
	return R


func boss(kind: String) -> Node3D:
	rng.seed = hash(kind)
	var R := Node3D.new()
	var s := rng.randi()
	match kind:
		"warden":
			R.add_child(mi(rock_mesh(s, 2, 0.3, Vector3(0.85, 0.7, 0.85)), rock_mat("8a7a6a", "4f443b", "ffb84a", 0.25, 1.0)))
			for i in 7:
				var a := TAU * i / 7.0
				R.add_child(mi(rock_mesh(s + i, 1, 0.35, Vector3.ONE * 0.3), rock_mat("7a6a5a", "40372f"), Vector3(cos(a) * 0.95, -0.1, sin(a) * 0.95)))
			eye(R, "ffb84a", Vector3(0, 0.55, 0.25), 0.2)
		"colossus":
			R.add_child(mi(rock_mesh(s, 2, 0.08, Vector3(0.9, 0.75, 0.9), 0.4), rock_mat("7a4e3a", "3e271d", "d07a3a", 0.3, 0.6, 0.55, 0.9, 0.5)))
			for i in 6:
				var a := TAU * i / 6.0
				var p := Vector3(cos(a) * 0.82, 0.15, sin(a) * 0.82)
				R.add_child(mi(rock_mesh(s + i, 1, 0.05, Vector3(0.38, 0.12, 0.3), 0.9), std("8a8e96", 0.9, 0.4), p, p))
			eye(R, "ff9a4a", Vector3(0, 0.62, 0.2), 0.2)
		"matriarch":
			R.add_child(mi(rock_mesh(s, 1, 0.3, Vector3(0.6, 0.4, 0.6)), rock_mat("2e2640", "18131f"), Vector3(0, -0.3, 0)))
			var gm := gem_mat("c49cff", "3a1f8a", 0.5)
			for i in 11:
				var a := TAU * i / 11.0
				var dir := Vector3(cos(a), 0.5 + rng.randf() * 0.4, sin(a))
				R.add_child(mi(prism(6, 0.16, rng.randf_range(0.6, 0.95), 0.25, 0.15), gm, dir * 0.25, dir))
			crystals(R, gem_mat("efe4ff", "9a78e0", 0.8), 3, Vector3(0, -0.1, 0), 0.2, 0.8, 1.0, 0.16, 0.2)
		"maw":
			R.add_child(mi(rock_mesh(s, 2, 0.15, Vector3(0.82, 0.75, 0.82)), rock_mat("2a140e", "120806", "ff6a10", 1.4, 2.2, 0.0, 0.0, 0.6, 2.2)))
			for i in 10:
				var a := TAU * i / 10.0
				var dir := Vector3(cos(a), 0.15, sin(a))
				R.add_child(mi(prism(5, 0.13, 0.25, 0.4, 0.1), rock_mat("2a2020", "120c0c"), dir * 0.7, dir))
			eye(R, "ffe08a", Vector3(0, 0.6, 0.2), 0.22)
		"glacier":
			R.add_child(mi(rock_mesh(s, 1, 0.25, Vector3(0.7, 0.6, 0.7)), gem_mat("bfeaff", "2f6fa0", 0.45, 0.05, 0.2)))
			var gm := gem_mat("e8fbff", "5ab8e8", 0.5, 0.05, 0.1)
			for i in 9:
				var a := TAU * i / 9.0
				var dir := Vector3(cos(a), 0.3 + rng.randf() * 0.5, sin(a))
				R.add_child(mi(prism(4, 0.13, rng.randf_range(0.45, 0.8), 0.3, 0.12), gm, dir * 0.4, dir))
			eye(R, "c8f6ff", Vector3(0, 0.55, 0.2), 0.2)
		"queen":
			var cap := SphereMesh.new()
			cap.is_hemisphere = true
			cap.radial_segments = 20
			cap.rings = 7
			R.add_child(mi(cyl(0.3, 0.4, 0.6), std("e6dcc0", 0.0, 0.8), Vector3(0, -0.4, 0)))
			R.add_child(mi(cap, rock_mat("7a8a3a", "3e4a1c", "d8ff7a", 0.6, 1.0, 0.0, 0.0, 0.55), Vector3(0, -0.3, 0), Vector3.UP, Vector3(2.0, 1.3, 2.0)))
			for i in 6:
				var a := TAU * i / 6.0 + 0.3
				var p := Vector3(cos(a) * 0.9, -0.45, sin(a) * 0.9)
				R.add_child(mi(cap, rock_mat("9ab04a", "4f6a2a", "e2f08a", 0.5, 0.9), p, Vector3.UP, Vector3(0.56, 0.4, 0.56)))
			eye(R, "e2f59a", Vector3(0, 0.55, 0.15), 0.18)
		"sentinel":
			R.add_child(mi(torus(0.62, 0.95), rock_mat("8a8a74", "4a4a3c", "f2c66a", 0.5, 0.9, 0.0, 0.95, 0.85, 3.0), Vector3(0, -0.2, 0)))
			R.add_child(mi(rock_mesh(s, 2, 0.05, Vector3(0.45, 0.8, 0.45), 0.9), rock_mat("9a9a84", "5a5a4a", "f2c66a", 0.45, 0.9), Vector3(0, 0.1, 0)))
			eye(R, "ffe9a8", Vector3(0, 0.75, 0.2), 0.17)
		"heart":
			R.add_child(mi(rock_mesh(s, 2, 0.12, Vector3(0.9, 0.85, 0.9)), rock_mat("c21a40", "5a0618", "ff6a8a", 0.7, 1.0, 0.0, 0.0, 0.25, 2.0)))
			var gm := gem_mat("ff8aa6", "8a0a2a", 1.0, 0.06, 0.3)
			for i in 8:
				var dir := surface_pt(0.1)
				R.add_child(mi(prism(5, 0.1, 0.3, 0.25, 0.08), gm, dir * 0.7, dir))
			R.add_child(mi(SphereMesh.new(), std("ffd0dc", 0.0, 0.3, "ff6a8a", 4.0), Vector3(0, 0.55, 0.2), Vector3.UP, Vector3.ONE * 0.5))
		"constellation":
			R.add_child(mi(SphereMesh.new(), std("ffffff", 0.0, 0.2, "b8c4ff", 4.0), Vector3.ZERO, Vector3.UP, Vector3.ONE * 0.8))
			R.add_child(mi(rock_mesh(s, 2, 0.1, Vector3(0.75, 0.7, 0.75)), gem_mat("4a5aa0", "10142e", 0.7, 0.08, 0.4)))
			for i in 7:
				var a := TAU * i / 7.0
				var p := Vector3(cos(a) * 0.95, rng.randf_range(-0.3, 0.4), sin(a) * 0.95)
				R.add_child(mi(prism(4, 0.1, 0.25, 0.2, 0.02), std("ffffff", 0.0, 0.2, "e0e8ff", 5.0), p, p))
				R.add_child(mi(cyl(0.015, 0.015, 0.95, 6), std("b8c4ff", 0.0, 0.3, "b8c4ff", 2.0), p * 0.5, p))
			eye(R, "ffffff", Vector3(0, 0.6, 0.22), 0.2)
		"titan":
			var brass := std("d4a63a", 1.0, 0.28)
			R.add_child(mi(SphereMesh.new(), std("3a3228", 0.9, 0.3), Vector3.ZERO, Vector3.UP, Vector3.ONE * 1.4))
			for i in 8:
				var a := TAU * i / 8.0
				var dir := Vector3(cos(a), 0.2, sin(a))
				R.add_child(mi(BoxMesh.new(), brass, dir * 0.72, dir, Vector3(0.5, 0.18, 0.55)))
			R.add_child(mi(torus(0.78, 0.95), brass, Vector3(0, 0.1, 0)))
			for i in 12:
				var a := TAU * i / 12.0
				R.add_child(mi(BoxMesh.new(), brass, Vector3(cos(a) * 0.98, 0.1, sin(a) * 0.98), Vector3(cos(a), 0, sin(a)), Vector3(0.12, 0.16, 0.12)))
			eye(R, "ffd870", Vector3(0, 0.62, 0.2), 0.22)
		"thornmother":
			R.add_child(mi(rock_mesh(s, 2, 0.12, Vector3(0.8, 0.75, 0.8)), rock_mat("5a1a4a", "200a1a", "ff6ad5", 0.6, 1.4, 0.0, 0.0, 0.5)))
			for i in 9:
				var a := TAU * i / 9.0
				var dir := Vector3(cos(a), 0.3, sin(a))
				R.add_child(mi(SphereMesh.new(), gem_mat("ff8ae0", "8a2a7a", 0.6, 0.2, 0.0), dir * 0.8, dir, Vector3(0.4, 0.14, 0.7)))
			for i in 12:
				var dir := surface_pt(0.0)
				R.add_child(mi(prism(4, 0.07, 0.45, 0.3, 0.02), std("2a0a20", 0.3, 0.5, "ff3ab0", 0.5), dir * 0.6, dir))
			eye(R, "ffd0f6", Vector3(0, 0.6, 0.2), 0.2)
		"leviathan":
			for i in 7:
				var t := i / 6.0
				var a := t * PI * 1.4
				R.add_child(mi(SphereMesh.new(), gem_mat("4aa8ff", "0a2a5a", 0.6 + t * 0.4, 0.12, 0.4), Vector3(cos(a) * 0.7, -0.3 + t * 0.6, sin(a) * 0.5), Vector3.UP, Vector3.ONE * (0.75 - t * 0.35)))
			for i in 5:
				var a := TAU * i / 5.0
				R.add_child(mi(prism(3, 0.1, 0.4, 0.2, 0.02), std("e8f4ff", 0.5, 0.2, "9fd6ff", 2.0), Vector3(0.5 + cos(a) * 0.2, 0.25, sin(a) * 0.2), Vector3(cos(a), 1, sin(a))))
			eye(R, "e8ff6a", Vector3(0.6, 0.35, 0.3), 0.18)
		"ossuary":
			var bone := std("efe6d2", 0.0, 0.6)
			R.add_child(mi(SphereMesh.new(), bone, Vector3(0, 0.1, 0), Vector3.UP, Vector3(1.6, 1.4, 1.5)))
			for i in 8:
				var a := PI * 0.1 + PI * 0.8 * i / 7.0
				R.add_child(mi(torus(0.85, 0.93), bone, Vector3(0, -0.35, 0), Vector3(cos(a), 0, sin(a)), Vector3(1, 1, 0.5)))
			for x in [-0.28, 0.28]:
				R.add_child(mi(SphereMesh.new(), std("1a120a", 0.0, 0.9, "6ff7e8", 3.0), Vector3(x, 0.2, 0.64), Vector3.UP, Vector3.ONE * 0.34))
		"archon":
			R.add_child(mi(prism(4, 0.5, 1.2, 0.6, 0.35), gem_mat("caffea", "1a6a5a", 0.9, 0.03, 0.5), Vector3(0, -0.7, 0)))
			for i in 6:
				var a := TAU * i / 6.0
				R.add_child(mi(cyl(0.3, 0.3, 0.06, 6), std("eefaf6", 1.0, 0.04), Vector3(cos(a) * 0.95, 0.1, sin(a) * 0.95), Vector3(cos(a), 0.2, sin(a))))
			R.add_child(mi(torus(0.95, 1.02), std("aaffd6", 0.6, 0.2, "aaffd6", 2.0), Vector3(0, 0.1, 0)))
			eye(R, "ffffff", Vector3(0, 0.4, 0.3), 0.2)
		"singularity":
			R.add_child(mi(SphereMesh.new(), std("020104", 0.2, 0.05), Vector3.ZERO, Vector3.UP, Vector3.ONE * 1.1))
			R.add_child(mi(torus(0.62, 1.05), gem_mat("b8a0ff", "3a1a8a", 1.6, 0.05, 0.3), Vector3.ZERO, Vector3(0, 1, 0.35), Vector3(1, 0.25, 1)))
			R.add_child(mi(torus(0.58, 0.66), std("ffffff", 0.0, 0.2, "e0d0ff", 5.0), Vector3.ZERO, Vector3(0, 0.4, 1)))
			for i in 10:
				var dir := surface_pt(-0.3)
				R.add_child(mi(rock_mesh(s + i, 1, 0.3, Vector3.ONE * 0.13), rock_mat("1a1628", "08060e", "8a6cff", 0.4, 1.4), dir * rng.randf_range(0.8, 1.0)))
		"firstkindler":
			R.add_child(mi(rock_mesh(s, 2, 0.14, Vector3(0.82, 0.8, 0.82)), rock_mat("3a2a1a", "120a04", "fff6c8", 1.0, 2.6, 0.4, 0.6, 0.5, 2.4)))
			for i in 3:
				R.add_child(mi(torus(0.85 + i * 0.07, 0.92 + i * 0.07), std("fff6c8", 1.0, 0.18, "ffd870", 0.8), Vector3.ZERO, Vector3(sin(i * 2.1), 1, cos(i * 2.1) * 0.8)))
			for i in 8:
				var a := TAU * i / 8.0
				var dir := Vector3(cos(a), 0.6, sin(a))
				R.add_child(mi(prism(5, 0.09, 0.4, 0.3, 0.04), std("ffffff", 0.0, 0.2, "fff2b0", 4.0), dir * 0.72, dir))
			eye(R, "ffffff", Vector3(0, 0.62, 0.22), 0.24)
		"abyss":
			R.add_child(mi(rock_mesh(s, 2, 0.22, Vector3(0.85, 0.75, 0.85)), rock_mat("26264a", "0c0c18", "7f7fff", 0.55, 1.2, 0.4, 0.0, 0.25)))
			var gm := gem_mat("a8a8ff", "1a1a40", 0.8, 0.05, 0.5)
			for i in 12:
				var a := TAU * i / 12.0
				var dir := Vector3(cos(a), rng.randf_range(-0.1, 0.4), sin(a))
				R.add_child(mi(prism(4, 0.07, rng.randf_range(0.5, 0.9), 0.3, 0.03), gm, dir * 0.6, dir))
			eye(R, "6ff7e8", Vector3(0, 0.6, 0.2), 0.24)
	return R


func icon(id: String) -> Node3D:
	rng.seed = hash(id) + 17
	var R := Node3D.new()
	var s := rng.randi()
	match id:
		"ore":
			R.add_child(mi(rock_mesh(s, 2, 0.3, Vector3(1, 0.8, 0.95)), std("ffc94a", 1.0, 0.25, "ffb020", 0.35)))
		"iron":
			R.add_child(mi(rock_mesh(s, 2, 0.02, Vector3(1.15, 0.5, 0.65), 1.0), std("c99a7a", 0.95, 0.32)))
		"crystal":
			R.add_child(mi(prism(6, 0.42, 1.0, 0.65, 0.4), gem_mat("b48cff", "3a1a8a", 0.35), Vector3(-0.4, -0.45, 0.95), Vector3(0.35, 0.4, -0.9), Vector3.ONE * 1.3))
		"ember":
			R.add_child(mi(rock_mesh(s, 2, 0.25, Vector3(1, 0.8, 0.95)), rock_mat("2e1d18", "15100e", "ff6a10", 1.2, 2.0)))
		"frost":
			var gm := gem_mat("d0f4ff", "3a98d8", 0.4, 0.05, 0.1)
			for i in 3:
				var a := PI * i / 3.0
				R.add_child(mi(prism(4, 0.16, 2.0, 0.0), gm, Vector3(cos(a), 0, sin(a)) * -1.0 + Vector3(0, 0, 0), Vector3(cos(a), 0.0, sin(a))))
		"spore":
			R.add_child(mi(rock_mesh(s, 2, 0.1, Vector3(0.9, 0.9, 0.9)), rock_mat("9ad040", "4f7a2a", "e2ff8a", 0.55, 1.0, 0.0, 0.0, 0.4)))
		"relic":
			R.add_child(mi(cyl(0.95, 0.95, 0.25, 40), std("f2c66a", 1.0, 0.18), Vector3.ZERO, Vector3(0, 1, 0.45)))
			R.add_child(mi(SphereMesh.new(), std("fff2c8", 0.0, 0.3, "ffe9a8", 3.0), Vector3(0, 0.2, 0.2), Vector3.UP, Vector3.ONE * 0.6))
		"heart":
			R.add_child(mi(rock_mesh(s, 0, 0.0, Vector3(0.85, 1.15, 0.85)), gem_mat("ff7a96", "a0102e", 0.7, 0.05, 0.3), Vector3.ZERO, Vector3(0, 1, 0.6)))
		"stardust":
			R.add_child(mi(rock_mesh(s, 2, 0.12, Vector3.ONE * 0.9), gem_mat("b8c4ff", "2a3470", 0.8, 0.06, 0.3)))
			for i in 7:
				var p := surface_pt(0.2) * 0.8
				R.add_child(mi(prism(4, 0.12, 0.15, 0.3, 0.02), std("ffffff", 0.0, 0.2, "e0e8ff", 4.0), p, p))
		"brass":
			var brass := std("e0b040", 1.0, 0.25)
			R.add_child(mi(cyl(0.7, 0.7, 0.3, 40), brass, Vector3.ZERO, Vector3(0, 1, 0.9)))
			for i in 8:
				var a := TAU * i / 8.0
				var dir := Vector3(cos(a), sin(a) * 0.74, sin(a) * -0.67)
				R.add_child(mi(BoxMesh.new(), brass, dir * 0.8, dir, Vector3(0.24, 0.3, 0.28)))
			R.add_child(mi(cyl(0.2, 0.2, 0.4, 24), std("3a3228", 0.9, 0.4), Vector3.ZERO, Vector3(0, 1, 0.9)))
		"bloom":
			R.add_child(mi(SphereMesh.new(), std("fff0fa", 0.0, 0.3, "ffa8ee", 3.0), Vector3.ZERO, Vector3.UP, Vector3.ONE * 0.55))
			for i in 6:
				var a := TAU * i / 6.0
				var dir := Vector3(cos(a), sin(a), 0.2)
				R.add_child(mi(SphereMesh.new(), gem_mat("ff6ad5", "8a1a7a", 0.7, 0.2, 0.0), dir * 0.6, dir, Vector3(0.4, 0.75, 0.16)))
		"volt":
			R.add_child(mi(SphereMesh.new(), gem_mat("4aa8ff", "0a2a6a", 1.0, 0.05, 0.3), Vector3.ZERO, Vector3.UP, Vector3.ONE * 1.5))
			var bolt := std("ffffff", 0.0, 0.2, "bfe6ff", 3.0)
			R.add_child(mi(BoxMesh.new(), bolt, Vector3(0.1, 0.3, 0.75), Vector3(0.45, 1, 0), Vector3(0.2, 0.7, 0.1)))
			R.add_child(mi(BoxMesh.new(), bolt, Vector3(-0.1, -0.3, 0.75), Vector3(0.45, 1, 0), Vector3(0.2, 0.7, 0.1)))
			R.add_child(mi(BoxMesh.new(), bolt, Vector3(0, 0, 0.75), Vector3(1, 0.2, 0), Vector3(0.18, 0.5, 0.1)))
		"fossil":
			for i in 5:
				R.add_child(mi(torus(0.12 + i * 0.16, 0.22 + i * 0.16), std("f4ead4", 0.0, 0.6), Vector3(i * 0.03, 0, 0), Vector3(0, 1, 0.9)))
		"prism":
			R.add_child(mi(prism(3, 0.75, 0.9, 0.5, 0.5), gem_mat("caffea", "1a8a6a", 0.6, 0.03, 0.5), Vector3(0, -0.6, 0), Vector3(0.15, 1, 0.25)))
		"grav":
			R.add_child(mi(SphereMesh.new(), std("0a0812", 0.6, 0.12), Vector3.ZERO, Vector3.UP, Vector3.ONE * 1.1))
			R.add_child(mi(torus(0.75, 0.95), std("c0b0ff", 0.2, 0.3, "8a6cff", 3.0), Vector3.ZERO, Vector3(0.3, 1, 0.6)))
		"aether":
			R.add_child(mi(SphereMesh.new(), std("ffffff", 0.0, 0.2, "fff2b0", 6.0), Vector3.ZERO, Vector3.UP, Vector3.ONE * 0.8))
			R.add_child(mi(torus(0.6, 0.7), std("fff6c8", 1.0, 0.2), Vector3.ZERO, Vector3(0.6, 1, 0.3)))
			R.add_child(mi(torus(0.75, 0.83), std("fff6c8", 1.0, 0.2), Vector3.ZERO, Vector3(-0.5, 1, 0.6)))
		"echo":
			R.add_child(mi(torus(0.7, 0.95), gem_mat("9ffff4", "1a8a80", 1.0, 0.05, 0.5), Vector3.ZERO, Vector3(0, 1, 0.9)))
			R.add_child(mi(SphereMesh.new(), std("e8fffc", 0.0, 0.2, "6ff7e8", 4.0), Vector3.ZERO, Vector3.UP, Vector3.ONE * 0.6))
	return R


func drill() -> Node3D:
	rng.seed = 4242
	var R := Node3D.new()
	var steel := std("c8ced8", 1.0, 0.22)
	var dark := std("2a2f3a", 0.85, 0.35)
	R.add_child(mi(cyl(0.55, 0.6, 0.35, 40), dark))
	R.add_child(mi(cyl(0.38, 0.45, 0.5, 40), steel, Vector3(0, 0.15, 0)))
	R.add_child(mi(torus(0.62, 0.72), std("46f0de", 0.2, 0.3, "46f0de", 3.0), Vector3(0, 0.12, 0)))
	R.add_child(mi(SphereMesh.new(), std("e8fffc", 0.0, 0.2, "8ffff2", 5.0), Vector3(0, 0.45, 0), Vector3.UP, Vector3.ONE * 0.3))
	for i in 8:
		var a := TAU * i / 8.0
		var dir := Vector3(cos(a), 0, sin(a))
		R.add_child(mi(prism(4, 0.09, 0.32, 0.18, 0.05), steel, dir * 0.72, dir))
	return R


func drone() -> Node3D:
	rng.seed = 777
	var R := Node3D.new()
	var dark := std("2a2f3a", 0.85, 0.35)
	R.add_child(mi(SphereMesh.new(), std("d0d6e0", 0.9, 0.25), Vector3.ZERO, Vector3.UP, Vector3(0.7, 0.35, 0.7)))
	for i in 4:
		var a := TAU * i / 4.0 + PI / 4.0
		var p := Vector3(cos(a), 0, sin(a)) * 0.62
		R.add_child(mi(cyl(0.05, 0.05, 0.6), dark, p * 0.5, Vector3(cos(a), 0, sin(a))))
		R.add_child(mi(cyl(0.3, 0.3, 0.04, 32), std("b8a6ff", 0.2, 0.4, "a58bff", 1.2), p))
	R.add_child(mi(SphereMesh.new(), std("ffffff", 0.0, 0.2, "c9a8ff", 5.0), Vector3(0, 0.18, 0), Vector3.UP, Vector3.ONE * 0.22))
	return R


func _bake_all() -> void:
	var kinds := ["stone", "copper", "iron", "magnetite", "quartz", "crystal", "geode", "basalt", "ember", "magma", "ice", "frost",
		"glacite", "mycel", "spore", "puffball", "sporeling", "masonry", "relic", "statue", "heartstone", "vein",
		"starrock", "nebula", "comet", "cog", "piston", "spring", "voidpod", "blossom", "thorn", "stormglass", "coral", "eel",
		"fossil", "skull", "amber", "prismshard", "mirror", "lens", "darkstone", "gravorb", "pulsar", "kindlestone", "slag", "aethercore"]
	for k in kinds:
		for v in VARIANTS:
			await shot(model(k, v), "res://art/rocks/%s_%d.png" % [k, v], 192)
	for k in ["cell", "capsule", "plate", "chunk", "jackpot", "petal", "bonelet"]:
		await shot(model(k, 0), "res://art/rocks/%s_0.png" % k, 192)
	for k in ["warden", "colossus", "matriarch", "maw", "glacier", "queen", "sentinel", "heart", "abyss",
		"constellation", "titan", "thornmother", "leviathan", "ossuary", "archon", "singularity", "firstkindler"]:
		await shot(boss(k), "res://art/bosses/%s.png" % k, 384)
	for k in ["ore", "iron", "crystal", "ember", "frost", "spore", "relic", "heart", "stardust", "brass", "bloom", "volt", "fossil", "prism", "grav", "aether", "echo"]:
		await shot(icon(k), "res://art/ui/res_%s.png" % k, 128, 2.9)
	await shot(drill(), "res://art/ui/drill.png", 256, 2.0, true)
	await shot(drone(), "res://art/ui/drone.png", 128, 2.0, true)
