extends Node3D
## Game flow (intro → lobby → cutscene → fight), camera, time, waves and the gun-fu combat rules.
const Player := preload("res://scripts/player.gd")
const Enemy := preload("res://scripts/enemy.gd")
const SAVE_PATH := "user://save.json"

var state = "boot"
var gt = 0.0
var ts = 1.0
var hitstop = 0.0
var slow = {"fu": false, "dodge": 0.0, "kill": 0.0, "death": false, "cine": 1.0}
var tokens = 0
var lungers = 0
var save = {"wave": 0, "cam": 0, "best": ""}
var stats = {}
var combo = 0
var combo_t = 0.0
var player
var cam: Camera3D
var ring: MeshInstance3D
var bracket: MeshInstance3D
var rounds: Array = []
var using_mouse = true
var last_tick = 0
var flash = 0.0
var low_v = 0.0
var slow_v = 0.0
var sat_v = 1.0
var beat_t = 0.0

# camera
const MODES := [
	{"name": "Tática 3/4", "pitch": 56.0, "dist": 21.0, "fov": 38.0, "look": 0.3},
	{"name": "Top-down clássica", "pitch": 80.0, "dist": 24.0, "fov": 36.0, "look": 0.34},
	{"name": "Cinemática baixa", "pitch": 40.0, "dist": 15.5, "fov": 44.0, "look": 0.22},
]
var cam_mode = 0
var cam_focus = Vector3.ZERO
var cam_pos = Vector3(0, 14, 24)
var cam_look = Vector3.ZERO
var cam_zoom = 1.0
var cam_zoom_t = 1.0
var cam_pitch_add = 0.0
var cam_pitch_add_t = 0.0
var cam_yaw = 0.0
var cam_yaw_t = 0.0
var cam_override = null
var cam_override_w = 0.0
var cine_cam = null
var trauma = 0.0
var aim_off = Vector3.ZERO

# waves
const WAVES := [
	{"name": "A entrada", "q": "gggg", "max": 3},
	{"name": "A pista", "q": "gkgkgg", "max": 4},
	{"name": "A Mesa manda o pesado", "q": "gkbgkgg", "max": 5},
]
var wave_i = 0
var queue: Array = []
var spawn_cd = 0.0
var clear_t = -1.0
var killed = 0
var total = 0
var act_done = false
var dead_timer = -1.0

# cutscene
var ct = 0.0
var cine_flags = {}
var cast: Array = []
var skip_hold = 0.0

# autotest
var autotest = ""
var at_t = 0.0
var at_flags = {}
var test_input = null

func _ready() -> void:
	G.main = self
	for w in WAVES:
		total += w.q.length()
	_inputs()
	_load()
	cam_mode = int(save.get("cam", 0))
	G.sfx = preload("res://scripts/sfx.gd").new()
	add_child(G.sfx)
	G.level = preload("res://scripts/level.gd").new()
	add_child(G.level)
	G.fx = preload("res://scripts/fx.gd").new()
	add_child(G.fx)
	cam = Camera3D.new()
	cam.fov = 38.0
	cam.far = 200.0
	add_child(cam)
	G.cam = cam
	G.hud = preload("res://scripts/hud.gd").new()
	add_child(G.hud)
	G.hud.menu_action.connect(_on_menu)
	player = Player.new()
	add_child(player)
	player.setup()
	player.died.connect(_on_hero_died)
	G.player = player
	player.global_position = Vector3(0, 0, 3)
	_ring()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--autotest="):
			autotest = a.substr(11)
	_start_intro()

# ---------- input ----------
func _act(name: String, events: Array) -> void:
	if not InputMap.has_action(name):
		InputMap.add_action(name, 0.2)
	for e in events:
		InputMap.action_add_event(name, e)

func _key(k: Key) -> InputEventKey:
	var e = InputEventKey.new()
	e.physical_keycode = k
	return e

func _mb(b: MouseButton) -> InputEventMouseButton:
	var e = InputEventMouseButton.new()
	e.button_index = b
	return e

func _jb(b: JoyButton) -> InputEventJoypadButton:
	var e = InputEventJoypadButton.new()
	e.button_index = b
	return e

func _ja(a: JoyAxis, v: float) -> InputEventJoypadMotion:
	var e = InputEventJoypadMotion.new()
	e.axis = a
	e.axis_value = v
	return e

func _inputs() -> void:
	_act("move_left", [_key(KEY_A), _key(KEY_LEFT), _ja(JOY_AXIS_LEFT_X, -1.0)])
	_act("move_right", [_key(KEY_D), _key(KEY_RIGHT), _ja(JOY_AXIS_LEFT_X, 1.0)])
	_act("move_up", [_key(KEY_W), _key(KEY_UP), _ja(JOY_AXIS_LEFT_Y, -1.0)])
	_act("move_down", [_key(KEY_S), _key(KEY_DOWN), _ja(JOY_AXIS_LEFT_Y, 1.0)])
	_act("aim_left", [_ja(JOY_AXIS_RIGHT_X, -1.0)])
	_act("aim_right", [_ja(JOY_AXIS_RIGHT_X, 1.0)])
	_act("aim_up", [_ja(JOY_AXIS_RIGHT_Y, -1.0)])
	_act("aim_down", [_ja(JOY_AXIS_RIGHT_Y, 1.0)])
	_act("fire", [_mb(MOUSE_BUTTON_LEFT), _ja(JOY_AXIS_TRIGGER_RIGHT, 1.0)])
	_act("fu", [_mb(MOUSE_BUTTON_RIGHT), _key(KEY_F), _key(KEY_E), _jb(JOY_BUTTON_X), _jb(JOY_BUTTON_B)])
	_act("roll", [_key(KEY_SPACE), _key(KEY_SHIFT), _jb(JOY_BUTTON_A)])
	_act("focus", [_key(KEY_Q), _jb(JOY_BUTTON_LEFT_SHOULDER), _ja(JOY_AXIS_TRIGGER_LEFT, 1.0)])
	_act("reload", [_key(KEY_R), _jb(JOY_BUTTON_Y)])
	_act("cam", [_key(KEY_C), _jb(JOY_BUTTON_BACK)])
	_act("pause", [_key(KEY_ESCAPE), _key(KEY_P), _jb(JOY_BUTTON_START)])
	_act("skip", [_key(KEY_SPACE), _key(KEY_ENTER), _key(KEY_ESCAPE), _mb(MOUSE_BUTTON_LEFT), _jb(JOY_BUTTON_A)])

func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch or e is InputEventScreenDrag:
		using_mouse = false
	elif e is InputEventMouseMotion and e.device != -1 and not G.hud.touch.active:
		using_mouse = true
	elif e is InputEventJoypadMotion and abs(e.axis_value) > 0.3:
		using_mouse = false
	if state == "intro" and (e is InputEventKey or e is InputEventMouseButton or e is InputEventJoypadButton) and e.is_pressed():
		_to_menu()

func gather_input() -> Dictionary:
	if test_input != null:
		return test_input
	var tc = G.hud.touch
	if tc.active:
		var cy0 = cos(cam_yaw)
		var sy0 = sin(cam_yaw)
		var tm: Vector2 = tc.move
		var ta: Vector2 = tc.aim
		return {"move": Vector2(tm.x * cy0 + tm.y * sy0, -tm.x * sy0 + tm.y * cy0), "aim_stick": Vector2(ta.x * cy0 + ta.y * sy0, -ta.x * sy0 + ta.y * cy0),
			"aim_mouse": false, "aim_point": Vector3.ZERO, "fire": tc.fire, "roll": tc.take("roll"), "fu": tc.take("fu"), "reload": false, "focus": tc.take("focus")}
	var mv = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var cy = cos(cam_yaw)
	var sy = sin(cam_yaw)
	mv = Vector2(mv.x * cy + mv.y * sy, -mv.x * sy + mv.y * cy)
	var st = Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down")
	st = Vector2(st.x * cy + st.y * sy, -st.x * sy + st.y * cy)
	var d = {"move": mv, "aim_stick": st, "aim_mouse": false, "aim_point": Vector3.ZERO,
		"fire": Input.is_action_pressed("fire"), "roll": Input.is_action_just_pressed("roll"),
		"fu": Input.is_action_just_pressed("fu"), "reload": Input.is_action_just_pressed("reload"),
		"focus": Input.is_action_just_pressed("focus")}
	if using_mouse:
		var mp = get_viewport().get_mouse_position()
		var o = cam.project_ray_origin(mp)
		var n = cam.project_ray_normal(mp)
		if abs(n.y) > 0.001:
			var t = (1.2 - o.y) / n.y
			d.aim_point = o + n * t
			d.aim_mouse = true
	return d

# ---------- save ----------
func _load() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		var f = FileAccess.open(SAVE_PATH, FileAccess.READ)
		var j = JSON.parse_string(f.get_as_text())
		if j is Dictionary:
			save.merge(j, true)

func persist() -> void:
	var f = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(save))

# ---------- intro & menu ----------
func _start_intro() -> void:
	state = "intro"
	G.hud.show_only(["studio"])
	var st: Control = G.hud.screens.studio
	var logo: Control = st.get_meta("logo")
	var sub: Control = st.get_meta("sub")
	logo.modulate.a = 0.0
	sub.modulate.a = 0.0
	logo.pivot_offset = logo.custom_minimum_size * 0.5
	logo.scale = Vector2(0.95, 0.95)
	var tw = create_tween()
	tw.tween_interval(0.4)
	tw.tween_callback(func(): G.sfx.play("logo", 0.0, 0.0))
	tw.parallel().tween_property(logo, "modulate:a", 1.0, 1.4)
	tw.parallel().tween_property(logo, "scale", Vector2.ONE, 4.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(sub, "modulate:a", 1.0, 0.8)
	tw.tween_interval(1.6)
	tw.tween_property(st, "modulate:a", 0.0, 0.8)
	tw.tween_callback(func():
		if state != "intro": return
		st.modulate.a = 1.0
		var tc: Control = G.hud.screens.title
		tc.modulate.a = 0.0
		G.hud.show_only(["title"])
		G.sfx.play("title", 0.0, 0.0)
		var t2 = create_tween()
		t2.tween_property(tc, "modulate:a", 1.0, 1.2)
		t2.tween_interval(2.8)
		t2.tween_property(tc, "modulate:a", 0.0, 0.8)
		t2.tween_callback(func():
			tc.modulate.a = 1.0
			if state == "intro": _to_menu()))

func _to_menu() -> void:
	state = "menu"
	Engine.time_scale = 1.0
	_reset_fight(0)
	G.level.set_gate(false)
	player.global_position = Vector3(0, 0, 3)
	player.face(PI)
	_refresh_menu()
	G.hud.show_only(["menu"])
	G.hud.letterbox(false)
	G.hud.subtitle("", "")
	G.hud.fade_to(0.0, 0.6)
	G.sfx.music_on(true, -9.0)
	G.hud.menu_buttons.play.grab_focus()

func _refresh_menu() -> void:
	var b: Dictionary = G.hud.menu_buttons
	b.play.text = "Novo jogo"
	b.cont.text = "Continuar  ·  onda %d de %d" % [int(save.wave) + 1, WAVES.size()] if int(save.wave) > 0 else "Continuar"
	b.cont.disabled = int(save.wave) <= 0
	b.cam.text = "Câmera  ·  " + MODES[cam_mode].name
	b.pcam.text = "Câmera  ·  " + MODES[cam_mode].name
	b.full.text = "Tela cheia  ·  " + ("sim" if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN else "não")
	b.quit.text = "Sair"
	b.foot.text = "WASD move · mouse mira · F gun-fu · Espaço rola · Q tempo lento · controle também funciona" + (("\nMelhor nota: " + str(save.best)) if str(save.best) != "" else "")

func _on_menu(id: String) -> void:
	G.sfx.play("ui", -4.0, 0.0)
	match id:
		"play":
			save.wave = 0
			persist()
			_start_cutscene()
		"cont":
			begin_play(int(save.wave))
		"cam":
			cam_mode = (cam_mode + 1) % MODES.size()
			save.cam = cam_mode
			persist()
			_refresh_menu()
		"full":
			if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MAXIMIZED)
			else:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
			_refresh_menu()
		"quit":
			get_tree().quit()
		"resume":
			_resume()
		"restart":
			begin_play(wave_i)
		"menu":
			save.wave = wave_i if state != "result" else 0
			persist()
			_to_menu()
		"again":
			save.wave = 0
			persist()
			begin_play(0)

func _pause() -> void:
	if state != "play":
		return
	G.hud.touch.reset()
	state = "pause"
	_refresh_menu()
	G.hud.show_only(["pause"])
	G.sfx.set_time(0.15)

func _resume() -> void:
	state = "play"
	G.hud.show_only(["hud"])

# ---------- fight setup ----------
func _reset_fight(wave: int) -> void:
	for e in G.enemies:
		e.queue_free()
	G.enemies.clear()
	for r in rounds:
		r.m.queue_free()
	rounds.clear()
	for c in cast:
		c.queue_free()
	cast.clear()
	G.fx.reset()
	tokens = 0
	lungers = 0
	player.reset_state()
	player.tempo = 0.5 if wave > 0 else 0.4
	player.controlled = true
	player.global_position = Vector3(0, 0, 10)
	player.face(PI)
	slow = {"fu": false, "dodge": 0.0, "kill": 0.0, "death": false, "cine": 1.0}
	cam_override = null
	cam_override_w = 0.0
	cam_zoom_t = 1.0
	cam_pitch_add_t = 0.0
	cam_yaw_t = 0.0
	killed = 0
	for i in wave:
		killed += WAVES[i].q.length()
	act_done = false
	dead_timer = -1.0
	combo = 0
	G.hud.set_combo(0)
	if wave == 0:
		stats = {"shots": 0, "hits": 0, "kills": 0, "heads": 0, "fus": 0, "dmg": 0.0, "time": 0.0, "perfect": 0}

func begin_play(wave := 0) -> void:
	var from_cine = state == "cine"
	if not from_cine:
		_reset_fight(wave)
	else:
		G.hud.subtitle("", "")
		G.hud.fade_to(0.0, 0.2)
		for c in cast:
			if c.alive:
				c.alive = false
				c.set_dead(true)
		player.controlled = true
		player.stop_act()
		_cine_walk(false)
		if player.global_position.z > 12.5:
			player.global_position = Vector3(0, 0, 11)
	state = "play"
	slow.cine = 1.0
	cine_cam = null
	G.level.set_gate(true)
	G.hud.letterbox(false)
	G.hud.show_only(["hud"])
	G.sfx.music_on(true, -7.0)
	_start_wave(wave, true)
	if wave == 0:
		G.hud.help_visible(true)
	else:
		G.hud.chapter("Checkpoint", "Onda %d de %d" % [wave + 1, WAVES.size()], 2.0)
	_update_obj()

func _start_wave(i: int, fresh: bool) -> void:
	wave_i = i
	queue = Array(WAVES[i].q.split(""))
	spawn_cd = 0.6 if fresh else 1.4
	clear_t = -1.0
	save.wave = i
	persist()
	if not fresh:
		G.hud.chapter("Onda %d de %d" % [i + 1, WAVES.size()], WAVES[i].name, 2.4)

func _update_waves(dt: float) -> void:
	if act_done:
		return
	var al = alive_count()
	spawn_cd -= dt
	if queue.size() > 0 and al < WAVES[wave_i].max and spawn_cd <= 0.0:
		var doors: Array = G.level.doors.duplicate()
		doors.sort_custom(func(a, b): return a.inside.distance_to(player.global_position) + randf() * 8.0 > b.inside.distance_to(player.global_position) + randf() * 8.0)
		spawn_enemy(queue.pop_front(), doors[0])
		spawn_cd = randf_range(0.7, 1.5)
	if queue.is_empty() and al == 0 and clear_t < 0.0:
		clear_t = 0.0
	if clear_t >= 0.0:
		clear_t += dt
		if clear_t > 2.2:
			if wave_i + 1 < WAVES.size():
				_start_wave(wave_i + 1, false)
			else:
				act_done = true
				_finish_act()

func spawn_enemy(code: String, door: Dictionary, inside := false):
	var e = Enemy.new()
	add_child(e)
	e.setup({"g": "gun", "k": "knife", "b": "brute"}[code], door, inside)
	e.face(G.yaw_to(e.global_position, player.global_position))
	G.enemies.append(e)
	G.sfx.play("door", -6.0)
	return e

func alive_count() -> int:
	var n = 0
	for e in G.enemies:
		if e.alive:
			n += 1
	return n

func nearest_enemy(p: Vector3, max_d: float):
	var best = null
	var bd = max_d
	for e in G.enemies:
		if not e.alive or e.state == "enter":
			continue
		var d: float = e.global_position.distance_to(p)
		if d < bd and los(p, e.global_position):
			bd = d
			best = e
	return best

func _update_obj() -> void:
	G.hud.objective("Ato I · Clube Hélio   ·   %d/%d da Mesa" % [killed, total])

# ---------- physics helpers ----------
func ray(a: Vector3, b: Vector3, mask: int, exclude: Array = []) -> Dictionary:
	var q = PhysicsRayQueryParameters3D.create(a, b, mask, exclude)
	return get_world_3d().direct_space_state.intersect_ray(q)

func los(a: Vector3, b: Vector3) -> bool:
	var h = ray(Vector3(a.x, 1.3, a.z), Vector3(b.x, 1.3, b.z), G.L_WORLD)
	return h.is_empty()

# ---------- combat: hero ----------
func _assist(base: float, max_deg: float):
	var best = null
	var bd = deg_to_rad(max_deg)
	for e in G.enemies:
		if not e.alive or e.state == "grabbed":
			continue
		var d: float = e.global_position.distance_to(player.global_position)
		if d > 26.0:
			continue
		var a: float = abs(wrapf(G.yaw_to(player.global_position, e.global_position) - base, -PI, PI))
		if a < bd and los(player.global_position, e.global_position):
			bd = a
			best = e
	return best

func hero_shoot() -> void:
	var a: float = player.yaw
	var tgt = _assist(a, 3.5 if using_mouse else 15.0)
	if tgt:
		a = G.yaw_to(player.global_position, tgt.global_position)
	if not player.focus:
		a += randf_range(-0.012, 0.012)
	var d = G.dir_of(a)
	var o: Vector3 = player.global_position + Vector3(0, 1.3, 0)
	var h = ray(o, o + d * 40.0, G.L_WORLD | G.L_ENEMY | G.L_PROP, [player.get_rid()])
	var end: Vector3 = h.position if h else o + d * 40.0
	var m: Vector3 = player.muzzle_pos()
	G.fx.tracer(m, end)
	G.fx.flash(m, true)
	G.fx.shell(m, Vector3(cos(a), 0, -sin(a)))
	G.sfx.play("shot")
	G.sfx.play("shell", -10.0)
	shake(0.13)
	player.fire_anim()
	G.hud.cross_kick = 1.0
	stats.shots += 1
	player.ammo -= 1
	player.fire_cd = 0.125
	if h:
		var c = h.collider
		if c and c.has_method("damage"):
			stats.hits += 1
			var precise: bool = using_mouse and Vector2(player.aim_point.x - c.global_position.x, player.aim_point.z - c.global_position.z).length() < 0.55
			var execu: bool = c.state == "stagger" or c.state == "down"
			c.damage(55.0, d, {"head": precise or execu or player.focus, "exec": execu})
		elif c and c.has_meta("bottle"):
			var b: Node3D = c.get_meta("bottle")
			G.fx.glass(b.global_position)
			G.sfx.play("glass", -4.0)
			b.visible = false
			c.queue_free()
		else:
			G.fx.sparks(end, -d, 10)
			G.sfx.play("wall", -6.0)
	if player.ammo <= 0:
		player.start_reload()

func on_hero_hurt(dmg: float, from: Vector3) -> void:
	stats.dmg += dmg
	flash = 1.0
	shake(0.38)
	G.sfx.play("hurt")
	hitstop = 0.035
	combo = 0
	G.hud.set_combo(0)
	var sp = cam.unproject_position(from + Vector3(0, 1, 0))
	var hp = cam.unproject_position(player.global_position + Vector3(0, 1, 0))
	G.hud.damage_mark(atan2(sp.y - hp.y, sp.x - hp.x))

func _on_hero_died() -> void:
	slow.death = true
	player.focus = false
	G.sfx.play("slow_in")
	G.sfx.music_on(false)
	G.hud.feed("O RELOJOEIRO CAIU", "red")
	dead_timer = 0.0

func on_enemy_killed(e, o: Dictionary) -> void:
	killed += 1
	stats.kills += 1
	if o.get("head", false):
		stats.heads += 1
	_update_obj()
	player.tempo = min(1.0, player.tempo + (0.2 if o.get("fu", "") != "" else (0.14 if o.get("head", false) else 0.1)))
	combo += 1
	combo_t = 3.0
	G.hud.set_combo(combo)
	var label: String = o.get("fu", "")
	if label == "":
		label = "EXECUÇÃO" if o.get("exec", false) else ("HEADSHOT" if o.get("head", false) else ("FOGO AMIGO" if o.get("friendly", false) else "DOUBLE TAP"))
	G.hud.feed(label, "gold" if o.get("head", false) or o.get("fu", "") != "" else "")
	shake(0.18)
	if queue.is_empty() and alive_count() == 0 and state == "play":
		slow.kill = 1.5
		cam_override = e.global_position.lerp(player.global_position, 0.35) + Vector3(0, 0.8, 0)
		cam_override_w = 1.0
		cam_zoom_t = 0.5
		cam_pitch_add_t = -14.0
		cam_yaw_t = 0.35
		G.sfx.play("slow_in")
		get_tree().create_timer(1.5, true, false, true).timeout.connect(func():
			cam_override_w = 0.0
			cam_zoom_t = 1.0
			cam_pitch_add_t = 0.0
			cam_yaw_t = 0.0)
	var bodies = G.enemies.filter(func(x): return not x.alive)
	if bodies.size() > 14:
		var b = bodies[0]
		G.enemies.erase(b)
		b.queue_free()

# ---------- combat: enemies ----------
func enemy_fire(e) -> void:
	var m: Vector3 = e.muzzle_pos()
	m.y = 1.3
	var pellets = 5 if e.kind == "brute" else 1
	var spread = 0.28 if e.kind == "brute" else 0.035
	for i in pellets:
		var a: float = e.yaw + ((float(i) / (pellets - 1) - 0.5) * spread if pellets > 1 else randf_range(-spread, spread))
		_round(m, G.dir_of(a), e.T.bspeed * randf_range(0.95, 1.05), e.T.dmg, e)
	G.fx.flash(m, false, 1.6 if e.kind == "brute" else 1.0)
	G.sfx.play("shotgun" if e.kind == "brute" else "eshot", -2.0 - clamp(e.global_position.distance_to(player.global_position) / 6.0, 0.0, 8.0))
	shake(0.04)

var round_mat: StandardMaterial3D
func _round(p: Vector3, d: Vector3, speed: float, dmg: float, owner) -> void:
	if round_mat == null:
		round_mat = StandardMaterial3D.new()
		round_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		round_mat.albedo_color = Color(5.0, 1.6, 0.5)
	var mi = MeshInstance3D.new()
	var cm = CapsuleMesh.new()
	cm.radius = 0.05
	cm.height = 0.55
	mi.mesh = cm
	mi.material_override = round_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_position = p
	mi.look_at(p + d, Vector3.UP)
	mi.rotate_object_local(Vector3.RIGHT, PI / 2)
	rounds.append({"m": mi, "p": p, "v": d * speed, "life": 2.2, "dmg": dmg, "owner": owner, "near": false})

func _update_rounds(dt: float) -> void:
	var keep: Array = []
	for r in rounds:
		var p: Vector3 = r.p
		var np: Vector3 = p + r.v * dt
		var dead = false
		var w = ray(p, np, G.L_WORLD)
		var wt = 1.0
		if w:
			wt = p.distance_to(w.position) / max(0.0001, p.distance_to(np))
		var seg = np - p
		var hp: Vector3 = player.global_position + Vector3(0, 1.3, 0)
		var tt = 0.0
		if seg.length_squared() > 0.0:
			tt = clamp((hp - p).dot(seg) / seg.length_squared(), 0.0, 1.0)
		var pd = Vector2((p + seg * tt - hp).x, (p + seg * tt - hp).z).length()
		if player.alive and state == "play" and tt <= wt:
			if pd < 0.42 and player.iframes <= 0.0 and player.fu.is_empty():
				if player.hurt(r.dmg, p):
					G.fx.bleed(hp, r.v.normalized())
					G.sfx.play("flesh")
				dead = true
			elif pd < 1.15 and player.iframes > 0.0 and player.roll_t >= 0.0 and not player.perfect_used and not r.near:
				r.near = true
				player.perfect_used = true
				_perfect_dodge()
		if not dead:
			for e in G.enemies:
				if not e.alive or e == r.owner or e.state == "enter":
					continue
				var ep: Vector3 = e.global_position
				var mid = p + seg * 0.5
				if Vector2(mid.x - ep.x, mid.z - ep.z).length() < 0.45:
					e.damage(45.0, r.v.normalized(), {"friendly": true})
					dead = true
					break
		if not dead and w:
			G.fx.sparks(w.position, -r.v.normalized(), 6)
			dead = true
		r.life -= dt
		if dead or r.life <= 0.0:
			r.m.queue_free()
			continue
		r.p = np
		r.m.global_position = np
		keep.append(r)
	rounds = keep

func _perfect_dodge() -> void:
	slow.dodge = 0.9
	player.tempo = min(1.0, player.tempo + 0.25)
	stats.perfect += 1
	G.hud.feed("ESQUIVA PERFEITA", "gold")
	G.sfx.play("perfect")
	G.sfx.play("slow_in")

# ---------- gun-fu finishers ----------
func finisher_target():
	var best = null
	var bs = 1e9
	for e in G.enemies:
		if not e.alive or e.state == "enter" or e.state == "grabbed":
			continue
		var d: float = e.global_position.distance_to(player.global_position)
		var counter: bool = e.kind == "knife" and (e.state == "windup" or e.state == "lunge")
		if d > (3.9 if counter else 3.3):
			continue
		if not los(player.global_position, e.global_position):
			continue
		var s: float = d + abs(wrapf(G.yaw_to(player.global_position, e.global_position) - player.yaw, -PI, PI)) * 0.8 - (3.0 if counter else 0.0)
		if s < bs:
			bs = s
			best = e
	return best

func start_finisher(e) -> void:
	var type = "strike"
	if e.kind == "knife" and (e.state == "windup" or e.state == "lunge"):
		type = "counter"
		lungers = max(0, lungers - 1)
	elif e.armor:
		type = "break"
	elif randf() < 0.45:
		type = "down"
	e.release_token()
	var dir: Vector3 = G.flat(e.global_position - player.global_position).normalized()
	var stand: Vector3 = e.global_position - dir * 0.95
	player.fu = {"type": type, "e": e, "t": 0.0, "from": player.global_position, "stand": stand, "dir": dir, "ev": {},
		"dur": {"strike": 0.86, "counter": 0.56, "down": 0.82, "break": 0.8}[type]}
	e.state = "grabbed"
	e.t = 0.0
	e.velocity = Vector3.ZERO
	e.face(G.yaw_to(e.global_position, player.global_position))
	player.roll_t = -1.0
	slow.fu = true
	cam_override = player.global_position.lerp(e.global_position, 0.5) + Vector3(0, 0.6, 0)
	cam_override_w = 0.9
	cam_zoom_t = 0.52
	cam_pitch_add_t = -10.0
	cam_yaw_t = 0.28 if randf() < 0.5 else -0.28
	G.sfx.play("whoosh")
	if type == "counter":
		G.hud.feed("CONTRA-ATAQUE", "gold")
		G.sfx.play("slow_in")

func _fu_shot(e, low := false) -> void:
	var m: Vector3 = player.muzzle_pos()
	var end: Vector3 = e.global_position + Vector3(0, 0.35 if low else 1.6, 0)
	G.fx.tracer(m, end, 0.045)
	G.fx.flash(m, true, 1.35)
	G.fx.shell(m, Vector3(player.fu.dir.z, 0, -player.fu.dir.x))
	G.sfx.play("shot")
	G.sfx.play("shell", -10.0)
	shake(0.32)
	hitstop = 0.06
	player.fire_anim()
	stats.shots += 1
	stats.hits += 1

func update_finisher(rdt: float) -> void:
	var F: Dictionary = player.fu
	var e = F.e
	F.t += rdt
	var t: float = F.t
	var k: float = clamp(t / 0.11, 0.0, 1.0)
	player.global_position = F.from.lerp(F.stand, 1.0 - pow(1.0 - k, 3.0))
	player.face(lerp_angle(player.yaw, G.yaw_to(player.global_position, e.global_position), min(1.0, rdt * 30.0)))
	player.iframes = max(player.iframes, 0.3)
	var dir: Vector3 = F.dir
	var once = func(key: String, at: float) -> bool:
		if not F.ev.has(key) and t >= at:
			F.ev[key] = true
			return true
		return false
	match F.type:
		"strike":
			if once.call("j", 0.04): player.act("Punch_Jab", 1.9, 0.03)
			if once.call("h1", 0.19):
				_impact(e, dir, "Hit_Head", 0.05, 0.3)
			if once.call("c", 0.3): player.act("Punch_Cross", 2.0, 0.04)
			if once.call("h2", 0.5):
				_impact(e, dir, "Hit_Chest", 0.06, 0.38)
				e.global_position += dir * 0.35
			if once.call("s", 0.64):
				_fu_shot(e)
				e.kill(dir, {"head": true, "fu": "GUN-FU"})
				G.fx.bleed(e.global_position + Vector3(0, 1.6, 0), dir, true)
		"counter":
			if once.call("j", 0.02): player.act("Punch_Jab", 2.2, 0.02)
			if once.call("h1", 0.15):
				_impact(e, dir, "Hit_Head", 0.06, 0.35)
				G.sfx.play("knife", -4.0)
			if once.call("s", 0.34):
				_fu_shot(e)
				e.kill(dir, {"head": true, "fu": "CONTRA-ATAQUE"})
				G.fx.bleed(e.global_position + Vector3(0, 1.6, 0), dir, true)
		"down":
			if once.call("c", 0.05): player.act("Punch_Cross", 2.0, 0.03)
			if once.call("h", 0.26):
				_impact(e, dir, "", 0.07, 0.5)
				G.sfx.play("slam")
				e.state = "down"
				e.set_dead(true)
				e.push = dir * 6.0
				e.face(atan2(-dir.x, -dir.z))
				G.fx.dust(e.global_position)
			if once.call("s", 0.6):
				_fu_shot(e, true)
				e.kill(dir, {"head": true, "fu": "EXECUÇÃO"})
				G.fx.bleed(e.global_position + Vector3(0, 0.3, 0), dir, true)
		"break":
			if once.call("j", 0.04): player.act("Punch_Jab", 1.9, 0.03)
			if once.call("h1", 0.19): _impact(e, dir, "Hit_Head", 0.04, 0.3)
			if once.call("c", 0.3): player.act("Punch_Cross", 2.0, 0.04)
			if once.call("h2", 0.5):
				_impact(e, dir, "Hit_Chest", 0.08, 0.55)
				e.armor = false
				G.sfx.play("glass")
				G.fx.sparks(e.global_position + Vector3(0, 1.3, 0), dir, 30)
				e.push = dir * 5.0
				G.hud.feed("ARMADURA QUEBRADA", "gold")
	if e.state == "down":
		e.velocity = e.push
		e.push *= max(0.0, 1.0 - rdt * ts * 5.0)
		e._slide(rdt * ts)
	cam_override = player.global_position.lerp(e.global_position, 0.5) + Vector3(0, 0.6, 0)
	if t >= F.dur:
		player.fu = {}
		slow.fu = false
		cam_override_w = 0.0
		cam_zoom_t = 1.0
		cam_pitch_add_t = 0.0
		cam_yaw_t = 0.0
		player.iframes = 0.25
		if F.type == "break":
			e.state = "stagger"
			e.t = 0.0
		else:
			player.hp = min(100.0, player.hp + 12.0)
			stats.fus += 1

func _impact(e, dir: Vector3, anim: String, stop: float, sh: float) -> void:
	G.sfx.play("punch")
	shake(sh)
	hitstop = stop
	if anim != "":
		e.act(anim, 1.6, 0.02)
	G.fx.bleed(e.global_position + Vector3(0, 1.55, 0), dir)

# ---------- cutscene ----------
const SUBS := [
	[0.8, 4.3, "ELIAS VARGA", "Sete anos consertando relógios. Sete anos sem ouvir um tiro."],
	[4.9, 8.4, "ELIAS VARGA", "Aí a Mesa queimou a minha oficina. E levou o Tomás, meu aprendiz."],
	[8.8, 12.0, "SEGURANÇA DA MESA", "O Relojoeiro. Disseram que você viria. Disseram que estaria enferrujado."],
	[12.4, 14.0, "ELIAS VARGA", "Eu conserto coisas enferrujadas."],
]

func _cine_walk(on: bool) -> void:
	var bs: AnimationNodeBlendSpace1D = player.tree.tree_root.get_node("loco")
	(bs.get_blend_point_node(0) as AnimationNodeAnimation).animation = "Walk_Formal" if on else "Pistol_Idle"

func _start_cutscene() -> void:
	_reset_fight(0)
	state = "cine"
	ct = 0.0
	cine_flags = {}
	skip_hold = 0.0
	G.level.set_gate(false)
	player.controlled = false
	player.global_position = Vector3(0, 0, 18)
	player.face(PI)
	_cine_walk(true)
	for p in [Vector3(-12.2, 0, -2.6), Vector3(-10.8, 0, -1.0), Vector3(-12.6, 0, 0.6)]:
		var e = Enemy.new()
		add_child(e)
		e.setup("gun", {"inside": p, "outside": p}, true)
		e.cinematic = true
		e.collision_layer = 0
		e.face(G.yaw_to(p, Vector3(0, 0, 8)))
		cast.append(e)
	G.hud.show_only([])
	G.hud.letterbox(true)
	G.hud.fade_to(1.0, 0.0)
	G.hud.fade_to(0.0, 1.2)
	G.sfx.music_on(false)
	cine_cam = {"pos": Vector3(6.5, 1.3, 2.0), "look": Vector3(0, 1.4, 15), "fov": 36.0, "k": 4.0}
	cam_pos = cine_cam.pos
	cam_look = cine_cam.look

func _cut(pos: Vector3, look: Vector3, fov := 34.0, k := 4.0) -> void:
	cine_cam = {"pos": pos, "look": look, "fov": fov, "k": k}
	cam_pos = pos
	cam_look = look
	cam.fov = fov

func _update_cutscene(rdt: float, wdt: float) -> void:
	ct += rdt
	var hp: Vector3 = player.global_position
	for i in SUBS.size():
		var s: Array = SUBS[i]
		if ct >= s[0] and not cine_flags.has("s%d" % i):
			cine_flags["s%d" % i] = true
			G.hud.subtitle(s[2], s[3])
		if ct >= s[1] and not cine_flags.has("e%d" % i):
			cine_flags["e%d" % i] = true
			G.hud.subtitle("", "")
	var walking = ct < 8.6
	if walking:
		player.global_position.z = 18.0 - ct * 1.16
	var leader: Vector3 = cast[1].global_position
	if ct > 8.6 and ct < 15.8:
		player.face(lerp_angle(player.yaw, G.yaw_to(hp, cast[1].global_position if ct < 14.5 else cast[0].global_position), min(1.0, rdt * 4.0)))
	if ct < 4.6:
		cine_cam.pos = Vector3(6.5 - ct * 0.2, 1.3 + ct * 0.03, 2.0 + ct * 0.3)
		cine_cam.look = hp + Vector3(0, 1.3, 0)
	elif ct < 8.6:
		if not cine_flags.has("c2"):
			cine_flags.c2 = true
			_cut(hp + Vector3(1.2, 0.85, -3.0), hp + Vector3(0, 1.45, 0), 32.0, 6.0)
		cine_cam.pos = hp + Vector3(1.2 - (ct - 4.6) * 0.1, 0.85, -3.0)
		cine_cam.look = hp + Vector3(0, 1.45, 0)
	elif ct < 12.2:
		var d = G.flat(leader - hp).normalized()
		var perp = Vector3(-d.z, 0, d.x)
		if not cine_flags.has("c3"):
			cine_flags.c3 = true
			_cut(leader + d * 1.5 + perp * 0.7 + Vector3(0, 1.85, 0), hp + Vector3(0, 1.5, 0), 30.0, 3.0)
		cine_cam.pos = leader + d * (1.5 - (ct - 8.6) * 0.08) + perp * 0.7 + Vector3(0, 1.85, 0)
	elif ct < 14.0:
		var d2 = G.flat(leader - hp).normalized()
		var perp2 = Vector3(-d2.z, 0, d2.x)
		if not cine_flags.has("c4"):
			cine_flags.c4 = true
			_cut(hp - perp2 * 2.3 + d2 * 0.6 + Vector3(0, 1.55, 0), hp + Vector3(0, 1.55, 0), 30.0, 3.0)
	elif ct < 16.2:
		if not cine_flags.has("draw"):
			cine_flags.draw = true
			for c in cast:
				c.aim_amt = 0.0
		if ct > 14.15 and not cine_flags.has("slow"):
			cine_flags.slow = true
			slow.cine = 0.15
			G.sfx.play("slow_in")
		var orbit = (ct - 14.0) * 0.5
		var d3 = G.flat(leader - hp).normalized()
		var base_a = atan2(d3.x, d3.z) + PI * 0.65 + orbit
		cine_cam.pos = hp + Vector3(sin(base_a) * 3.6, 1.5, cos(base_a) * 3.6)
		cine_cam.look = hp + Vector3(0, 1.3, 0) + d3 * 1.5
		cine_cam.k = 5.0
		for j in 3:
			if ct > 14.45 + j * 0.3 and not cine_flags.has("k%d" % j):
				cine_flags["k%d" % j] = true
				var g = cast[j]
				player.face(G.yaw_to(hp, g.global_position))
				var m: Vector3 = player.muzzle_pos()
				var end: Vector3 = g.global_position + Vector3(0, 1.6, 0)
				G.fx.tracer(m, end, 0.045)
				G.fx.flash(m, true, 1.3)
				G.fx.shell(m, Vector3(1, 0, 0))
				player.fire_anim()
				G.sfx.play("shot")
				G.sfx.play("head")
				shake(0.25)
				var dd = G.flat(g.global_position - hp).normalized()
				G.fx.bleed(end, dd, true)
				g.alive = false
				g.face(atan2(-dd.x, -dd.z))
				g.set_dead(true)
				g.push = dd * 4.0
		if ct > 15.5 and slow.cine < 1.0:
			slow.cine = 1.0
			G.sfx.play("slow_out")
	else:
		if not cine_flags.has("c6"):
			cine_flags.c6 = true
			G.sfx.music_on(true, -7.0)
			G.sfx.play("title", -4.0)
			G.hud.chapter("ATO I", "Clube Hélio", 3.0)
			cine_cam.k = 1.3
		var m6: Dictionary = MODES[cam_mode]
		var p6 = deg_to_rad(m6.pitch)
		cine_cam.pos = hp + Vector3(0, 0.8 + sin(p6) * m6.dist, cos(p6) * m6.dist)
		cine_cam.look = hp + Vector3(0, 0.8, 0)
		cine_cam.fov = m6.fov
		if ct > 19.2:
			begin_play(0)
			return
	# cast animation
	for c in cast:
		if not c.alive:
			c.dead_t += wdt
			c.velocity = c.push
			c.push *= max(0.0, 1.0 - wdt * 5.0)
			c._slide(wdt)
			c.animate(wdt, 0.0, 0.0, 0.0)
		else:
			c.face(lerp_angle(c.yaw, G.yaw_to(c.global_position, hp), min(1.0, wdt * 3.0)))
			c.animate(wdt, 0.0, 0.0, 1.0 if ct > 13.9 else 0.0)
	var aim = 1.0 if ct > 14.05 else 0.0
	if ct > 14.05:
		player.animate(rdt * 1.6, 0.0, 0.0, aim)
	else:
		player.animate(wdt, 1.16 if walking else 0.0, 0.0, aim)
	if walking:
		player.tree.set("parameters/loco/blend_position", 0.0)
	# hold to skip
	if Input.is_action_pressed("skip") and ct > 0.5:
		skip_hold += rdt
	else:
		skip_hold = max(0.0, skip_hold - rdt * 2.0)
	G.hud.skip_label.text = "Segure Espaço para pular  " + "●".repeat(int(skip_hold / 0.8 * 5.0))
	if skip_hold > 0.8:
		begin_play(0)

# ---------- end of act ----------
func _finish_act() -> void:
	var grade = _grade()
	save.wave = 0
	save.best = grade
	persist()
	await get_tree().create_timer(1.2, true, false, true).timeout
	G.hud.letterbox(true)
	G.hud.subtitle("ELIAS VARGA", "Uma hora a menos. Faltam onze.")
	G.sfx.music_on(false)
	await get_tree().create_timer(3.6, true, false, true).timeout
	G.hud.subtitle("", "")
	G.hud.letterbox(false)
	state = "result"
	var s = stats
	var mins = int(s.time) / 60
	var secs = int(s.time) % 60
	G.hud.result_stats.text = "Tempo   %d:%02d\nAbates   %d\nHeadshots   %d\nGun-fu   %d\nEsquivas perfeitas   %d\nPrecisão   %d%%\nDano sofrido   %d" % [mins, secs, s.kills, s.heads, s.fus, s.perfect, int(100.0 * s.hits / max(1, s.shots)), int(s.dmg)]
	G.hud.result_grade.text = grade
	G.hud.show_only(["result"])

func _grade() -> String:
	var s = stats
	var acc: float = float(s.hits) / max(1, s.shots)
	var sc: float = 100.0 - s.dmg * 0.25 + s.fus * 4.0 + s.heads * 2.0 + acc * 30.0 - max(0.0, s.time - 150.0) * 0.2
	return "S" if sc > 120 else ("A" if sc > 95 else ("B" if sc > 70 else "C"))

# ---------- camera ----------
func shake(a: float) -> void:
	trauma = min(1.0, trauma + a)

func _update_camera(rdt: float) -> void:
	var m: Dictionary = MODES[cam_mode]
	cam_zoom = lerp(cam_zoom, cam_zoom_t, min(1.0, rdt * 5.0))
	cam_pitch_add = lerp(cam_pitch_add, cam_pitch_add_t, min(1.0, rdt * 4.0))
	cam_yaw = lerp(cam_yaw, cam_yaw_t, min(1.0, rdt * 2.5))
	var hp: Vector3 = player.global_position
	if cine_cam != null:
		cam_pos = cam_pos.lerp(cine_cam.pos, min(1.0, rdt * cine_cam.k))
		cam_look = cam_look.lerp(cine_cam.look, min(1.0, rdt * cine_cam.k))
		cam.fov = lerp(cam.fov, float(cine_cam.fov), min(1.0, rdt * 2.0))
	else:
		var f = Vector3(clamp(hp.x + aim_off.x * m.look, -12.0, 12.0), 0.8, clamp(hp.z + aim_off.z * m.look, -9.0, 10.0))
		if cam_override != null:
			f = f.lerp(cam_override, cam_override_w)
		cam_focus = cam_focus.lerp(f, min(1.0, rdt * 7.0))
		var aspect = get_viewport().get_visible_rect().size.aspect()
		var portrait = 1.45 if aspect < 1.0 else (1.12 if aspect < 1.45 else 1.0)
		var p = deg_to_rad(m.pitch + cam_pitch_add)
		var d: float = m.dist * cam_zoom * portrait
		var pos = cam_focus + Vector3(sin(cam_yaw) * cos(p) * d, sin(p) * d, cos(cam_yaw) * cos(p) * d)
		cam_pos = cam_pos.lerp(pos, min(1.0, rdt * 9.0))
		cam_look = cam_look.lerp(cam_focus, min(1.0, rdt * 12.0))
		cam.fov = lerp(cam.fov, float(m.fov), min(1.0, rdt * 3.0))
	trauma = max(0.0, trauma - rdt * 1.7)
	var s = trauma * trauma
	var tt = G.real_now()
	var off = Vector3(sin(tt * 61.3), sin(tt * 47.1 + 1.0) * 0.7, sin(tt * 53.7 + 2.0)) * s * 0.8
	cam.global_position = cam_pos + off
	if cam.global_position.distance_to(cam_look) > 0.01:
		cam.look_at(cam_look, Vector3.UP)
	cam.rotate_object_local(Vector3.FORWARD, s * 0.05 * sin(tt * 37.0))

# ---------- hero ring ----------
func _ring() -> void:
	var sh = Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform float hp = 1.0;
uniform float ammo = 15.0;
uniform float max_ammo = 15.0;
uniform float reload = 0.0;
uniform float tempo = 0.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	vec3 col = vec3(0.0);
	float band = smoothstep(0.83, 0.86, r) * (1.0 - smoothstep(0.92, 0.95, r));
	float aL = atan(p.y, -p.x);
	if (abs(aL) < 1.15) {
		float k = (aL + 1.15) / 2.3;
		bool f = (1.0 - k) < hp;
		vec3 c = hp > 0.35 ? vec3(0.75, 0.72, 0.66) : vec3(2.0, 0.2, 0.25);
		col += band * (f ? c : vec3(0.05));
	}
	float aR = atan(p.y, p.x);
	if (abs(aR) < 1.15) {
		float k = 1.0 - (aR + 1.15) / 2.3;
		if (reload > 0.0) {
			col += band * (k < reload ? vec3(1.3, 0.85, 0.25) : vec3(0.04));
		} else {
			float x = k * max_ammo;
			float g = step(0.18, fract(x)) * step(fract(x), 0.82);
			col += band * g * (floor(x) < ammo ? vec3(1.4, 0.95, 0.3) : vec3(0.04));
		}
	}
	float inner = smoothstep(0.72, 0.74, r) * (1.0 - smoothstep(0.77, 0.79, r));
	float aT = atan(p.x, -p.y);
	if (abs(aT) < 0.9) {
		float k = (aT + 0.9) / 1.8;
		col += inner * (k < tempo ? (tempo >= 1.0 ? vec3(3.0, 2.2, 0.8) : vec3(1.6, 1.1, 0.35)) : vec3(0.06, 0.04, 0.01));
	}
	ALBEDO = col;
}
"""
	var m = ShaderMaterial.new()
	m.shader = sh
	ring = MeshInstance3D.new()
	var pm = PlaneMesh.new()
	pm.size = Vector2(2.7, 2.7)
	ring.mesh = pm
	ring.material_override = m
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	var bm = StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.albedo_color = Color(2.2, 2.2, 2.2)
	bracket = MeshInstance3D.new()
	var tm = TorusMesh.new()
	tm.inner_radius = 0.62
	tm.outer_radius = 0.68
	tm.rings = 6
	tm.ring_segments = 4
	bracket.mesh = tm
	bracket.material_override = bm
	bracket.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bracket)

# ---------- main loop ----------
func _process(_delta: float) -> void:
	var now = Time.get_ticks_usec()
	var rdt: float = 0.016 if last_tick == 0 else clamp((now - last_tick) / 1000000.0, 0.0, 0.05)
	last_tick = now
	gt += rdt
	if autotest != "":
		_autotest(rdt)
	if G.hud.touch.take("pause") and state == "play":
		_pause()
	if Input.is_action_just_pressed("pause"):
		if state == "play":
			_pause()
		elif state == "pause":
			_resume()
	if Input.is_action_just_pressed("cam") and (state == "play" or state == "menu"):
		cam_mode = (cam_mode + 1) % MODES.size()
		save.cam = cam_mode
		persist()
		_refresh_menu()
		if state == "play":
			G.hud.camera_tag(MODES[cam_mode].name)
	# time scale
	slow.dodge = max(0.0, slow.dodge - rdt)
	slow.kill = max(0.0, slow.kill - rdt)
	var target = 1.0
	if slow.fu: target = min(target, 0.36)
	if player.focus: target = min(target, 0.3)
	if slow.dodge > 0.0: target = min(target, 0.25)
	if slow.kill > 0.0: target = min(target, 0.12)
	if slow.death: target = min(target, 0.22)
	if slow.cine < 1.0: target = min(target, slow.cine)
	if state == "dead" or state == "result": target = min(target, 0.6)
	ts = lerp(ts, target, min(1.0, rdt * (14.0 if target < ts else 4.0)))
	hitstop -= rdt
	var eff = ts
	if hitstop > 0.0: eff = 0.02
	if state == "pause": eff = 0.0
	Engine.time_scale = max(eff, 0.0001)
	var wdt = rdt * eff
	if state != "pause":
		G.sfx.set_time(ts)
	match state:
		"play", "dead", "result":
			if state == "play" and player.alive and not act_done:
				stats.time += rdt
			player.update(rdt if state == "play" else 0.0, wdt, gather_input() if state == "play" else _no_input())
			if state == "play":
				_update_waves(wdt)
			for e in G.enemies:
				e.update(wdt)
			_update_rounds(wdt)
			var ft = finisher_target() if state == "play" and player.fu.is_empty() and player.alive else null
			bracket.visible = ft != null
			G.hud.touch.fu_ready = ft != null
			G.hud.touch.tempo_full = player.tempo >= 1.0
			if ft:
				bracket.global_position = ft.global_position + Vector3(0, 0.06, 0)
				bracket.rotation.y = gt * 2.0
				bracket.scale = Vector3.ONE * (1.0 + sin(gt * 10.0) * 0.05) * (1.25 if ft.kind == "brute" else 1.0)
			ring.visible = player.alive
			ring.global_position = player.global_position + Vector3(0, 0.04, 0)
			var rm: ShaderMaterial = ring.material_override
			rm.set_shader_parameter("hp", player.hp / 100.0)
			rm.set_shader_parameter("ammo", float(player.ammo))
			rm.set_shader_parameter("reload", 1.0 - player.reload_t / 1.1 if player.reload_t > 0.0 else 0.0)
			rm.set_shader_parameter("tempo", player.tempo)
			combo_t -= rdt
			if combo_t <= 0.0 and combo > 0:
				combo = 0
				G.hud.set_combo(0)
			if player.hp < 35.0 and player.alive:
				beat_t -= rdt
				if beat_t <= 0.0:
					beat_t = 0.95
					G.sfx.play("beat", 0.0, 0.0)
			var ao = Vector3.ZERO
			var inp = gather_input()
			if using_mouse and inp.aim_mouse:
				ao = G.flat(inp.aim_point - player.global_position).limit_length(11.0)
			elif inp.aim_stick.length() > 0.25:
				ao = Vector3(inp.aim_stick.x, 0, inp.aim_stick.y) * 7.0
			else:
				ao = G.flat(player.velocity) * 0.5
			aim_off = aim_off.lerp(ao, min(1.0, rdt * 4.0))
			G.level.fade_pillars(player.global_position, rdt)
			if dead_timer >= 0.0:
				dead_timer += rdt
				if dead_timer > 2.4 and state == "play":
					state = "dead"
					G.hud.show_only(["dead"])
		"cine":
			_update_cutscene(rdt, wdt)
			ring.visible = false
			bracket.visible = false
		"menu", "intro":
			var a = gt * 0.06
			cine_cam = {"pos": Vector3(sin(a) * 16.0, 8.5 + sin(gt * 0.13) * 1.5, 7.0 + cos(a) * 9.0), "look": Vector3(0, 1.0, 2.0), "fov": 40.0, "k": 0.8}
			player.global_position = Vector3(0, 0, 3)
			player.face(PI + sin(gt * 0.3) * 0.25)
			player.animate(rdt, 0.0, 0.0, 0.0)
			ring.visible = false
			bracket.visible = false
		"pause":
			pass
	if (state == "play" or state == "dead" or state == "result" or state == "pause") and not autotest.ends_with("pose"):
		if cine_cam != null and state != "cine":
			cine_cam = null
	_update_camera(rdt)
	flash = max(0.0, flash - rdt * 3.0)
	var low: float = clamp((40.0 - player.hp) / 40.0, 0.0, 1.0) if player.alive and state == "play" else 0.0
	low_v = lerp(low_v, low * (0.7 + 0.3 * sin(gt * 6.6)), min(1.0, rdt * 6.0))
	slow_v = lerp(slow_v, clamp((1.0 - ts) / 0.75, 0.0, 1.0) * (0.4 if state == "pause" else 1.0), min(1.0, rdt * 8.0))
	sat_v = lerp(sat_v, 1.0 - low * 0.55 - (0.6 if state == "pause" else 0.0), min(1.0, rdt * 5.0))
	G.hud.set_post(slow_v, flash, low_v, sat_v, gt)
	G.level.env.glow_intensity = 0.85 + slow_v * 0.4

func _no_input() -> Dictionary:
	return {"move": Vector2.ZERO, "aim_stick": Vector2.ZERO, "aim_mouse": false, "aim_point": Vector3.ZERO, "fire": false, "roll": false, "fu": false, "reload": false, "focus": false}

func _posetest() -> void:
	if _at_once("setup", true):
		_reset_fight(0)
		state = "play"
		G.hud.show_only(["hud"])
		player.global_position = Vector3(0, 0, 4)
		spawn_enemy("g", G.level.doors[0], true).global_position = Vector3(-2.2, 0, 2.2)
		spawn_enemy("k", G.level.doors[0], true).global_position = Vector3(2.2, 0, 2.0)
		spawn_enemy("b", G.level.doors[0], true).global_position = Vector3(0, 0, 0.5)
		for e in G.enemies: e.cinematic = true
	var runs = at_t > 2.0 and at_t < 6.0
	test_input = {"move": Vector2(-1, 0) if runs else Vector2.ZERO, "aim_stick": Vector2.ZERO, "aim_mouse": true, "aim_point": player.global_position + Vector3(0, 1.2, -10), "fire": at_t > 6.5 and at_t < 7.5, "roll": false, "fu": false, "reload": false, "focus": false}
	for e in G.enemies: e.animate(get_process_delta_time(), 0.0, 0.0, 1.0)
	cine_cam = {"pos": player.global_position + Vector3(2.6, 2.4, 3.4), "look": player.global_position + Vector3(0, 1.0, -0.6), "fov": 45.0, "k": 20.0}
	if _at_once("p1", at_t > 1.5): _shot("p1_idle_aim")
	if _at_once("p2", at_t > 4.0): _shot("p2_strafe_aim")
	if _at_once("p3", at_t > 6.9): _shot("p3_shoot")
	if at_t > 7.6: get_tree().quit()

# ---------- automated visual check (used only with --autotest=<dir>) ----------
func _shot(name: String) -> void:
	var img = get_viewport().get_texture().get_image()
	img.save_png(autotest.path_join(name + ".png"))
	print("[autotest] ", name, " state=", state, " fps=", Engine.get_frames_per_second())

func _at_once(key: String, cond: bool) -> bool:
	if cond and not at_flags.has(key):
		at_flags[key] = true
		return true
	return false

func _autotest(rdt: float) -> void:
	at_t += rdt
	if autotest.ends_with("touch"):
		G.hud.touch.active = true
	if autotest.ends_with("pose"):
		_posetest()
		return
	if _at_once("studio", at_t > 2.4): _shot("01_studio")
	if _at_once("title", state == "intro" and G.hud.screens.title.visible and G.hud.screens.title.modulate.a > 0.95): _shot("02_title")
	if _at_once("tomenu", at_t > 9.0 and state == "intro"): _to_menu()
	if _at_once("menu", state == "menu" and at_t > 10.5): _shot("03_menu")
	if _at_once("cine", at_t > 11.0 and state == "menu"): _start_cutscene()
	for c in [[2.5, "04_cine_a"], [6.5, "05_cine_b"], [10.0, "06_cine_c"], [13.0, "07_cine_d"], [14.9, "08_cine_e"], [18.0, "09_cine_f"]]:
		if _at_once(c[1], state == "cine" and ct > c[0]): _shot(c[1])
	if state == "play" and not at_flags.has("p0"):
		at_flags.p0 = at_t
	if at_flags.has("p0"):
		var pt: float = at_t - at_flags.p0
		var tgt = nearest_enemy(player.global_position, 30.0)
		var ap: Vector3 = tgt.global_position if tgt else player.global_position + Vector3(2, 0, -6)
		test_input = {"move": Vector2(0.3, -0.6) if pt < 3.0 else Vector2.ZERO, "aim_stick": Vector2.ZERO, "aim_mouse": true, "aim_point": ap,
			"fire": pt > 2.0 and pt < 6.0 and fmod(pt, 0.4) < 0.2, "roll": false, "fu": false, "reload": false, "focus": false}
		if _at_once("play1", pt > 1.5):
			_shot("10_play")
		if _at_once("play2", pt > 4.0): _shot("11_firefight")
		if pt > 6.5 and not at_flags.has("fu"):
			var e = null
			for x in G.enemies:
				if x.alive and x.state != "enter":
					e = x
					break
			if e:
				at_flags.fu = at_t
				player.global_position = e.global_position + Vector3(1.4, 0, 1.4)
				start_finisher(e)
		if at_flags.has("fu"):
			var ft: float = at_t - at_flags.fu
			if _at_once("fu1", ft > 0.22): _shot("12_gunfu_hit")
			if _at_once("fu2", ft > 0.66): _shot("13_gunfu_shot")
			if _at_once("fu3", ft > 2.5): _shot("14_after")
			if ft > 2.8:
				print("[autotest] stats ", stats, " enemies=", G.enemies.size(), " hp=", player.hp)
				get_tree().quit()
	if at_t > 120.0:
		print("[autotest] timeout state=", state)
		get_tree().quit()
