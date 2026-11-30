extends Control
## Touch controls for phones: left stick moves, right stick aims and fires, plus GUN-FU / ROLAR / TEMPO buttons.
const STICK_R := 95.0
var active := false
var move := Vector2.ZERO
var aim := Vector2.ZERO
var fire := false
var pressed := {}
var L = null
var R = null
var fu_ready := false
var tempo_full := false
var font: Font
var buttons := [
	{"id": "fu", "label": "GUN-FU", "off": Vector2(-150, -150), "r": 74.0, "down": -1},
	{"id": "roll", "label": "ROLAR", "off": Vector2(-330, -95), "r": 56.0, "down": -1},
	{"id": "focus", "label": "TEMPO", "off": Vector2(-120, -335), "r": 52.0, "down": -1},
	{"id": "pause", "label": "II", "off": Vector2(-60, 0), "r": 36.0, "down": -1, "top": true},
]

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	font = load("res://assets/fonts/BarlowCondensed-SemiBold.ttf")

func _bpos(b: Dictionary) -> Vector2:
	var s := size
	if b.get("top", false):
		return Vector2(s.x + b.off.x, 60.0)
	return s + b.off

func take(id: String) -> bool:
	var v: bool = pressed.get(id, false)
	pressed[id] = false
	return v

func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		active = true
		if not visible:
			return
		if e.pressed:
			for b in buttons:
				if e.position.distance_to(_bpos(b)) < b.r * 1.2:
					pressed[b.id] = true
					b.down = e.index
					get_viewport().set_input_as_handled()
					return
			if e.position.x < size.x * 0.45:
				if L == null:
					L = {"id": e.index, "o": e.position, "c": e.position}
			elif R == null:
				R = {"id": e.index, "o": e.position, "c": e.position}
			get_viewport().set_input_as_handled()
		else:
			for b in buttons:
				if b.down == e.index:
					b.down = -1
			if L != null and L.id == e.index:
				L = null
			if R != null and R.id == e.index:
				R = null
	elif e is InputEventScreenDrag and visible:
		for s in [L, R]:
			if s != null and s.id == e.index:
				s.c = e.position
				var d: Vector2 = s.c - s.o
				if s == L and d.length() > STICK_R * 1.5:
					s.o = s.c - d.normalized() * STICK_R * 1.5
				get_viewport().set_input_as_handled()

func reset() -> void:
	L = null
	R = null
	move = Vector2.ZERO
	aim = Vector2.ZERO
	fire = false
	pressed.clear()

func _process(_d: float) -> void:
	position = Vector2.ZERO
	size = get_viewport_rect().size
	move = Vector2.ZERO
	aim = Vector2.ZERO
	fire = false
	if L != null:
		move = ((L.c - L.o) / STICK_R).limit_length(1.0)
	if R != null:
		var v: Vector2 = (R.c - R.o) / STICK_R
		if v.length() > 0.2:
			aim = v.limit_length(1.0)
			fire = v.length() > 0.55
	queue_redraw()

func _draw() -> void:
	var ink := Color(0.93, 0.9, 0.85)
	var gold := Color(0.85, 0.64, 0.25)
	for s in [[L, ink], [R, gold]]:
		var st = s[0]
		if st == null:
			continue
		var c: Color = s[1]
		draw_circle(st.o, STICK_R, Color(c.r, c.g, c.b, 0.06))
		draw_arc(st.o, STICK_R, 0, TAU, 48, Color(c.r, c.g, c.b, 0.35), 2.0, true)
		var k: Vector2 = st.o + (st.c - st.o).limit_length(STICK_R)
		draw_circle(k, 36.0, Color(c.r, c.g, c.b, 0.28))
		draw_arc(k, 36.0, 0, TAU, 32, Color(c.r, c.g, c.b, 0.7), 2.0, true)
	for b in buttons:
		var p := _bpos(b)
		var hot: bool = (b.id == "fu" and fu_ready) or (b.id == "focus" and tempo_full)
		var col := gold if b.id == "focus" else ink
		var fill := 0.32 if b.down >= 0 else (0.16 if hot else 0.07)
		draw_circle(p, b.r, Color(0.04, 0.04, 0.06, 0.45))
		draw_circle(p, b.r, Color(col.r, col.g, col.b, fill))
		draw_arc(p, b.r, 0, TAU, 48, Color(col.r, col.g, col.b, 0.95 if hot else 0.45), 3.0 if hot else 2.0, true)
		if hot:
			draw_arc(p, b.r + 7.0, 0, TAU, 48, Color(col.r, col.g, col.b, 0.25), 6.0, true)
		var fs := 24 if b.r > 60 else 20
		var tw := font.get_string_size(b.label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, p + Vector2(-tw * 0.5, fs * 0.35), b.label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(col.r, col.g, col.b, 0.95))
