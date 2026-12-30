class_name GameUI
extends CanvasLayer
## Pantallas: marcador mínimo, inventario, tienda, papá, resumen del día y ajustes.
## Solo lee de Sim; los cambios los pide con la señal request.

signal request(action: String, arg: Variant)
signal closed
signal new_game
signal quit_game
signal trial
signal settings_changed

const INK := Color("23272e")
const GREY := Color("5d6672")
const PAPER := Color("f4f5f6")
const LEMON := Color("f2c230")
const GLASS := Color(0.09, 0.10, 0.12, 0.72)
const ALL := "Todo"
const STAFF_TAB := "Personal"
const HOME := "Mi negocio"
const SHOP_COLORS := {"net": Color("3f8a5b"), "jardin": Color("2f7d4f"), "hogar": Color("b9483b")}

var sensitivity := 0.5
var high_quality := true
var inside := false
var trial_mode := false
var sim: Sim
var sounds: Sounds
var terminal := TerminalUI.new()

var _hud: Control
var _money: Label
var _clock: Label
var _pop: Label
var _goal_box: PanelContainer
var _goal: Label
var _goal_t := 0.0
var _orders_box: PanelContainer
var _orders: Label
var _prompt_box: PanelContainer
var _prompt_key: Label
var _prompt_key_box: PanelContainer
var _prompt: Label
var _work_box: PanelContainer
var _work_text: Label
var _work_bar: ProgressBar
var _toasts: VBoxContainer
var _bag: PanelContainer
var _bag_body: VBoxContainer
var _bag_shown := ""

var _shop: Control
var _shop_body: PanelContainer
var _where := "net"
var _tab := ALL
var _selected := ""
var _cart := {}
var _shop_shown := ""
var _rows := {}
var _tabs := {}
var _pay: Button
var _cart_list: VBoxContainer

var _dad: Control
var _dad_line: Label
var _dad_list: VBoxContainer
var _note: Control
var _report: Control
var _report_body: VBoxContainer
var _pause: Control
var _pause_menu: VBoxContainer
var _settings: VBoxContainer
var _confirm: Button
var _quality: Button
var _keys := {}
var _waiting := ""
var _fade: ColorRect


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
	theme.set_stylebox("panel", "PanelContainer", _style(PAPER, 14, 18, 14))
	_hud = _full(theme)
	_build_hud()
	_shop = _full(theme)
	_shop_body = _window(_shop, _style(Color("17191d"), 12, 8, 8))
	_dad = _full(theme)
	_build_dad()
	_note = _full(theme)
	_build_note()
	_report = _full(theme)
	_report_body = VBoxContainer.new()
	_report_body.add_theme_constant_override("separation", 10)
	_window(_report, _style(PAPER, 16, 40, 28)).add_child(_report_body)
	terminal.sim = sim
	terminal.request.connect(func(a: String, arg: Variant) -> void: request.emit(a, arg))
	terminal.closed.connect(func() -> void: closed.emit())
	add_child(terminal)
	_pause = _full(theme)
	_build_pause()
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)
	for c: Control in [_shop, _dad, _note, _report, terminal, _pause]:
		c.hide()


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


func _window(parent: Control, style: StyleBoxFlat) -> PanelContainer:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(center)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", style)
	center.add_child(p)
	return p


# Los marcadores son solo para mirar: nunca deben recibir el ratón.
func _ignore_mouse(n: Node) -> void:
	if n is Control:
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in n.get_children():
		_ignore_mouse(c)


func _label(parent: Node, text := "", size := 20, color := INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	if color != INK:
		l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l


func _wrapped(parent: Node, text: String, size: int, color: Color, width: float) -> Label:
	var l := _label(parent, text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = width
	return l


func _button(parent: Node, text: String, do: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(do)
	parent.add_child(b)
	return b


func _paint(b: Button, back: Color, front: Color) -> void:
	for s in [["normal", back], ["hover", back.lightened(0.15)], ["pressed", back.darkened(0.15)]]:
		b.add_theme_stylebox_override(s[0], _style(s[1], 8, 14, 7))
	for s in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(s, front)


func _picture(parent: Node, file: String, size: Vector2) -> TextureRect:
	var pic := TextureRect.new()
	pic.texture = load("res://assets/ui/%s.png" % file)
	pic.custom_minimum_size = size
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	parent.add_child(pic)
	return pic


func _empty(n: Node) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()


func fade() -> void:
	_fade.color.a = 1.0
	create_tween().tween_property(_fade, "color:a", 0.0, 0.7)


# ----------------------------------------------------------------- Marcador ---
# En pantalla, solo la cartera y la hora. Lo demás aparece cuando hace falta.

func _build_hud() -> void:
	var wallet := PanelContainer.new()
	wallet.add_theme_stylebox_override("panel", _style(GLASS, 10, 14, 6))
	wallet.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 18)
	wallet.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_hud.add_child(wallet)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -4)
	wallet.add_child(v)
	_money = _label(v, "", 24, Color("8fe388"))
	_clock = _label(v, "", 14, Color("c9ced6"))
	for l: Label in [_money, _clock]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_pop = _label(_hud, "", 22, Color("8fe388"))
	_pop.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_pop.offset_left = -220
	_pop.offset_right = -24
	_pop.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_pop.add_theme_color_override("font_outline_color", INK)
	_pop.add_theme_constant_override("outline_size", 6)

	_orders_box = PanelContainer.new()
	_orders_box.add_theme_stylebox_override("panel", _style(Color(0.13, 0.08, 0.20, 0.72), 10, 12, 6))
	_orders_box.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 18)
	_orders_box.offset_top = 84
	_orders_box.offset_bottom = 84
	_orders_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_hud.add_child(_orders_box)
	_orders = _label(_orders_box, "", 15, Color("e6d6ff"))
	_orders.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	_goal_box = PanelContainer.new()
	_goal_box.add_theme_stylebox_override("panel", _style(GLASS, 10, 18, 8))
	_goal_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 18)
	_goal_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hud.add_child(_goal_box)
	_goal = _label(_goal_box, "", 19, Color.WHITE)

	var dot := Panel.new()
	dot.add_theme_stylebox_override("panel", _style(Color(1, 1, 1, 0.7), 3, 0, 0))
	dot.set_anchors_preset(Control.PRESET_CENTER)
	dot.offset_left = -3; dot.offset_top = -3; dot.offset_right = 3; dot.offset_bottom = 3
	_hud.add_child(dot)

	_prompt_box = PanelContainer.new()
	_prompt_box.add_theme_stylebox_override("panel", _style(GLASS, 9, 8, 5))
	_prompt_box.set_anchors_preset(Control.PRESET_CENTER)
	_prompt_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_prompt_box.offset_top = 46
	_hud.add_child(_prompt_box)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 9)
	_prompt_box.add_child(h)
	_prompt_key_box = PanelContainer.new()
	_prompt_key_box.add_theme_stylebox_override("panel", _style(Color.WHITE, 6, 9, 0))
	h.add_child(_prompt_key_box)
	_prompt_key = _label(_prompt_key_box, "", 19)
	_prompt = _label(h, "", 19, Color.WHITE)

	_work_box = PanelContainer.new()
	_work_box.add_theme_stylebox_override("panel", _style(GLASS, 9, 12, 7))
	_work_box.set_anchors_preset(Control.PRESET_CENTER)
	_work_box.offset_left = -105
	_work_box.offset_right = 105
	_work_box.offset_top = 46
	_hud.add_child(_work_box)
	var wv := VBoxContainer.new()
	wv.add_theme_constant_override("separation", 5)
	_work_box.add_child(wv)
	_work_text = _label(wv, "", 17, Color.WHITE)
	_work_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_work_bar = ProgressBar.new()
	_work_bar.max_value = 1.0
	_work_bar.step = 0.0
	_work_bar.show_percentage = false
	_work_bar.custom_minimum_size.y = 9
	_work_bar.add_theme_stylebox_override("background", _style(Color(1, 1, 1, 0.18), 4, 0, 0))
	_work_bar.add_theme_stylebox_override("fill", _style(LEMON, 4, 0, 0))
	wv.add_child(_work_bar)
	_work_box.hide()

	# Avisos por encima de todo: también se ven con la tienda o papá abiertos.
	var over := _full(_hud.theme)
	over.z_index = 50
	_toasts = VBoxContainer.new()
	_toasts.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 20)
	_toasts.grow_vertical = Control.GROW_DIRECTION_BEGIN
	over.add_child(_toasts)

	_bag = PanelContainer.new()
	_bag.add_theme_stylebox_override("panel", _style(Color(0.09, 0.10, 0.12, 0.90), 16, 24, 18))
	var middle := CenterContainer.new()
	middle.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud.add_child(middle)
	middle.add_child(_bag)
	_bag_body = VBoxContainer.new()
	_bag_body.add_theme_constant_override("separation", 12)
	_bag.add_child(_bag_body)
	_bag.hide()
	_ignore_mouse(_hud)


func refresh(dt := 0.0) -> void:
	_money.text = Sim.euros(sim.money)
	var h := sim.hour()
	_clock.text = "Día %d   %s" % [sim.day, "noche" if sim.is_night() else "%d:%02d" % [int(h), int(fmod(h, 1.0) * 6.0) * 10]]
	_clock.visible = sim.started
	var goal := sim.goal()
	if goal != _goal.text:
		_goal.text = goal
		_goal_t = 8.0
	_goal_t = maxf(0.0, _goal_t - dt)
	_goal_box.modulate.a = clampf(_goal_t, 0.0, 1.0)
	_goal_box.visible = _goal_t > 0.0 and not _bag.visible
	_draw_orders()
	if _bag.visible:
		_draw_bag()
	if terminal.visible:
		terminal.refresh()
	if _shop.visible:
		_draw_shop()


func money_pop(cents: int) -> void:
	_pop.text = "+ " + Sim.euros(cents)
	_pop.modulate.a = 1.0
	_pop.offset_top = 86
	_pop.offset_bottom = 116
	var t := _pop.create_tween()
	t.tween_property(_pop, "offset_top", 70.0, 0.9)
	t.parallel().tween_property(_pop, "modulate:a", 0.0, 0.9).set_delay(0.4)


func _draw_orders() -> void:
	var lines: Array[String] = []
	var fresh := 0
	for o in sim.cellar.orders:
		if o.accepted:
			var here: bool = o.pos == Cellar.PLACES[o.place].pos
			lines.append("%d × %s   %s\n%s: %s" % [o.qty, Cellar.PLANTS[o.plant].name, TerminalUI.clock(o.t), "Te espera" if here else "Vendrá", Cellar.PLACES[o.place].name.to_lower()])
		else:
			fresh += 1
	if fresh > 0:
		lines.append("Mensajes: %d" % fresh)
	_orders_box.visible = not lines.is_empty()
	_orders.text = "\n".join(lines)


## Barra de lo que se está haciendo.
func work(text: String, progress: float) -> void:
	_prompt_box.hide()
	_work_box.visible = not _bag.visible
	_work_text.text = text
	_work_bar.value = clampf(progress, 0.0, 1.0)


func prompt(text: String, key := "") -> void:
	_work_box.hide()
	_prompt_box.visible = text != "" and not _bag.visible
	_prompt.text = text
	_prompt_key_box.visible = key != ""
	if key != "":
		_prompt_key.text = Keys.label(key)
	_prompt_box.reset_size()
	_prompt_box.offset_left = -_prompt_box.size.x / 2
	_prompt_box.offset_right = _prompt_box.size.x / 2


func toast(text: String, color := PAPER, seconds := 3.0) -> void:
	if _toasts.get_child_count() >= 4:
		_toasts.get_child(0).free()
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _style(color, 10, 14, 6))
	_label(p, text, 17)
	_toasts.add_child(p)
	_ignore_mouse(p)
	var t := p.create_tween()
	t.tween_interval(seconds)
	t.tween_property(p, "modulate:a", 0.0, 0.4)
	t.tween_callback(p.queue_free)


# --------------------------------------------------------------- Inventario ---

func toggle_bag() -> void:
	_bag.visible = not _bag.visible
	_bag_shown = ""


func _draw_bag() -> void:
	var c := sim.cellar
	var now := str([sim.lemons, sim.hands, sim.cups, sim.glasses, sim.spray, sim.saplings, sim.rep, sim.goal(), sim.store, c.cash, c.seeds, c.leaves, c.bags, c.bags_empty, c.orders.size()])
	if now == _bag_shown:
		return
	_bag_shown = now
	_empty(_bag_body)
	_label(_bag_body, sim.goal(), 20, LEMON)
	var carrying := [["i_limon", "Limones", "%d/%d" % [sim.hands.lemons, sim.carry_max()]]]
	for k: String in sim.hands.bags:
		carrying.append(["p_" + k, Cellar.PLANTS[k].name, sim.hands.bags[k]])
	_items("Llevas encima", carrying)
	_items("En casa", [["i_limon", "Cajón", sim.lemons], ["cups", "Vasos", sim.cups], ["limonada", "Limonadas", sim.glasses], ["spray", "Insecticida", sim.spray], ["sapling", "Limoneros", sim.saplings]] + ([["limones", "Cajas de 100", sim.store]] if sim.shed_open else []))
	if sim.hatch_open:
		for part: Array in [["Semillas", c.seeds], ["Hojas", c.leaves], ["Bolsas en la estantería", c.bags]]:
			if not part[1].is_empty():
				_items(part[0], part[1].keys().map(func(k: String) -> Array: return ["p_" + k, Cellar.PLANTS[k].name, part[1][k]]))
		_label(_bag_body, "Dinero sucio: %s        Bolsitas vacías: %d" % [Sim.euros(c.cash), c.bags_empty], 17, Color("c9a2ff"))
	var stars := HBoxContainer.new()
	stars.add_theme_constant_override("separation", 12)
	_bag_body.add_child(stars)
	_label(stars, ("Fama  %.1f / 5" % sim.rep).replace(".", ","), 19, Color.WHITE)
	_label(stars, "Sube al servir y baja si se van enfadados. Con más fama viene más gente y paga más.", 15, Color("aab1bb"))
	_ignore_mouse(_bag)


func _items(title: String, list: Array) -> void:
	_label(_bag_body, title, 16, Color("aab1bb"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_bag_body.add_child(row)
	for it: Array in list:
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _style(Color(1, 1, 1, 0.08), 10, 10, 6))
		row.add_child(card)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		card.add_child(v)
		_picture(v, it[0], Vector2(104, 62))
		_label(v, str(it[2]), 21, Color.WHITE).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_label(v, it[1], 14, Color("aab1bb")).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


# ------------------------------------------------------------------ Tiendas ---
# La misma pantalla sirve para el portátil ("net") y las dos tiendas de la calle.

func open_shop(where: String) -> void:
	_where = where
	_tab = ALL
	_selected = ""
	_cart.clear()
	_shop_shown = ""
	_bag.hide()
	_hud.hide()
	_shop.show()
	_draw_shop()


func show_tab(tab: String) -> void:
	_tab = tab
	_selected = ""
	_draw_shop()


func _sold_here(item: String) -> bool:
	return _where == "net" or Sim.SHOP[item].shop == _where


# Se rehace solo cuando cambia algo, para no quitar un botón a mitad de un clic.
func _draw_shop() -> void:
	var now := str([_where, _tab, _selected, _cart, sim.money, sim.price, sim.lemons >= 5, sim.up, sim.staff, sim.boxes.size(), sim.parcels.size(), sim.hands.box, sim.store, sim.shipped, sim.flat])
	if now == _shop_shown or (_shop_shown != "" and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)):
		return
	_shop_shown = now
	_empty(_shop_body)
	_rows.clear()
	_tabs.clear()
	var color: Color = SHOP_COLORS[_where]
	var page := PanelContainer.new()
	page.custom_minimum_size = Vector2(1130, 620)
	page.add_theme_stylebox_override("panel", _style(Color.WHITE, 6, 0, 0))
	_shop_body.add_child(page)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	page.add_child(v)
	var head := _strip(v, color, 22, 10)
	_label(head, "Don Regadera" if _where == "net" else Sim.SHOPS[_where].name, 28, Color.WHITE).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label(head, Sim.euros(sim.money), 26, Color.WHITE)
	_paint(_button(head, "X", func() -> void: closed.emit()), Color("d9534f"), Color.WHITE)
	var nav := _strip(v, color.darkened(0.25), 16, 7)
	nav.add_theme_constant_override("separation", 6)
	var tabs: Array[String] = [ALL]
	for item: String in Sim.SHOP:
		if _sold_here(item) and not tabs.has(Sim.SHOP[item].tab):
			tabs.append(Sim.SHOP[item].tab)
	if _where == "net":
		tabs.append_array([STAFF_TAB, HOME])
	for t in tabs:
		_tabs[t] = _button(nav, t, show_tab.bind(t))
		_paint(_tabs[t], Color.WHITE if t == _tab else color, INK if t == _tab else Color.WHITE)
	if _tab == STAFF_TAB:
		_draw_staff(_padded(v))
	elif _tab == HOME:
		_draw_home(_padded(v))
	else:
		_draw_goods(v)


func _strip(parent: Node, color: Color, mx: int, my: int) -> HBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _style(color, 0, mx, my))
	parent.add_child(p)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	p.add_child(h)
	return h


func _padded(parent: Node) -> VBoxContainer:
	var m := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 32)
	m.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 22)
	m.add_child(v)
	return v


func _draw_goods(parent: Node) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(row)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(scroll)
	var pad := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 14)
	scroll.add_child(pad)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	pad.add_child(grid)
	for item: String in Sim.SHOP:
		if _sold_here(item) and (_tab == ALL or Sim.SHOP[item].tab == _tab):
			_card(grid, item)
	_side(row)


# Foto, nombre y precio. Al tocarlo, a la derecha sale para qué sirve.
func _card(parent: Node, item: String) -> void:
	var cost := sim.cost(item)
	var card := PanelContainer.new()
	var st := _style(Color("fff6d6") if item == _selected else Color("f0f1ed"), 8, 10, 9)
	if item == _selected:
		st.border_color = LEMON
		st.set_border_width_all(2)
	card.add_theme_stylebox_override("panel", st)
	card.custom_minimum_size = Vector2(186, 0)
	card.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_selected = item)
	parent.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 1)
	card.add_child(v)
	_picture(v, _icon_of(item), Vector2(0, 104))
	_label(v, sim.info(item).name, 18)
	_label(v, Sim.euros(cost) if cost >= 0 else "Ya lo tienes", 18, Color("2f8a4a"))
	for n in [v] + v.get_children():
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var b := _button(v, "Añadir", func() -> void:
		_selected = item
		_add_to_cart(item, 1))
	b.add_theme_font_size_override("font_size", 16)
	var trial_cart := _cart.duplicate()
	trial_cart[item] = _cart.get(item, 0) + 1
	b.disabled = sim.cart_total(trial_cart, _where) < 0
	_rows[item] = {"button": b, "card": card}


func _icon_of(item: String) -> String:
	var l := mini(sim.level(item), 9)
	match item:
		"basket": return "mochila" if l > 0 else "cesta"
		"fence": return ["fence", "camara", "alarma"][mini(l, 2)]
		"sign": return ["pizarra", "sign", "luces"][mini(l, 2)]
		"flavor": return "sirope%d" % (mini(l, 2) + 1)
	return item


func _side(parent: Node) -> void:
	var side := PanelContainer.new()
	side.add_theme_stylebox_override("panel", _style(Color("e9ebe6"), 0, 16, 12))
	side.custom_minimum_size.x = 306
	parent.add_child(side)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	side.add_child(v)
	var about := PanelContainer.new()
	about.add_theme_stylebox_override("panel", _style(Color("fff6d6"), 8, 12, 9))
	about.custom_minimum_size.y = 124
	v.add_child(about)
	var av := VBoxContainer.new()
	about.add_child(av)
	if _selected == "":
		_wrapped(av, "Toca un producto para ver qué hace.", 16, GREY, 240)
	else:
		_label(av, sim.info(_selected).name, 19)
		_wrapped(av, sim.info(_selected).desc, 16, GREY, 240)
	_label(v, "Carrito", 20)
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", _style(Color.WHITE, 8, 10, 8))
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(box)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_cart_list = VBoxContainer.new()
	_cart_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_cart_list)
	for item: String in _cart:
		var h := HBoxContainer.new()
		_cart_list.add_child(h)
		var l := _label(h, "%d × %s" % [_cart[item], sim.info(item).name], 16)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var b := _button(h, "−", _add_to_cart.bind(item, -1))
		b.add_theme_font_size_override("font_size", 15)
		_paint(b, Color("e3e6e0"), INK)
	var total := maxi(0, sim.cart_total(_cart, _where))
	if _where == "net" and not _cart.is_empty():
		_label(v, "Transporte: %s" % (Sim.euros(sim.fee()) if sim.fee() > 0 else "gratis (primer envío del día)"), 16, GREY).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		total += sim.fee()
	var sum := _label(v, "Total: %s" % Sim.euros(total), 23, Color("c0392b") if total > sim.money else INK)
	sum.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pay = _button(v, "Comprar", _checkout)
	_pay.add_theme_font_size_override("font_size", 23)
	_pay.disabled = _cart.is_empty() or total > sim.money


func _add_to_cart(item: String, n: int) -> void:
	var trial_cart := _cart.duplicate()
	trial_cart[item] = _cart.get(item, 0) + n
	if trial_cart[item] <= 0:
		trial_cart.erase(item)
	if sim.cart_total(trial_cart, _where) >= 0:
		_cart = trial_cart
	_draw_shop()


func _checkout() -> void:
	var before := sim.money
	request.emit("checkout", [_where, _cart.duplicate()])
	if sim.money != before:
		_cart.clear()
		if _where != "net":
			closed.emit()  # ya llevas la caja en las manos


func _draw_staff(p: Node) -> void:
	_label(p, "Trabajan de día. Cobran cada noche, cuando terminas el día.", 18, GREY)
	for k: String in Sim.STAFF:
		var d: Dictionary = Sim.STAFF[k]
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _style(Color("f0f1ed"), 10, 20, 14))
		p.add_child(card)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 20)
		card.add_child(h)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(v)
		_label(v, d.name, 24)
		_label(v, d.desc, 17, GREY)
		_label(v, "Sueldo: %s al día" % Sim.euros(d.wage), 17, GREY)
		var b: Button
		if sim.staff[k]:
			b = _button(h, "Despedir", func() -> void: request.emit("fire", k))
			_paint(b, Color("d8dbd4"), INK)
		else:
			b = _button(h, "Contratar por %s" % Sim.euros(d.hire), func() -> void: request.emit("hire", k))
			b.disabled = sim.money < d.hire
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _draw_home(p: Node) -> void:
	var a := _home_row(p, "Precio de la limonada")
	_button(a, "  −  ", func() -> void: request.emit("price", sim.price - 10))
	var price := _label(a, Sim.euros(sim.price), 28)
	price.custom_minimum_size.x = 110
	price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_button(a, "  +  ", func() -> void: request.emit("price", sim.price + 10))
	var d := sim.demand()
	_label(p, "A este precio se para: %s" % ("nadie" if d <= 0.0 else "muy poca gente" if d < 0.25 else "alguna gente" if d < 0.6 else "bastante gente" if d < 0.9 else "casi todo el mundo"), 17, Color("c0392b") if d < 0.25 else GREY)
	if sim.shed_open:
		var w := _home_row(p, "Vender una caja de %d limones (tienes %d)" % [Sim.BOX_LEMONS, sim.store])
		_button(w, "Vender por %s" % Sim.euros(Sim.BOX_SALE), func() -> void: request.emit("sell_box", null)).disabled = sim.store < 1
	var b := _home_row(p, "Vender 5 limones sueltos")
	_button(b, "Vender por 1,00 €", func() -> void: request.emit("sell_lemons", null)).disabled = sim.lemons < 5
	var f := _home_row(p, "Fama")
	_label(f, ("%.1f / 5" % sim.rep).replace(".", ","), 24)
	_wrapped(p, "Sube cada vez que sirves y baja si un cliente se va enfadado. Con fama 5 viene un 50 % más de gente y paga hasta un 25 % más.", 16, GREY, 900)
	var c := _home_row(p, "Tu primer piso" if sim.flat else "Ahorrar para tu primer piso")
	if sim.flat:
		_label(c, "¡Es tuyo!", 22, Color("2f8a4a"))
		return
	_label(c, "%s de %s" % [Sim.euros(mini(sim.money, Sim.DREAM)), Sim.euros(Sim.DREAM)], 20)
	if sim.money >= Sim.DREAM:
		_button(c, "¡Comprar!", func() -> void: request.emit("flat", null))
	var bar := ProgressBar.new()
	bar.max_value = Sim.DREAM
	bar.value = sim.money
	bar.show_percentage = false
	bar.custom_minimum_size.y = 18
	bar.add_theme_stylebox_override("background", _style(Color("e3e6ea"), 9, 0, 0))
	bar.add_theme_stylebox_override("fill", _style(Color("3fa65a"), 9, 0, 0))
	p.add_child(bar)


func _home_row(p: Node, text: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	p.add_child(h)
	_label(h, text, 23).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return h


# --------------------------------------------------- Papá y resumen del día ---

func _build_dad() -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _style(Color(0.09, 0.10, 0.12, 0.92), 14, 26, 18))
	p.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	p.offset_bottom = -36
	_dad.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	_dad_line = _wrapped(v, "", 22, Color.WHITE, 700)
	_dad_list = VBoxContainer.new()
	_dad_list.add_theme_constant_override("separation", 7)
	v.add_child(_dad_list)


func open_dad() -> void:
	_bag.hide()
	_hud.hide()
	_dad.show()
	refresh_dad()


func refresh_dad() -> void:
	if not _dad.visible:
		return
	_empty(_dad_list)
	var night := sim.is_night()
	var talk := sim.dad_talk()
	_dad_line.text = "La casa está en silencio. Tu cama te espera." if night else "Papá: «%s»" % talk.line
	if not night:
		for o: Dictionary in talk.options:
			_button(_dad_list, o.label, func() -> void: request.emit(o.action, null))
	if sim.stats.served > 0 and not sim.can_sleep():
		_label(_dad_list, "Puedes terminar el día a partir de las 18:00.", 16, Color("aab1bb"))
	elif sim.can_sleep():
		var text := "Terminar el día %d" % sim.day
		var b := _button(_dad_list, text, func() -> void: pass)
		b.pressed.connect(func() -> void:
			# De día, un clic sin querer costaría la jornada.
			if night or b.text != text:
				request.emit("sleep", null)
			else:
				b.text = "Aún es de día. ¿Seguro? Pulsa otra vez")
		_paint(b, Color("3b5b8c"), Color.WHITE)
	_paint(_button(_dad_list, "Volver", func() -> void: closed.emit()), Color("4a4f58"), Color.WHITE)


func open_report(d: Dictionary) -> void:
	close_all()
	_hud.hide()
	fade()
	_empty(_report_body)
	_label(_report_body, "Día %d" % d.day, 38).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_report_row("Limonadas vendidas", str(d.served))
	_report_row("Ventas", Sim.euros(d.sales + d.loose))
	if d.laundered > 0:
		_report_row("Blanqueado", Sim.euros(d.laundered))
	_report_row("Compras y gastos", Sim.euros(-d.spent))
	if d.wages > 0:
		_report_row("Sueldos", Sim.euros(-d.wages))
	if d.lost > 0:
		_report_row("Clientes que se fueron enfadados", str(d.lost))
	if d.stolen > 0:
		_report_row("Limones robados", str(d.stolen))
	if d.dirty > 0:
		_report_row("Dinero sucio ganado", Sim.euros(d.dirty))
	_report_body.add_child(HSeparator.new())
	_report_row("Resultado del día", Sim.euros(d.profit), Color("2f8a4a") if d.profit >= 0 else Color("c0392b"), 26)
	_report_row("Tienes", Sim.euros(d.money), INK, 22)
	for who: String in d.quit:
		_label(_report_body, "%s se ha ido: no podías pagarle." % who, 17, Color("c0392b"))
	_button(_report_body, "Empezar el día %d" % (d.day + 1), func() -> void: closed.emit())
	_report.show()


## Final de esta versión: te vas de casa.
func open_flat(day: int) -> void:
	close_all()
	_hud.hide()
	_empty(_report_body)
	_label(_report_body, "¡Tienes tu propio piso!", 34).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wrapped(_report_body, "Has tardado %d días y %d limonadas.\n\nMamá: «¿Y ahora quién me trae limones?»\nPapá: «...Oye. ¿No necesitarás a alguien para el puesto?»\n\nPuedes seguir jugando: el negocio es tuyo." % [day, sim.stats.served], 21, INK, 560)
	_button(_report_body, "Seguir jugando", func() -> void: closed.emit())
	_report.show()


func _report_row(name_: String, value: String, color := INK, size := 20) -> void:
	var h := HBoxContainer.new()
	h.custom_minimum_size.x = 460
	_report_body.add_child(h)
	_label(h, name_, size).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label(h, value, size, color)


func _build_note() -> void:
	var p := _window(_note, _style(Color("f3e6bf"), 4, 40, 32))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 22)
	p.add_child(v)
	_label(v, "Si lees esto, has encontrado mi sótano.\n\nEn estas macetas crecen plantas que no salen en ningún libro.\nTe dejo dos semillas y mi viejo ordenador.\nCruza las plantas entre sí: hay diez en total.\n\nTu padre no sabe nada. Que siga así.\n\nEl abuelo", 23, Color("4a3520"))
	_button(v, "Guardar la nota", func() -> void: closed.emit())


func open_note() -> void:
	_bag.hide()
	_note.show()


func open_terminal(tab: String) -> void:
	_bag.hide()
	_hud.hide()
	terminal.open(tab)


# --------------------------------------------------------- Pausa y ajustes ---

func _build_pause() -> void:
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.5)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause.add_child(shade)
	var p := _window(_pause, _style(PAPER, 16, 30, 22))
	var both := VBoxContainer.new()
	p.add_child(both)
	_pause_menu = VBoxContainer.new()
	_pause_menu.custom_minimum_size.x = 380
	_pause_menu.add_theme_constant_override("separation", 12)
	both.add_child(_pause_menu)
	_label(_pause_menu, "Pausa", 34)
	_button(_pause_menu, "Seguir jugando", func() -> void: closed.emit())
	_button(_pause_menu, "Ajustes", _show_settings.bind(true))
	_confirm = _button(_pause_menu, "Partida nueva", _ask_new)
	_button(_pause_menu, "Volver a mi partida" if trial_mode else "Probar el sótano (partida aparte)", func() -> void: trial.emit())
	_button(_pause_menu, "Guardar y salir", func() -> void: quit_game.emit())
	_settings = VBoxContainer.new()
	_settings.custom_minimum_size.x = 640
	_settings.add_theme_constant_override("separation", 9)
	both.add_child(_settings)
	_label(_settings, "Ajustes", 34)
	for s: Array in [["Música", sounds.music, func(x: float) -> void: sounds.music = x; settings_changed.emit()],
			["Efectos de sonido", sounds.volume, func(x: float) -> void: sounds.volume = x; settings_changed.emit()],
			["Sensibilidad del ratón", sensitivity, func(x: float) -> void: sensitivity = x; settings_changed.emit()]]:
		var h := HBoxContainer.new()
		_settings.add_child(h)
		_label(h, s[0], 18).custom_minimum_size.x = 230
		_slider(h, s[1], s[2])
	_quality = _button(_settings, "", func() -> void:
		high_quality = not high_quality
		settings_changed.emit()
		_show_settings(true))
	_label(_settings, "Controles (pulsa uno para cambiarlo)", 18, GREY)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 6)
	_settings.add_child(grid)
	for a: String in Keys.DEFAULTS:
		var h := HBoxContainer.new()
		h.custom_minimum_size.x = 310
		grid.add_child(h)
		_label(h, Keys.NAMES[a], 17).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_keys[a] = _button(h, "", func() -> void:
			_waiting = a
			_show_settings(true))
		_keys[a].custom_minimum_size.x = 104
		_keys[a].focus_mode = Control.FOCUS_NONE
		_paint(_keys[a], Color("dfe3e8"), INK)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	_settings.add_child(foot)
	_button(foot, "Volver", _show_settings.bind(false)).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_paint(_button(foot, "Controles de fábrica", func() -> void:
		Keys.setup()
		settings_changed.emit()
		_show_settings(true)), Color("dfe3e8"), INK)


func _show_settings(on: bool) -> void:
	_settings.visible = on
	_pause_menu.visible = not on
	_quality.text = "Calidad gráfica: %s" % ("alta" if high_quality else "baja")
	for a: String in _keys:
		_keys[a].text = "Pulsa..." if a == _waiting else Keys.label(a)


## Si se está cambiando un control, se queda la tecla y devuelve true.
func rebinding(e: InputEvent) -> bool:
	if _waiting == "" or not _pause.visible or not (e is InputEventKey and e.pressed and not e.echo):
		return false
	if e.physical_keycode != KEY_ESCAPE:
		Keys.rebind(_waiting, e.physical_keycode)
		settings_changed.emit()
	_waiting = ""
	_show_settings(true)
	return true


func _slider(parent: Node, value: float, do: Callable) -> void:
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = value
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.value_changed.connect(do)
	parent.add_child(s)


func _ask_new() -> void:
	if _confirm.text == "Partida nueva":
		_confirm.text = "¿Borrar la actual? Pulsa otra vez"
	else:
		new_game.emit()


func open_pause() -> void:
	_confirm.text = "Partida nueva"
	_waiting = ""
	_bag.hide()
	_show_settings(false)
	_pause.show()


func close_all() -> void:
	for c: Control in [_shop, _dad, _note, _report, terminal, _pause]:
		c.hide()
	_waiting = ""
	_hud.show()


func busy() -> bool:
	return _shop.visible or _dad.visible or _note.visible or _report.visible or terminal.visible or _pause.visible


func paused() -> bool:
	return _pause.visible or _report.visible or _dad.visible
