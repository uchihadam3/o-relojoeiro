extends CanvasLayer
## All 2D: studio logo, title card, lobby, cinematic bars and subtitles, in-game HUD, panels, post-processing.
signal menu_action(id: String)

const GOLD := Color(0.85, 0.64, 0.25)
const INK := Color(0.93, 0.9, 0.85)
const DIM := Color(0.55, 0.53, 0.49)
const RED := Color(1.0, 0.3, 0.36)

var f_ui: Font
var f_ui_b: Font
var f_title: FontVariation
var root: Control
var post: ColorRect
var screens = {}
var feed_box: VBoxContainer
var obj_label: Label
var combo_label: Label
var combo_sub: Label
var cam_tag: Label
var sub_label: RichTextLabel
var lb_top: ColorRect
var lb_bot: ColorRect
var chapter_box: VBoxContainer
var skip_label: Label
var fade: ColorRect
var help: Label
var cross: Control
var dmg_layer: Control
var menu_buttons = {}
var result_grade: Label
var result_stats: Label
var dead_text: Label
var dial: Control
var mouse_hidden = false
var touch: Control

func _ready() -> void:
	layer = 5
	f_ui = load("res://assets/fonts/BarlowCondensed-Medium.ttf")
	f_ui_b = load("res://assets/fonts/BarlowCondensed-SemiBold.ttf")
	f_title = FontVariation.new()
	f_title.base_font = load("res://assets/fonts/BodoniModa-Italic.ttf")
	f_title.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 650}
	_post()
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var th = Theme.new()
	th.default_font = f_ui
	th.default_font_size = 22
	root.theme = th
	add_child(root)
	_cinematic()
	_game_hud()
	_studio()
	_titlecard()
	_menu()
	_panels()
	touch = preload("res://scripts/touch.gd").new()
	root.add_child(touch)
	touch.visible = false
	fade = ColorRect.new()
	fade.color = Color(0, 0, 0, 0)
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fade)
	show_only([])

# ---------- builders ----------
func lab(text: String, size: int, col := INK, font: Font = null) -> Label:
	var l = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if font:
		l.add_theme_font_override("font", font)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func full() -> Control:
	var c = Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(c)
	return c

func _post() -> void:
	var cl = CanvasLayer.new()
	cl.layer = 1
	add_child(cl)
	post = ColorRect.new()
	post.set_anchors_preset(Control.PRESET_FULL_RECT)
	post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh = Shader.new()
	sh.code = """
shader_type canvas_item;
uniform sampler2D screen_texture : hint_screen_texture, filter_linear;
uniform float slow = 0.0;
uniform float flash = 0.0;
uniform float low = 0.0;
uniform float sat = 1.0;
uniform float time_s = 0.0;
float rnd(vec2 p){ return fract(sin(dot(p, vec2(12.9898,78.233))) * 43758.5453); }
void fragment(){
	vec2 uv = SCREEN_UV;
	vec2 d = uv - 0.5;
	float r = dot(d, d);
	vec2 off = d * (0.0025 + slow * 0.006 + flash * 0.01) * (0.4 + r * 3.0);
	vec3 c = vec3(texture(screen_texture, uv + off).r, texture(screen_texture, uv).g, texture(screen_texture, uv - off).b);
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(l), c, sat);
	vec3 gold = vec3(l) * vec3(1.3, 1.03, 0.66) + vec3(0.01, 0.006, 0.0);
	c = mix(c, gold, slow * 0.65);
	c += vec3(0.55, 0.0, 0.02) * flash * (0.12 + r * 2.4);
	c += vec3(0.35, 0.0, 0.0) * low * smoothstep(0.12, 0.5, r);
	c *= 1.0 - r * 1.1;
	c += (rnd(uv * vec2(1731.0, 977.0) + fract(time_s)) - 0.5) * 0.035;
	COLOR = vec4(c, 1.0);
}
"""
	var m = ShaderMaterial.new()
	m.shader = sh
	post.material = m
	cl.add_child(post)

func set_post(slow: float, flash: float, low: float, sat: float, t: float) -> void:
	var m: ShaderMaterial = post.material
	m.set_shader_parameter("slow", slow)
	m.set_shader_parameter("flash", flash)
	m.set_shader_parameter("low", low)
	m.set_shader_parameter("sat", sat)
	m.set_shader_parameter("time_s", t)

func _studio() -> void:
	var c = full()
	var bg = ColorRect.new()
	bg.color = Color(0, 0, 0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.add_child(bg)
	var v = VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_CENTER)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 14)
	v.grow_horizontal = Control.GROW_DIRECTION_BOTH
	v.grow_vertical = Control.GROW_DIRECTION_BOTH
	c.add_child(v)
	var tr = TextureRect.new()
	tr.texture = load("res://assets/logo-uchihadam.png")
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.custom_minimum_size = Vector2(520, 402)
	v.add_child(tr)
	var a = lab("apresenta", 26, DIM, f_title)
	a.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(a)
	screens.studio = c
	c.set_meta("logo", tr)
	c.set_meta("sub", a)

func _titlecard() -> void:
	var c = full()
	var bg = ColorRect.new()
	bg.color = Color(0.01, 0.008, 0.005)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.add_child(bg)
	dial = Control.new()
	dial.set_anchors_preset(Control.PRESET_FULL_RECT)
	dial.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dial.draw.connect(_draw_dial)
	c.add_child(dial)
	var v = VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_CENTER)
	v.grow_horizontal = Control.GROW_DIRECTION_BOTH
	v.grow_vertical = Control.GROW_DIRECTION_BOTH
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	c.add_child(v)
	var o = lab("O", 40, GOLD, f_title)
	o.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(o)
	var t = lab("Relojoeiro", 150, INK, f_title)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var tg = lab("Ele consertava o tempo. Agora vai pará-lo.", 28, DIM, f_title)
	tg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(tg)
	screens.title = c

func _draw_dial() -> void:
	var s = dial.size
	var c = s * 0.5
	var r: float = min(s.x, s.y) * 0.36
	var col = Color(GOLD.r, GOLD.g, GOLD.b, 0.22)
	dial.draw_arc(c, r, 0, TAU, 128, col, 1.5, true)
	for i in 60:
		var a = float(i) / 60.0 * TAU
		var r1 = r * (0.9 if i % 5 == 0 else 0.95)
		dial.draw_line(c + Vector2(sin(a), -cos(a)) * r1, c + Vector2(sin(a), -cos(a)) * r * 0.985, col, 2.0 if i % 5 == 0 else 1.0, true)
	var ha = Time.get_ticks_msec() / 1000.0 * TAU / 6.0
	dial.draw_line(c, c + Vector2(sin(ha), -cos(ha)) * r * 0.9, Color(1, 0.2, 0.25, 0.5), 2.0, true)

func _menu() -> void:
	var c = full()
	var grad = TextureRect.new()
	var gt = GradientTexture2D.new()
	var g = Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0.88))
	g.set_color(1, Color(0, 0, 0, 0.0))
	gt.gradient = g
	gt.fill_to = Vector2(0.75, 0)
	grad.texture = gt
	grad.set_anchors_preset(Control.PRESET_FULL_RECT)
	grad.stretch_mode = TextureRect.STRETCH_SCALE
	grad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(grad)
	var v = VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	v.position = Vector2(80, 0)
	v.anchor_top = 1.0
	v.anchor_bottom = 1.0
	v.offset_top = -560
	v.offset_bottom = -60
	v.offset_left = 80
	v.add_theme_constant_override("separation", 2)
	c.add_child(v)
	v.add_child(lab("O", 30, GOLD, f_title))
	v.add_child(lab("Relojoeiro", 96, INK, f_title))
	var tag = lab("Ato I · Clube Hélio — protótipo de combate", 24, DIM, f_title)
	v.add_child(tag)
	var sp = Control.new()
	sp.custom_minimum_size = Vector2(0, 26)
	v.add_child(sp)
	for id in ["play", "cont", "cam", "full", "quit"]:
		var b = Button.new()
		b.flat = true
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_override("font", f_ui_b)
		b.add_theme_font_size_override("font_size", 34)
		b.add_theme_color_override("font_color", DIM)
		b.add_theme_color_override("font_hover_color", INK)
		b.add_theme_color_override("font_focus_color", INK)
		b.add_theme_color_override("font_pressed_color", GOLD)
		b.add_theme_color_override("font_disabled_color", Color(DIM.r, DIM.g, DIM.b, 0.35))
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		b.pressed.connect(func(): menu_action.emit(id))
		b.mouse_entered.connect(func(): b.grab_focus())
		v.add_child(b)
		menu_buttons[id] = b
	var foot = lab("", 19, DIM)
	foot.custom_minimum_size = Vector2(0, 50)
	v.add_child(foot)
	menu_buttons.foot = foot
	screens.menu = c

func _panel(title: String, red := false) -> Array:
	var c = full()
	var bg = ColorRect.new()
	bg.color = Color(0.01, 0.01, 0.02, 0.72)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.add_child(bg)
	var v = VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_CENTER)
	v.grow_horizontal = Control.GROW_DIRECTION_BOTH
	v.grow_vertical = Control.GROW_DIRECTION_BOTH
	v.custom_minimum_size = Vector2(560, 0)
	v.add_theme_constant_override("separation", 6)
	c.add_child(v)
	v.add_child(lab(title, 64, RED if red else INK, f_title))
	return [c, v]

func _btn(v: Control, text: String, id: String) -> Button:
	var b = Button.new()
	b.text = text
	b.flat = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_override("font", f_ui_b)
	b.add_theme_font_size_override("font_size", 30)
	b.add_theme_color_override("font_color", DIM)
	b.add_theme_color_override("font_hover_color", INK)
	b.add_theme_color_override("font_focus_color", INK)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.pressed.connect(func(): menu_action.emit(id))
	b.mouse_entered.connect(func(): b.grab_focus())
	v.add_child(b)
	return b

func _panels() -> void:
	var p = _panel("Pausa")
	_btn(p[1], "Continuar", "resume")
	menu_buttons.pcam = _btn(p[1], "Câmera", "cam")
	_btn(p[1], "Reiniciar do checkpoint", "restart")
	_btn(p[1], "Salvar e voltar ao menu", "menu")
	screens.pause = p[0]
	var d = _panel("O tempo parou.", true)
	dead_text = lab("Para você, desta vez.", 24, DIM)
	d[1].add_child(dead_text)
	_btn(d[1], "Tentar de novo do checkpoint", "restart")
	_btn(d[1], "Voltar ao menu", "menu")
	screens.dead = d[0]
	var r = _panel("Ato I concluído")
	r[1].add_child(lab("O Clube Hélio está em silêncio. A Mesa vai ouvir isso.", 24, DIM))
	var h = HBoxContainer.new()
	result_stats = lab("", 26, INK)
	result_stats.custom_minimum_size = Vector2(380, 0)
	h.add_child(result_stats)
	result_grade = lab("S", 150, GOLD, f_title)
	h.add_child(result_grade)
	r[1].add_child(h)
	_btn(r[1], "Jogar de novo", "again")
	_btn(r[1], "Voltar ao menu", "menu")
	screens.result = r[0]

func _cinematic() -> void:
	var c = full()
	lb_top = ColorRect.new()
	lb_top.color = Color.BLACK
	lb_top.anchor_right = 1.0
	lb_top.size.y = 0
	c.add_child(lb_top)
	lb_bot = ColorRect.new()
	lb_bot.color = Color.BLACK
	lb_bot.anchor_right = 1.0
	lb_bot.anchor_top = 1.0
	lb_bot.anchor_bottom = 1.0
	c.add_child(lb_bot)
	sub_label = RichTextLabel.new()
	sub_label.bbcode_enabled = true
	sub_label.fit_content = true
	sub_label.scroll_active = false
	sub_label.anchor_left = 0.15
	sub_label.anchor_right = 0.85
	sub_label.anchor_top = 0.76
	sub_label.anchor_bottom = 0.87
	sub_label.add_theme_font_override("normal_font", f_title)
	sub_label.add_theme_font_size_override("normal_font_size", 30)
	sub_label.add_theme_font_override("bold_font", f_ui_b)
	sub_label.add_theme_font_size_override("bold_font_size", 19)
	sub_label.add_theme_constant_override("outline_size", 6)
	sub_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	sub_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(sub_label)
	chapter_box = VBoxContainer.new()
	chapter_box.position = Vector2(90, 150)
	chapter_box.modulate.a = 0.0
	c.add_child(chapter_box)
	chapter_box.add_child(lab("", 22, GOLD, f_ui_b))
	chapter_box.add_child(lab("", 64, INK, f_title))
	skip_label = lab("", 20, DIM)
	skip_label.anchor_left = 1.0
	skip_label.anchor_right = 1.0
	skip_label.anchor_top = 1.0
	skip_label.anchor_bottom = 1.0
	skip_label.offset_left = -330
	skip_label.offset_top = -60
	c.add_child(skip_label)
	screens.cine_layer = c

func _game_hud() -> void:
	var c = full()
	dmg_layer = Control.new()
	dmg_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	dmg_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dmg_layer.draw.connect(_draw_dmg)
	c.add_child(dmg_layer)
	obj_label = lab("", 22, DIM)
	obj_label.position = Vector2(28, 20)
	c.add_child(obj_label)
	cam_tag = lab("", 22, GOLD)
	cam_tag.anchor_left = 0.5
	cam_tag.anchor_right = 0.5
	cam_tag.offset_left = -200
	cam_tag.offset_right = 200
	cam_tag.offset_top = 20
	cam_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cam_tag.modulate.a = 0
	c.add_child(cam_tag)
	feed_box = VBoxContainer.new()
	feed_box.anchor_left = 0.5
	feed_box.anchor_right = 0.5
	feed_box.anchor_top = 1.0
	feed_box.anchor_bottom = 1.0
	feed_box.offset_left = -300
	feed_box.offset_right = 300
	feed_box.offset_top = -230
	feed_box.offset_bottom = -110
	feed_box.alignment = BoxContainer.ALIGNMENT_END
	c.add_child(feed_box)
	var cb = VBoxContainer.new()
	cb.anchor_left = 1.0
	cb.anchor_right = 1.0
	cb.anchor_top = 0.4
	cb.offset_left = -220
	cb.offset_right = -30
	c.add_child(cb)
	combo_label = lab("", 64, GOLD, f_title)
	combo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cb.add_child(combo_label)
	combo_sub = lab("SEQUÊNCIA", 18, DIM, f_ui_b)
	combo_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cb.add_child(combo_sub)
	cb.modulate.a = 0
	combo_label.set_meta("box", cb)
	help = lab("WASD mover   ·   Mouse mirar   ·   Clique atirar   ·   Espaço rolar\nF / botão direito  gun-fu: golpe + tiro à queima-roupa   ·   Q tempo lento   ·   R recarregar   ·   C câmera   ·   Esc pausa\nControle: analógicos, RT atirar, A rolar, X gun-fu, LB tempo", 19, DIM)
	help.anchor_top = 1.0
	help.anchor_bottom = 1.0
	help.offset_left = 28
	help.offset_top = -100
	c.add_child(help)
	cross = Control.new()
	cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cross.draw.connect(_draw_cross)
	cross.size = Vector2(40, 40)
	c.add_child(cross)
	screens.hud = c

var dmg_marks: Array = []
func damage_mark(angle: float) -> void:
	dmg_marks.append({"a": angle, "t": 0.8})

func _draw_dmg() -> void:
	var s = dmg_layer.size
	var c = s * 0.5
	var r: float = min(s.x, s.y) * 0.36
	for m in dmg_marks:
		var col = Color(1, 0.12, 0.15, clamp(m.t / 0.8, 0.0, 1.0) * 0.9)
		dmg_layer.draw_arc(c, r, m.a - 0.35, m.a + 0.35, 24, col, 7.0, true)

var cross_kick = 0.0
func _draw_cross() -> void:
	var c = cross.size * 0.5
	var g = 6.0 + cross_kick * 10.0
	var col = Color(0.95, 0.92, 0.86, 0.9)
	for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		cross.draw_line(c + d * g, c + d * (g + 8.0), col, 2.0, true)
	cross.draw_circle(c, 1.6, col)

# ---------- API ----------
func show_only(names: Array) -> void:
	skip_label.text = ""
	for k in screens:
		if k == "cine_layer":
			continue
		screens[k].visible = k in names

func feed(text: String, cls := "") -> void:
	var l = lab(text, 30, GOLD if cls == "gold" else (RED if cls == "red" else INK), f_ui_b)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	l.pivot_offset = Vector2(300, 18)
	feed_box.add_child(l)
	while feed_box.get_child_count() > 3:
		feed_box.get_child(0).queue_free()
		feed_box.remove_child(feed_box.get_child(0))
	l.scale = Vector2(1.25, 1.25)
	var tw = l.create_tween()
	tw.tween_property(l, "scale", Vector2.ONE, 0.15)
	tw.tween_interval(0.9)
	tw.tween_property(l, "modulate:a", 0.0, 0.35)
	tw.tween_callback(l.queue_free)

func set_combo(n: int) -> void:
	var box: Control = combo_label.get_meta("box")
	if n >= 2:
		combo_label.text = "×%d" % n
		box.modulate.a = 1.0
	else:
		box.modulate.a = 0.0

func objective(text: String) -> void:
	obj_label.text = text

func camera_tag(text: String) -> void:
	cam_tag.text = "Câmera: " + text
	cam_tag.modulate.a = 1.0
	var tw = cam_tag.create_tween()
	tw.tween_interval(1.4)
	tw.tween_property(cam_tag, "modulate:a", 0.0, 0.4)

func subtitle(who: String, text: String) -> void:
	if text == "":
		sub_label.text = ""
		return
	sub_label.text = "[center][b][color=#d9a441]%s[/color][/b]\n%s[/center]" % [who, text]

func letterbox(on: bool) -> void:
	var h = get_viewport().get_visible_rect().size.y * 0.12 if on else 0.0
	var tw = create_tween().set_parallel(true)
	tw.tween_property(lb_top, "size:y", h, 1.0).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(lb_bot, "offset_top", -h, 1.0).set_trans(Tween.TRANS_CUBIC)

func chapter(a: String, b: String, dur := 3.0) -> void:
	(chapter_box.get_child(0) as Label).text = a
	(chapter_box.get_child(1) as Label).text = b
	var tw = chapter_box.create_tween()
	tw.tween_property(chapter_box, "modulate:a", 1.0, 0.8)
	tw.tween_interval(dur)
	tw.tween_property(chapter_box, "modulate:a", 0.0, 0.8)

func fade_to(a: float, t := 0.4) -> void:
	var tw = fade.create_tween()
	tw.tween_property(fade, "color:a", a, t)

func help_visible(on: bool) -> void:
	if touch.active:
		help.text = "Analógico esquerdo move  ·  direito mira e atira  ·  GUN-FU perto do inimigo  ·  ROLAR desvia  ·  TEMPO câmera lenta"
	help.modulate.a = 1.0 if on else 0.0
	if on:
		var tw = help.create_tween()
		tw.tween_interval(9.0)
		tw.tween_property(help, "modulate:a", 0.0, 1.5)

func _process(delta: float) -> void:
	var rd = delta / max(Engine.time_scale, 0.001)
	for m in dmg_marks:
		m.t -= rd
	dmg_marks = dmg_marks.filter(func(m): return m.t > 0.0)
	dmg_layer.queue_redraw()
	if screens.title.visible:
		dial.queue_redraw()
	cross_kick = max(0.0, cross_kick - rd * 8.0)
	touch.visible = screens.hud.visible and touch.active and G.main and G.main.state == "play"
	var show_cross: bool = screens.hud.visible and G.main and G.main.state == "play" and G.main.using_mouse
	cross.visible = show_cross
	if show_cross:
		cross.position = get_viewport().get_mouse_position() - cross.size * 0.5
		cross.queue_redraw()
	var want_hidden = show_cross
	if want_hidden != mouse_hidden:
		mouse_hidden = want_hidden
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if want_hidden else Input.MOUSE_MODE_VISIBLE
