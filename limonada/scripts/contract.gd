class_name Contract
extends Control
## Contrato de compra del local: se lee, se firma con el ratón y se sella.

signal signed
signal closed

const PAPER := Vector2(560, 640)
const LINE := Rect2(60, 470, 440, 96)  # donde se firma
const ENOUGH := 220.0  # largo de trazo que ya parece una firma

var sounds: Sounds
var phase := ""  # leer, sello, fin
var _sheet: Control
var _strokes: Array[PackedVector2Array] = []
var _long := 0.0
var _down := false
var _stamp := 0.0
var _enter := 0.0
var _ok: Button
var _again: Button
var _row: HBoxContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var dark := ColorRect.new()
	dark.color = Color(0.04, 0.03, 0.02, 0.72)
	dark.set_anchors_preset(PRESET_FULL_RECT)
	dark.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(dark)
	_sheet = Control.new()
	_sheet.set_anchors_preset(PRESET_FULL_RECT)
	_sheet.mouse_filter = MOUSE_FILTER_IGNORE
	_sheet.draw.connect(_paint)
	add_child(_sheet)
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 12)
	_row.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM, PRESET_MODE_MINSIZE, 10)
	_row.grow_horizontal = GROW_DIRECTION_BOTH
	_row.grow_vertical = GROW_DIRECTION_BEGIN
	add_child(_row)
	_button("No firmar", Color("d8cfba"), func() -> void: closed.emit())
	_again = _button("Borrar la firma", Color("d8cfba"), _clear)
	_ok = _button("Entregar el contrato", Color("f2c230"), _deliver)
	hide()


func _button(text: String, back: Color, do: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = FOCUS_NONE
	b.add_theme_font_size_override("font_size", 20)
	for s: Array in [["normal", back], ["hover", back.lightened(0.15)], ["pressed", back.darkened(0.12)], ["disabled", Color("8d8676")]]:
		var st := StyleBoxFlat.new()
		st.bg_color = s[1]
		st.set_corner_radius_all(9)
		st.set_content_margin_all(10)
		b.add_theme_stylebox_override(s[0], st)
	for s in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(s, Color("2b2620"))
	b.pressed.connect(do)
	_row.add_child(b)
	return b


func open() -> void:
	phase = "leer"
	_clear()
	_enter = 0.0
	_stamp = 0.0
	_row.show()
	show()
	sounds.play("mensaje")


func _clear() -> void:
	_strokes.clear()
	_long = 0.0
	_down = false


func _deliver() -> void:
	if _long < ENOUGH or phase != "leer":
		return
	phase = "sello"
	_row.hide()


func _origin() -> Vector2:
	var k := 1.0 - pow(1.0 - minf(1.0, _enter * 2.2), 3.0)
	return Vector2((size.x - PAPER.x) / 2, lerpf(size.y, (size.y - PAPER.y) / 2 - 24, k))


func _gui_input(e: InputEvent) -> void:
	if phase == "leer" and e is InputEventMouse:
		var at: Vector2 = e.position - _origin()
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			_down = e.pressed and LINE.grow(14).has_point(at)
			if _down:
				_strokes.append(PackedVector2Array([at]))
				sounds.play("cortar", 1.9)
		elif e is InputEventMouseMotion and _down:
			at = at.clamp(LINE.position - Vector2(14, 14), LINE.end + Vector2(14, 14))
			var last := _strokes[-1]
			var step := last[-1].distance_to(at)
			if step > 1.5:
				last.append(at)
				_strokes[-1] = last
				_long += step
	accept_event()


func _process(dt: float) -> void:
	if not visible:
		return
	_enter += dt
	_ok.disabled = _long < ENOUGH
	_again.visible = not _strokes.is_empty()
	if phase == "sello":
		var before := _stamp
		_stamp += dt
		if before < 0.35 and _stamp >= 0.35:
			sounds.play("patada", 0.8)
		if _stamp > 1.7:
			phase = "fin"
			hide()
			signed.emit()
	_sheet.queue_redraw()


func _write(at: Vector2, text: String, font: int, tone := Color("2b2620"), how := HORIZONTAL_ALIGNMENT_LEFT, w := 0.0) -> void:
	_sheet.draw_string(get_theme_default_font(), at, text, how, w if w > 0.0 else 440.0 if how == HORIZONTAL_ALIGNMENT_CENTER else -1.0, font, tone)


func _paint() -> void:
	var o := _origin()
	var shake := 5.0 * maxf(0.0, 0.5 - _stamp) * sin(_stamp * 90.0) if _stamp > 0.35 else 0.0
	o.x += shake
	_sheet.draw_rect(Rect2(o + Vector2(10, 14), PAPER), Color(0, 0, 0, 0.35))
	_sheet.draw_rect(Rect2(o, PAPER), Color("f3ead3"))
	for i in 24:  # papel algo manchado
		_sheet.draw_circle(o + Vector2(fmod(i * 137.0, PAPER.x - 40) + 20, fmod(i * 211.0, PAPER.y - 40) + 20), 9 + i % 7, Color(0.75, 0.62, 0.38, 0.05))
	_sheet.draw_rect(Rect2(o + Vector2(18, 18), PAPER - Vector2(36, 36)), Color("8c3b2e"), false, 2)
	_write(o + Vector2(60, 76), "CONTRATO DE COMPRAVENTA", 26, Color("8c3b2e"), HORIZONTAL_ALIGNMENT_CENTER)
	_write(o + Vector2(60, 104), "Notaría del pueblo, escritura n.º 74", 14, Color("7d7462"), HORIZONTAL_ALIGNMENT_CENTER)
	var y := 148.0
	for l: String in ["Se vende el local de la acera de enfrente, junto a La", "Regadera, con todo lo que tiene dentro:", "", "   •  Tienda con escaparate y mostrador", "   •  Obrador con una máquina", "   •  Campo con ocho limoneros", "",
			"Precio: %s, al contado." % Sim.euros(Store.COST), "", "El comprador se compromete a hacer buena limonada.", "El sótano del trastero no figura en esta escritura.", "El notario prefiere no preguntar."]:
		_write(o + Vector2(60, y), l, 17)
		y += 25
	_sheet.draw_line(o + Vector2(LINE.position.x, LINE.end.y - 16), o + Vector2(LINE.end.x, LINE.end.y - 16), Color("2b2620"), 1.5)
	_write(o + Vector2(60, LINE.end.y + 6), "Firma del comprador", 14, Color("7d7462"))
	if _strokes.is_empty() and phase == "leer":
		_write(o + Vector2(60, LINE.get_center().y + 4), "Firma aquí: mantén el clic y dibuja", 19, Color(0.55, 0.23, 0.18, 0.45 + 0.3 * sin(_enter * 4.0)), HORIZONTAL_ALIGNMENT_CENTER)
	for s in _strokes:
		if s.size() > 1:
			var moved := PackedVector2Array()
			for v in s:
				moved.append(v + o)
			_sheet.draw_polyline(moved, Color("1d3a7a"), 3.2, true)
	if _stamp > 0.2:
		var k := clampf((_stamp - 0.2) / 0.15, 0.0, 1.0)
		var big := lerpf(2.6, 1.0, k)
		_sheet.draw_set_transform(o + Vector2(440, 445), -0.28, Vector2.ONE * big)
		var red := Color(0.72, 0.12, 0.10, 0.85 * k)
		_sheet.draw_arc(Vector2.ZERO, 70, 0, TAU, 48, red, 6, true)
		_sheet.draw_arc(Vector2.ZERO, 58, 0, TAU, 48, red, 2, true)
		_sheet.draw_string(get_theme_default_font(), Vector2(-80, 9), "VENDIDO", HORIZONTAL_ALIGNMENT_CENTER, 160, 23, red)
		_sheet.draw_set_transform(Vector2.ZERO)
