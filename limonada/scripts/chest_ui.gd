class_name ChestUI
extends Control
## Baúl del huerto: lo que hay dentro, el hacha y el plano para montar, plantar o quitar parcelas.

signal request(action: String, arg: Variant)
signal closed

const WOOD := Color("4a3222")
const INK := Color("2b2620")
const PAPER := Color("f3ead3")
const MODES := [["dig", "Montar parcela"], ["plant", "Plantar limonero"], ["undig", "Quitar parcela"]]

var sim: Sim
var mode := "dig"
var _body: VBoxContainer
var _shown := ""
var cells := {}


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var dark := ColorRect.new()
	dark.color = Color(0, 0, 0, 0.45)
	dark.set_anchors_preset(PRESET_FULL_RECT)
	add_child(dark)
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", _style(WOOD, 14, 18))
	box.set_anchors_and_offsets_preset(PRESET_CENTER, PRESET_MODE_MINSIZE)
	box.grow_horizontal = GROW_DIRECTION_BOTH
	box.grow_vertical = GROW_DIRECTION_BOTH
	add_child(box)
	_body = VBoxContainer.new()
	_body.custom_minimum_size = Vector2(820, 0)
	_body.add_theme_constant_override("separation", 12)
	box.add_child(_body)
	hide()


func _style(c: Color, r: int, m: int, line := Color.TRANSPARENT) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(r)
	s.set_content_margin_all(m)
	s.border_color = line
	s.set_border_width_all(3 if line.a > 0.0 else 0)
	return s


func _label(parent: Node, text: String, font := 18, color := PAPER) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l


func _button(parent: Node, text: String, do: Callable, back := Color("f2c230")) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = FOCUS_NONE
	b.add_theme_font_size_override("font_size", 18)
	for s: Array in [["normal", back], ["hover", back.lightened(0.14)], ["pressed", back.darkened(0.12)], ["disabled", Color("7a6a58")]]:
		b.add_theme_stylebox_override(s[0], _style(s[1], 8, 9))
	for s in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(s, INK)
	b.pressed.connect(do)
	parent.add_child(b)
	return b


func open() -> void:
	mode = "dig" if sim.up.kit > 0 else "plant"
	_shown = ""
	show()


func _process(_dt: float) -> void:
	if not visible:
		return
	var now := str([mode, sim.up.kit, sim.saplings, sim.spray, sim.money, sim.hands.tool, sim.shop.owned, sim.plots.map(func(p: Dictionary) -> Array: return [p.owned, p.planted, p.growth >= 1.0])])
	if now == _shown:
		return
	_shown = now
	for c in _body.get_children():
		_body.remove_child(c)  # ya mismo, para que la ventana no crezca
		c.queue_free()
	_fill()


func _draw_item(parent: Node, file: String, text: String, n: int) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _style(PAPER, 10, 10))
	p.size_flags_horizontal = SIZE_EXPAND_FILL
	parent.add_child(p)
	var h := HBoxContainer.new()
	p.add_child(h)
	var t := TextureRect.new()
	t.texture = load("res://assets/ui/%s.png" % file)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(58, 58)
	t.modulate.a = 1.0 if n > 0 else 0.35
	h.add_child(t)
	_label(h, "%s: %d" % [text, n], 18, INK)


func _fill() -> void:
	if sim == null:
		return
	var head := HBoxContainer.new()
	_body.add_child(head)
	_label(head, "Baúl del huerto", 28).size_flags_horizontal = SIZE_EXPAND_FILL
	_button(head, "X", func() -> void: closed.emit(), Color("d9534f"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_body.add_child(row)
	_draw_item(row, "sapling", "Limoneros", sim.saplings)
	_draw_item(row, "spray", "Insecticida", sim.spray)
	_draw_item(row, "plot", "Parcelas", sim.up.kit)
	var half := HBoxContainer.new()
	half.add_theme_constant_override("separation", 18)
	_body.add_child(half)
	# Plano: la calle queda abajo, igual que se ve desde la casa.
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	half.add_child(grid)
	cells.clear()
	var order := range(sim.plots.size())
	order.sort_custom(func(a: int, b: int) -> bool: return Sim.PLOTS[a].z < Sim.PLOTS[b].z or (Sim.PLOTS[a].z == Sim.PLOTS[b].z and Sim.PLOTS[a].x < Sim.PLOTS[b].x))
	for i: int in order:
		if i >= Sim.FIRST and not sim.flat:
			continue
		var p: Dictionary = sim.plots[i]
		var can := _can(i)
		var b := _button(grid, "Limonero" if p.planted else "Vacía" if p.owned else "", func() -> void: request.emit(mode, i), Color("7fae5a") if p.planted else Color("a07a4c") if p.owned else Color("c9d8a4"))
		b.custom_minimum_size = Vector2(96, 62)
		b.add_theme_font_size_override("font_size", 14)
		if can:
			b.add_theme_stylebox_override("normal", _style(Color("7fae5a") if p.planted else Color("a07a4c") if p.owned else Color("c9d8a4"), 8, 9, Color("f2c230")))
		else:
			b.disabled = true
			b.add_theme_stylebox_override("disabled", _style(Color("6d9150") if p.planted else Color("85663f") if p.owned else Color("9aa781"), 8, 9))
			b.add_theme_color_override("font_disabled_color", Color(0.1, 0.08, 0.05, 0.8))
		cells[i] = b
	var side := VBoxContainer.new()
	side.add_theme_constant_override("separation", 9)
	side.size_flags_horizontal = SIZE_EXPAND_FILL
	half.add_child(side)
	if not sim.shop.owned:
		_label(side, "Elige qué hacer y toca el plano", 17)
		for m: Array in MODES:
			_button(side, ("▸ " if mode == m[0] else "") + m[1], func() -> void: mode = m[0], Color("f2c230") if mode == m[0] else Color("d8cfba"))
	else:
		_label(side, "Ya vendes enfrente. Corta los limoneros\ncon el hacha o déjalos: sus limones\nvan a la tienda.", 17)
		_button(side, "Que lo quiten todo mis jardineros", func() -> void: request.emit("clear_orchard", null), Color("d8cfba")).disabled = sim.orchard() == 0
	_button(side, "Guardar el hacha" if sim.hands.tool == "hacha" else "Coger el hacha", func() -> void:
		request.emit("tool", "" if sim.hands.tool == "hacha" else "hacha")
		closed.emit())
	_label(side, "Con el hacha en la mano, ve a un\nlimonero y córtalo.", 15, Color("d9ccb4"))


func _can(i: int) -> bool:
	return not sim.shop.owned and sim._plot_allows(mode, i)
