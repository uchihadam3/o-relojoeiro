extends "res://scripts/actor.gd"
## Masked enforcers of "A Mesa": gunman, knife rusher and armoured brute.
const TYPES := {
	"gun": {"hp": 100.0, "speed": 3.3, "pref": [6.5, 11.0], "aim": 0.65, "burst": 2, "dmg": 13.0, "bspeed": 22.0, "cd": [1.3, 2.4]},
	"knife": {"hp": 55.0, "speed": 6.2, "pref": [0.0, 0.0], "aim": 0.0, "burst": 0, "dmg": 24.0, "bspeed": 0.0, "cd": [1.0, 1.7]},
	"brute": {"hp": 240.0, "speed": 2.5, "pref": [4.0, 7.0], "aim": 0.9, "burst": 1, "dmg": 9.0, "bspeed": 19.0, "cd": [2.0, 3.0]},
}
var kind = "gun"
var T: Dictionary
var state = "enter"
var t = 0.0
var cd = 1.0
var door: Dictionary
var dest = Vector3.ZERO
var repick = 0.0
var token = false
var burst = 0
var shot_t = 0.0
var aim_t = 0.0
var armor = false
var lunge_dir = Vector3.ZERO
var lunge_hit = false
var dead_t = 0.0
var pooled = false
var push = Vector3.ZERO
var laser: MeshInstance3D
var warn: MeshInstance3D
var cinematic = false

func setup(k: String, d: Dictionary, inside := false) -> void:
	kind = k
	T = TYPES[k]
	hp = T.hp
	max_hp = hp
	armor = k == "brute"
	door = d
	collision_layer = G.L_ENEMY
	collision_mask = G.L_WORLD
	var col = Color(0.5, 0.06, 0.1) if k == "gun" else (Color(0.3, 0.3, 0.33) if k == "knife" else Color(0.12, 0.12, 0.14))
	build(col, Color(0.02, 0.02, 0.02), "Idle" if k == "knife" else "Pistol_Idle", 1.22 if k == "brute" else 1.0, 0.55)
	_mask()
	if k == "knife":
		_knife()
	else:
		give_pistol(k == "brute")
	if k == "brute":
		_armor()
	global_position = d.inside if inside else d.outside
	state = "move" if inside else "enter"
	cd = randf_range(0.6, 1.4)
	_telegraphs()

func _mask() -> void:
	var m = StandardMaterial3D.new()
	m.albedo_color = Color(0.92, 0.9, 0.86)
	m.roughness = 0.2
	m.metallic = 0.1
	var sm = SphereMesh.new()
	sm.radius = 0.118
	sm.height = 0.25
	var mk = part(sm, m, Vector3(1.0, 1.05, 0.75))
	var head = skel.get_bone_global_rest(skel.find_bone("DEF-head")).origin
	attach("DEF-head", mk, head + Vector3(0, 0.11, 0.035))
	var em = StandardMaterial3D.new()
	em.albedo_color = Color(0, 0, 0)
	em.emission_enabled = true
	em.emission = Color(1, 0.1, 0.15)
	em.emission_energy_multiplier = 2.0 if kind == "brute" else 0.0
	for sx in [-1.0, 1.0]:
		var eb = BoxMesh.new()
		eb.size = Vector3(0.04, 0.016, 0.02)
		attach("DEF-head", part(eb, em), head + Vector3(sx * 0.042, 0.135, 0.12))

func _knife() -> void:
	var m = StandardMaterial3D.new()
	m.albedo_color = Color(0.85, 0.88, 0.95)
	m.metallic = 1.0
	m.roughness = 0.1
	var bm = BoxMesh.new()
	bm.size = Vector3(0.3, 0.05, 0.015)
	var k = part(bm, m)
	var hr = skel.get_bone_global_rest(skel.find_bone("DEF-hand.R")).origin
	attach("DEF-hand.R", k, hr + Vector3(-0.2, -0.02, 0.02))

func _armor() -> void:
	var m = StandardMaterial3D.new()
	m.albedo_color = Color(0.16, 0.17, 0.19)
	m.metallic = 0.8
	m.roughness = 0.35
	var bm = BoxMesh.new()
	bm.size = Vector3(0.44, 0.42, 0.08)
	var sp = skel.get_bone_global_rest(skel.find_bone("DEF-spine.003")).origin
	attach("DEF-spine.003", part(bm, m), sp + Vector3(0, -0.04, 0.13))
	var nm = StandardMaterial3D.new()
	nm.albedo_color = Color(0, 0, 0)
	nm.emission_enabled = true
	nm.emission = Color(1, 0.12, 0.18)
	nm.emission_energy_multiplier = 4.0
	var lb = BoxMesh.new()
	lb.size = Vector3(0.4, 0.03, 0.02)
	attach("DEF-spine.003", part(lb, nm), sp + Vector3(0, 0.15, 0.18))

func _telegraphs() -> void:
	if kind != "knife":
		var lm = StandardMaterial3D.new()
		lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		lm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		lm.albedo_color = Color(4.0, 0.2, 0.25, 0.0)
		laser = MeshInstance3D.new()
		var bm = BoxMesh.new()
		bm.size = Vector3(1, 1, 1)
		laser.mesh = bm
		laser.material_override = lm
		laser.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		laser.visible = false
		laser.top_level = true
		add_child(laser)
	else:
		var wm = StandardMaterial3D.new()
		wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		wm.albedo_color = Color(4.0, 0.25, 0.25, 0.8)
		warn = MeshInstance3D.new()
		var tm = TorusMesh.new()
		tm.inner_radius = 0.6
		tm.outer_radius = 0.7
		warn.mesh = tm
		warn.material_override = wm
		warn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		warn.visible = false
		warn.top_level = true
		add_child(warn)

func release_token() -> void:
	if token:
		token = false
		G.main.tokens = max(0, G.main.tokens - 1)
	if laser:
		laser.visible = false

func pick_dest() -> void:
	var hero: Vector3 = G.player.global_position
	var best = global_position
	for i in 10:
		var ang = randf() * TAU
		var r = randf_range(T.pref[0], T.pref[1])
		var p = Vector3(clamp(hero.x + sin(ang) * r, -18.5, 18.5), 0, clamp(hero.z + cos(ang) * r, -12.5, 12.5))
		best = p
		if G.main.los(p, hero):
			break
	dest = best
	repick = randf_range(1.8, 3.2)

func update(dt: float) -> void:
	if cinematic:
		return
	t += dt
	cd -= dt
	var hero: Vector3 = G.player.global_position
	var to_p = G.flat(hero - global_position)
	var dist = to_p.length()
	var want = Vector3.ZERO
	var spd: float = T.speed
	var face_t = atan2(to_p.x, to_p.z)
	var turn = 9.0
	var aim = 1.0 if kind != "knife" else 0.0
	var p_ok: bool = G.player.alive and G.main.state == "play" and G.player.fu.is_empty()
	match state:
		"enter":
			want = G.flat(door.inside - global_position)
			if want.length() < 0.5:
				state = "move"
				t = 0.0
			face_t = atan2(want.x, want.z)
			aim = 0.3
		"move":
			if kind == "knife":
				want = to_p
				if p_ok and dist < 3.0 and G.main.lungers == 0 and cd <= 0.0:
					state = "windup"
					t = 0.0
					G.main.lungers += 1
					act("Punch_Enter", 1.5, 0.05)
					G.sfx.play("knife")
			else:
				repick -= dt
				if repick <= 0.0 or global_position.distance_to(dest) < 0.6:
					pick_dest()
				want = G.flat(dest - global_position)
				if want.length() < 0.4:
					want = Vector3.ZERO
				spd *= 1.2 if dist > 14.0 else 0.8
				if p_ok and cd <= 0.0 and G.main.tokens < 2 and dist < 22.0 and G.main.los(global_position, hero):
					state = "aim"
					t = 0.0
					token = true
					G.main.tokens += 1
					G.sfx.play("laser", -6.0)
		"aim":
			turn = 2.0 if kind == "brute" else 2.7
			spd = 0.0
			aim_t = t / T.aim
			if t >= T.aim:
				state = "fire"
				t = 0.0
				burst = T.burst
				shot_t = 0.0
			if not p_ok:
				release_token()
				state = "move"
		"fire":
			spd = 0.0
			turn = 1.4
			shot_t -= dt
			if shot_t <= 0.0 and burst > 0:
				G.main.enemy_fire(self)
				fire_anim()
				burst -= 1
				shot_t = 0.17
			if burst <= 0 and shot_t <= 0.0:
				release_token()
				state = "recover"
				t = 0.0
				cd = randf_range(T.cd[0], T.cd[1])
		"recover":
			spd *= 0.5
			want = G.flat(dest - global_position) if kind != "knife" else Vector3.ZERO
			if t > 0.55:
				state = "move"
				t = 0.0
		"windup":
			spd = 0.0
			turn = 6.0
			aim_t = t / 0.45
			if t > 0.45:
				state = "lunge"
				t = 0.0
				lunge_dir = G.dir_of(yaw)
				lunge_hit = false
				act("Punch_Cross", 2.0, 0.03)
				G.sfx.play("whoosh")
		"lunge":
			turn = 0.0
			spd = 0.0
			velocity = lunge_dir * 12.5
			if not lunge_hit and dist < 1.1:
				lunge_hit = true
				if G.player.hurt(T.dmg, global_position):
					G.fx.bleed(hero + Vector3(0, 1.2, 0), lunge_dir)
			if t > 0.27:
				state = "recover"
				t = -0.5
				cd = randf_range(T.cd[0], T.cd[1])
				G.main.lungers = max(0, G.main.lungers - 1)
		"stagger":
			spd = 0.0
			turn = 0.0
			aim = 0.3
			if t > (0.3 if kind == "knife" else 0.45):
				state = "move"
				t = 0.0
				cd = max(cd, 0.4)
		"grabbed", "down":
			spd = 0.0
			turn = 0.0
		"dead":
			dead_t += dt
			velocity = push
			push *= max(0.0, 1.0 - dt * 5.0)
			_slide(dt)
			if dead_t > 1.0 and not pooled:
				pooled = true
				G.fx.pool(global_position - G.dir_of(yaw) * 0.9)
			animate(dt, 0.0, 0.0, 0.0)
			return
	if state != "lunge":
		if want.length() > 0.001 and spd > 0.0:
			want = want.normalized()
			for o in G.enemies:
				if o == self or not o.alive:
					continue
				var dv = G.flat(global_position - o.global_position)
				var d = dv.length()
				if d < 1.3 and d > 0.01:
					want += dv / d * (1.3 - d) * 1.6
			if kind != "knife" and dist < 3.0:
				want -= to_p.normalized()
			want = want.normalized() * spd
		else:
			want = Vector3.ZERO
		velocity = velocity.lerp(want, min(1.0, dt * 8.0)) + push
		push *= max(0.0, 1.0 - dt * 6.0)
	if state != "grabbed":
		_slide(dt)
		if state != "enter":
			global_position.x = clamp(global_position.x, -19.5, 19.5)
			global_position.z = clamp(global_position.z, -13.5, 13.5)
	if turn > 0.0:
		var d = wrapf(face_t - yaw, -PI, PI)
		face(yaw + clamp(d, -turn * dt, turn * dt))
	var hv = Vector3(velocity.x, 0, velocity.z)
	var ml = 0.0
	if hv.length() > 0.2:
		ml = wrapf(atan2(hv.x, hv.z) - yaw, -PI, PI)
	animate(dt, hv.length() if state != "lunge" else 0.0, ml, aim)
	_update_telegraphs()

func _slide(dt: float) -> void:
	var pd = get_physics_process_delta_time()
	var keep = velocity
	velocity = velocity * (dt / pd) if pd > 0.0 else velocity
	move_and_slide()
	velocity = keep
	global_position.y = 0.0

func _update_telegraphs() -> void:
	if laser:
		var on = state == "aim" or state == "fire"
		laser.visible = on
		if on:
			var m = muzzle_pos()
			m.y = 1.3
			var d = G.dir_of(yaw)
			var hit: Dictionary = G.main.ray(m, m + d * 30.0, G.L_WORLD | G.L_PLAYER)
			var end: Vector3 = hit.position if hit else m + d * 30.0
			var len = m.distance_to(end)
			laser.global_position = m + d * len * 0.5
			laser.global_rotation = Vector3(0, yaw, 0)
			laser.scale = Vector3(0.022, 0.022, len)
			var blink = 1.0
			if state == "aim" and aim_t > 0.75:
				blink = 1.0 if sin(G.main.gt * 70.0) > 0.0 else 0.25
			var a = 0.25 if state == "fire" else (0.25 + aim_t * 0.55) * blink
			(laser.material_override as StandardMaterial3D).albedo_color.a = a
	if warn:
		var on2 = state == "windup"
		warn.visible = on2
		if on2:
			warn.global_position = global_position + Vector3(0, 0.05, 0)
			warn.scale = Vector3.ONE * (1.4 - aim_t * 0.5)
			(warn.material_override as StandardMaterial3D).albedo_color.a = 0.4 + 0.6 * (sin(G.main.gt * 40.0) * 0.5 + 0.5)

func damage(dmg: float, dir: Vector3, o: Dictionary) -> void:
	if not alive:
		return
	var d = dmg
	if armor:
		d = 0.0 if o.get("fu", "") != "" else 10.0
		G.fx.sparks(global_position + Vector3(0, 1.3, 0), -dir)
		G.sfx.play("wall")
	elif o.get("head", false):
		d = 999.0
	hp -= d
	if not armor:
		G.fx.bleed(global_position + Vector3(0, 1.6 if o.get("head", false) else 1.25, 0), dir, o.get("head", false))
		G.sfx.play("head" if o.get("head", false) else "flesh")
	if hp <= 0.0:
		kill(dir, o)
		return
	if not armor and state != "grabbed":
		release_token()
		if state == "windup" or state == "lunge":
			G.main.lungers = max(0, G.main.lungers - 1)
		state = "stagger"
		t = 0.0
		push += dir * 2.5
		act("Hit_Chest", 1.5, 0.03)

func kill(dir: Vector3, o: Dictionary) -> void:
	release_token()
	if state == "windup" or state == "lunge":
		G.main.lungers = max(0, G.main.lungers - 1)
	alive = false
	state = "dead"
	dead_t = 0.0
	collision_layer = 0
	face(atan2(-dir.x, -dir.z))
	push = dir * (5.5 if o.get("head", false) else 3.5)
	stop_act()
	set_dead(true)
	if laser: laser.visible = false
	if warn: warn.visible = false
	G.main.on_enemy_killed(self, o)
