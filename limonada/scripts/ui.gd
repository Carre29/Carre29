class_name GameUI
extends CanvasLayer
## Marcadores, portátil y menú de pausa. Solo lee de Sim; los cambios los
## pide con la señal request.

signal request(action: String, arg: Variant)
signal closed
signal new_game
signal quit_game
signal settings_changed

const INK := Color("23272e")
const PAPER := Color("f4f5f6")
const LEMON := Color("f2c230")
const GLASS := Color(0.09, 0.10, 0.12, 0.78)

var sensitivity := 0.5
var high_quality := true
var _quality: Button
var sim: Sim
var sounds: Sounds
var _hud: Control
var _money: Label
var _stock: Label
var _rep: Label
var _goal: Label
var _prompt: Label
var _bar: ProgressBar
var _toasts: VBoxContainer
var _laptop: Control
var _laptop_money: Label
var _price: Label
var _rows := {}
var _pause: Control
var _confirm: Button


func _ready() -> void:
	var theme := Theme.new()
	theme.default_font_size = 20
	theme.set_color("font_color", "Label", INK)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var c := {"normal": LEMON, "hover": LEMON.lightened(0.35), "pressed": LEMON.darkened(0.15),
			"disabled": Color("ddd5c0"), "focus": Color(0, 0, 0, 0)}[state] as Color
		theme.set_stylebox(state, "Button", _style(c, 10, 14, 8))
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		theme.set_color(state, "Button", INK)
	theme.set_color("font_disabled_color", "Button", Color("7d7364"))
	theme.set_stylebox("panel", "PanelContainer", _style(PAPER, 16, 18, 14))
	_hud = _full(theme)
	_build_hud()
	_ignore_mouse(_hud)
	_laptop = _full(theme)
	_build_laptop()
	_pause = _full(theme)
	_build_pause()
	_laptop.hide()
	_pause.hide()


func _style(color: Color, radius: int, mx: int, my: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.content_margin_left = mx
	s.content_margin_right = mx
	s.content_margin_top = my
	s.content_margin_bottom = my
	return s


func _full(theme: Theme) -> Control:
	var c := Control.new()
	c.theme = theme
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	return c


# Los marcadores son solo para mirar: nunca deben recibir el ratón.
func _ignore_mouse(n: Node) -> void:
	if n is Control:
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in n.get_children():
		_ignore_mouse(c)


func _label(parent: Node, text := "", size := 20) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	parent.add_child(l)
	return l


func _button(parent: Node, text: String, do: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(do)
	parent.add_child(b)
	return b


# ----------------------------------------------------------------- Marcador ---

func _build_hud() -> void:
	var left := PanelContainer.new()
	left.position = Vector2(20, 20)
	_hud.add_child(left)
	var v := VBoxContainer.new()
	left.add_child(v)
	left.add_theme_stylebox_override("panel", _style(GLASS, 10, 18, 12))
	_money = _label(v, "", 32)
	_money.add_theme_color_override("font_color", Color("8fe388"))
	_stock = _label(v, "", 17)
	_rep = _label(v, "", 17)
	for l: Label in [_stock, _rep]:
		l.add_theme_color_override("font_color", Color("e8eaed"))

	var top := PanelContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 20)
	top.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hud.add_child(top)
	top.add_theme_stylebox_override("panel", _style(GLASS, 10, 18, 9))
	_goal = _label(top, "", 19)
	_goal.add_theme_color_override("font_color", Color.WHITE)

	var dot := Panel.new()
	dot.add_theme_stylebox_override("panel", _style(Color(1, 1, 1, 0.85), 4, 0, 0))
	dot.set_anchors_preset(Control.PRESET_CENTER)
	dot.offset_left = -4; dot.offset_top = -4; dot.offset_right = 4; dot.offset_bottom = 4
	_hud.add_child(dot)

	_prompt = _label(_hud, "", 24)
	_prompt.set_anchors_preset(Control.PRESET_CENTER)
	_prompt.offset_left = -400; _prompt.offset_right = 400
	_prompt.offset_top = 40; _prompt.offset_bottom = 76
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.add_theme_color_override("font_color", Color.WHITE)
	_prompt.add_theme_color_override("font_outline_color", INK)
	_prompt.add_theme_constant_override("outline_size", 8)

	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.max_value = 1.0
	_bar.step = 0.0
	_bar.add_theme_stylebox_override("background", _style(Color(0, 0, 0, 0.4), 6, 0, 0))
	_bar.add_theme_stylebox_override("fill", _style(LEMON, 6, 0, 0))
	_bar.set_anchors_preset(Control.PRESET_CENTER)
	_bar.offset_left = -110; _bar.offset_right = 110
	_bar.offset_top = 84; _bar.offset_bottom = 98
	_hud.add_child(_bar)

	_toasts = VBoxContainer.new()
	_toasts.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 20)
	_toasts.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hud.add_child(_toasts)

	var keys := _label(_hud, "WASD moverse · E usar · Mayús correr · Esc pausa", 16)
	keys.add_theme_color_override("font_color", Color.WHITE)
	keys.add_theme_color_override("font_outline_color", INK)
	keys.add_theme_constant_override("outline_size", 6)
	keys.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 20)
	keys.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	keys.grow_vertical = Control.GROW_DIRECTION_BEGIN


func refresh() -> void:
	_money.text = Sim.euros(sim.money)
	_stock.text = "Limones: %d\nVasos: %d\nLimonadas: %d\nInsecticida: %d\nLimoneros sin plantar: %d" % [
		sim.lemons, sim.cups, sim.glasses, sim.spray, sim.saplings]
	_rep.text = "Fama: %.1f / 5" % sim.rep
	_stock.visible = sim.started
	_rep.visible = sim.started
	_goal.text = sim.goal()
	if _laptop.visible:
		_refresh_laptop()


func prompt(text: String, progress := 0.0) -> void:
	_prompt.text = text
	_bar.visible = progress > 0.0
	_bar.value = progress


func toast(text: String, color := PAPER) -> void:
	if _toasts.get_child_count() >= 5:
		_toasts.get_child(0).free()
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _style(color, 10, 14, 6))
	_label(p, text, 18)
	_toasts.add_child(p)
	_ignore_mouse(p)
	var t := p.create_tween()
	t.tween_interval(2.8)
	t.tween_property(p, "modulate:a", 0.0, 0.4)
	t.tween_callback(p.queue_free)


# ---------------------------------------------------------------- Portátil ---

func _build_laptop() -> void:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_laptop.add_child(center)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", _style(Color("17191d"), 14, 14, 14))
	center.add_child(frame)
	var screen := PanelContainer.new()
	frame.add_child(screen)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	screen.add_child(v)

	var head := HBoxContainer.new()
	v.add_child(head)
	_label(head, "Suministros Pérez", 28).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_laptop_money = _label(head, "", 28)
	_button(head, "Cerrar", func() -> void: closed.emit())

	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 10)
	v.add_child(bar)
	_label(bar, "Precio de tu limonada")
	_button(bar, " − ", func() -> void: request.emit("price", sim.price - 10))
	_price = _label(bar, "", 24)
	_price.custom_minimum_size.x = 84
	_price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_button(bar, " + ", func() -> void: request.emit("price", sim.price + 10))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(gap)
	_button(bar, "Vender 5 limones sueltos (1,00 €)", func() -> void: request.emit("sell_lemons", null))

	var dream := _label(v, "Tu sueño: una casa en la playa por 250.000 €", 16)
	dream.add_theme_color_override("font_color", Color("5d6672"))

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	v.add_child(grid)
	for item: String in Sim.SHOP:
		var info: Dictionary = Sim.SHOP[item]
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _style(Color.WHITE, 12, 14, 10))
		card.custom_minimum_size = Vector2(530, 74)
		grid.add_child(card)
		var h := HBoxContainer.new()
		card.add_child(h)
		var t := VBoxContainer.new()
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.add_theme_constant_override("separation", 0)
		h.add_child(t)
		var title := _label(t, info.name, 20)
		_label(t, info.desc, 15).add_theme_color_override("font_color", Color("5d6672"))
		var b := _button(h, "", func() -> void: request.emit("buy", item))
		b.custom_minimum_size.x = 112
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_rows[item] = {"button": b, "title": title}


func _refresh_laptop() -> void:
	_laptop_money.text = Sim.euros(sim.money) + "  "
	_price.text = Sim.euros(sim.price)
	for item: String in _rows:
		var c := sim.cost(item)
		var b: Button = _rows[item].button
		b.text = "Comprado" if c < 0 else Sim.euros(c)
		b.disabled = c < 0 or sim.money < c
		var info: Dictionary = Sim.SHOP[item]
		if info.cost.size() > 1:
			_rows[item].title.text = "%s (%d/%d)" % [info.name, sim.up[item], info.cost.size()]


# ------------------------------------------------------------------- Pausa ---

func _build_pause() -> void:
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.45)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause.add_child(center)
	var p := PanelContainer.new()
	p.custom_minimum_size.x = 380
	center.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	_label(v, "Pausa", 34)
	_button(v, "Seguir jugando", func() -> void: closed.emit())
	_label(v, "Sensibilidad del ratón", 18)
	_slider(v, sensitivity, func(x: float) -> void: sensitivity = x; settings_changed.emit())
	_label(v, "Volumen", 18)
	_slider(v, sounds.volume, func(x: float) -> void: sounds.volume = x; settings_changed.emit())
	_quality = _button(v, "", func() -> void: high_quality = not high_quality; settings_changed.emit())
	_confirm = _button(v, "Partida nueva", _ask_new)
	_button(v, "Guardar y salir", func() -> void: quit_game.emit())


func _slider(parent: Node, value: float, do: Callable) -> void:
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = value
	s.value_changed.connect(do)
	parent.add_child(s)


func _ask_new() -> void:
	if _confirm.text == "Partida nueva":
		_confirm.text = "¿Borrar la actual? Pulsa otra vez"
	else:
		new_game.emit()


func show_quality() -> void:
	_quality.text = "Calidad gráfica: %s" % ("alta" if high_quality else "baja")


func open_laptop() -> void:
	_laptop.show()
	_hud.hide()
	_refresh_laptop()


func open_pause() -> void:
	show_quality()
	_confirm.text = "Partida nueva"
	_pause.show()


func close_all() -> void:
	_laptop.hide()
	_pause.hide()
	_hud.show()


func busy() -> bool:
	return _laptop.visible or _pause.visible


func paused() -> bool:
	return _pause.visible
