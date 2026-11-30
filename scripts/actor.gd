extends CharacterBody3D
## Shared body for the hero and the enemies: rigged model, layered animation tree, attachments.
const MODEL := preload("res://assets/characters/AnimationLibrary_Godot_Standard.gltf")
const UPPER_FIRST := 3   # DEF-spine.002
const UPPER_LAST := 44   # last right thumb bone

var model: Node3D
var skel: Skeleton3D
var ap: AnimationPlayer
var tree: AnimationTree
var act_anim: AnimationNodeAnimation
var hips_i = -1
var sp1_i = -1
var sp2_i = -1
var yaw = 0.0
var twist = 0.0
var aim_amt = 0.0
var muzzle: Node3D
var gun_root: Node3D
var alive = true
var hp = 100.0
var max_hp = 100.0
var body_scale = 1.0

func build(main_col: Color, joint_col: Color, idle_anim: String, scale_f := 1.0, rim := 0.5) -> void:
	body_scale = scale_f
	model = MODEL.instantiate()
	model.scale = Vector3.ONE * scale_f
	add_child(model)
	skel = model.find_child("Skeleton3D", true, false)
	ap = model.find_child("AnimationPlayer", true, false)
	hips_i = skel.find_bone("DEF-hips")
	sp1_i = skel.find_bone("DEF-spine.001")
	sp2_i = skel.find_bone("DEF-spine.002")
	var mi: MeshInstance3D = model.find_child("Mannequin", true, false)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for s in mi.mesh.get_surface_count():
		var src = mi.mesh.surface_get_material(s)
		var m = StandardMaterial3D.new()
		var joint = src != null and src.resource_name.contains("Joint")
		m.albedo_color = joint_col if joint else main_col
		m.roughness = 0.45 if not joint else 0.3
		m.metallic = 0.15 if not joint else 0.6
		m.rim_enabled = true
		m.rim = rim
		m.rim_tint = 0.4
		mi.set_surface_override_material(s, m)
	var cs = CollisionShape3D.new()
	var cap = CapsuleShape3D.new()
	cap.radius = 0.34 * scale_f
	cap.height = 1.8 * scale_f
	cs.shape = cap
	cs.position.y = 0.9 * scale_f
	add_child(cs)
	_setup_tree(idle_anim)

func _anim(n: String) -> AnimationNodeAnimation:
	var a = AnimationNodeAnimation.new()
	a.animation = n
	return a

func _upper(n: AnimationNode) -> void:
	n.filter_enabled = true
	for i in range(UPPER_FIRST, UPPER_LAST + 1):
		n.set_filter_path(NodePath("Rig/Skeleton3D:" + skel.get_bone_name(i)), true)

func _setup_tree(idle_anim: String) -> void:
	tree = AnimationTree.new()
	model.add_child(tree)
	tree.anim_player = tree.get_path_to(ap)
	tree.root_node = tree.get_path_to(model)
	tree.root_motion_track = NodePath("Rig/Skeleton3D:root")
	tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var bt = AnimationNodeBlendTree.new()
	var bs = AnimationNodeBlendSpace1D.new()
	bs.min_space = 0.0
	bs.max_space = 2.0
	bs.add_blend_point(_anim(idle_anim), 0.0)
	bs.add_blend_point(_anim("Jog_Fwd"), 1.0)
	bs.add_blend_point(_anim("Sprint"), 2.0)
	bt.add_node("loco", bs)
	bt.add_node("loco_ts", AnimationNodeTimeScale.new())
	bt.connect_node("loco_ts", 0, "loco")
	bt.add_node("aim_pose", _anim("Pistol_Aim_Neutral"))
	var ab = AnimationNodeBlend2.new()
	_upper(ab)
	bt.add_node("aim", ab)
	bt.connect_node("aim", 0, "loco_ts")
	bt.connect_node("aim", 1, "aim_pose")
	var sh = AnimationNodeOneShot.new()
	sh.fadein_time = 0.02
	sh.fadeout_time = 0.12
	_upper(sh)
	bt.add_node("shoot", sh)
	bt.add_node("shoot_anim", _anim("Pistol_Shoot"))
	bt.add_node("shoot_ts", AnimationNodeTimeScale.new())
	bt.connect_node("shoot_ts", 0, "shoot_anim")
	bt.connect_node("shoot", 0, "aim")
	bt.connect_node("shoot", 1, "shoot_ts")
	var rl = AnimationNodeOneShot.new()
	rl.fadein_time = 0.1
	rl.fadeout_time = 0.15
	_upper(rl)
	bt.add_node("reload", rl)
	bt.add_node("reload_anim", _anim("Pistol_Reload"))
	bt.add_node("reload_ts", AnimationNodeTimeScale.new())
	bt.connect_node("reload_ts", 0, "reload_anim")
	bt.connect_node("reload", 0, "shoot")
	bt.connect_node("reload", 1, "reload_ts")
	var ac = AnimationNodeOneShot.new()
	ac.fadein_time = 0.06
	ac.fadeout_time = 0.14
	bt.add_node("act", ac)
	act_anim = _anim("Roll")
	bt.add_node("act_anim", act_anim)
	bt.add_node("act_ts", AnimationNodeTimeScale.new())
	bt.connect_node("act_ts", 0, "act_anim")
	bt.connect_node("act", 0, "reload")
	bt.connect_node("act", 1, "act_ts")
	var tr = AnimationNodeTransition.new()
	tr.xfade_time = 0.1
	tr.add_input("alive")
	tr.add_input("dead")
	bt.add_node("state", tr)
	bt.add_node("dead_anim", _anim("Death01"))
	bt.add_node("dead_ts", AnimationNodeTimeScale.new())
	bt.connect_node("dead_ts", 0, "dead_anim")
	bt.connect_node("state", 0, "act")
	bt.connect_node("state", 1, "dead_ts")
	bt.connect_node("output", 0, "state")
	tree.tree_root = bt
	tree.active = true
	tree.set("parameters/loco_ts/scale", 1.0)
	tree.set("parameters/shoot_ts/scale", 1.6)
	tree.set("parameters/reload_ts/scale", 1.45)
	tree.set("parameters/act_ts/scale", 1.0)
	tree.set("parameters/dead_ts/scale", 1.25)
	tree.set("parameters/state/transition_request", "alive")

## Attach a node to a bone; `model_pos` is where it should sit in the model's rest pose (model space, facing +Z).
func attach(bone: String, node: Node3D, model_pos: Vector3, model_basis := Basis()) -> Node3D:
	var ba = BoneAttachment3D.new()
	ba.bone_name = bone
	skel.add_child(ba)
	var rest = skel.get_bone_global_rest(skel.find_bone(bone))
	node.transform = rest.affine_inverse() * Transform3D(model_basis, model_pos)
	ba.add_child(node)
	return node

func part(mesh: Mesh, m: Material, scl := Vector3.ONE) -> MeshInstance3D:
	var mi = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.scale = scl
	return mi

func give_pistol(long := false) -> void:
	var gm = StandardMaterial3D.new()
	gm.albedo_color = Color(0.06, 0.06, 0.07)
	gm.metallic = 0.9
	gm.roughness = 0.3
	gun_root = Node3D.new()
	var bx = BoxMesh.new()
	var length = 0.62 if long else 0.2
	bx.size = Vector3(length, 0.045, 0.035)
	var slide = part(bx, gm)
	slide.position = Vector3(-length * 0.5 + 0.06, 0.0, 0.035)
	gun_root.add_child(slide)
	var gb = BoxMesh.new()
	gb.size = Vector3(0.05, 0.035, 0.11)
	var grip = part(gb, gm)
	grip.position = Vector3(0.02, -0.005, -0.03)
	gun_root.add_child(grip)
	muzzle = Node3D.new()
	muzzle.position = Vector3(-length + 0.06, 0.0, 0.035)
	gun_root.add_child(muzzle)
	var hr = skel.get_bone_global_rest(skel.find_bone("DEF-hand.R")).origin
	attach("DEF-hand.R", gun_root, hr + Vector3(-0.08, -0.01, 0.0))

## Advance the animation tree by dt, then twist hips toward the run direction while the chest stays on target.
func animate(dt: float, move_speed: float, move_local: float, aim: float) -> void:
	var back = abs(move_local) > PI * 0.5 and move_speed > 0.3
	var leg = move_local
	if back:
		leg = wrapf(move_local - PI, -PI, PI)
	var target_twist: float = clamp(leg, -1.2, 1.2) if move_speed > 0.3 else 0.0
	twist = lerp_angle(twist, target_twist, min(1.0, dt * 12.0))
	aim_amt = lerp(aim_amt, aim, min(1.0, dt * 14.0))
	var b: float = clamp(move_speed / 6.0, 0.0, 1.0) if move_speed <= 6.6 else clamp(move_speed / 6.0, 1.0, 2.0)
	tree.set("parameters/loco/blend_position", b)
	tree.set("parameters/loco_ts/scale", (-1.0 if back else 1.0) * (0.85 + 0.25 * clamp(move_speed / 6.0, 0.0, 1.2)))
	tree.set("parameters/aim/blend_amount", aim_amt)
	tree.advance(dt)
	if abs(twist) > 0.001 and alive:
		skel.set_bone_pose_rotation(hips_i, skel.get_bone_pose_rotation(hips_i) * Quaternion(Vector3.UP, twist))
		skel.set_bone_pose_rotation(sp1_i, skel.get_bone_pose_rotation(sp1_i) * Quaternion(Vector3.UP, -twist * 0.55))
		skel.set_bone_pose_rotation(sp2_i, skel.get_bone_pose_rotation(sp2_i) * Quaternion(Vector3.UP, -twist * 0.45 * aim_amt))

func fire_anim() -> void:
	tree.set("parameters/shoot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)

func reload_anim() -> void:
	tree.set("parameters/reload/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)

func act(name: String, speed := 1.0, fade_in := 0.06) -> void:
	act_anim.animation = name
	(tree.tree_root.get_node("act") as AnimationNodeOneShot).fadein_time = fade_in
	tree.set("parameters/act_ts/scale", speed)
	tree.set("parameters/act/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)

func stop_act() -> void:
	tree.set("parameters/act/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)

func acting() -> bool:
	return tree.get("parameters/act/active")

func set_dead(on: bool) -> void:
	tree.set("parameters/state/transition_request", "dead" if on else "alive")

func muzzle_pos() -> Vector3:
	if muzzle:
		return muzzle.global_position
	return global_position + Vector3(0, 1.35, 0) + G.dir_of(yaw) * 0.6

func face(y: float) -> void:
	yaw = y
	rotation.y = y
