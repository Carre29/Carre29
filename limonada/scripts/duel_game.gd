class_name DuelGame
extends Control
## Duelo de limonada: repite la receta de abajo arriba, más rápido que el rival. Solo dibuja y pide;
## las reglas están en Rival.

signal add(k: String)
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
	show()


## Lo que va pasando en el duelo.
func note(kind: String, data: Dictionary) -> void:
	match kind:
		"duel_add":
			sounds.play("soltar", 1.0 + 0.12 * rival.duel.glass.size())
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


func _unhandled_input(e: InputEvent) -> void:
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
	_level = move_toward(_level, d.glass.size(), dt * 9.0)
	var c := size / 2
	_put(_title, {"defensa": "Defiende %s", "reto": "Duelo por %s", "final": "Duelo final"}[d.kind] % ([Rival.ZONES[d.place]] if d.place >= 0 else []), Vector2(c.x, 18), 700)
	_put(_clock, str(ceili(d.wait)) if d.wait > 0.0 else TerminalUI.clock(maxf(0.0, d.t)), Vector2(c.x, 50))
	_put(_mine, str(d.mine), Vector2(c.x - 250, 96))
	_put(_theirs, str(d.theirs), Vector2(c.x + 330, 96))
	_put(_boss, rival.boss().name, Vector2(c.x + 330, 74))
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
