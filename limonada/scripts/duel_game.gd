class_name DuelGame
extends Control
## Duelo de limonada: repite la receta de abajo arriba, más rápido que el rival. Solo dibuja y pide;
## las reglas están en Rival.

signal add(k: String)
signal cut
signal press(side: String)
signal quit

const COLORS := {"limon": Color("f4d13a"), "azucar": Color("f3efe6"), "hielo": Color("a9d9ea"), "menta": Color("5fb35a"), "fresa": Color("e2574c"), "frambuesa": Color("b8336a")}
const NAMES := {"limon": "Limón", "azucar": "Azúcar", "hielo": "Hielo", "menta": "Menta", "fresa": "Fresa", "frambuesa": "Frambuesa"}
const PICS := {"limon": "ing_limon", "azucar": "azucar", "hielo": "hielo", "menta": "ing_menta", "fresa": "ing_fresa", "frambuesa": "ing_frambuesa"}
const GOLD := Color("f2c230")

var rival: Rival
var sounds: Sounds
var _stage: Control
var _title: Label
var _clock: Label
var _mine: Label
var _theirs: Label
var _boss: Label
var _hint: Label
var _shake := 0.0
var _pop := 0.0
var _level := 0.0  # altura a la que va subiendo el vaso
var _buttons := {}
var _row: HBoxContainer
var _flash := ""
var _flash_t := 0.0
var _knife := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var dark := ColorRect.new()
	dark.color = Color(0.06, 0.05, 0.04, 0.82)
	dark.set_anchors_preset(PRESET_FULL_RECT)
	dark.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(dark)
	_stage = Control.new()
	_stage.set_anchors_preset(PRESET_FULL_RECT)
	_stage.mouse_filter = MOUSE_FILTER_IGNORE
	_stage.draw.connect(_draw_stage)
	add_child(_stage)
	_title = _text(26, Color.WHITE)
	_clock = _text(46, GOLD)
	_mine = _text(76, Color("8fe08a"))
	_theirs = _text(76, Color("ff9a86"))
	_boss = _text(22, Color("ffc9bd"))
	_hint = _text(20, Color("d9d3c7"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM, PRESET_MODE_MINSIZE, 22)
	row.grow_horizontal = GROW_DIRECTION_BOTH
	row.grow_vertical = GROW_DIRECTION_BEGIN
	add_child(row)
	_row = row
	for i in Rival.INGREDIENTS.size():
		var k := Rival.INGREDIENTS[i]
		var b := Button.new()
		b.focus_mode = FOCUS_NONE
		b.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
		b.custom_minimum_size = Vector2(128, 138)
		b.add_theme_stylebox_override("normal", _style(Color("3a322a"), COLORS[k].darkened(0.25)))
		b.add_theme_stylebox_override("hover", _style(Color("4d4337"), COLORS[k]))
		b.add_theme_stylebox_override("pressed", _style(Color("665845"), COLORS[k]))
		b.pressed.connect(func() -> void: add.emit(k))
		row.add_child(b)
		_buttons[k] = b
		var pic := TextureRect.new()
		pic.texture = load("res://assets/ui/%s.png" % PICS[k])
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.position = Vector2(24, 8)
		pic.size = Vector2(80, 80)
		pic.mouse_filter = MOUSE_FILTER_IGNORE
		b.add_child(pic)
		var l := Label.new()
		l.text = "%d  %s" % [i + 1, NAMES[k]]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", 18)
		l.position = Vector2(0, 98)
		l.size = Vector2(128, 26)
		l.mouse_filter = MOUSE_FILTER_IGNORE
		b.add_child(l)
	var x := Button.new()
	x.text = "Rendirse"
	x.focus_mode = FOCUS_NONE
	x.add_theme_stylebox_override("normal", _style(Color("3a322a"), Color("7a4038")))
	x.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT, PRESET_MODE_MINSIZE, 20)
	x.grow_horizontal = GROW_DIRECTION_BEGIN
	x.pressed.connect(func() -> void: quit.emit())
	add_child(x)
	hide()


func _style(c: Color, line: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.border_color = line
	s.set_border_width_all(3)
	s.set_corner_radius_all(12)
	s.set_content_margin_all(9)
	return s


func _text(font: int, color: Color) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(l)
	return l


func _put(l: Label, text: String, mid: Vector2, w := 420.0) -> void:
	l.text = text
	l.size.x = w
	l.position = mid - Vector2(w / 2, 0)


func start() -> void:
	_level = 0.0
	_shake = 0.0
	_flash = ""
	_row.visible = rival.duel.game == "recetas"
	show()


## Lo que va pasando en el duelo.
func note(kind: String, data: Dictionary) -> void:
	if rival.duel.get("game", "") == "cortar" and kind != "duel_theirs":
		_flash = rival.duel.cut
		_flash_t = 0.7
		_knife = 1.0
		sounds.play("cortar" if kind == "duel_mine" else "no", 1.25 if data.get("extra", false) else 1.0)
		if kind == "duel_spill":
			_shake = 0.6
		return
	match kind:
		"duel_add":
			sounds.play("soltar", 1.0 + 0.12 * rival.duel.glass.size() + 0.05 * rival.duel.press)
		"duel_mine":
			_pop = 1.0
			_level = 0.0
			sounds.play("logro" if data.extra else "dinero")
		"duel_spill":
			_shake = 1.0
			_level = 0.0
			sounds.play("no")
		"duel_theirs":
			sounds.play("servir", 0.7)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and not rival.duel.is_empty():
		if rival.duel.game == "cortar" and e.button_index == MOUSE_BUTTON_LEFT:
			cut.emit()
		elif rival.duel.game == "exprimir" and e.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			press.emit("a" if e.button_index == MOUSE_BUTTON_LEFT else "d")


func _unhandled_input(e: InputEvent) -> void:
	if visible and e is InputEventKey and e.pressed and not e.echo and not rival.duel.is_empty() and rival.duel.game != "recetas":
		if rival.duel.game == "cortar" and e.physical_keycode in [KEY_SPACE, KEY_E]:
			cut.emit()
			get_viewport().set_input_as_handled()
		elif rival.duel.game == "exprimir" and e.physical_keycode in [KEY_A, KEY_D, KEY_LEFT, KEY_RIGHT]:
			press.emit("a" if e.physical_keycode in [KEY_A, KEY_LEFT] else "d")
			get_viewport().set_input_as_handled()
		return
	if visible and e is InputEventKey and e.pressed and not e.echo:
		var i: int = e.physical_keycode - KEY_1
		if i >= 0 and i < Rival.INGREDIENTS.size():
			add.emit(Rival.INGREDIENTS[i])
			get_viewport().set_input_as_handled()


func _process(dt: float) -> void:
	if not visible or rival.duel.is_empty():
		return
	var d := rival.duel
	_shake = maxf(0.0, _shake - dt * 2.0)
	_pop = maxf(0.0, _pop - dt * 2.4)
	_flash_t = maxf(0.0, _flash_t - dt)
	_knife = maxf(0.0, _knife - dt * 6.0)
	_level = move_toward(_level, d.glass.size(), dt * 9.0)
	var c := size / 2
	_put(_title, {"defensa": "Defiende %s", "reto": "Duelo por %s", "final": "Duelo final"}[d.kind] % ([Rival.ZONES[d.place]] if d.place >= 0 else []) + ": " + Rival.GAMES[d.game].name.to_lower(), Vector2(c.x, 18), 800)
	_put(_clock, str(ceili(d.wait)) if d.wait > 0.0 else TerminalUI.clock(maxf(0.0, d.t)), Vector2(c.x, 50))
	_put(_mine, str(d.mine), Vector2(c.x - 343, 96))
	_put(_theirs, str(d.theirs), Vector2(c.x + 330, 96))
	_put(_boss, rival.boss().name, Vector2(c.x + 330, 74))
	if d.game != "recetas":
		_put(_hint, Rival.GAMES[d.game].help if d.wait > 0.0 or d.t > Rival.GAMES[d.game].time - 6.0 else "Clic o espacio para cortar" if d.game == "cortar" else "A, D, A, D...  o clic izquierdo y derecho", Vector2(c.x, size.y - 92), 900)
	else:
		_put(_hint, "Prepárate: repite la receta de abajo arriba" if d.wait > 0.0 else "¡Se ha derramado! Empieza el vaso" if d.stuck > 0.0 else "%d seguidos: al quinto, vaso de regalo" % (d.streak % Rival.STREAK) if d.streak % Rival.STREAK > 1 else "Ratón o teclas 1 a 6", Vector2(c.x, size.y - 196), 700)
	_stage.queue_redraw()


# --------------------------------------------------------------- Dibujo ---

# Un vaso con sus capas. top = cuántas capas, con decimales mientras se llena.
func _glass(at: Vector2, w: float, h: float, layers: Array, top: float, slots: int, faded := false) -> void:
	var narrow := 0.76
	var edge := func(y: float) -> float: return w / 2 * lerpf(narrow, 1.0, y)
	var point := func(y: float, s: float) -> Vector2: return at + Vector2(s * edge.call(y), -y * h)
	_stage.draw_colored_polygon(PackedVector2Array([point.call(0.0, -1), point.call(0.0, 1), point.call(1.0, 1), point.call(1.0, -1)]), Color(1, 1, 1, 0.07))
	var each := 0.92 / slots
	for i in layers.size():
		var part := clampf(top - i, 0.0, 1.0)
		if part <= 0.0:
			break
		var y0 := 0.03 + i * each
		var y1 := y0 + each * part
		var c: Color = COLORS[layers[i]]
		if faded:
			c = c.darkened(0.05)
		_stage.draw_polygon(PackedVector2Array([point.call(y0, -0.95), point.call(y0, 0.95), point.call(y1, 0.95), point.call(y1, -0.95)]), PackedColorArray([c.darkened(0.28), c.darkened(0.12), c, c.darkened(0.10)]))
		if part >= 1.0:
			var pic: Texture2D = load("res://assets/ui/%s.png" % PICS[layers[i]])
			var s := minf(each * h * 0.92, w * 0.5)
			var mid: Vector2 = at - Vector2(0, (y0 + y1) / 2 * h)
			_stage.draw_texture_rect(pic, Rect2(mid - Vector2(s, s) / 2, Vector2(s, s)), false)
	var rim := PackedVector2Array([point.call(1.0, -1), point.call(0.0, -1), point.call(0.0, 1), point.call(1.0, 1)])
	_stage.draw_polyline(rim, Color(0.86, 0.93, 0.95, 0.75), 4.0, true)
	_stage.draw_line(point.call(0.06, -0.78), point.call(0.94, -0.80), Color(1, 1, 1, 0.22), 5.0, true)


func _draw_stage() -> void:
	if rival == null or rival.duel.is_empty():
		return
	var d := rival.duel
	var c := size / 2
	var base := size.y - 218.0
	var tall := minf(300.0, base - 200.0)
	if d.game == "cortar":
		_draw_cutting(d, c)
		return
	if d.game == "exprimir":
		_draw_squeezing(d, c)
		return
	# Tabla de madera
	_stage.draw_rect(Rect2(c.x - 500, base, 1000, 16), Color("6b4a2e"))
	_stage.draw_rect(Rect2(c.x - 500, base + 16, 1000, 8), Color("432c1a"))
	# Receta
	var note_ := Rect2(c.x - 450, base - tall - 22, 214, tall + 8)
	_stage.draw_rect(note_, Color("d8cba9"))
	_stage.draw_rect(Rect2(note_.position, Vector2(214, 34)), Color("8c3b2e"))
	_stage.draw_string(get_theme_default_font(), note_.position + Vector2(0, 25), "RECETA", HORIZONTAL_ALIGNMENT_CENTER, 214, 21, Color("f4ead0"))
	if rival.recipe_shown():
		var n: int = d.order.size()
		var each := (note_.size.y - 46) / maxf(n, 5)
		for i in n:
			var y := note_.end.y - 6 - each * (i + 1)
			var done: bool = i < d.glass.size()
			_stage.draw_rect(Rect2(note_.position.x + 10, y + 2, 194, each - 5), COLORS[d.order[i]].lerp(Color("d8cba9"), 0.7 if done else 0.35))
			var s := each - 8
			_stage.draw_texture_rect(load("res://assets/ui/%s.png" % PICS[d.order[i]]), Rect2(note_.position.x + 14, y + 2, s, s), false, Color(1, 1, 1, 0.35 if done else 1.0))
			_stage.draw_string(get_theme_default_font(), Vector2(note_.position.x + 22 + s, y + each / 2 + 6), NAMES[d.order[i]] + ("  ✓" if done else ""), HORIZONTAL_ALIGNMENT_LEFT, 130, 18, Color("33291c", 0.45 if done else 1.0))
	else:
		_stage.draw_string(get_theme_default_font(), note_.position + Vector2(0, tall * 0.6), "?", HORIZONTAL_ALIGNMENT_CENTER, 214, 120, Color("8c3b2e"))
	# Tu vaso
	var slip := Vector2(12.0 * _shake * sin(_shake * 40.0), 0)
	_glass(Vector2(c.x - 40, base) + slip, 176 + 16 * _pop, tall + 12 * _pop, d.glass, _level, maxi(5, d.order.size()))
	if _pop > 0.0:
		_stage.draw_circle(Vector2(c.x - 40, base - tall / 2), 130 + 90 * (1.0 - _pop), Color(0.95, 0.80, 0.25, 0.28 * _pop))
	if _shake > 0.0:
		for i in 9:
			_stage.draw_circle(Vector2(c.x - 40 + (i - 4) * 32 * (1.4 - _shake), base - 6 - 70 * _shake * absf(sin(i * 1.7))), 9 * _shake + 2, Color("f4d13a", _shake))
	# El suyo, que se va llenando
	_glass(Vector2(c.x + 330, base), 120, tall * 0.72, ["limon", "hielo", "limon", "azucar", "limon"], d.fill * 5.0, 5, true)


# Tabla de cortar con los limones que pasan y el cuchillo en medio.
func _draw_cutting(d: Dictionary, c: Vector2) -> void:
	var w := 980.0
	var y := c.y + 90
	var x0 := c.x - w / 2
	_stage.draw_rect(Rect2(x0 - 20, y - 20, w + 40, 130), Color("7a5232"))
	_stage.draw_rect(Rect2(x0 - 20, y + 104, w + 40, 12), Color("4c3120"))
	for i in 7:
		_stage.draw_line(Vector2(x0 - 20, y - 4 + i * 17), Vector2(x0 + w + 20, y - 2 + i * 17), Color(0.30, 0.19, 0.11, 0.35), 1.5)
	var knife := x0 + w * Rival.KNIFE
	_stage.draw_rect(Rect2(knife - w * Rival.NEAR, y - 20, w * Rival.NEAR * 2, 124), Color(1, 1, 1, 0.07))
	_stage.draw_rect(Rect2(knife - w * Rival.CLEAN, y - 20, w * Rival.CLEAN * 2, 124), Color(0.95, 0.80, 0.25, 0.16))
	var pic: Texture2D = load("res://assets/ui/ing_limon.png")
	for l: Dictionary in d.lemons:
		var at := Vector2(x0 + l.x * w, y + 40)
		if l.bad:
			var pts := PackedVector2Array()
			for k in 9:
				pts.append(at + Vector2(cos(TAU * k / 9.0) * (40 + 6 * sin(k * 2.3)), sin(TAU * k / 9.0) * (30 + 5 * sin(k * 1.7))))
			_stage.draw_colored_polygon(pts, Color("77797d") if l.cut <= 0.0 else Color("b8453b"))
			_stage.draw_circle(at + Vector2(-10, -9), 7, Color(1, 1, 1, 0.14))
		elif l.cut <= 0.0:
			_stage.draw_texture_rect(pic, Rect2(at - Vector2(48, 48), Vector2(96, 96)), false)
		else:  # las dos mitades se separan
			for s in [-1, 1]:
				var half := at + Vector2(s * (18 + l.cut * 190), l.cut * 60)
				var fade: float = 1.0 - l.cut * 2.0
				_stage.draw_circle(half, 33, Color(0.95, 0.76, 0.12, fade))
				_stage.draw_circle(half, 28, Color(0.99, 0.95, 0.72, fade))
				for k in 8:
					_stage.draw_line(half, half + Vector2.from_angle(TAU * k / 8.0) * 25, Color(0.96, 0.82, 0.28, fade), 3)
	var drop := 62.0 * sin(_knife * PI * 0.5)
	var k0 := Vector2(knife, y - 150 + drop)
	_stage.draw_colored_polygon(PackedVector2Array([k0 + Vector2(-5, -30), k0 + Vector2(5, -30), k0 + Vector2(9, 92), k0 + Vector2(0, 112), k0 + Vector2(-9, 92)]), Color("c9ced2"))
	_stage.draw_line(k0 + Vector2(0, -26), k0 + Vector2(0, 108), Color("f0f3f5"), 2)
	_stage.draw_rect(Rect2(k0 + Vector2(-10, -92), Vector2(20, 64)), Color("3a2417"))
	if _flash_t > 0.0:
		_stage.draw_string(get_theme_default_font(), Vector2(knife - 200, y - 168 - 40 * (0.7 - _flash_t)), _flash, HORIZONTAL_ALIGNMENT_CENTER, 400, 34, Color(Color("ffd84a") if _flash.begins_with("¡Por") else Color("ff9a86") if _shake > 0.0 else Color.WHITE, minf(1.0, _flash_t * 3.0)))


# Dos mitades de limón que se aprietan por turnos sobre el vaso.
func _draw_squeezing(d: Dictionary, c: Vector2) -> void:
	var base := c.y + 190
	_stage.draw_rect(Rect2(c.x - 500, base, 1000, 16), Color("6b4a2e"))
	_glass(Vector2(c.x - 40, base), 190 + 14 * _pop, 260, ["limon"], float(d.press) / Rival.SQUEEZES, 1)
	for s in [-1, 1]:
		var on: bool = d.side == ("a" if s < 0 else "d")
		var at := Vector2(c.x - 40 + s * (118 if on else 150), base - 320)
		_stage.draw_set_transform(at, 0.0, Vector2(0.72 if on else 1.0, 1.1 if on else 1.0))
		_stage.draw_circle(Vector2.ZERO, 62, Color("e8b91e"))
		_stage.draw_circle(Vector2.ZERO, 53, Color("fdf3bf"))
		for k in 8:
			_stage.draw_line(Vector2.ZERO, Vector2.from_angle(TAU * k / 8.0) * 48, Color("f2d14a"), 5)
		_stage.draw_set_transform(Vector2.ZERO)
		if on:
			for k in 4:
				_stage.draw_circle(at + Vector2(-s * (30 + k * 9), 60 + k * 32), 7 - k, Color("f4d13a"))
		_stage.draw_string(get_theme_default_font(), at + Vector2(-40 + s * 110, 14), "A" if s < 0 else "D", HORIZONTAL_ALIGNMENT_CENTER, 80, 44, Color("ffd84a") if not on else Color(1, 1, 1, 0.3))
	if _shake > 0.0:
		_stage.draw_string(get_theme_default_font(), Vector2(c.x - 240, base - 420), "¡Se te ha resbalado!", HORIZONTAL_ALIGNMENT_CENTER, 400, 28, Color("ff9a86"))
	_glass(Vector2(c.x + 330, base), 120, 190, ["limon"], d.fill, 1, true)
