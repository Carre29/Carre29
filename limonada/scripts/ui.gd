class_name GameUI
extends CanvasLayer
## Marcadores, portátil y menú de pausa. Solo lee de Sim; los cambios los
## pide con la señal request.

signal request(action: String, arg: Variant)
signal closed
signal new_game
signal quit_game
signal trial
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
var _dirty: Label
var _orders: Label
var _orders_box: PanelContainer
var terminal := TerminalUI.new()
var inside := false
var trial_mode := false
var _fade: ColorRect
var _note: Control
var _goal: Label
var _prompt: Label
var _bar: ProgressBar
var _toasts: VBoxContainer
var _laptop: Control
var _laptop_money: Label
var _price: Label
var _rows := {}
var _cart := {}
var _shop_page: HBoxContainer
var _home_page: MarginContainer
var _cart_list: VBoxContainer
var _cart_total: Label
var _pay: Button
var _family: Array[Button] = []
var _tabs := {}
var _sell: Button
var _dream: ProgressBar
var _dream_text: Label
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
	terminal.sim = sim
	terminal.request.connect(func(a: String, arg: Variant) -> void: request.emit(a, arg))
	terminal.closed.connect(func() -> void: closed.emit())
	add_child(terminal)
	terminal.hide()
	_note = _full(theme)
	_build_note()
	_note.hide()
	_pause = _full(theme)
	_build_pause()
	_laptop.hide()
	_pause.hide()
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)


func fade() -> void:
	_fade.color.a = 1.0
	create_tween().tween_property(_fade, "color:a", 0.0, 0.7)


func _build_note() -> void:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_note.add_child(center)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _style(Color("f3e6bf"), 4, 40, 32))
	center.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 22)
	p.add_child(v)
	var l := _label(v, "Si lees esto, has encontrado mi sótano.\n\nEn estas macetas crecen plantas que no salen en ningún libro.\nTe dejo dos semillas y mi viejo ordenador.\nCruza las plantas entre sí: hay diez en total.\n\nTu padre no sabe nada. Que siga así.\n\nEl abuelo", 23)
	l.add_theme_color_override("font_color", Color("4a3520"))
	_button(v, "Guardar la nota", func() -> void: closed.emit())


func open_note() -> void:
	_note.show()


func open_terminal(tab: String) -> void:
	_hud.hide()
	terminal.open(tab)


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
	_dirty = _label(v, "", 20)
	_dirty.add_theme_color_override("font_color", Color("c9a2ff"))
	_stock = _label(v, "", 17)
	_rep = _label(v, "", 17)
	for l: Label in [_stock, _rep]:
		l.add_theme_color_override("font_color", Color("e8eaed"))

	_orders_box = PanelContainer.new()
	_orders_box.add_theme_stylebox_override("panel", _style(Color(0.13, 0.08, 0.20, 0.8), 10, 16, 10))
	_orders_box.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 20)
	_orders_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_hud.add_child(_orders_box)
	_orders = _label(_orders_box, "", 17)
	_orders.add_theme_color_override("font_color", Color("e6d6ff"))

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
	if inside:
		_stock.text = _cellar_stock()
	else:
		_stock.text = "Limones: %d\nVasos: %d\nLimonadas: %d\nInsecticida: %d\nLimoneros sin plantar: %d" % [
			sim.lemons, sim.cups, sim.glasses, sim.spray, sim.saplings]
	_dirty.visible = sim.hatch_open
	_dirty.text = "Sucio: %s" % Sim.euros(sim.cellar.cash)
	_draw_orders()
	if terminal.visible:
		terminal.refresh()
	_rep.text = "Fama: %.1f / 5" % sim.rep
	_stock.visible = sim.started
	_rep.visible = sim.started and not inside
	_goal.text = sim.goal()
	if _laptop.visible:
		_refresh_laptop()


func _cellar_stock() -> String:
	var c := sim.cellar
	var out := "Bolsitas vacías: %d" % c.bags_empty
	for part: Array in [["Semillas", c.seeds], ["Hojas", c.leaves], ["Bolsas listas", c.bags]]:
		if not part[1].is_empty():
			out += "\n\n%s" % part[0]
			for k: String in part[1]:
				out += "\n  %s: %d" % [Cellar.PLANTS[k].name, part[1][k]]
	return out


func _draw_orders() -> void:
	var lines: Array[String] = []
	var fresh := 0
	for o in sim.cellar.orders:
		if o.accepted:
			lines.append("%s   %d × %s\n%s" % [TerminalUI.clock(o.t), o.qty, Cellar.PLANTS[o.plant].name, Cellar.PLACES[o.place].name])
		else:
			fresh += 1
	if fresh > 0:
		lines.append("Mensajes nuevos: %d" % fresh)
	if not sim.cellar.cop.is_empty():
		lines.append("Policía en la calle")
	_orders_box.visible = not lines.is_empty()
	_orders.text = "\n".join(lines)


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

const HOME := "Mi negocio"
const ALL := "Todo"
const SHOP_GREEN := Color("3f8a5b")


# Una web sencilla: secciones arriba, productos a la izquierda y carrito a la derecha.
func _build_laptop() -> void:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_laptop.add_child(center)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", _style(Color("17191d"), 12, 8, 8))
	center.add_child(frame)
	var page := PanelContainer.new()
	page.custom_minimum_size = Vector2(1120, 610)
	page.add_theme_stylebox_override("panel", _style(Color.WHITE, 6, 0, 0))
	frame.add_child(page)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	page.add_child(v)

	var head := _strip(v, SHOP_GREEN, 22, 10)
	var logo := _label(head, "Don Regadera", 28)
	logo.add_theme_color_override("font_color", Color.WHITE)
	logo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_laptop_money = _label(head, "", 26)
	_laptop_money.add_theme_color_override("font_color", Color.WHITE)
	_paint(_button(head, "X", func() -> void: closed.emit()), Color("d9534f"), Color.WHITE)
	var nav := _strip(v, SHOP_GREEN.darkened(0.25), 16, 7)
	nav.add_theme_constant_override("separation", 6)

	_shop_page = HBoxContainer.new()
	_shop_page.add_theme_constant_override("separation", 0)
	_shop_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_shop_page)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shop_page.add_child(scroll)
	var pad := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 16)
	scroll.add_child(pad)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	pad.add_child(grid)
	_add_tab(nav, ALL)
	for item: String in Sim.SHOP:
		if not _tabs.has(Sim.SHOP[item].tab):
			_add_tab(nav, Sim.SHOP[item].tab)
		_card(grid, item)
	_add_tab(nav, HOME)
	_build_cart(_shop_page)

	_home_page = MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		_home_page.add_theme_constant_override("margin_" + side, 34)
	_home_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_home_page)
	var home := VBoxContainer.new()
	_home_page.add_child(home)
	_build_home(home)
	show_tab(ALL)


func _build_cart(parent: Node) -> void:
	var side := PanelContainer.new()
	side.add_theme_stylebox_override("panel", _style(Color("e9ebe6"), 0, 18, 14))
	side.custom_minimum_size.x = 300
	parent.add_child(side)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	side.add_child(v)
	_label(v, "Carrito", 22)
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", _style(Color.WHITE, 8, 10, 10))
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(box)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_cart_list = VBoxContainer.new()
	_cart_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_cart_list)
	_cart_total = _label(v, "", 24)
	_cart_total.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pay = _button(v, "Comprar", _checkout)
	_pay.add_theme_font_size_override("font_size", 24)


func _add_to_cart(item: String, n: int) -> void:
	var count: int = _cart.get(item, 0) + n
	var trial := _cart.duplicate()
	if count > 0:
		trial[item] = count
	else:
		trial.erase(item)
	if sim.cart_total(trial) >= 0:
		_cart = trial
	_draw_cart()


func _checkout() -> void:
	if sim.cart_total(_cart) > sim.money or _cart.is_empty():
		return
	request.emit("checkout", _cart.duplicate())
	_cart.clear()
	_draw_cart()


func _draw_cart() -> void:
	for c in _cart_list.get_children():
		_cart_list.remove_child(c)
		c.queue_free()
	for item: String in _cart:
		var h := HBoxContainer.new()
		_cart_list.add_child(h)
		var l := _label(h, "%d × %s" % [_cart[item], Sim.SHOP[item].name], 17)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var b := _button(h, "−", _add_to_cart.bind(item, -1))
		b.add_theme_font_size_override("font_size", 16)
		_paint(b, Color("e3e6e0"), INK)


func _strip(parent: Node, color: Color, mx: int, my: int) -> HBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _style(color, 0, mx, my))
	parent.add_child(p)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	p.add_child(h)
	return h


func _paint(b: Button, back: Color, front: Color) -> void:
	for s in [["normal", back], ["hover", back.lightened(0.15)], ["pressed", back.darkened(0.15)]]:
		b.add_theme_stylebox_override(s[0], _style(s[1], 8, 16, 8))
	for s in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(s, front)


func _add_tab(nav: Node, tab: String) -> void:
	_tabs[tab] = _button(nav, tab, show_tab.bind(tab))


func show_tab(tab: String) -> void:
	_home_page.visible = tab == HOME
	_shop_page.visible = tab != HOME
	for item: String in _rows:
		_rows[item].card.visible = tab == ALL or Sim.SHOP[item].tab == tab
	for t: String in _tabs:
		_paint(_tabs[t], Color.WHITE if t == tab else SHOP_GREEN, INK if t == tab else Color.WHITE)


# Lo justo a la vista: foto, nombre y precio. La explicación sale al pasar el ratón.
func _card(parent: Node, item: String) -> void:
	var info: Dictionary = Sim.SHOP[item]
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _style(Color("f0f1ed"), 8, 10, 10))
	card.custom_minimum_size = Vector2(182, 0)
	card.tooltip_text = info.desc
	parent.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	card.add_child(v)
	var pic := TextureRect.new()
	pic.texture = load("res://assets/ui/%s.png" % item)
	pic.custom_minimum_size = Vector2(0, 118)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	v.add_child(pic)
	_label(v, info.name, 18)
	var cost := _label(v, "", 19)
	cost.add_theme_color_override("font_color", Color("2f8a4a"))
	var b := _button(v, "Añadir", _add_to_cart.bind(item, 1))
	b.add_theme_font_size_override("font_size", 17)
	for c in [v, pic]:
		c.mouse_filter = Control.MOUSE_FILTER_PASS
	_rows[item] = {"button": b, "cost": cost, "card": card}


func _build_home(p: VBoxContainer) -> void:
	p.add_theme_constant_override("separation", 28)
	var a := _home_row(p, "Precio de la limonada")
	_button(a, "  −  ", func() -> void: request.emit("price", sim.price - 10))
	_price = _label(a, "", 28)
	_price.custom_minimum_size.x = 110
	_price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_button(a, "  +  ", func() -> void: request.emit("price", sim.price + 10))
	var b := _home_row(p, "Vender 5 limones sueltos")
	_sell = _button(b, "Vender por 1,00 €", func() -> void: request.emit("sell_lemons", null))
	for i in Sim.FAMILY.size():
		var f := _home_row(p, Sim.FAMILY[i].name)
		_family.append(_button(f, "", func() -> void: request.emit("family", null)))
	var c := _home_row(p, "Ahorrar para tu primer piso")
	_dream_text = _label(c, "", 20)
	_dream = ProgressBar.new()
	_dream.max_value = Sim.DREAM
	_dream.show_percentage = false
	_dream.custom_minimum_size.y = 18
	_dream.add_theme_stylebox_override("background", _style(Color("e3e6ea"), 9, 0, 0))
	_dream.add_theme_stylebox_override("fill", _style(Color("3fa65a"), 9, 0, 0))
	p.add_child(_dream)


func _home_row(p: Node, text: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	p.add_child(h)
	_label(h, text, 23).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return h


func _refresh_laptop() -> void:
	_laptop_money.text = Sim.euros(sim.money)
	_price.text = Sim.euros(sim.price)
	_sell.disabled = sim.lemons < 5
	_dream.value = sim.money
	_dream_text.text = "%s de 60.000 €" % Sim.euros(sim.money)
	for i in _family.size():
		var paid := i < sim.family
		_family[i].text = "Hecho" if paid else "Pagar %s" % Sim.euros(Sim.FAMILY[i].cost)
		_family[i].disabled = i != sim.family or not sim.family_open() or sim.money < Sim.FAMILY[i].cost
	for item: String in _rows:
		var c := sim.cost(item)
		var trial := _cart.duplicate()
		trial[item] = _cart.get(item, 0) + 1
		_rows[item].cost.text = Sim.euros(c) if c >= 0 else "Comprado"
		_rows[item].button.disabled = sim.cart_total(trial) < 0
	var total := sim.cart_total(_cart)
	_cart_total.text = "Total: %s" % Sim.euros(maxi(0, total))
	_cart_total.add_theme_color_override("font_color", Color("c0392b") if total > sim.money else INK)
	_pay.disabled = _cart.is_empty() or total < 0 or total > sim.money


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
	_button(v, "Volver a mi partida" if trial_mode else "Probar el sótano (partida aparte)", func() -> void: trial.emit())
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
	terminal.hide()
	_note.hide()
	_hud.show()


func busy() -> bool:
	return _laptop.visible or _pause.visible or terminal.visible or _note.visible


func paused() -> bool:
	return _pause.visible
