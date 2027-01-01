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
const ALL := "Comprar"
const HOME := "Mi negocio"
const HOUSE_TAB := "Mi casa"
const STOCK_TAB := "Lo que tengo"
const FUN_TAB := "Estilo"
const MAIL_TAB := "Correo"
const SHOP_COLORS := {"net": Color("3f8a5b"), "jardin": Color("2f7d4f"), "hogar": Color("b9483b")}

var sensitivity := 0.5
var screen: Screen
var inside := false
var trial_mode := false
var sim: Sim
var sounds: Sounds
var terminal := TerminalUI.new()
var pack := PackOpening.new()
var duel := DuelGame.new()
var till := StoreUI.new()
var arcade := Arcade.new()
var contract := Contract.new()
var chest := ChestUI.new()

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
var _scroll_tab := ""
var _stock_box: VBoxContainer  # lista de lo que tienes, al final de "Mi negocio"
var _stock_shown := ""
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
var _picture_page: VBoxContainer
var _options := {}
var _keys := {}
var _waiting := ""
var _fade: ColorRect
var packing := false:  # el minijuego de la mesa ocupa la pantalla
	set(v):
		packing = v
		_bag.hide()
		_hud.visible = not v
		if _toasts:
			_toasts.visible = not v
var signal_level := -1.0  # peligro que marca el móvil; -1 si no hay nada que vigilar
var _signal_box: PanelContainer
var _signal_text: Label
var _signal_bars: Array[Panel] = []
var _phone: Control
var _phone_body: VBoxContainer
var _phone_tab := "Pedidos"
var _phone_shown := ""
var _phone_timers := {}
var _pick: Control
var _pick_body: VBoxContainer
var _wash: Control
var _wash_body: VBoxContainer
var _wash_shown := ""
var _book: Control
var _book_body: VBoxContainer
var _book_page := "Plantas"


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
	_pick = _full(theme)
	_pick_body = VBoxContainer.new()
	_pick_body.add_theme_constant_override("separation", 14)
	_window(_pick, _style(PAPER, 16, 24, 18)).add_child(_pick_body)
	_wash = _full(theme)
	_wash_body = VBoxContainer.new()
	_wash_body.custom_minimum_size.x = 620
	_wash_body.add_theme_constant_override("separation", 14)
	_window(_wash, _style(PAPER, 16, 28, 20)).add_child(_wash_body)
	_book = _full(theme)
	_book_body = VBoxContainer.new()
	_book_body.add_theme_constant_override("separation", 12)
	_window(_book, _style(Color("f3e6bf"), 8, 30, 20)).add_child(_book_body)
	_phone = _full(theme)
	_build_phone()
	till.sim = sim
	till.request.connect(func(a: String, v: Variant) -> void: request.emit(a, v))
	till.closed.connect(func() -> void: closed.emit())
	add_child(till)
	chest.sim = sim
	chest.request.connect(func(a: String, v: Variant) -> void: request.emit(a, v))
	chest.closed.connect(func() -> void: closed.emit())
	add_child(chest)
	contract.sounds = sounds
	contract.signed.connect(func() -> void: request.emit("store_buy", null))
	contract.closed.connect(func() -> void: closed.emit())
	contract.visibility_changed.connect(func() -> void: _toasts.visible = not contract.visible)
	add_child(contract)
	arcade.sounds = sounds
	arcade.closed.connect(func() -> void: closed.emit())
	arcade.record.connect(func(g: String, n: int) -> void:
		request.emit("record", [g, n])
		arcade.records[g] = maxi(arcade.records.get(g, 0), n))
	arcade.visibility_changed.connect(func() -> void:
		_hud.visible = not arcade.visible
		_toasts.visible = not arcade.visible)
	add_child(arcade)
	duel.rival = sim.rival
	duel.sounds = sounds
	duel.add.connect(func(k: String) -> void: request.emit("duel_add", k))
	duel.visibility_changed.connect(func() -> void:
		_hud.visible = not duel.visible
		_toasts.visible = not duel.visible)
	duel.cut.connect(func() -> void: request.emit("duel_cut", null))
	duel.press.connect(func(s: String) -> void: request.emit("duel_press", s))
	duel.quit.connect(func() -> void: request.emit("duel_quit", null))
	add_child(duel)
	pack.sounds = sounds
	pack.another.connect(func() -> void: request.emit("open_packet", null))
	pack.closed.connect(func() -> void:
		pack.hide()
		if not terminal.visible:
			closed.emit())
	add_child(pack)
	_pause = _full(theme)
	_build_pause()
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)
	for c: Control in [_shop, _dad, _note, _report, terminal, _phone, _pick, _wash, _book, pack, duel, till, arcade, contract, chest, _pause]:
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

	# Señal del móvil: barras de peligro y si se puede vender.
	_signal_box = PanelContainer.new()
	_signal_box.add_theme_stylebox_override("panel", _style(GLASS, 10, 12, 6))
	_signal_box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 18)
	_signal_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_signal_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hud.add_child(_signal_box)
	_make_signal(_signal_box)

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
	_bag.add_theme_stylebox_override("panel", _style(Color(0.09, 0.10, 0.12, 0.86), 14, 16, 10))
	_bag.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 24)
	_bag.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_bag.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hud.add_child(_bag)
	_bag_body = VBoxContainer.new()
	_bag_body.add_theme_constant_override("separation", 6)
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
	_signal_box.visible = signal_level >= 0.0 and not _phone.visible
	if _phone.visible:
		_orders_box.hide()
	_draw_signal()
	if _phone.visible:
		_draw_phone()
	if _wash.visible:
		_draw_wash()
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
		if o.has("runner"):
			continue
		if o.accepted:
			var here: bool = o.pos == Cellar.PLACES[o.place].pos
			lines.append("%d × %s   %s\n%s: %s" % [o.qty, Cellar.PLANTS[o.plant].name, TerminalUI.clock(o.t), "Te espera" if here else "Vendrá", Cellar.PLACES[o.place].name.to_lower()])
		else:
			fresh += 1
	if fresh > 0:
		lines.append("Mensajes: %d" % fresh)
	if sim.party:
		lines = ["Fiesta  %s\nContentos: %d    Se han cansado: %d" % [TerminalUI.clock(sim.party.t), sim.party.given, sim.party.missed]]
		if sim.party.noise > 0.0:
			lines.append("¡Baja la música!  %d s" % ceili(sim.party.noise))
	for j: Dictionary in sim.jobs:
		if j.accepted and not sim.party:
			lines.append("%s: %d de %d%s" % [j.who, j.given, j.n, "  ¡último día!" if sim.day >= j.until else ""])
	if sim.special.left > 0:
		lines.append("Jarra especial: %d%s" % [sim.special.left, "" if sim.special.on else " (escondida)"])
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


# Solo lo que llevas encima. El total está en el móvil y en el portátil.
func _draw_bag() -> void:
	var now := str([sim.hands, sim.goal(), sim.up.basket])
	if now == _bag_shown:
		return
	_bag_shown = now
	_empty(_bag_body)
	_label(_bag_body, sim.goal(), 17, LEMON).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var carrying := [["i_limon", "Limones", "%d/%d" % [sim.hands.lemons, sim.carry_max()]]]
	for k: String in sim.hands.box:
		carrying.append(["limones" if k == Sim.LEMON_BOX else _icon_of(k), "Caja", "%d" % (Sim.BOX_LEMONS if k == Sim.LEMON_BOX else sim.hands.box[k])])
	for k: String in sim.hands.leaves:
		carrying.append(["p_" + k, "Hojas de %s" % Cellar.PLANTS[k].name, sim.hands.leaves[k]])
	for k: String in sim.hands.bags:
		carrying.append(["p_" + k, "Bolsas de %s" % Cellar.PLANTS[k].name, sim.hands.bags[k]])
	_items(_bag_body, "", carrying, Color(1, 1, 1, 0.08), Color.WHITE, Vector2(74, 44))
	_ignore_mouse(_bag)
	_bag.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 24)


## Todo lo que tienes guardado, por sitios: [título, [[icono, nombre, cuánto]...]].
func _stock() -> Array:
	var c := sim.cellar
	var out := [["Para vender", [["i_limon", "Limones", sim.lemons], ["limonada", "Limonadas", sim.glasses], ["cups", "Vasos", sim.cups], ["spray", "Insecticida", sim.spray], ["sapling", "Limoneros", sim.saplings]]]]
	if sim.shed_open:
		out[0][1].append(["limones", "Cajas de 100", sim.store])
	for i: int in sim.up.flavor:
		out[0][1].append([["menta", "fresa", "frambuesa"][i], "Sabor", sim.herbs[i].stock])
	if sim.hatch_open:
		for part: Array in [["Semillas", c.seeds], ["Hojas en la estantería", c.leaves], ["Bolsas en la estantería", c.bags]]:
			if not part[1].is_empty():
				out.append([part[0], part[1].keys().map(func(k: String) -> Array: return ["p_" + k, Cellar.PLANTS[k].name, part[1][k]])])
	return out


func _items(parent: Node, title: String, list: Array, back: Color, front: Color, size: Vector2, columns := 9) -> void:
	if title != "":
		_label(parent, title, 16, GREY if front == INK else Color("aab1bb"))
	var row := GridContainer.new()
	row.columns = mini(columns, maxi(1, list.size()))
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if parent == _bag_body else Control.SIZE_SHRINK_BEGIN
	parent.add_child(row)
	for it: Array in list:
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _style(back, 9, 8, 4))
		row.add_child(card)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", -2)
		card.add_child(v)
		_picture(v, it[0], size)
		_label(v, str(it[2]), 18, front).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_label(v, it[1], 12, GREY if front == INK else Color("aab1bb")).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


# ------------------------------------------------------------------- Móvil ---

func _make_signal(parent: Node) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	parent.add_child(h)
	var bars := HBoxContainer.new()
	bars.add_theme_constant_override("separation", 3)
	h.add_child(bars)
	for i in 5:
		var b := Panel.new()
		b.custom_minimum_size = Vector2(7, 8 + i * 4)
		b.size_flags_vertical = Control.SIZE_SHRINK_END
		bars.add_child(b)
		_signal_bars.append(b)
	_signal_text = _label(h, "", 17, Color.WHITE)


## Qué dice el móvil según el peligro: [texto, color].
static func signal_says(level: float) -> Array:
	if level >= 1.0:
		return ["¡Cuidado! Hay policía", Color("ff6b5e")]
	if level > 0.0:
		return ["Se acerca un policía", Color("ffc04d")]
	return ["Sin policía", Color("7fe08a")]


func _draw_signal() -> void:
	if signal_level < 0.0:
		return
	var says := signal_says(signal_level)
	if _signal_text.text != says[0]:
		_signal_text.text = says[0]
		_signal_box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 18)
	_signal_text.add_theme_color_override("font_color", says[1])
	var lit := 1 + ceili(signal_level * 4.0)
	for i in _signal_bars.size():
		_signal_bars[i].add_theme_stylebox_override("panel", _bar_style(says[1] if i < lit else Color(1, 1, 1, 0.18)))


var _bar_styles := {}
func _bar_style(c: Color) -> StyleBoxFlat:
	if not _bar_styles.has(c):
		_bar_styles[c] = _style(c, 2, 0, 0)
	return _bar_styles[c]


func _build_phone() -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _style(Color("15171c"), 34, 12, 18))
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_MINSIZE, 40)
	p.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	_phone.add_child(p)
	var screen := PanelContainer.new()
	screen.add_theme_stylebox_override("panel", _style(Color("eef0f4"), 20, 14, 12))
	screen.custom_minimum_size = Vector2(390, 620)
	p.add_child(screen)
	_phone_body = VBoxContainer.new()
	_phone_body.add_theme_constant_override("separation", 9)
	screen.add_child(_phone_body)


func open_phone() -> void:
	_bag.hide()
	_phone_shown = ""
	_phone.show()
	_draw_phone()


func phone_open() -> bool:
	return _phone.visible


func _draw_phone() -> void:
	var c := sim.cellar
	var ids := c.orders.map(func(o: Dictionary) -> Array: return [o.id, o.accepted, o.pos == Cellar.PLACES[o.place].pos, c.danger(Cellar.PLACES[o.place].pos) >= 1.0])
	var now := str([_phone_tab, sim.rival.hold, sim.rival.targets, sim.rival.attack.get("place"), sim.rival.challenges, sim.rival.gifts, ids, c.cash, sim.money, c.bags, c.leaves, c.seeds, c.bags_empty, sim.hands, sim.lemons, sim.special, sim.glasses, sim.cups, sim.spray, sim.saplings, sim.store, int(sim.hour() * 6)])
	if now != _phone_shown and (_phone_shown == "" or not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)):
		_phone_shown = now
		_phone_timers.clear()
		_empty(_phone_body)
		var top := HBoxContainer.new()
		_phone_body.add_child(top)
		_label(top, _clock.text, 15, GREY).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_paint(_button(top, "X", func() -> void: closed.emit()), Color("d9534f"), Color.WHITE)
		var tabs := HBoxContainer.new()
		tabs.add_theme_constant_override("separation", 6)
		_phone_body.add_child(tabs)
		for t in ["Pedidos", "Barrio", STOCK_TAB] if sim.rival.on else ["Pedidos", STOCK_TAB]:
			var b := _button(tabs, t, func() -> void:
				_phone_tab = t
				_phone_shown = "")
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_paint(b, Color("5b3fa0") if t == _phone_tab else Color("d5d8e0"), Color.WHITE if t == _phone_tab else INK)
		var scroll := ScrollContainer.new()
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_phone_body.add_child(scroll)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 9)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(v)
		if _phone_tab == "Pedidos":
			_phone_orders(v)
		elif _phone_tab == "Barrio":
			_phone_zones(v)
		else:
			_label(v, "Dinero sucio: %s     Bolsitas vacías: %d" % [Sim.euros(c.cash), c.bags_empty], 15, Color("5b3fa0"))
			for part: Array in _stock():
				_items(v, part[0], part[1], Color.WHITE, INK, Vector2(66, 40), 4)
	for o in c.orders:
		if _phone_timers.has(o.id):
			_phone_timers[o.id].text = TerminalUI.clock(o.t)


# Quién manda en cada zona del barrio.
func _phone_zones(v: Node) -> void:
	var r := sim.rival
	var b := r.boss()
	_label(v, "Contra %s" % b.name, 21, Color("8c3b2e"))
	_wrapped(v, "Descansan %d días. Aprovecha." % r.truce if r.truce > 0 else b.trick + (" ¡Ya acepta el duelo final!" if r.final_ready() else " Con todas las zonas al 70 % aceptará el duelo final."), 15, GREY, 350)
	for i in Rival.ZONES.size():
		var hot: bool = r.attack.get("place", -1) == i
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _style(Color("ffe0d8") if hot else Color.WHITE, 10, 10, 7))
		v.add_child(card)
		var body := VBoxContainer.new()
		body.add_theme_constant_override("separation", 3)
		card.add_child(body)
		var h := HBoxContainer.new()
		body.add_child(h)
		_label(h, Rival.ZONES[i], 18).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_label(h, "%d %%" % roundi(r.hold[i] * 100), 18, Color("2f8a4a") if r.hold[i] >= Rival.READY - 0.001 else Color("c0392b") if r.hold[i] < 0.3 else INK)
		var bar := ProgressBar.new()
		bar.max_value = 1.0
		bar.step = 0.001
		bar.value = r.hold[i]
		bar.show_percentage = false
		bar.custom_minimum_size.y = 10
		bar.add_theme_stylebox_override("background", _style(Color("8c3b2e"), 5, 0, 0))
		bar.add_theme_stylebox_override("fill", _style(Color("f2c230"), 5, 0, 0))
		body.add_child(bar)
		var low := HBoxContainer.new()
		body.add_child(low)
		_label(low, "¡Están aquí ahora!" if hot else "Hoy irán aquí, sobre las %d h" % Rival.HOURS[Rival.HOURS.size() - r.targets.size() + r.targets.find(i)] if r.targets.has(i) else "Ya no te compran" if r.hold[i] <= 0.0 else Cellar.PLACES[i].name, 14, Color("c0392b") if hot or r.targets.has(i) or r.hold[i] <= 0.0 else GREY).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var g := _button(low, "Invitar  %s" % Sim.euros(r.gift_cost()), func() -> void: request.emit("zone_gift", i))
		g.add_theme_font_size_override("font_size", 14)
		g.disabled = sim.money < r.gift_cost() or r.hold[i] >= 1.0
	_wrapped(v, "Entregar tú en una zona: +6 %. Ganar un duelo: +12 % al defender o +18 % al retar. Tu repartidor no cuenta. Cada invitación del día cuesta el doble que la anterior.", 14, GREY, 350)


func _phone_orders(v: Node) -> void:
	var c := sim.cellar
	if sim.special.left > 0:
		var jar := _button(v, ("Esconder" if sim.special.on else "Sacar") + " la jarra especial", func() -> void: request.emit("special_toggle", null))
		_paint(jar, Color("c0392b") if sim.special.on else Color("2f8a4a"), Color.WHITE)
	if c.orders.is_empty():
		_wrapped(v, "No hay mensajes. Cuando alguien quiera algo, te escribirá.", 17, GREY, 340)
	for o in c.orders:
		var spot: Dictionary = Cellar.PLACES[o.place]
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _style(Color.WHITE, 12, 10, 8))
		v.add_child(card)
		var body := VBoxContainer.new()
		body.add_theme_constant_override("separation", 3)
		card.add_child(body)
		var h := HBoxContainer.new()
		body.add_child(h)
		_picture(h, "p_" + o.plant, Vector2(54, 54))
		var text := VBoxContainer.new()
		text.add_theme_constant_override("separation", -2)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(text)
		_label(text, "%d × %s" % [o.qty, Cellar.PLANTS[o.plant].name], 18)
		if o.get("who", "") != "":
			_label(text, Cellar.who_name(o.who), 15, Color("5b3fa0"))
		_label(text, spot.name, 14, GREY)
		_label(text, "Bolsas: llevas %d, guardadas %d" % [sim.hands.bags.get(o.plant, 0), c.bags.get(o.plant, 0)], 14, GREY)
		var right := VBoxContainer.new()
		h.add_child(right)
		_label(right, Sim.euros(c.pay_for(o)), 18, Color("2f8a4a"))
		_phone_timers[o.id] = _label(right, "", 15, GREY)
		if o.has("runner"):
			_label(body, "Lo lleva tu repartidor", 16, Color("2f8a4a"))
		elif o.accepted:
			var risky := c.danger(spot.pos) >= 1.0
			_label(body, "Policía cerca: espera" if risky else "Te espera" if o.pos == spot.pos else "Está de camino", 16, Color("c0392b") if risky else Color("5b3fa0"))
		else:
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 8)
			body.add_child(row)
			_button(row, "Aceptar", func() -> void: request.emit("accept", o.id)).size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_paint(_button(row, "No", func() -> void: request.emit("reject", o.id)), Color("d5d8e0"), INK)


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
	return (_where == "net" or Sim.SHOP[item].shop == _where) and sim.on_sale(item)


# Se rehace solo cuando cambia algo, para no quitar un botón a mitad de un clic.
func _draw_shop() -> void:
	var now := str([_where, _tab, _selected, _cart, sim.money, sim.price, sim.lemons >= 5, sim.up, sim.staff, sim.levels, sim.cellar.up.helper, sim.boxes.size(), sim.parcels.size(), sim.hands.box, sim.store, sim.shipped, sim.flat, sim.home, sim.furni.map(func(f: Dictionary) -> bool: return f.on), sim.jobs, sim.glasses if _tab == MAIL_TAB else 0, sim.style, sim.styles, sim.closet, sim.wear, sim.today.get("boxes", 0), sim.shop.owned, sim.orchard()])
	if _tab == HOME:
		_draw_stock()
	if now == _shop_shown or (_shop_shown != "" and (Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or _typing())):
		return
	_shop_shown = now
	# Al comprar se rehace la página: la lista sigue por donde iba.
	var old := _shop_body.find_children("*", "ScrollContainer", true, false)
	var at: int = old[0].scroll_vertical if not old.is_empty() and _scroll_tab == _tab else 0
	_scroll_tab = _tab
	_empty(_shop_body)
	_keep_scroll.call_deferred(at)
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
	var tabs := _tabs_now()
	for t in tabs:
		var fresh := sim.jobs.filter(func(j: Dictionary) -> bool: return not j.accepted).size() if t == MAIL_TAB else 0
		_tabs[t] = _button(nav, t + (" (%d)" % fresh if fresh > 0 else ""), show_tab.bind(t))
		_tabs[t].add_theme_font_size_override("font_size", 19)
		_paint(_tabs[t], Color.WHITE if t == _tab else color, INK if t == _tab else Color.WHITE)
	if _tab == HOME:
		var p := _padded(v)
		_draw_sale(p)
		if not sim.shop.owned:
			_draw_home(p)
		_label(p, "Personal", 26)
		_draw_staff(p)
		_label(p, "Lo que tienes", 26)
		_stock_box = VBoxContainer.new()
		p.add_child(_stock_box)
		_stock_shown = ""
		_draw_stock()
	elif _tab == HOUSE_TAB:
		_draw_house(v)
	elif _tab == MAIL_TAB:
		_draw_mail(v)
	elif _tab == FUN_TAB:
		_draw_fun(v)
	else:
		_draw_goods(v)


func _keep_scroll(at: int) -> void:
	var lists := _shop_body.find_children("*", "ScrollContainer", true, false)
	if at > 0 and not lists.is_empty():
		# Todavía no se ha medido la lista: se le da margen para que no dé un salto.
		(lists[0] as ScrollContainer).get_v_scroll_bar().max_value = 99999
		lists[0].scroll_vertical = at


## Pestañas del portátil. Las que aún no sirven de nada no salen, para no agobiar.
func _tabs_now() -> Array[String]:
	var out: Array[String] = [ALL]
	if _where != "net":
		return out
	out.append(HOME)
	if sim.stats.served >= Sim.JOB_AFTER or not sim.jobs.is_empty():
		out.append(MAIL_TAB)
	if sim.family >= Sim.FAMILY.size() or sim.flat:
		out.append(HOUSE_TAB)
	if sim.stats.served >= 40 or not sim.closet.is_empty() or not sim.styles.is_empty():
		out.append(FUN_TAB)
	return out


# Esta lista cambia a cada momento: se refresca sola, sin rehacer la página entera.
func _draw_stock() -> void:
	if not is_instance_valid(_stock_box):
		return
	var now := str(_stock())
	if now == _stock_shown:
		return
	_stock_shown = now
	_empty(_stock_box)
	for part: Array in _stock():
		_items(_stock_box, part[0], part[1], Color("f0f1ed"), INK, Vector2(84, 50), 10)


func _strip(parent: Node, color: Color, mx: int, my: int) -> HBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _style(color, 0, mx, my))
	parent.add_child(p)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	p.add_child(h)
	return h


func _padded(parent: Node) -> VBoxContainer:
	# Con desplazamiento, por si la lista no cabe.
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(scroll)
	var m := MarginContainer.new()
	for side: Array in [["left", 32], ["right", 32], ["top", 20], ["bottom", 20]]:
		m.add_theme_constant_override("margin_" + side[0], side[1])
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(m)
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
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	pad.add_child(v)
	# Por apartados, y lo que ya tienes al máximo no estorba.
	var groups := {"Lo de siempre": []}
	var owned: Array[String] = []
	for item: String in Sim.SHOP:
		if not _sold_here(item):
			continue
		if sim.cost(item) < 0:
			owned.append(sim.info(item).name)
			continue
		# Lo que se gasta va siempre arriba; después, las mejoras.
		var g: String = "Lo de siempre" if Sim.SHOP[item].has("stock") else {"Plantas": "Huerto", "Riego": "Huerto"}.get(Sim.SHOP[item].tab, Sim.SHOP[item].tab)
		if not groups.has(g):
			groups[g] = []
		groups[g].append(item)
	for g: String in groups:
		_label(v, g, 21)
		var grid := GridContainer.new()
		grid.columns = 4
		grid.add_theme_constant_override("h_separation", 10)
		grid.add_theme_constant_override("v_separation", 10)
		v.add_child(grid)
		for item: String in groups[g]:
			_card(grid, item)
	if not owned.is_empty():
		_wrapped(v, "Ya tienes al máximo: " + ", ".join(owned) + ".", 16, GREY, 740)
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
		"plot2": return "plot"
		"basket": return "mochila" if l > 0 else "cesta"
		"fence": return ["fence", "camara", "alarma"][mini(l, 2)]
		"sign": return ["pizarra", "sign", "luces"][mini(l, 2)]
		"flavor": return ["menta", "fresa", "frambuesa"][mini(l, 2)]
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
		var many := LineEdit.new()
		_amount_box(many, _cart[item], func(n: int) -> void: _set_amount(item, n))
		h.add_child(many)
		var l := _label(h, sim.info(item).name, 16)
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


## Casilla para escribir una cantidad. Vale con Intro o al salir de ella.
static func _amount_box(e: LineEdit, n: int, done: Callable) -> void:
	e.text = str(n)
	e.max_length = 3
	e.select_all_on_focus = true
	e.context_menu_enabled = false
	e.alignment = HORIZONTAL_ALIGNMENT_CENTER
	e.custom_minimum_size.x = 52
	e.add_theme_font_size_override("font_size", 18)
	var used := [false]
	var apply := func() -> void:
		if not used[0] and e.text.strip_edges() != str(n):
			used[0] = true
			done.call(maxi(0, int(e.text)))
	e.text_submitted.connect(func(_t: String) -> void: apply.call())
	e.focus_exited.connect(apply)


## Pone la cantidad pedida, o la mayor que se pueda comprar.
func _set_amount(item: String, n: int) -> void:
	var cart := _cart.duplicate()
	cart.erase(item)
	while n > 0:
		cart[item] = n
		if sim.cart_total(cart, _where) >= 0:
			break
		n -= 1
	if n <= 0:
		cart.erase(item)
	_cart = cart
	_shop_shown = ""
	_draw_shop()


func _typing() -> bool:
	return get_viewport().gui_get_focus_owner() is LineEdit


func _checkout() -> void:
	var before := sim.money
	request.emit("checkout", [_where, _cart.duplicate()])
	if sim.money != before:
		_cart.clear()
		if _where != "net":
			closed.emit()  # ya llevas la caja en las manos


func _draw_staff(p: Node) -> void:
	p.add_theme_constant_override("separation", 12)
	_wrapped(p, "Cobran cada noche. Subir de nivel mejora a todos los de ese oficio, también a los que contrates después, y el sueldo no cambia.", 16, GREY, 980)
	for k: String in Sim.STAFF:
		if sim.shop.owned and (k == "seller" or sim.orchard() == 0):
			continue
		var d: Dictionary = Sim.STAFF[k]
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _style(Color("f0f1ed"), 10, 20, 10))
		p.add_child(card)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 20)
		card.add_child(h)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(v)
		_label(v, d.name, 24)
		_level_line(v, k)
		_wrapped(v, d.desc, 16, GREY, 600)
		_label(v, "Sueldo: %s al día cada uno" % Sim.euros(d.wage), 17, GREY)
		if k == "picker":
			_label(v, "En tu jardín caben cuatro." if sim.flat else "En el jardín de tus padres caben dos. En tu propia casa, cuatro.", 17, GREY)
		var n := _label(h, "%d de %d" % [sim.staff[k], sim.staff_max(k)], 22)
		n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var side := VBoxContainer.new()
		side.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(side)
		var b := _button(side, "Contratar por %s" % Sim.euros(d.hire), func() -> void: request.emit("hire", k))
		b.disabled = sim.money < d.hire or sim.staff[k] >= sim.staff_max(k)
		if sim.staff[k] > 0:
			_train_button(side, k)
			_paint(_button(side, "Despedir a uno", func() -> void: request.emit("fire", k)), Color("d8dbd4"), INK)
	if sim.cellar.up.helper > 0:
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _style(Color("f0f1ed"), 10, 20, 12))
		p.add_child(card)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 20)
		card.add_child(h)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(v)
		_label(v, "Ayudante del sótano", 24)
		_level_line(v, "helper")
		_label(v, "Se contratan en el ordenador viejo.", 17, GREY)
		_label(h, "%d de 3" % sim.cellar.up.helper, 22).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var side := VBoxContainer.new()
		side.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(side)
		_train_button(side, "helper")


func _level_line(v: Node, k: String) -> void:
	var most: int = Sim.TRAIN[k].size() + 1
	var extra := roundi((sim.work_speed(k) - 1.0) * 100)
	_label(v, "Nivel %d de %d%s" % [sim.levels[k], most, ":  un %d %% más rápido" % extra if extra > 0 else ""], 18, Color("7a4a00"))


# Pagar para subir de nivel a todos los de un oficio.
func _train_button(parent: Node, k: String) -> void:
	var cost := sim.train_cost(k)
	var b := _button(parent, "Subir a nivel %d  (%s)" % [sim.levels[k] + 1, Sim.euros(cost)] if cost >= 0 else "Nivel máximo", func() -> void: request.emit("train", k))
	b.disabled = cost < 0 or sim.money < cost
	_paint(b, Color("5b3fa0"), Color.WHITE)


# Terreno, casita y lo que se compra para ella.
func _draw_house(parent: Node) -> void:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(scroll)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 16)
	scroll.add_child(pad)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	pad.add_child(v)
	if not sim.flat:
		var step := ["Mudarte a la casa de al lado", "Te llevas el negocio entero: puesto, limoneros, cajas y sótano. El jardín es el doble de grande (16 limoneros, 4 jardineros) y la casa es tuya para amueblarla.", Sim.DREAM, "flat"]
		var ok: bool = sim.family >= Sim.FAMILY.size()
		if not ok:
			step[1] += " Antes, paga a papá lo que le debes."
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _style(Color("fff6d6"), 10, 20, 14))
		v.add_child(card)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 20)
		card.add_child(h)
		_picture(h, "casita", Vector2(150, 110))
		var text := VBoxContainer.new()
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(text)
		_label(text, step[0], 25)
		_wrapped(text, step[1], 17, GREY, 560)
		var bar := ProgressBar.new()
		bar.max_value = step[2]
		bar.value = sim.money
		bar.show_percentage = false
		bar.custom_minimum_size.y = 14
		bar.add_theme_stylebox_override("background", _style(Color("e3dcc0"), 7, 0, 0))
		bar.add_theme_stylebox_override("fill", _style(Color("3fa65a"), 7, 0, 0))
		text.add_child(bar)
		var b := _button(h, "Comprar\n%s" % Sim.euros(step[2]), func() -> void: request.emit(step[3], null))
		b.disabled = sim.money < step[2] or not ok
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	else:
		_label(v, "Una casa bonita da buena fama. Con lo que tienes, no bajará de " + ("%.1f" % sim.fame_floor()).replace(".", ","), 17, GREY)
	for group: Array in [["Para la casa", "in"], ["Para el jardín", "out"]]:
		_label(v, group[0] if sim.flat else group[0] + " (cuando te mudes)", 21)
		var grid := GridContainer.new()
		grid.columns = 5
		grid.add_theme_constant_override("h_separation", 9)
		grid.add_theme_constant_override("v_separation", 9)
		v.add_child(grid)
		for k: String in Sim.HOME:
			if Sim.HOME[k].place == group[1]:
				_house_card(grid, k)


# Encargos: cartas nuevas y los que tienes en marcha.
func _draw_mail(parent: Node) -> void:
	var p := _padded(parent)
	p.add_theme_constant_override("separation", 12)
	if sim.jobs.is_empty():
		_label(p, "No hay cartas. Cada mañana puede llegar algún encargo.", 20, GREY)
	for j: Dictionary in sim.jobs:
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _style(Color("e3f1e2") if j.accepted else Color("fff6d6"), 10, 18, 12))
		p.add_child(card)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 18)
		card.add_child(h)
		_picture(h, "limones" if j.kind == "box" else "limonada" if j.kind == "" else ["menta", "fresa", "frambuesa"][int(j.kind)], Vector2(76, 76))
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 1)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(v)
		_label(v, "%s:  %s" % [j.who, Sim.job_what(j)], 21)
		_wrapped(v, "«%s»" % j.text, 16, GREY, 560)
		if j.accepted:
			var left: int = j.until - sim.day
			_label(v, "Apartado: %d de %d.  %s" % [j.given, j.n, "Es el último día" if left <= 0 else "Queda 1 día" if left == 1 else "Quedan %d días" % left], 17, Color("c0392b") if left <= 0 else INK)
		else:
			_label(v, "Pagan %s.  Tienes %s" % [Sim.euros(j.pay), "hasta mañana" if j.days == 1 else "%d días" % j.days], 17, Color("2f8a4a"))
		var side := VBoxContainer.new()
		side.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		side.custom_minimum_size.x = 210
		h.add_child(side)
		if j.accepted:
			var n := sim.job_ready(j)
			_button(side, "Apartar %d" % n if n > 0 else "Nada que apartar", func() -> void: request.emit("job_give", j.id)).disabled = n < 1
			var auto := _button(side, "Apartar solas: %s" % ("sí" if j.auto else "no"), func() -> void: request.emit("job_auto", j.id))
			_paint(auto, Color("2f8a4a") if j.auto else Color("d5d8e0"), Color.WHITE if j.auto else INK)
			auto.add_theme_font_size_override("font_size", 16)
		else:
			_button(side, "Aceptar", func() -> void: request.emit("job_yes", j.id))
			_paint(_button(side, "No, gracias", func() -> void: request.emit("job_no", j.id)), Color("d5d8e0"), INK)
	_wrapped(p, "Apartas las limonadas y ellos vienen a recogerlas. Con «Apartar solas», se van guardando las que sobran y siempre quedan %d en la mesa para los clientes." % Sim.JOB_KEEP, 15, GREY, 980)


# Estilo del puesto, ropa y juguetes: se compran una vez y se ponen o se quitan.
func _draw_fun(parent: Node) -> void:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(scroll)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 16)
	scroll.add_child(pad)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	pad.add_child(v)
	for group: Array in [["Estilo del puesto (uno a la vez)", Sim.STYLES, "style", "e_"], ["Ropa y juguetes (pulsa %s para verte)" % Keys.label("view"), Sim.CLOTHES, "wear", "g_"]]:
		_label(v, group[0], 21)
		var grid := GridContainer.new()
		grid.columns = 5
		grid.add_theme_constant_override("h_separation", 9)
		grid.add_theme_constant_override("v_separation", 9)
		v.add_child(grid)
		for k: String in group[1]:
			var d: Dictionary = group[1][k]
			var styles: bool = group[2] == "style"
			var owned: bool = sim.styles.has(k) if styles else sim.closet.has(k)
			var on: bool = sim.style == k if styles else sim.wear[d.slot] == k
			var card := PanelContainer.new()
			card.add_theme_stylebox_override("panel", _style(Color("fff6d6") if on else Color("f0f1ed"), 8, 10, 8))
			grid.add_child(card)
			var c := VBoxContainer.new()
			c.add_theme_constant_override("separation", 2)
			card.add_child(c)
			_picture(c, group[3] + k, Vector2(188, 84))
			_label(c, d.name, 17)
			_wrapped(c, d.desc, 13, GREY, 188).size_flags_vertical = Control.SIZE_EXPAND_FILL
			var b := _button(c, "Comprar  %s" % Sim.euros(d.cost) if not owned else "Quitar" if on else "Poner", func() -> void: request.emit(group[2], k))
			b.add_theme_font_size_override("font_size", 15)
			b.disabled = not owned and sim.money < d.cost


func _house_card(grid: Node, k: String) -> void:
	var d: Dictionary = Sim.HOME[k]
	var got: bool = sim.home.has(k)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _style(Color("e3f1e2") if got else Color("f0f1ed"), 8, 10, 8))
	grid.add_child(card)
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", 2)
	card.add_child(c)
	_picture(c, "m_" + d.model if d.has("model") else d.icon, Vector2(188, 92))
	_label(c, d.name, 17)
	_wrapped(c, d.desc, 13, GREY, 188).size_flags_vertical = Control.SIZE_EXPAND_FILL
	var many: bool = d.place == "in"
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	c.add_child(row)
	var b := _button(row, "Ya es tuyo" if got and not many else "Comprar  %s" % Sim.euros(d.cost), func() -> void: request.emit("furnish", k))
	b.add_theme_font_size_override("font_size", 14)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.disabled = (got and not many) or sim.money < d.cost or not sim.flat
	var waiting := sim.stored(k).size()
	if waiting > 0:
		var put := _button(row, "Colocar (%d)" % waiting, func() -> void: request.emit("ui_place", k))
		put.add_theme_font_size_override("font_size", 14)
		_paint(put, Color("2f8a4a"), Color.WHITE)


# Anuncio del local de enfrente; cuando es tuyo, un recordatorio.
func _draw_sale(p: Node) -> void:
	var s := sim.shop
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _style(Color("dff0ea") if s.owned else Color("fff1c9"), 12, 18, 12))
	p.add_child(card)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	card.add_child(h)
	_picture(h, "local", Vector2(210, 118))
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	if s.owned:
		_label(v, "La Limonería", 25)
		_wrapped(v, "Ya es tuya. Los precios, las mejoras y el equipo se llevan desde su caja registradora. Ventas hechas: %d." % s.sold, 17, GREY, 620)
		return
	_label(v, "SE VENDE: local enfrente de tu casa", 25)
	_wrapped(v, "Tienda con escaparate, obrador para hacer siete productos y campo con limoneros. Tu negocio entero se muda allí; el sótano se queda en casa.", 17, GREY, 560)
	var why := "Primero necesitas tu propia casa" if not sim.flat else "Te faltan %s" % Sim.euros(Store.COST - sim.money) if sim.money < Store.COST else ""
	if why != "":
		_label(v, why, 17, Color("b8453b"))
	var b := _button(h, "%s\nVer el contrato" % Sim.euros(Store.COST), func() -> void: request.emit("ui_contract", null))
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.disabled = why != ""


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
		_button(w, "Vender por %s" % Sim.euros(sim.box_price()), func() -> void: request.emit("sell_box", null)).disabled = sim.store < 1
		_label(p, "Cada caja que vendes el mismo día vale 2 € menos que la anterior.", 16, GREY)
	var b := _home_row(p, "Vender 5 limones sueltos")
	_button(b, "Vender por 1,00 €", func() -> void: request.emit("sell_lemons", null)).disabled = sim.lemons < 5
	var f := _home_row(p, "Fama")
	_label(f, ("%.1f / 5" % sim.rep).replace(".", ","), 24)
	_wrapped(p, "Sube cada vez que sirves y baja si un cliente se va enfadado. Con fama 5 viene un 50 % más de gente y paga hasta un 25 % más.", 16, GREY, 900)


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
	_report_row("Ventas hechas" if sim.shop.owned else "Limonadas vendidas", str(d.served))
	_report_row("Dinero de las ventas", Sim.euros(d.sales + d.loose))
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


## Te vas de casa de tus padres.
func open_flat(day: int) -> void:
	_story("¡Te mudas!", "Día %d. Has servido %d limonadas para llegar hasta aquí.\n\nMamá: «¿Tan lejos te vas?»\nPapá: «Es la casa de al lado, Carmen.»\n\nTe has llevado el puesto, los limoneros y las cajas. Y resulta que el sótano del abuelo pasa por debajo de las dos casas. El viejo lo tenía todo pensado.\n\nAhora tienes el doble de huerto y una casa vacía por amueblar." % [day, sim.stats.served], "Empezar aquí")


## La casa, terminada.
func open_contract() -> void:
	close_all()
	contract.open()


func open_store() -> void:
	_story("¡Es tuyo!", "El local de enfrente ya es tuyo.\n\nAhora toca la mudanza. Junto a tu mesa hay cuatro cajas: crúzalas y déjalas en el despacho del obrador. Las cajas de limones del trastero también caben allí, en las estanterías.\n\nSi no te apetece cargar, apunta a una caja y llama al camión.\n\nEl sótano se queda en casa, claro. Y los limoneros, hasta que los cortes con el hacha del baúl.", "A cargar cajas")


func open_moved() -> void:
	_story("La Limonería", "Todo está en su sitio. En el jardín solo queda el sótano.\n\nRecoge limones en el campo, lleva las bandejas a las neveras y atiende en el mostrador. En la caja registradora pones los precios, compras recetas y mejoras, y contratas gente.\n\nEl abuelo te mira desde la pared del despacho. Parece contento.", "Abrir la tienda")


func open_rival(b: Dictionary) -> void:
	_story("Los Agrios", "Esta mañana hay otro puesto de limonada enfrente de tu casa.\n\n%s: «%s»\n\nQuieren quedarse con el barrio, zona a zona. Donde manden ellos vendrá menos gente y te pagarán peor. Cada día atacarán dos zonas: ve allí y gánales un duelo de limonada.\n\nEn el móvil, en Barrio, ves cómo va todo." % [b.name, b.say], "Que vengan")


func open_duel(d: Dictionary) -> void:
	var text := "Tú: %d vasos\n%s: %d vasos\n\n" % [d.mine, d.boss, d.theirs]
	if d.has("prize"):
		if d.ending:
			_story("El barrio es tuyo", text + "Don Agrio deja el delantal sobre la mesa.\n\n«Tu abuelo me ganó en el 74. Pensé que contigo sería más fácil.»\n\nTe paga la deuda de familia: %s. Dicen que sus primos vienen de camino, y que son más rápidos." % Sim.euros(d.prize), "Brindar con limonada")
		else:
			_story("¡Has echado a %s!" % d.boss, text + "Se va calle abajo sin mirar atrás. Los vecinos te han juntado %s.\n\nTienes dos días de calma. Después vendrá %s." % [Sim.euros(d.prize), d.next], "Seguir")
	elif d.kind == "final":
		_story("Casi lo echas" if d.win else "Aguanta el tirón", text + "Has perdido un poco de terreno en todo el barrio. Mañana puedes volver a retarle.", "Volveré")
	else:
		_story("¡Duelo ganado!" if d.win else "Duelo perdido", text + "En %s ahora te compra el %d %% de la gente." % [d.zone, roundi(d.hold * 100)], "Seguir")


func open_party(d: Dictionary) -> void:
	var how := "¡La fiesta del año!" if d.fun > 0.85 else "¡Menuda fiesta!" if d.fun > 0.6 else "No ha estado mal" if d.fun > 0.3 else "Un poco sosa..."
	_story(how, "Peticiones atendidas: %d\nInvitados que se cansaron de esperar: %d\n\nPropinas: %s%s\n\n%s" % [d.given, d.missed, Sim.euros(d.tips), "\nY una multa por ruido." if d.fined else "", "Mañana todo el barrio hablará de ti: sube tu fama." if d.fun > 0.3 else "Otro día saldrá mejor."], "Recoger los vasos")


func open_finished() -> void:
	_story("Casa terminada", "No falta de nada. Tus padres han venido a verla y no encuentran nada de lo que quejarse.\n\nPapá: «Con limonada. Todo esto, con limonada.»\nMamá: «Déjalo, que me gusta la piscina.»\n\nPuedes seguir jugando todo lo que quieras.", "Seguir jugando")


func _story(title: String, text: String, button: String) -> void:
	close_all()
	_hud.hide()
	_empty(_report_body)
	_label(_report_body, title, 34).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wrapped(_report_body, text, 21, INK, 560)
	_button(_report_body, button, func() -> void: closed.emit())
	_report.show()


func _report_row(name_: String, value: String, color := INK, size := 20) -> void:
	var h := HBoxContainer.new()
	h.custom_minimum_size.x = 460
	_report_body.add_child(h)
	_label(h, name_, size).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label(h, value, size, color)


# -------------------------------------------------- Elegir planta y libro ---

## Menú de plantas: list = [[planta, texto, se puede]...].
func open_pick(title: String, list: Array, done: Callable) -> void:
	_bag.hide()
	_empty(_pick_body)
	_label(_pick_body, title, 25).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var grid := GridContainer.new()
	grid.columns = mini(6, maxi(1, list.size()))
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	_pick_body.add_child(grid)
	for it: Array in list:
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _style(Color("e7eaee"), 10, 10, 8))
		grid.add_child(card)
		var v := VBoxContainer.new()
		card.add_child(v)
		_picture(v, "p_" + it[0], Vector2(130, 90))
		_label(v, it[1], 14, GREY).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var b := _button(v, Cellar.PLANTS[it[0]].name, func() -> void:
			closed.emit()
			done.call(it[0]))
		b.add_theme_font_size_override("font_size", 16)
		b.disabled = not it[2]
	_paint(_button(_pick_body, "Volver", func() -> void: closed.emit()), Color("d5d8e0"), INK)
	_pick.show()


## Sala de blanqueo: metes dinero y las máquinas hacen el resto.
func open_wash() -> void:
	_bag.hide()
	_wash_shown = ""
	_wash.show()
	_draw_wash()


func _draw_wash() -> void:
	var c := sim.cellar
	var now := str([c.cash, c.wash.amount, sim.money, c.up.washer])
	if now == _wash_shown or (_wash_shown != "" and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)):
		return
	_wash_shown = now
	_empty(_wash_body)
	_label(_wash_body, "Sala de blanqueo", 30).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var speed: int = Cellar.WASH_SPEED * c.up.washer
	for row: Array in [["Dinero sucio que tienes", Sim.euros(c.cash), Color("7a3fc0")], ["Dentro de las máquinas", Sim.euros(c.wash.amount), INK], ["En el banco, limpio", Sim.euros(sim.money), Color("2f8a4a")]]:
		var h := HBoxContainer.new()
		_wash_body.add_child(h)
		_label(h, row[0], 21).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_label(h, row[1], 25, row[2])
	var left := ceili(float(c.wash.amount) / speed)
	_label(_wash_body, "%d máquina%s: %s por minuto.%s" % [c.up.washer, "s" if c.up.washer > 1 else "", Sim.euros(speed * 60), "  Acaban en %d:%02d" % [left / 60, left % 60] if left > 0 else ""], 16, GREY)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	_wash_body.add_child(buttons)
	for n in [1000, 5000, 20000]:
		var b := _button(buttons, "Meter %d €" % (n / 100), func() -> void: request.emit("wash", n))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.disabled = c.cash < n
	var all := _button(buttons, "Meter todo", func() -> void: request.emit("wash", c.cash))
	all.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	all.disabled = c.cash < 1
	_paint(_button(_wash_body, "Volver", func() -> void: closed.emit()), Color("d5d8e0"), INK)


func open_book() -> void:
	_bag.hide()
	_hud.hide()
	_book.show()
	_draw_book()


func book_open() -> bool:
	return _book.visible


const BROWN := Color("4a3520")
const FADED := Color("8a7350")

func _draw_book() -> void:
	_empty(_book_body)
	var c := sim.cellar
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	_book_body.add_child(head)
	_label(head, "El libro del abuelo", 28, BROWN).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for page in ["Plantas", "Vecinos", "Cintas", "Cómo se hace"]:
		_paint(_button(head, page, func() -> void:
			_book_page = page
			_draw_book()), BROWN if page == _book_page else Color("ddc995"), Color.WHITE if page == _book_page else BROWN)
	_paint(_button(head, "X", func() -> void: closed.emit()), Color("b5533c"), Color.WHITE)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(1100, 530)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_book_body.add_child(scroll)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 9)
	scroll.add_child(v)
	match _book_page:
		"Plantas":
			_label(v, "Descubiertas: %d de %d.  Brillantes: %d.  Las recetas se apuntan solas la primera vez que cosechas la planta." % [c.known.size(), Cellar.PLANTS.size(), c.shiny.size()], 16, FADED)
			var grid := GridContainer.new()
			grid.columns = 2
			grid.add_theme_constant_override("h_separation", 10)
			grid.add_theme_constant_override("v_separation", 8)
			v.add_child(grid)
			for k: String in Cellar.PLANTS:
				_book_plant(grid, k)
		"Vecinos": _book_people(v)
		"Cintas": _book_tapes(v)
		_: _wrapped(v, "1.  Elige qué va en cada maceta. Riega y espera.\n2.  Calidad: que no se quede sin agua y pódala a media altura (icono de tijeras). La perfecta se paga un 50 % más.\n3.  Cosecha y guarda las hojas en su estantería.\n4.  En la mesa de embolsar, cada hoja llena una bolsita. Si no se te cae ninguna, te ahorras una de cada cinco.\n5.  Guarda las bolsas y coge solo las que pida cada cliente.\n\nCruces: 2 hojas de una planta y 2 de otra dan 2 semillas de una planta nueva.\n\nSala de blanqueo: metes el dinero sucio y las máquinas lo mandan limpio a tu cuenta, también de noche.\n\nMáquinas: la embolsadora llena bolsitas sola mientras no falten, y el dron corta las plantas maduras.\n\nAyudante: riega, cosecha, vuelve a plantar lo que hayas elegido, hace los cruces que ya sabes y embolsa. Siempre deja %d hojas de cada planta sin tocar. Las semillas básicas las paga con tu dinero sucio.\n\nLimonada especial: lleva una bolsa a la mesita morada, junto al puesto. Da para %d vasos que se pagan mucho mejor. Si viene la policía, escóndela.\n\nEl mayorista pide muchas bolsas de golpe y paga algo menos. Hace falta la bolsa de deporte." % [Cellar.HELP_KEEP, Sim.SPECIAL_GLASSES], 19, BROWN, 1060)


func _paper(parent: Node) -> HBoxContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _style(Color("fbf3d9"), 8, 12, 8))
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(card)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	card.add_child(h)
	return h


func _book_plant(grid: Node, k: String) -> void:
	var c := sim.cellar
	var d: Dictionary = Cellar.PLANTS[k]
	var got := c.known.has(k)
	var h := _paper(grid)
	h.custom_minimum_size.x = 515
	var pic := _picture(h, "p_" + k, Vector2(78, 84))
	if not got:
		pic.modulate = Color(0, 0, 0, 0.55)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -1)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	_label(v, d.name if got or c.recipe_known(k) else "???", 20, BROWN)
	if got:
		_label(v, d.fx, 14, FADED)
	var how := "Semillas en el ordenador viejo"
	if c.recipe_known(k):
		how = "%s + %s" % [Cellar.PLANTS[d.from[0]].name, Cellar.PLANTS[d.from[1]].name]
	elif d.has("secret"):
		how = "Página arrancada. Diario del abuelo: %d de 4" % c.pages().size()
	elif d.has("from"):
		how = "Se cruza con %s y otra más..." % Cellar.PLANTS[d.from[0]].name if c.known.has(d.from[0]) else "Es un cruce de dos plantas"
	elif not c.seed_for_sale(k):
		how = "Te la venderán cuando hagas %d entregas" % d.cred
	_label(v, how, 16, Color("2f6b3c") if got or c.recipe_known(k) else FADED)
	if got:
		_label(v, "Bolsa: %s    Crece en %d s%s" % [Sim.euros(int(d.price * c.worth(k) / 10.0) * 10), d.grow, "    ¡Brillante!" if c.shiny.has(k) else ""], 14, BROWN)
		_label(v, "Tienes: %d semillas, %d hojas, %d bolsas" % [c.seeds.get(k, 0), c.leaf_total(k, sim), c.bags.get(k, 0) + sim.hands.bags.get(k, 0)] + ("    Calidad: %s" % Cellar.grade_name(c.quality[k]) if c.quality.has(k) else ""), 14, BROWN)


func _book_people(v: Node) -> void:
	var c := sim.cellar
	for k: String in Cellar.STORY:
		var d: Dictionary = Cellar.STORY[k]
		var done: int = c.story.get(k, 0)
		if k == "abuelo" and not c.known.has("sol") and done == 0:
			continue
		var h := _paper(v)
		var t := VBoxContainer.new()
		t.add_theme_constant_override("separation", 0)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(t)
		_label(t, d.name if not c.friend(k) or k != "abuelo" else "El abuelo", 21, BROWN)
		if c.friend(k):
			_label(t, d.gift, 16, Color("2f6b3c"))
			if d.page != "":
				_wrapped(t, "Página del diario: " + d.page, 16, BROWN, 880)
		else:
			var step: Array = d.steps[done]
			_wrapped(t, "«%s»" % step[2], 16, BROWN, 880)
			var name_: String = Cellar.PLANTS[step[0]].name if c.known.has(step[0]) else "una planta que aún no conoces"
			_label(t, "Quiere: %d × %s" % [step[1], name_], 16, FADED)
		_label(h, "%d de %d" % [done, d.steps.size()], 20, BROWN).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if c.pages().size() < 4:
		_label(v, "Cada vecino guarda una página del diario del abuelo: %d de 4." % c.pages().size(), 16, FADED)


func _book_tapes(v: Node) -> void:
	var c := sim.cellar
	_wrapped(v, "Escondí cinco cintas por ahí. Cada una guarda un número de la caja fuerte. Aquí van las pistas.", 17, FADED, 1060)
	for i in Cellar.TAPES.size():
		var d: Dictionary = Cellar.TAPES[i]
		var t := VBoxContainer.new()
		_paper(v).add_child(t)
		_label(t, d.name + (": encontrada" if c.tapes.has(i) else ""), 20, Color("2f6b3c") if c.tapes.has(i) else BROWN)
		_wrapped(t, d.text if c.tapes.has(i) else d.hint, 17, BROWN, 1000)
	_label(v, "Caja fuerte: abierta" if c.safe_open else "Números: %d de 5" % c.tapes.size(), 18, BROWN)


func open_tape(i: int, found: int) -> void:
	var left := Cellar.TAPES.size() - found
	_story(Cellar.TAPES[i].name, "Suena la voz del abuelo:\n\n%s\n\n%s" % [Cellar.TAPES[i].text, "Ya tienes los cinco números. Detrás del cuadro del sótano hay una caja fuerte." if left == 0 else "Y al final, un número. Faltan %d cintas. Las pistas están en el libro (tecla %s)." % [left, Keys.label("book")] if left > 1 else "Y al final, un número. Falta una cinta. La pista está en el libro (tecla %s)." % Keys.label("book")], "Guardar la cinta")


func open_safe() -> void:
	_story("La caja fuerte", "Dentro hay %s en billetes viejos, muy doblados, y una regadera dorada con una nota:\n\n«Con esta no se seca nada. Úsala bien, que era de mi abuelo.»\n\nDesde ahora el agua dura el doble, en el huerto y en el sótano." % Sim.euros(Cellar.SAFE_CASH), "Llevártela")


## Sobre recién abierto, a toda pantalla.
func open_packet(cards: Array) -> void:
	_bag.hide()
	pack.open(cards, sim.cellar.packets)


## Un vecino con historia ha recibido lo suyo.
func open_story(d: Dictionary) -> void:
	var s: Dictionary = Cellar.STORY[d.who]
	if d.who == "abuelo":
		_story("El abuelo", "El señor de las gafas prueba el Sol de Limón, empieza a brillar... y se las quita.\n\n«Cuarenta años intentándolo y lo haces tú en un jardín.»\n\n«¿Muerto? ¿Quién te ha dicho eso, tu padre? Me fui a la playa. Allí nadie me pedía que ordenara el trastero.»\n\n«Venga, enséñame en qué has convertido mi sótano.»\n\n%s." % s.gift, "Bajar con él")
	elif d.done:
		_story(d.name, "«Eres de fiar. Esto era de tu abuelo, me pidió que lo guardara.»\n\nPágina del diario (%d de 4):\n%s\n\nY además: %s." % [d.pages, d.page, d.gift.to_lower()], "Guardar la página")
	else:
		_story(d.name, "«Perfecto. Ya te escribiré cuando necesite otra cosa.»\n\nTu fama sube un poco. Le falta%s %d encargo%s para confiar en ti del todo." % ["n" if s.steps.size() - sim.cellar.story[d.who] > 1 else "", s.steps.size() - sim.cellar.story[d.who], "s" if s.steps.size() - sim.cellar.story[d.who] > 1 else ""], "Seguir")


func _build_note() -> void:
	var p := _window(_note, _style(Color("f3e6bf"), 4, 40, 32))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 22)
	p.add_child(v)
	_label(v, "Si lees esto, has encontrado mi sótano.\n\nEn estas macetas crecen plantas que no salen en ningún libro.\nTe dejo dos semillas y mi viejo ordenador.\nCruza las plantas entre sí. Lo apunto todo en mi libro (tecla B).\nHay diez... y otra que nunca me atreví a terminar.\nY he escondido cinco cintas. Las pistas están al final del libro.\n\nTu padre no sabe nada. Que siga así.\n\nEl abuelo", 23, Color("4a3520"))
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
	_build_picture(both)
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
	_button(_settings, "Imagen y pantalla", _show_picture)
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


func _build_picture(parent: Node) -> void:
	_picture_page = VBoxContainer.new()
	_picture_page.custom_minimum_size.x = 640
	_picture_page.add_theme_constant_override("separation", 9)
	parent.add_child(_picture_page)
	_label(_picture_page, "Imagen y pantalla", 34)
	for k: String in ["full", "size", "sharp", "high", "vsync", "limit", "bob"]:
		_options[k] = _button(_picture_page, "", func() -> void:
			screen.toggle(k)
			settings_changed.emit()
			_show_picture())
		_paint(_options[k], Color("dfe3e8"), INK)
	var h := HBoxContainer.new()
	_picture_page.add_child(h)
	_label(h, "Campo de visión", 18).custom_minimum_size.x = 230
	_slider(h, (screen.fov - 55.0) / 40.0, func(x: float) -> void:
		screen.fov = 55.0 + 40.0 * x
		settings_changed.emit())
	_wrapped(_picture_page, "Automática ajusta la nitidez a tu gráfica para que vaya fluido. F11 cambia entre ventana y pantalla completa.", 15, GREY, 620)
	_button(_picture_page, "Volver", _show_settings.bind(true))


func _show_picture() -> void:
	_settings.hide()
	_pause_menu.hide()
	_picture_page.show()
	for k: String in _options:
		_options[k].text = screen.label(k)
	_options.size.disabled = screen.full


func _show_settings(on: bool) -> void:
	_picture_page.hide()
	_settings.visible = on
	_pause_menu.visible = not on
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
	for c: Control in [_shop, _dad, _note, _report, terminal, _phone, _pick, _wash, _book, pack, duel, till, arcade, contract, chest, _pause]:
		c.hide()
	_waiting = ""
	_hud.show()


func busy() -> bool:
	return packing or _shop.visible or _dad.visible or _note.visible or _report.visible or terminal.visible or _phone.visible or _pick.visible or _wash.visible or _book.visible or pack.visible or duel.visible or till.visible or arcade.visible or contract.visible or chest.visible or _pause.visible


func paused() -> bool:
	return _pause.visible or _report.visible or _dad.visible
