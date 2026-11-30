extends "res://scripts/actor.gd"
## Elias Varga, "O Relojoeiro": twin-stick gun-fu controller.
signal died

const SPEED := 6.4
var ammo = 15
const MAX_AMMO := 15
var reload_t = 0.0
var fire_cd = 0.0
var roll_t = -1.0
var roll_dir = Vector3.ZERO
var iframes = 0.0
var perfect_used = false
var tempo = 0.4
var focus = false
var tick_t = 0.0
var tick_hi = false
var fu: Dictionary = {}
var last_hurt = -99.0
var hit_flash = 0.0
var aim_point = Vector3.ZERO
var aim_yaw = PI
var aim_valid = false
var stats = {}
var dead_t = 0.0
var controlled = true

func setup() -> void:
	collision_layer = G.L_PLAYER
	collision_mask = G.L_WORLD
	build(Color(0.36, 0.39, 0.47), Color(0.08, 0.08, 0.09), "Pistol_Idle", 1.0, 0.9)
	give_pistol()
	_dress()
	face(PI)
	var l = OmniLight3D.new()
	l.light_color = Color(1.0, 0.86, 0.7)
	l.light_energy = 0.9
	l.omni_range = 6.0
	l.position = Vector3(0.8, 4.0, 2.0)
	l.light_volumetric_fog_energy = 0.0
	l.light_specular = 0.08
	add_child(l)

func _dress() -> void:
	# a charcoal fedora with a brass band: reads clearly from the top-down camera
	var felt = StandardMaterial3D.new()
	felt.albedo_color = Color(0.24, 0.24, 0.27)
	felt.roughness = 0.7
	felt.rim_enabled = true
	felt.rim = 0.6
	var head = skel.get_bone_global_rest(skel.find_bone("DEF-head")).origin
	var brim = CylinderMesh.new()
	brim.top_radius = 0.2
	brim.bottom_radius = 0.21
	brim.height = 0.018
	attach("DEF-head", part(brim, felt), head + Vector3(0, 0.205, 0.0))
	var crown = CylinderMesh.new()
	crown.top_radius = 0.1
	crown.bottom_radius = 0.122
	crown.height = 0.13
	attach("DEF-head", part(crown, felt), head + Vector3(0, 0.27, -0.005))
	var band = StandardMaterial3D.new()
	band.albedo_color = Color(0.8, 0.58, 0.22)
	band.metallic = 1.0
	band.roughness = 0.3
	var bm = CylinderMesh.new()
	bm.top_radius = 0.124
	bm.bottom_radius = 0.124
	bm.height = 0.03
	attach("DEF-head", part(bm, band), head + Vector3(0, 0.225, -0.005))
	var shirt = StandardMaterial3D.new()
	shirt.albedo_color = Color(0.85, 0.83, 0.78)
	var cb = BoxMesh.new()
	cb.size = Vector3(0.12, 0.2, 0.02)
	var c = part(cb, shirt)
	var sp = skel.get_bone_global_rest(skel.find_bone("DEF-spine.003")).origin
	attach("DEF-spine.003", c, sp + Vector3(0, 0.07, 0.115))
	var brass = StandardMaterial3D.new()
	brass.albedo_color = Color(0.9, 0.65, 0.25)
	brass.metallic = 1.0
	brass.roughness = 0.2
	brass.emission_enabled = true
	brass.emission = Color(1, 0.65, 0.25)
	brass.emission_energy_multiplier = 1.5
	var wm = CylinderMesh.new()
	wm.top_radius = 0.045
	wm.bottom_radius = 0.045
	wm.height = 0.025
	var w = part(wm, brass)
	var hl = skel.get_bone_global_rest(skel.find_bone("DEF-forearm.L")).origin
	attach("DEF-forearm.L", w, hl + Vector3(0.24, 0.0, 0.0), Basis(Vector3(0, 0, 1), PI / 2))

func reset_state() -> void:
	hp = 100.0
	ammo = MAX_AMMO
	reload_t = 0.0
	fire_cd = 0.0
	roll_t = -1.0
	iframes = 0.0
	focus = false
	fu = {}
	alive = true
	dead_t = 0.0
	velocity = Vector3.ZERO
	set_dead(false)
	stop_act()

func update(rdt: float, wdt: float, input: Dictionary) -> void:
	var pdt = rdt * 0.85 if focus else wdt
	hit_flash = max(0.0, hit_flash - rdt * 4.0)
	iframes -= pdt
	fire_cd -= pdt
	if not alive:
		dead_t += wdt
		animate(wdt, 0.0, 0.0, 0.0)
		return
	if reload_t > 0.0:
		reload_t -= pdt
		if reload_t <= 0.0:
			ammo = MAX_AMMO
	# --- aim ---
	aim_valid = false
	if input.aim_mouse:
		var d: Vector3 = G.flat(input.aim_point - global_position)
		if d.length() > 0.4:
			aim_yaw = atan2(d.x, d.z)
			aim_valid = true
		aim_point = input.aim_point
	elif input.aim_stick.length() > 0.25:
		aim_yaw = atan2(input.aim_stick.x, input.aim_stick.y)
		aim_valid = true
	else:
		var near = G.main.nearest_enemy(global_position, 13.0)
		if near:
			aim_yaw = G.yaw_to(global_position, near.global_position)
		elif input.move.length() > 0.1:
			aim_yaw = atan2(input.move.x, input.move.y)
	var move_vec = Vector3(input.move.x, 0, input.move.y)
	if not fu.is_empty():
		G.main.update_finisher(rdt)
		animate(rdt, 0.0, 0.0, 1.0)
		return
	if roll_t >= 0.0:
		roll_t += pdt / 0.62
		var sp = 10.5 * (1.0 - roll_t * 0.7)
		velocity = roll_dir * sp
		face(lerp_angle(yaw, atan2(roll_dir.x, roll_dir.z), min(1.0, pdt * 30.0)))
		_move(pdt)
		if roll_t >= 1.0:
			roll_t = -1.0
		animate(pdt, 0.0, 0.0, 0.0)
		return
	var desired = move_vec * SPEED
	velocity = velocity.lerp(desired, min(1.0, pdt * 16.0))
	_move(pdt)
	face(lerp_angle(yaw, aim_yaw, min(1.0, pdt * 24.0)))
	if input.roll:
		roll_dir = move_vec.normalized() if move_vec.length() > 0.2 else G.dir_of(yaw)
		roll_t = 0.0
		iframes = 0.42
		perfect_used = false
		face(atan2(roll_dir.x, roll_dir.z))
		act("Roll", 2.35, 0.03)
		G.sfx.play("whoosh")
		return
	if input.fu:
		var t = G.main.finisher_target()
		if t:
			G.main.start_finisher(t)
			return
		else:
			act("Punch_Jab", 2.0)
			G.sfx.play("whoosh")
	if input.reload:
		start_reload()
	if input.fire and fire_cd <= 0.0 and reload_t <= 0.0:
		if ammo > 0:
			G.main.hero_shoot()
		else:
			G.sfx.play("empty")
			fire_cd = 0.25
			start_reload()
	if input.focus:
		if focus:
			focus = false
			G.sfx.play("slow_out")
		elif tempo >= 0.25:
			focus = true
			G.sfx.play("slow_in")
			G.hud.feed("TEMPO DO RELOJOEIRO", "gold")
	if focus:
		tempo -= rdt * 0.22
		tick_t -= rdt
		if tick_t <= 0.0:
			tick_t = 0.5
			tick_hi = not tick_hi
			G.sfx.play("tick" if tick_hi else "tock", -4.0, 0.0)
		if tempo <= 0.0:
			tempo = 0.0
			focus = false
			G.sfx.play("slow_out")
	if G.main.gt - last_hurt > 3.5 and hp < 60.0:
		hp = min(60.0, hp + rdt * 7.0)
	var hv = Vector3(velocity.x, 0, velocity.z)
	var ml = 0.0
	if hv.length() > 0.2:
		ml = wrapf(atan2(hv.x, hv.z) - yaw, -PI, PI)
	animate(pdt, hv.length(), ml, 1.0 if reload_t <= 0.0 else 0.6)

func _move(dt: float) -> void:
	# move_and_slide uses the physics delta; scale velocity so slow-motion and focus stay correct
	var pd = get_physics_process_delta_time()
	var keep = velocity
	velocity = velocity * (dt / pd) if pd > 0.0 else velocity
	move_and_slide()
	velocity = keep
	global_position.y = 0.0

func start_reload() -> void:
	if reload_t > 0.0 or ammo >= MAX_AMMO:
		return
	reload_t = 1.1
	reload_anim()
	G.sfx.play("reload")

func hurt(dmg: float, from: Vector3) -> bool:
	if iframes > 0.0 or not fu.is_empty() or not alive or not controlled:
		return false
	hp -= dmg
	last_hurt = G.main.gt
	hit_flash = 1.0
	G.main.on_hero_hurt(dmg, from)
	if hp <= 0.0:
		hp = 0.0
		alive = false
		set_dead(true)
		died.emit()
	elif roll_t < 0.0:
		act("Hit_Chest", 1.6, 0.03)
	return true
