extends Node
## Global references shared by every system.
const L_WORLD := 1
const L_ENEMY := 2
const L_PLAYER := 4
const L_PROP := 8

var main: Node
var sfx: Node
var fx: Node
var level: Node
var player: Node
var hud: Node
var cam: Camera3D
var enemies: Array = []
var rng = RandomNumberGenerator.new()

func _ready() -> void:
	rng.randomize()

func real_now() -> float:
	return Time.get_ticks_usec() / 1000000.0

func flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)

func dir_of(yaw: float) -> Vector3:
	return Vector3(sin(yaw), 0.0, cos(yaw))

func yaw_to(a: Vector3, b: Vector3) -> float:
	return atan2(b.x - a.x, b.z - a.z)
