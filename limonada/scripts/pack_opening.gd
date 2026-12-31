class_name PackOpening
extends Control
## Abrir un sobre: aparece en grande, lo rasgas arrastrando y pasas las cartas una a una.

signal closed
signal another

const CARD := Vector2(300, 420)
const RARE := {"": 0, "new": 1, "shiny": 2}

var sounds: Sounds
var left := 0  # sobres que quedan
var phase := ""  # sobre, cartas, final
var _cards: Array = []
var _nodes: Array[Control] = []
var _wrap: Control
var _strip: Control
var _rays: Control
var _flash: ColorRect
var _hint: Label
var _buttons: HBoxContainer
var _again: Button
var _tear := 0.0
var _drag := false
var _grab := Vector2.ZERO
var _t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var dark := ColorRect.new()
	dark.color = Color(0.05, 0.03, 0.10, 0.88)
	dark.set_anchors_preset(PRESET_FULL_RECT)
	dark.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(dark)
	_rays = Control.new()
	_rays.set_anchors_preset(PRESET_FULL_RECT)
	_rays.mouse_filter = MOUSE_FILTER_IGNORE
	_rays.draw.connect(_draw_rays)
	add_child(_rays)
	_hint = _text(self, "", 26, Color.WHITE)
	_hint.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM, PRESET_MODE_MINSIZE, 34)
	_hint.grow_horizontal = GROW_DIRECTION_BOTH
	_buttons = HBoxContainer.new()
	_buttons.add_theme_constant_override("separation", 16)
	_buttons.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM, PRESET_MODE_MINSIZE, 40)
	_buttons.grow_horizontal = GROW_DIRECTION_BOTH
	add_child(_buttons)
	_button("Guardar las semillas", func() -> void: closed.emit())
	_again = _button("", func() -> void: another.emit())
	_flash = ColorRect.new()
	_flash.set_anchors_preset(PRESET_FULL_RECT)
	_flash.color = Color(1, 1, 1, 0)
	_flash.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_flash)
	hide()


func _style(c: Color, r: int, line := Color.TRANSPARENT, w := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(r)
	s.border_color = line
	s.set_border_width_all(w)
	s.set_content_margin_all(12)
	return s


func _button(text: String, do: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = FOCUS_NONE
	b.add_theme_font_size_override("font_size", 22)
	for s: Array in [["normal", Color("f2c230")], ["hover", Color("ffd95e")], ["pressed", Color("d9a91c")]]:
		b.add_theme_stylebox_override(s[0], _style(s[1], 12))
	for s in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(s, Color("23272e"))
	b.pressed.connect(do)
	_buttons.add_child(b)
	return b


func _text(parent: Node, text: String, font: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _panel(parent: Node, at: Vector2, area: Vector2, style: StyleBox) -> Panel:
	var p := Panel.new()
	p.add_theme_stylebox_override("panel", style)
	p.position = at
	p.size = area
	p.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(p)
	return p


func _picture(parent: Node, file: String, at: Vector2, area: Vector2) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load("res://assets/ui/%s.png" % file)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.position = at
	t.size = area
	t.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(t)
	return t


# ------------------------------------------------------------------- Sobre ---

## cards = [{plant, n, kind}...]. La mejor carta siempre sale la última.
func open(cards: Array, packets_left: int) -> void:
	for n in _nodes:
		n.queue_free()
	_nodes.clear()
	if _wrap:
		_wrap.queue_free()
	_cards = cards.duplicate()
	_cards.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return RARE[a.kind] < RARE[b.kind])
	left = packets_left
	phase = "sobre"
	_tear = 0.0
	_drag = false
	_buttons.hide()
	_hint.show()
	_say("Arrastra de lado a lado para rasgar el sobre")
	show()
	# Cartas debajo, tapadas por el sobre. La primera que se ve queda encima.
	for i in range(_cards.size() - 1, -1, -1):
		var c := _make_card(_cards[i])
		c.hide()
		add_child(c)
		_nodes.push_front(c)
	_wrap = _make_wrap()
	add_child(_wrap)
	_flash.move_to_front()
	_buttons.move_to_front()
	_wrap.scale = Vector2(0.2, 0.2)
	_wrap.rotation = -0.5
	var t := _wrap.create_tween().set_parallel()
	t.tween_property(_wrap, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(_wrap, "rotation", 0.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	sounds.play("abrir_caja")


func _say(text: String) -> void:
	_hint.text = text
	_hint.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM, PRESET_MODE_MINSIZE, 34)


func _middle() -> Vector2:
	return size / 2 - CARD / 2 - Vector2(0, 26)


func _make_wrap() -> Control:
	var w := Control.new()
	w.size = CARD + Vector2(24, 34)
	w.position = _middle() - Vector2(12, 17)
	w.pivot_offset = w.size / 2
	w.mouse_filter = MOUSE_FILTER_IGNORE
	var gold := Color("ffd84a")
	var body := _panel(w, Vector2(0, 44), Vector2(w.size.x, w.size.y - 44), _style(Color("4b2a9a"), 10, gold, 3))
	body.clip_contents = true
	# Brillo diagonal del envoltorio
	for i in 5:
		var shine := ColorRect.new()
		shine.color = Color(1, 1, 1, 0.05 + 0.02 * (i % 2))
		shine.size = Vector2(26 + i * 10, 760)
		shine.position = Vector2(-30 + i * 84, -140)
		shine.rotation = 0.42
		shine.mouse_filter = MOUSE_FILTER_IGNORE
		body.add_child(shine)
	_panel(w, Vector2(38, 118), Vector2(w.size.x - 76, 232), _style(Color("7a4fe0"), 116, gold, 4))
	_picture(w, "p_globo", Vector2(48, 120), Vector2(w.size.x - 96, 226))
	for l: Array in [["SEMILLAS", 40, 58, gold], ["SORPRESA", 40, 350, Color.WHITE], ["3 cartas", 20, 404, Color("d9ccff")]]:
		var t := _text(w, l[0], l[1], l[3])
		t.add_theme_color_override("font_outline_color", Color("2a1460"))
		t.add_theme_constant_override("outline_size", 10)
		t.position = Vector2(0, l[2])
		t.size.x = w.size.x
	_strip = Control.new()
	_strip.size = Vector2(w.size.x, 46)
	_strip.pivot_offset = Vector2(0, 46)
	_strip.mouse_filter = MOUSE_FILTER_IGNORE
	w.add_child(_strip)
	_panel(_strip, Vector2.ZERO, _strip.size, _style(Color("5d38b8"), 6, gold, 3))
	# Borde dentado y línea por la que se rasga
	for i in 16:
		_panel(_strip, Vector2(8 + i * 20, 6), Vector2(9, 12), _style(Color("8a68e6"), 2))
	for i in 20:
		_panel(_strip, Vector2(6 + i * 16, 40), Vector2(9, 3), _style(Color.WHITE, 1))
	return w


func _make_card(d: Dictionary) -> Control:
	var tone: Color = {"": Color("dfe7ee"), "new": Color("a6e3a1"), "shiny": Color("ffd84a")}[d.kind]
	var c := Control.new()
	c.size = CARD
	c.position = _middle()
	c.pivot_offset = CARD / 2
	c.mouse_filter = MOUSE_FILTER_IGNORE
	_panel(c, Vector2.ZERO, CARD, _style(Color.WHITE, 20, tone.darkened(0.25), 6))
	_panel(c, Vector2(16, 62), Vector2(CARD.x - 32, 232), _style(tone, 14))
	var name_ := _text(c, Cellar.PLANTS[d.plant].name, 28, Color("23272e"))
	name_.position = Vector2(0, 15)
	name_.size.x = CARD.x
	_picture(c, "p_" + d.plant, Vector2(24, 66), Vector2(CARD.x - 48, 224))
	var what := _text(c, {"": "Semilla", "new": "¡PLANTA NUEVA!", "shiny": "¡BRILLANTE!"}[d.kind], 24, {"": Color("5d6672"), "new": Color("2f6b3c"), "shiny": Color("a86a00")}[d.kind])
	what.position = Vector2(0, 300)
	what.size.x = CARD.x
	var fx := _text(c, "Se paga un 10 % más, para siempre" if d.kind == "shiny" else Cellar.PLANTS[d.plant].fx, 15, Color("5d6672"))
	fx.position = Vector2(20, 336)
	fx.size = Vector2(CARD.x - 40, 42)
	fx.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var many := _text(c, "× %d" % d.n, 24, Color("23272e"))
	many.position = Vector2(0, 378)
	many.size.x = CARD.x
	if d.kind == "shiny":
		# Reflejo que cruza la carta
		var clip := Control.new()
		clip.position = Vector2(8, 8)
		clip.size = CARD - Vector2(16, 16)
		clip.clip_contents = true
		clip.mouse_filter = MOUSE_FILTER_IGNORE
		c.add_child(clip)
		var glint := ColorRect.new()
		glint.color = Color(1, 1, 1, 0.45)
		glint.size = Vector2(46, 700)
		glint.rotation = 0.42
		glint.mouse_filter = MOUSE_FILTER_IGNORE
		clip.add_child(glint)
		glint.position = Vector2(-160, -100)
		var t := glint.create_tween().set_loops()
		t.tween_property(glint, "position:x", 520.0, 1.0).from(-160.0)
		t.tween_interval(0.8)
	return c


# ------------------------------------------------------------------- Gestos ---

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		_drag = e.pressed
		if e.pressed:
			_grab = e.position
		elif phase == "cartas" and not _nodes.is_empty():
			var off: float = e.position.x - _grab.x
			# Un clic o un buen tirón pasan la carta; si te quedas corto, vuelve.
			if absf(off) > 90.0 or e.position.distance_to(_grab) < 8.0:
				_next(1.0 if off >= 0.0 else -1.0)
			else:
				var c := _top()
				var t := c.create_tween().set_parallel()
				t.tween_property(c, "position", _middle(), 0.18)
				t.tween_property(c, "rotation", 0.0, 0.18)
	elif e is InputEventMouseMotion and _drag:
		if phase == "sobre":
			_tear = clampf(maxf(_tear, absf(e.position.x - _grab.x) / (CARD.x * 0.85)), 0.0, 1.0)
			_strip.rotation = -0.35 * _tear
			_strip.position = Vector2(0, -16.0 * _tear)
			if _tear >= 1.0:
				_rip()
		elif phase == "cartas":
			var c := _top()
			if c:
				var off: float = e.position.x - _grab.x
				c.position = _middle() + Vector2(off, absf(off) * 0.08)
				c.rotation = off * 0.0008
	accept_event()


# Primera carta que aún no se ha pasado.
func _top() -> Control:
	for i in _nodes.size():
		if not _nodes[i].has_meta("seen"):
			return _nodes[i]
	return null


func _rip() -> void:
	phase = "saliendo"
	_drag = false
	sounds.play("cortar", 0.7)
	_flash.color.a = 0.85
	_flash.create_tween().tween_property(_flash, "color:a", 0.0, 0.5)
	for n in _nodes:
		n.show()
		n.position = _middle() + Vector2(0, 30)
	var t := create_tween().set_parallel()
	t.tween_property(_strip, "position", Vector2(420, -420), 0.55).set_ease(Tween.EASE_IN)
	t.tween_property(_strip, "rotation", 2.4, 0.55)
	t.tween_property(_strip, "modulate:a", 0.0, 0.5)
	t.tween_property(_wrap, "position:y", size.y + 80.0, 0.6).set_delay(0.15).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	for n in _nodes:
		t.tween_property(n, "position", _middle(), 0.35).set_delay(0.2)
	t.chain().tween_callback(func() -> void:
		phase = "cartas"
		_greet())


# La carta de arriba se presenta; si es buena, con más ruido.
func _greet() -> void:
	var c := _top()
	if c == null:
		return
	var d: Dictionary = _cards[_nodes.find(c)]
	var rest := _nodes.filter(func(n: Control) -> bool: return not n.has_meta("seen")).size()
	_say("Desliza la carta o haz clic para ver la siguiente" if rest > 1 else "Desliza la última")
	sounds.play("logro" if d.kind != "" else "recoger")
	if d.kind != "":
		_flash.color = Color(1.0, 0.92, 0.55, 0.7) if d.kind == "shiny" else Color(0.75, 1.0, 0.75, 0.5)
		_flash.create_tween().tween_property(_flash, "color:a", 0.0, 0.6)
		c.scale = Vector2(0.86, 0.86)
		c.create_tween().tween_property(c, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _next(side: float) -> void:
	var c := _top()
	if c == null:
		return
	c.set_meta("seen", true)
	sounds.play("soltar", 1.3)
	var t := c.create_tween().set_parallel()
	t.tween_property(c, "position", Vector2(size.x / 2 - CARD.x / 2 + side * size.x * 0.75, _middle().y + 60), 0.3).set_ease(Tween.EASE_IN)
	t.tween_property(c, "rotation", 0.5 * side, 0.3)
	if _top() != null:
		_greet()
	else:
		phase = "final"
		t.chain().tween_callback(_lay_out)


# Al final, las tres juntas.
func _lay_out() -> void:
	_hint.hide()
	_wrap.hide()
	for i in _nodes.size():
		var c := _nodes[i]
		c.rotation = 0.0
		c.position = Vector2(size.x / 2 - CARD.x / 2 + (i - (_nodes.size() - 1) / 2.0) * 270.0, size.y)
		c.scale = Vector2(0.82, 0.82)
		c.create_tween().tween_property(c, "position:y", size.y / 2 - CARD.y / 2 - 50.0, 0.4).set_delay(i * 0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_again.visible = left > 0
	_again.text = "Abrir otro (quedan %d)" % left
	_buttons.show()
	_buttons.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM, PRESET_MODE_MINSIZE, 34)


func _process(dt: float) -> void:
	if not visible:
		return
	_t += dt
	if phase == "sobre" and not _drag and _wrap:
		_wrap.position.y = _middle().y - 17.0 + 7.0 * sin(_t * 2.2)
	_rays.queue_redraw()


# Rayos de luz detrás de las cartas buenas.
func _draw_rays() -> void:
	var c := _top() if phase == "cartas" else null
	var kind: String = _cards[_nodes.find(c)].kind if c else ""
	if kind == "":
		return
	var tone := Color(1.0, 0.85, 0.35, 0.28) if kind == "shiny" else Color(0.6, 1.0, 0.65, 0.18)
	var mid := size / 2 - Vector2(0, 26)
	for i in 14:
		var a := _t * 0.35 + TAU * i / 14.0
		_rays.draw_colored_polygon(PackedVector2Array([mid, mid + Vector2.from_angle(a) * 900.0, mid + Vector2.from_angle(a + 0.2) * 900.0]), tone)
