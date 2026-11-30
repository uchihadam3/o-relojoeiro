extends Node3D
## Clube Hélio: a neon nightclub built in code, with lighting tuned for the top-down camera.
var env: Environment
var doors: Array = []
var fadeables: Array = []
var south_gate: StaticBody3D
var tiles: MultiMeshInstance3D
var spots: Array = []
var clock_hands: Array = []
var beat_t = 0.0
var beat = 0
var gt = 0.0
const BPM := 100.0
var pal = [Color(1.0, 0.18, 0.7), Color(0.16, 0.85, 1.0), Color(1.0, 0.7, 0.25), Color(0.48, 0.24, 1.0)]
var bodoni: Font

func _ready() -> void:
	bodoni = load("res://assets/fonts/BodoniModa-Italic.ttf")
	_environment()
	_floor()
	_walls()
	_stage()
	_bar()
	_pillars()
	_furniture()
	_dance_floor()
	_lights()

# ---------- helpers ----------
func mat(c: Color, rough := 0.6, metal := 0.0) -> StandardMaterial3D:
	var m = StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m

func neon(c: Color, energy := 5.0) -> StandardMaterial3D:
	var m = StandardMaterial3D.new()
	m.albedo_color = Color(0, 0, 0)
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	return m

func box(size: Vector3, pos: Vector3, m: Material, collide := true, layer := 1, parent: Node = self) -> MeshInstance3D:
	var mi = MeshInstance3D.new()
	var bm = BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	if collide:
		var sb = StaticBody3D.new()
		sb.collision_layer = layer
		sb.collision_mask = 0
		sb.position = pos
		var cs = CollisionShape3D.new()
		var sh = BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		sb.add_child(cs)
		sb.add_child(mi)
		parent.add_child(sb)
	else:
		mi.position = pos
		parent.add_child(mi)
	return mi

func cyl(r: float, h: float, pos: Vector3, m: Material, collide := false, r2 := -1.0) -> MeshInstance3D:
	var mi = MeshInstance3D.new()
	var cm = CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r if r2 < 0 else r2
	cm.height = h
	mi.mesh = cm
	mi.material_override = m
	mi.position = pos
	add_child(mi)
	if collide:
		var sb = StaticBody3D.new()
		sb.collision_mask = 0
		sb.position = pos
		var cs = CollisionShape3D.new()
		var sh = CylinderShape3D.new()
		sh.radius = max(r, r2)
		sh.height = h
		cs.shape = sh
		sb.add_child(cs)
		add_child(sb)
	return mi

func omni(c: Color, e: float, pos: Vector3, rng := 12.0, shadow := false) -> OmniLight3D:
	var l = OmniLight3D.new()
	l.light_color = c
	l.light_energy = e
	l.omni_range = rng
	l.omni_attenuation = 1.4
	l.position = pos
	l.shadow_enabled = shadow
	l.light_volumetric_fog_energy = 0.6
	add_child(l)
	return l

# ---------- build ----------
func _environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.01, 0.008, 0.02)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42, 0.36, 0.6)
	env.ambient_light_energy = 1.25
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.45
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_strength = 1.0
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.15
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	for i in 7:
		env.set_glow_level(i, i >= 1 and i <= 5)
	env.ssr_enabled = true
	env.ssr_max_steps = 56
	env.ssr_fade_in = 0.2
	env.ssr_fade_out = 2.5
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 2.0
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.008
	env.volumetric_fog_albedo = Color(0.85, 0.8, 1.0)
	env.volumetric_fog_emission = Color(0.02, 0.01, 0.04)
	env.volumetric_fog_anisotropy = 0.45
	env.volumetric_fog_length = 48.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.08
	env.adjustment_contrast = 1.05
	if OS.has_feature("mobile"):
		env.volumetric_fog_enabled = false
		env.ssr_enabled = false
		env.ssao_enabled = false
		env.ambient_light_energy = 1.45
	var we = WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun = DirectionalLight3D.new()
	sun.light_color = Color(0.62, 0.68, 1.0)
	sun.light_energy = 1.1
	sun.rotation_degrees = Vector3(-62, 28, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	sun.light_volumetric_fog_energy = 0.0
	add_child(sun)

func _floor() -> void:
	var img = Image.create(512, 512, false, Image.FORMAT_RGB8)
	img.fill(Color(0.16, 0.15, 0.19))
	var rng = RandomNumberGenerator.new()
	rng.seed = 7
	for i in 3500:
		var c = 0.13 + rng.randf() * 0.07
		var x = rng.randi_range(0, 509)
		var y = rng.randi_range(0, 509)
		img.fill_rect(Rect2i(x, y, 3, 3), Color(c, c * 0.95, c * 1.15))
	for i in 5:
		img.fill_rect(Rect2i(i * 128 - 2, 0, 4, 512), Color(0.06, 0.055, 0.07))
		img.fill_rect(Rect2i(0, i * 128 - 2, 512, 4), Color(0.06, 0.055, 0.07))
	var tex = ImageTexture.create_from_image(img)
	var m = StandardMaterial3D.new()
	m.albedo_texture = tex
	m.uv1_scale = Vector3(17, 12, 1)
	m.metallic = 0.25
	m.roughness = 0.3
	var nt = NoiseTexture2D.new()
	nt.width = 512
	nt.height = 512
	nt.seamless = true
	var fn = FastNoiseLite.new()
	fn.frequency = 0.012
	nt.noise = fn
	m.roughness_texture = nt
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(0.43, 0.43, 0.43)
	var pm = PlaneMesh.new()
	pm.size = Vector2(10, 10)
	for ix in 7:
		for iz in 5:
			var fl = MeshInstance3D.new()
			fl.mesh = pm
			fl.material_override = m
			fl.position = Vector3(-30 + ix * 10, 0, -16 + iz * 10)
			add_child(fl)
	var sb = StaticBody3D.new()
	sb.collision_mask = 0
	var cs = CollisionShape3D.new()
	var sh = WorldBoundaryShape3D.new()
	cs.shape = sh
	sb.add_child(cs)
	add_child(sb)

func _wall_run(axis: String, fixed: float, from: float, to: float, gaps: Array, h: float, thick: float, m: Material) -> void:
	var segs = []
	var a = from
	gaps.sort_custom(func(p, q): return p[0] < q[0])
	for g in gaps:
		if g[0] > a:
			segs.append([a, g[0]])
		a = g[1]
	if a < to:
		segs.append([a, to])
	for s in segs:
		var l: float = s[1] - s[0]
		var mid: float = (s[0] + s[1]) * 0.5
		if axis == "x":
			box(Vector3(l, h, thick), Vector3(mid, h * 0.5, fixed), m)
		else:
			box(Vector3(thick, h, l), Vector3(fixed, h * 0.5, mid), m)

func _walls() -> void:
	var wimg = Image.create(256, 256, false, Image.FORMAT_RGB8)
	wimg.fill(Color(0.2, 0.15, 0.24))
	for x in range(0, 256, 16):
		wimg.fill_rect(Rect2i(x, 0, 3, 256), Color(0.07, 0.05, 0.09) if x % 32 else Color(0.14, 0.11, 0.17))
	var wm = StandardMaterial3D.new()
	wm.albedo_texture = ImageTexture.create_from_image(wimg)
	wm.uv1_scale = Vector3(10, 1, 1)
	wm.uv1_triplanar = true
	wm.roughness = 0.75
	var dark = mat(Color(0.06, 0.055, 0.07), 0.4, 0.4)
	_wall_run("x", -14.25, -20.5, 20.5, [[-16.0, -13.0], [13.0, 16.0]], 5.0, 0.5, wm)
	_wall_run("z", -20.25, -14.5, 14.5, [[8.5, 11.5]], 4.2, 0.5, wm)
	_wall_run("z", 20.25, -14.5, 14.5, [[4.5, 7.5]], 4.2, 0.5, wm)
	_wall_run("x", 14.25, -20.5, 20.5, [[-1.6, 1.6]], 1.0, 0.5, dark)
	south_gate = StaticBody3D.new()
	south_gate.collision_mask = 0
	south_gate.position = Vector3(0, 1, 14.25)
	var cs = CollisionShape3D.new()
	var sh = BoxShape3D.new()
	sh.size = Vector3(3.2, 2, 0.5)
	cs.shape = sh
	south_gate.add_child(cs)
	add_child(south_gate)
	set_gate(false)
	# neon trims
	box(Vector3(40, 0.05, 0.05), Vector3(0, 4.6, -13.97), neon(Color(1, 0.18, 0.7), 2.2), false)
	box(Vector3(0.05, 0.05, 28), Vector3(-19.97, 3.9, 0), neon(Color(0.16, 0.85, 1.0), 1.6), false)
	box(Vector3(0.05, 0.05, 28), Vector3(19.97, 3.9, 0), neon(Color(0.16, 0.85, 1.0), 1.6), false)
	box(Vector3(40, 0.04, 0.04), Vector3(0, 1.03, 14.0), neon(Color(1, 0.18, 0.7), 2.5), false)
	# doorways: dark openings with red signal light
	for d in [[Vector3(-14.5, 0, -14.25), 0.0, Vector3(-14.5, 0, -13.0), Vector3(-14.5, 0, -18.5)],
			[Vector3(14.5, 0, -14.25), 0.0, Vector3(14.5, 0, -13.0), Vector3(14.5, 0, -18.5)],
			[Vector3(-20.25, 0, 10.0), PI / 2, Vector3(-19.0, 0, 10.0), Vector3(-24.5, 0, 10.0)],
			[Vector3(20.25, 0, 6.0), -PI / 2, Vector3(19.0, 0, 6.0), Vector3(24.5, 0, 6.0)]]:
		var g = Node3D.new()
		g.position = d[0]
		g.rotation.y = d[1]
		add_child(g)
		box(Vector3(3.4, 0.25, 0.6), Vector3(0, 3.25, 0), dark, false, 1, g)
		box(Vector3(3.0, 0.06, 0.06), Vector3(0, 3.05, 0.32), neon(Color(1, 0.1, 0.16), 6.0), false, 1, g)
		var l = OmniLight3D.new()
		l.light_color = Color(1, 0.15, 0.2)
		l.light_energy = 1.6
		l.omni_range = 5
		l.position = Vector3(0, 2.6, 0.9)
		g.add_child(l)
		doors.append({"inside": d[2], "outside": d[3]})

func set_gate(closed: bool) -> void:
	south_gate.collision_layer = 1 if closed else 0

func _stage() -> void:
	var marble = mat(Color(0.12, 0.11, 0.14), 0.15, 0.3)
	box(Vector3(14, 0.4, 3.2), Vector3(0, 0.2, -12.4), marble, false)
	box(Vector3(5, 1.1, 1.0), Vector3(0, 0.95, -11.6), mat(Color(0.05, 0.05, 0.06), 0.35, 0.5))
	box(Vector3(5.02, 0.05, 1.02), Vector3(0, 1.52, -11.6), neon(Color(1, 0.6, 0.2), 1.2), false)
	var sign = Label3D.new()
	sign.text = "Hélio"
	sign.font = bodoni
	sign.font_size = 220
	sign.pixel_size = 0.012
	sign.modulate = Color(2.2, 0.9, 1.9)
	sign.outline_size = 0
	sign.shaded = false
	sign.double_sided = false
	sign.position = Vector3(-7.5, 3.4, -13.95)
	add_child(sign)
	omni(Color(1, 0.25, 0.75), 2.0, Vector3(-7.5, 3.2, -12.6), 7.0)
	# the brass clock: the watchmaker's motif
	var clock = Node3D.new()
	clock.position = Vector3(7, 3.0, -13.9)
	add_child(clock)
	var tor = MeshInstance3D.new()
	var tm = TorusMesh.new()
	tm.inner_radius = 1.52
	tm.outer_radius = 1.64
	tm.rings = 48
	tor.mesh = tm
	tor.rotation.x = PI / 2
	tor.material_override = neon(Color(1, 0.72, 0.3), 2.2)
	clock.add_child(tor)
	for i in 12:
		var t = box(Vector3(0.06, 0.18 if i % 3 else 0.34, 0.04), Vector3.ZERO, neon(Color(1, 0.72, 0.3), 1.8), false, 1, clock)
		var a = float(i) / 12.0 * TAU
		t.position = Vector3(sin(a) * 1.33, cos(a) * 1.33, 0)
		t.rotation.z = -a
	for spec in [[0.08, 0.8, Color(1, 0.95, 0.85)], [0.05, 1.2, Color(1, 0.95, 0.85)], [0.025, 1.35, Color(1, 0.15, 0.2)]]:
		var piv = Node3D.new()
		clock.add_child(piv)
		var h = box(Vector3(spec[0], spec[1], 0.04), Vector3(0, spec[1] * 0.48, 0.03), neon(spec[2], 2.4), false, 1, piv)
		clock_hands.append(piv)
	omni(Color(1, 0.7, 0.35), 1.0, Vector3(7, 3, -12.8), 6.0)

func _bar() -> void:
	var marble = mat(Color(0.1, 0.09, 0.12), 0.12, 0.35)
	var brass = mat(Color(0.75, 0.55, 0.2), 0.25, 1.0)
	box(Vector3(1.4, 1.15, 15), Vector3(-18, 0.575, -1.5), marble)
	box(Vector3(1.5, 0.06, 15.1), Vector3(-18, 1.18, -1.5), brass, false)
	box(Vector3(0.04, 0.04, 15), Vector3(-17.28, 0.9, -1.5), neon(Color(1, 0.18, 0.7), 2.4), false)
	var shelf = mat(Color(0.05, 0.045, 0.06), 0.4, 0.4)
	for s in 3:
		box(Vector3(0.5, 0.05, 15), Vector3(-19.7, 1.5 + s * 0.65, -1.5), shelf, false)
	var cols = [Color(0.25, 1, 0.6), Color(1, 0.7, 0.25), Color(1, 0.2, 0.7), Color(0.2, 0.85, 1), Color(0.9, 0.9, 1)]
	var rng = RandomNumberGenerator.new()
	rng.seed = 3
	for s in 3:
		for i in 26:
			if rng.randf() < 0.18:
				continue
			var c: Color = cols[rng.randi() % cols.size()]
			var bm = StandardMaterial3D.new()
			bm.albedo_color = Color(c.r, c.g, c.b, 0.75)
			bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			bm.emission_enabled = true
			bm.emission = c
			bm.emission_energy_multiplier = 1.2
			bm.roughness = 0.05
			var hgt = rng.randf_range(0.28, 0.42)
			var b = cyl(0.07, hgt, Vector3(-19.62 + rng.randf() * 0.12, 1.53 + s * 0.65 + hgt * 0.5, -8.6 + i * 0.56), bm)
			# shootable: a tiny static body on the props layer
			var sb = StaticBody3D.new()
			sb.collision_layer = 8
			sb.collision_mask = 0
			sb.position = b.position
			var cs = CollisionShape3D.new()
			var sh = SphereShape3D.new()
			sh.radius = 0.12
			cs.shape = sh
			sb.add_child(cs)
			sb.set_meta("bottle", b)
			add_child(sb)
	var velvet = mat(Color(0.3, 0.03, 0.09), 0.85)
	for i in 5:
		cyl(0.25, 0.8, Vector3(-16.6, 0.4, -7 + i * 3), velvet, false, 0.2)
	omni(Color(1, 0.25, 0.7), 2.4, Vector3(-16.5, 3.0, -2), 14.0)

func _pillars() -> void:
	for p in [Vector2(-9, -5.5), Vector2(9, -5.5), Vector2(-9, 5.5), Vector2(9, 5.5)]:
		var m = mat(Color(0.09, 0.08, 0.11), 0.3, 0.5)
		var mi = box(Vector3(1.3, 6, 1.3), Vector3(p.x, 3, p.y), m)
		var rm = neon(Color(0.16, 0.85, 1.0), 4.0)
		var r = box(Vector3(1.36, 0.06, 1.36), Vector3(p.x, 2.4, p.y), rm, false)
		fadeables.append({"pos": Vector3(p.x, 0, p.y), "mats": [m, rm], "meshes": [mi, r], "op": 1.0})

func _furniture() -> void:
	var velvet = mat(Color(0.3, 0.03, 0.09), 0.85)
	var marble = mat(Color(0.12, 0.11, 0.14), 0.15, 0.3)
	var brass = mat(Color(0.75, 0.55, 0.2), 0.25, 1.0)
	for z in [-9.5, -4.5, 10.5]:
		box(Vector3(1.0, 0.5, 3.0), Vector3(18.9, 0.25, z), velvet)
		box(Vector3(0.3, 1.3, 3.0), Vector3(19.6, 0.65, z), velvet)
		cyl(0.7, 0.06, Vector3(17.6, 0.8, z), marble, true)
		cyl(0.06, 0.8, Vector3(17.6, 0.4, z), brass, false, 0.2)
		cyl(0.08, 0.12, Vector3(17.6, 0.89, z + 0.3), neon(Color(1, 0.7, 0.3), 6.0))
		omni(Color(1, 0.7, 0.4), 0.8, Vector3(17.6, 1.4, z), 3.5)
	for x in [-12.5, 12.5]:
		box(Vector3(3.0, 0.5, 1.0), Vector3(x, 0.25, 11.4), velvet)
		box(Vector3(3.0, 1.3, 0.3), Vector3(x, 0.65, 12.0), velvet)
		cyl(0.7, 0.06, Vector3(x, 0.8, 10.2), marble, true)
		cyl(0.08, 0.12, Vector3(x + 0.3, 0.89, 10.2), neon(Color(1, 0.7, 0.3), 6.0))
		omni(Color(1, 0.7, 0.4), 0.8, Vector3(x, 1.4, 10.2), 3.5)
	for p in [Vector2(-4.5, 8.5), Vector2(5, 8), Vector2(-13.5, -1), Vector2(13.2, 0.5), Vector2(-4, -9.5), Vector2(4.5, -9)]:
		cyl(0.55, 0.05, Vector3(p.x, 1.05, p.y), marble, false)
		cyl(0.05, 1.05, Vector3(p.x, 0.52, p.y), brass, false, 0.25)
		cyl(0.035, 0.1, Vector3(p.x, 1.12, p.y), neon(Color(1, 0.7, 0.3), 8.0))
		var sb = StaticBody3D.new()
		sb.collision_mask = 0
		sb.position = Vector3(p.x, 0.55, p.y)
		var cs = CollisionShape3D.new()
		var sh = CylinderShape3D.new()
		sh.radius = 0.5
		sh.height = 1.1
		cs.shape = sh
		sb.add_child(cs)
		add_child(sb)

func _dance_floor() -> void:
	var mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.instance_count = 12 * 9
	var bm = BoxMesh.new()
	bm.size = Vector3(0.95, 0.03, 0.95)
	mm.mesh = bm
	for i in 12:
		for j in 9:
			mm.set_instance_transform(i * 9 + j, Transform3D(Basis(), Vector3(-5.5 + i, 0.016, -5.5 + j)))
			mm.set_instance_color(i * 9 + j, Color(0.05, 0.02, 0.08))
	var m = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	tiles = MultiMeshInstance3D.new()
	tiles.multimesh = mm
	tiles.material_override = m
	tiles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(tiles)

func _lights() -> void:
	omni(Color(0.16, 0.85, 1.0), 2.0, Vector3(15, 3, -4), 16.0)
	omni(Color(1.0, 0.62, 0.35), 2.2, Vector3(0, 3.5, -9), 13.0)
	omni(Color(0.5, 0.25, 1.0), 1.6, Vector3(0, 3, 3), 15.0)
	omni(Color(1.0, 0.3, 0.35), 1.6, Vector3(0, 2.5, 12), 11.0)
	omni(Color(0.7, 0.6, 1.0), 1.2, Vector3(-10, 3.5, 8), 12.0)
	omni(Color(0.7, 0.6, 1.0), 1.2, Vector3(10, 3.5, 8), 12.0)
	var cols = [Color(1, 0.2, 0.7), Color(0.2, 0.85, 1), Color(1, 0.75, 0.4), Color(1, 0.2, 0.7), Color(0.2, 0.85, 1)]
	var at = [Vector3(-3, 8, -2), Vector3(3, 8, -3), Vector3(0, 8, 1), Vector3(-8, 8, -9), Vector3(8, 8, -9)]
	for i in 5:
		var s = SpotLight3D.new()
		s.light_color = cols[i]
		s.light_energy = 9.0
		s.spot_range = 14.0
		s.spot_angle = 16.0
		s.spot_attenuation = 0.8
		s.light_volumetric_fog_energy = 3.0
		s.position = at[i]
		s.rotation.x = -PI / 2
		add_child(s)
		spots.append({"l": s, "ph": i * 1.7})

func _process(delta: float) -> void:
	gt += delta
	beat_t += delta
	var period = 60.0 / BPM
	if beat_t > period:
		beat_t -= period
		beat += 1
	var ph = beat_t / period
	var mm = tiles.multimesh
	for i in 12:
		for j in 9:
			var k = (i + j + beat) % 4
			var wave = sin(i * 0.6 - j * 0.4 + gt * 1.2 + beat) * 0.5 + 0.5
			var on = ((i * 7 + j * 3 + beat * 5) % 9) < 2
			var b = (2.2 * (1.0 - ph * 0.7) if on else 0.05) + wave * 0.1
			var c: Color = pal[k] * b
			c.a = 1.0
			mm.set_instance_color(i * 9 + j, c)
	for s in spots:
		var l: SpotLight3D = s.l
		l.rotation = Vector3(-PI / 2 + cos(gt * 0.4 + s.ph) * 0.35, 0, sin(gt * 0.5 + s.ph) * 0.35)
	var secs = gt * 6.0
	clock_hands[2].rotation.z = -secs * PI / 30.0
	clock_hands[1].rotation.z = -(secs / 60.0 + 37.0) * PI / 30.0
	clock_hands[0].rotation.z = -(secs / 720.0 + 2.2) * PI / 6.0

func fade_pillars(hero: Vector3, delta: float) -> void:
	for f in fadeables:
		var p: Vector3 = f.pos
		var hide: bool = p.z > hero.z - 1.2 and p.z - hero.z < 7.5 and abs(p.x - hero.x) < 2.4
		f.op = lerp(float(f.op), 0.22 if hide else 1.0, min(1.0, delta * 8.0))
		for m in f.mats:
			var sm: StandardMaterial3D = m
			if f.op < 0.98:
				sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_HASH
				sm.albedo_color.a = f.op
			else:
				sm.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
