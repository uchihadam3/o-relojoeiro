extends Node3D
## Visual effects: particles, tracers, muzzle flashes, shells, blood decals.
var glow_pool: Array = []
var blood_pool: Array = []
var dust_pool: Array = []
var gi = 0
var bi = 0
var di = 0
var tracers: Array = []
var ti = 0
var flashes: Array = []
var fi = 0
var shells: Array = []
var si = 0
var decals: Array = []
var dci = 0
var p_light: OmniLight3D
var e_light: OmniLight3D
var blood_tex: ImageTexture
var flash_tex: ImageTexture
var soft_tex: ImageTexture

func _ready() -> void:
	blood_tex = _blood_texture()
	flash_tex = _flash_texture()
	soft_tex = _soft_texture()
	for i in 10: glow_pool.append(_particles(true))
	for i in 14: blood_pool.append(_particles(false))
	for i in 4: dust_pool.append(_particles(false, true))
	var tm = StandardMaterial3D.new()
	tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tm.albedo_color = Color(5.0, 3.6, 1.6, 1.0)
	for i in 20:
		var m = MeshInstance3D.new()
		var bm = BoxMesh.new()
		bm.size = Vector3(1, 1, 1)
		m.mesh = bm
		m.material_override = tm.duplicate()
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.visible = false
		add_child(m)
		tracers.append({"m": m, "t": 0.0})
	var fm = StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	fm.albedo_texture = flash_tex
	fm.albedo_color = Color(3, 2.4, 1.6, 1)
	for i in 8:
		var q = MeshInstance3D.new()
		var qm = QuadMesh.new()
		qm.size = Vector2(1, 1)
		q.mesh = qm
		q.material_override = fm
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		q.visible = false
		add_child(q)
		flashes.append({"m": q, "t": 0.0})
	var sm = StandardMaterial3D.new()
	sm.albedo_color = Color(0.85, 0.62, 0.22)
	sm.metallic = 1.0
	sm.roughness = 0.25
	for i in 36:
		var s = MeshInstance3D.new()
		var cm = CylinderMesh.new()
		cm.top_radius = 0.016
		cm.bottom_radius = 0.016
		cm.height = 0.055
		cm.radial_segments = 6
		s.mesh = cm
		s.material_override = sm
		s.visible = false
		add_child(s)
		shells.append({"m": s, "v": Vector3.ZERO, "live": false})
	for i in 70:
		var d = Decal.new()
		d.texture_albedo = blood_tex
		d.size = Vector3(1, 0.6, 1)
		d.albedo_mix = 0.95
		d.modulate = Color(0.55, 0.02, 0.04)
		d.visible = false
		d.upper_fade = 0.2
		d.lower_fade = 0.2
		add_child(d)
		decals.append({"d": d, "s": 1.0, "t": 1.0, "slow": false})
	p_light = OmniLight3D.new()
	p_light.light_color = Color(1.0, 0.75, 0.4)
	p_light.omni_range = 9.0
	p_light.light_energy = 0.0
	p_light.shadow_enabled = false
	add_child(p_light)
	e_light = OmniLight3D.new()
	e_light.light_color = Color(1.0, 0.55, 0.25)
	e_light.omni_range = 7.0
	e_light.light_energy = 0.0
	add_child(e_light)

func _particles(glow: bool, dust := false) -> CPUParticles3D:
	var p = CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = 24 if not dust else 18
	p.lifetime = 0.55 if glow else (0.8 if not dust else 1.1)
	p.local_coords = false
	var q = QuadMesh.new()
	q.size = Vector2(0.05, 0.05) if glow else (Vector2(0.07, 0.07) if not dust else Vector2(0.35, 0.35))
	var m = StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = soft_tex
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if glow:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(4.0, 2.6, 1.2)
	elif dust:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0.5, 0.45, 0.5, 0.35)
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	else:
		m.albedo_color = Color(0.45, 0.01, 0.03)
		m.roughness = 0.2
	q.material = m
	p.mesh = q
	p.direction = Vector3(0, 0.4, 1)
	p.spread = 35.0 if glow else 28.0
	p.initial_velocity_min = 3.0 if glow else 2.0
	p.initial_velocity_max = 7.0 if glow else 6.0
	p.gravity = Vector3(0, -12 if not dust else -0.5, 0)
	p.damping_min = 1.0
	p.damping_max = 3.0
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	var curve = Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(1, 0))
	p.scale_amount_curve = curve
	add_child(p)
	return p

func _fire(pool: Array, i: int, pos: Vector3, dir: Vector3, amount := -1) -> int:
	var p: CPUParticles3D = pool[i]
	p.global_position = pos
	if dir.length() > 0.01:
		p.direction = dir.normalized() + Vector3(0, 0.25, 0)
	if amount > 0:
		p.amount = amount
	p.restart()
	p.emitting = true
	return (i + 1) % pool.size()

func sparks(pos: Vector3, dir: Vector3, n := 14) -> void:
	gi = _fire(glow_pool, gi, pos, dir, n)

func bleed(pos: Vector3, dir: Vector3, big := false) -> void:
	bi = _fire(blood_pool, bi, pos, dir, 36 if big else 18)
	if randf() < 0.85:
		var f = G.flat(dir).normalized()
		decal(pos + f * randf_range(0.6, 1.6), randf_range(0.5, 1.0) * (1.4 if big else 1.0))

func dust(pos: Vector3) -> void:
	di = _fire(dust_pool, di, pos + Vector3(0, 0.1, 0), Vector3.UP)

func glass(pos: Vector3) -> void:
	gi = _fire(glow_pool, gi, pos, Vector3(1, 0.5, 0), 20)

func decal(pos: Vector3, s: float, slow := false) -> void:
	var e: Dictionary = decals[dci]
	dci = (dci + 1) % decals.size()
	var d: Decal = e.d
	d.visible = true
	d.global_position = Vector3(pos.x, 0.05, pos.z)
	d.rotation.y = randf() * TAU
	e.s = s
	e.t = 0.0
	e.slow = slow
	d.scale = Vector3(0.01, 1, 0.01)

func pool(pos: Vector3) -> void:
	decal(pos, randf_range(1.8, 2.4), true)

func tracer(a: Vector3, b: Vector3, w := 0.03) -> void:
	var e: Dictionary = tracers[ti]
	ti = (ti + 1) % tracers.size()
	var m: MeshInstance3D = e.m
	var len = a.distance_to(b)
	if len < 0.05:
		return
	m.visible = true
	m.global_position = (a + b) * 0.5
	m.look_at(b, Vector3.UP if abs((b - a).normalized().y) < 0.99 else Vector3.RIGHT)
	m.scale = Vector3(w, w, len)
	e.t = 0.08

func flash(pos: Vector3, player: bool, big := 1.0) -> void:
	var e: Dictionary = flashes[fi]
	fi = (fi + 1) % flashes.size()
	var q: MeshInstance3D = e.m
	q.visible = true
	q.global_position = pos
	q.scale = Vector3.ONE * randf_range(0.5, 0.8) * big
	q.rotation.z = randf() * TAU
	e.t = 0.05
	if player:
		p_light.global_position = pos
		p_light.light_energy = 6.0 * big
	else:
		e_light.global_position = pos
		e_light.light_energy = 4.5 * big

func shell(pos: Vector3, side: Vector3) -> void:
	var e: Dictionary = shells[si]
	si = (si + 1) % shells.size()
	var m: MeshInstance3D = e.m
	m.visible = true
	m.global_position = pos
	e.v = side * 2.6 + Vector3(randf_range(-0.6, 0.6), randf_range(2.2, 3.2), randf_range(-0.6, 0.6))
	e.live = true

func _process(delta: float) -> void:
	var rd = get_process_delta_time() / max(Engine.time_scale, 0.001)
	for e in tracers:
		if e.t > 0.0:
			e.t -= delta
			var m: MeshInstance3D = e.m
			(m.material_override as StandardMaterial3D).albedo_color.a = clamp(e.t / 0.08, 0.0, 1.0)
			if e.t <= 0.0:
				m.visible = false
	for e in flashes:
		if e.t > 0.0:
			e.t -= rd
			if e.t <= 0.0:
				e.m.visible = false
	p_light.light_energy = max(0.0, p_light.light_energy - rd * 70.0)
	e_light.light_energy = max(0.0, e_light.light_energy - rd * 55.0)
	for e in shells:
		if not e.live:
			continue
		var m: MeshInstance3D = e.m
		e.v.y -= 14.0 * delta
		m.global_position += e.v * delta
		m.rotation += Vector3(17, 9, 5) * delta
		if m.global_position.y < 0.02:
			m.global_position.y = 0.02
			e.v *= Vector3(0.6, -0.35, 0.6)
			if abs(e.v.y) < 0.4:
				e.live = false
	for e in decals:
		if e.t < 1.0:
			e.t = min(1.0, e.t + delta * (0.35 if e.slow else 6.0))
			var k: float = 1.0 - pow(1.0 - e.t, 3.0)
			var s: float = max(0.01, e.s * k)
			e.d.scale = Vector3(s, 1, s)

func reset() -> void:
	for e in decals:
		e.d.visible = false
	for e in shells:
		e.live = false
		e.m.visible = false

func _blood_texture() -> ImageTexture:
	var img = Image.create(128, 128, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for k in 10:
		var c = Vector2(64 + randf_range(-30, 30), 64 + randf_range(-30, 30))
		var r = randf_range(8, 26)
		for y in 128:
			for x in 128:
				var d = Vector2(x, y).distance_to(c)
				if d < r:
					var a: float = clamp((r - d) / 4.0, 0.0, 1.0) * 0.95
					var o = img.get_pixel(x, y)
					img.set_pixel(x, y, Color(1, 1, 1, max(o.a, a)))
	return ImageTexture.create_from_image(img)

func _soft_texture() -> ImageTexture:
	var img = Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var r = Vector2(x - 15.5, y - 15.5).length() / 16.0
			img.set_pixel(x, y, Color(1, 1, 1, clamp(1.0 - r, 0.0, 1.0) ** 1.5))
	return ImageTexture.create_from_image(img)

func _flash_texture() -> ImageTexture:
	var img = Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var p = Vector2(x - 31.5, y - 31.5) / 32.0
			var r = p.length()
			var ang = atan2(p.y, p.x)
			var star: float = pow(abs(cos(ang * 3.0)), 18.0) * (1.0 - r)
			var a: float = clamp((1.0 - r) * (1.0 - r) * 1.3 + star * 1.2, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 0.9, 0.7, a))
	return ImageTexture.create_from_image(img)
