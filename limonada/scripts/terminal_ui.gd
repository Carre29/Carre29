class_name TerminalUI
extends Control
## El ordenador viejo del sótano (pedidos y mercado negro) y la mesa de cruces.

signal request(action: String, arg: Variant)
signal closed

const GREEN := Color("8dffb0")
const DIM := Color("4f9a6a")
const BACK := Color("07130c")
const TABS: Array[String] = ["Pedidos", "Comprar"]
const CROSS := "Cruces"  # pantalla propia de la mesa de cruces

var sim: Sim
var _tabs := {}
var _tab := "Pedidos"
var _body: VBoxContainer
var _cash: Label
var _title: Label
var _drawn := ""
var _timers := {}
var _mix: Array[String] = []
var _cart := {}
var _foot: VBoxContainer  # carrito, fijo abajo


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var th := Theme.new()
	th.default_font_size = 19
	th.set_color("font_color", "Label", GREEN)
	for s: Array in [["normal", Color("12301e")], ["hover", Color("1d4c2f")], ["pressed", Color("2b6d44")], ["disabled", Color("0c1a12")], ["focus", Color(0, 0, 0, 0)]]:
		th.set_stylebox(s[0], "Button", _style(s[1], DIM if s[0] != "focus" else s[1], 14, 7))
	for s in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		th.set_color(s, "Button", GREEN)
	th.set_color("font_disabled_color", "Button", Color("35563f"))
	theme = th
	var center := CenterContainer.new()
	center.set_anchors_preset(PRESET_FULL_RECT)
	add_child(center)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", _style(Color("b9ad8d"), Color("8f8468"), 22, 22))
	center.add_child(frame)
	var screen := PanelContainer.new()
	screen.custom_minimum_size = Vector2(1000, 560)
	screen.add_theme_stylebox_override("panel", _style(BACK, Color("20462f"), 24, 18))
	frame.add_child(screen)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	screen.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	v.add_child(head)
	for t in TABS:
		_tabs[t] = _button(head, t, open.bind(t))
	_title = _label(head, "Mesa de cruces", 24)
	_cash = _label(head, "", 19)
	_cash.size_flags_horizontal = SIZE_EXPAND_FILL
	_cash.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_button(head, "X", func() -> void: closed.emit())
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 10)
	scroll.add_child(_body)
	_foot = VBoxContainer.new()
	v.add_child(_foot)


func _style(back: Color, line: Color, mx: int, my: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = back
	s.border_color = line
	s.set_border_width_all(1)
	s.set_corner_radius_all(5)
	s.content_margin_left = mx
	s.content_margin_right = mx
	s.content_margin_top = my
	s.content_margin_bottom = my
	return s


func _label(parent: Node, text: String, size := 19, color := GREEN) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l


func _button(parent: Node, text: String, do: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(do)
	parent.add_child(b)
	return b


func open(tab: String) -> void:
	_tab = tab
	_cart.clear()
	_drawn = ""
	show()
	refresh()


# Solo se rehace la página cuando cambia algo: si no, los botones
# desaparecerían a mitad de un clic.
func refresh() -> void:
	var c := sim.cellar
	_cash.text = "Sucio: %s   Limpio: %s  " % [Sim.euros(c.cash), Sim.euros(sim.money)]
	for t: String in _tabs:
		_tabs[t].text = "[ %s ]" % t if t == _tab else t
		_tabs[t].visible = _tab != CROSS
	_title.visible = _tab == CROSS
	var ids := c.orders.map(func(o: Dictionary) -> Array: return [o.id, o.accepted, o.pos == Cellar.PLACES[o.place].pos])
	var now := str([_tab, ids, c.cash, sim.money, c.seeds, c.leaves, c.bags, c.bags_empty, c.known, c.up, c.delivered, _mix, _cart, c.packets, c.shiny, c.machines])
	if now != _drawn and (_drawn == "" or not (Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or get_viewport().gui_get_focus_owner() is LineEdit)):
		_drawn = now
		_timers.clear()
		for box: Node in [_body, _foot]:
			for n in box.get_children():
				box.remove_child(n)
				n.queue_free()
		match _tab:
			"Pedidos": _orders(c)
			"Comprar": _shop(c)
			CROSS: _cross(c)
	for o in c.orders:
		if _timers.has(o.id):
			_timers[o.id].text = clock(o.t)


static func clock(t: float) -> String:
	return "%d:%02d" % [int(t) / 60, int(t) % 60]


func _card(parent: Node) -> HBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _style(Color("0b1f14"), Color("1f4a30"), 14, 10))
	p.size_flags_horizontal = SIZE_EXPAND_FILL
	parent.add_child(p)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	p.add_child(h)
	return h


func _icon(parent: Node, plant: String, size := 72.0, dark := false) -> void:
	_picture(parent, "p_" + plant, size, dark)


func _picture(parent: Node, file: String, size := 72.0, dark := false) -> void:
	var t := TextureRect.new()
	t.texture = load("res://assets/ui/%s.png" % file)
	t.custom_minimum_size = Vector2(size, size)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.modulate = Color(0, 0, 0, 0.75) if dark else Color.WHITE
	parent.add_child(t)


func _text(parent: Node, big: String, small: String) -> void:
	var v := VBoxContainer.new()
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	v.size_flags_vertical = SIZE_SHRINK_CENTER
	v.add_theme_constant_override("separation", 0)
	parent.add_child(v)
	_label(v, big, 21)
	if small != "":
		var l := _label(v, small, 16, DIM)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 150


func _orders(c: Cellar) -> void:
	if c.up.runner > 0:
		var r := _card(_body)
		_picture(r, "repartidor", 60)
		_text(r, "Repartidor: %s" % ("trabajando" if c.machines.runner else "descansando"), "Lleva los pedidos normales con las bolsas de la estantería y se queda el 20 %.")
		_button(r, "Que descanse" if c.machines.runner else "A trabajar", func() -> void: request.emit("machine", "runner")).size_flags_vertical = SIZE_SHRINK_CENTER
	if c.orders.is_empty():
		_label(_body, "No hay mensajes." if c.stats.picked > 0 else "No hay mensajes. Cosecha algo y se correrá la voz.", 20, DIM)
	for o in c.orders:
		var h := _card(_body)
		_icon(h, o.plant)
		var who: String = o.get("who", "")
		_text(h, "%d × %s   %s" % [o.qty, Cellar.PLANTS[o.plant].name, Sim.euros(c.pay_for(o))], (Cellar.who_name(who) + ". " if who != "" else "") + Cellar.PLACES[o.place].name)
		_timers[o.id] = _label(h, clock(o.t), 20, DIM)
		if o.has("runner"):
			_label(h, "Lo lleva tu repartidor", 19)
		elif o.accepted:
			_label(h, "Te espera" if o.pos == Cellar.PLACES[o.place].pos else "De camino", 19)
		else:
			_button(h, "Aceptar", func() -> void: request.emit("accept", o.id))
			_button(h, "No", func() -> void: request.emit("reject", o.id))


func _shop(c: Cellar) -> void:
	if c.packets > 0:
		_packs(c)
	# Solo sale lo que se puede comprar hoy, por apartados.
	var later := 0
	var groups := [["Semillas", []], ["Sobres sorpresa", ["packet"]], ["Material", ["bags", "pot", "phone", "sack"]], ["Mejorar el cultivo", ["lamp", "drip", "fan", "rack", "room"]], ["Máquinas y ayuda", ["helper", "planter", "trimmer", "cutter", "packer", "runner", "washer"]]]
	for k: String in Cellar.PLANTS:
		if c.seed_for_sale(k):
			groups[0][1].append("seed:" + k)
		elif Cellar.PLANTS[k].has("seed"):
			later += 1
	for g: Array in groups:
		var list: Array = g[1].filter(func(k: String) -> bool: return c.cost(k) >= 0)
		later += g[1].filter(func(k: String) -> bool: return not k.begins_with("seed:") and c.locked(k) != "").size()
		if list.is_empty():
			continue
		_label(_body, g[0], 20)
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 10)
		grid.add_theme_constant_override("v_separation", 10)
		_body.add_child(grid)
		for k: String in list:
			var h := _card(grid)
			if k.begins_with("seed:"):
				var plant := k.trim_prefix("seed:")
				_icon(h, plant, 60)
				_text(h, Cellar.PLANTS[plant].name, "Tienes: %d" % c.seeds.get(plant, 0))
			else:
				_picture(h, {"packet": "sobre", "bags": "bolsa", "pot": "maceta", "lamp": "foco", "drip": "can", "phone": "movil", "room": "sala", "helper": "ayudante", "packer": "embolsadora", "runner": "repartidor", "washer": "lavadora", "cutter": "brazo_recoger", "fan": "ventilador", "rack": "estanteria", "trimmer": "brazo_podar", "planter": "brazo_sembrar", "sack": "mochila"}[k], 60)
				var levels: int = Cellar.MARKET[k].cost.size()
				_text(h, "Tres semillas al azar" if k == "packet" else Cellar.MARKET[k].name, "Brillantes: %d de %d" % [c.shiny.size(), Cellar.PLANTS.size() - 1] if k == "packet" else "Tienes: %d" % c.bags_empty if k == "bags" else Cellar.MARKET[k].get("desc", "") + ("  (%d de %d)" % [c.up[k], levels] if levels > 1 else ""))
			_buy(h, c, k)
	if later > 0:
		_label(_body, "Habrá más cosas cuando hagas más entregas y llenes el sótano de macetas.", 16, DIM)
	_summary(c)


# Se elige con + y −; no se paga nada hasta pulsar Comprar.
func _buy(h: Node, c: Cellar, item: String) -> void:
	var cost := c.cost(item)
	var n: int = _cart.get(item, 0)
	_label(h, Sim.euros(cost), 18)
	var less := _button(h, "−", _change.bind(item, -1))
	less.disabled = n == 0
	var many := LineEdit.new()
	GameUI._amount_box(many, n, func(want: int) -> void: _set_amount(item, want))
	many.size_flags_vertical = SIZE_SHRINK_CENTER
	h.add_child(many)
	var more := _button(h, "+", _change.bind(item, 1))
	more.disabled = _with(item, 1).is_empty()
	for b in [less, more]:
		b.size_flags_vertical = SIZE_SHRINK_CENTER


# Carrito con un cambio, o vacío si no se puede.
func _with(item: String, n: int) -> Dictionary:
	var cart := _cart.duplicate()
	cart[item] = cart.get(item, 0) + n
	return cart if sim.cellar.cart_total(cart) >= 0 else {}


# Cantidad escrita a mano: la que pides, o la mayor que se venda.
func _set_amount(item: String, n: int) -> void:
	_cart.erase(item)
	while n > 0 and _with(item, n).is_empty():
		n -= 1
	if n > 0:
		_cart = _with(item, n)
	_drawn = ""
	refresh()


func _change(item: String, n: int) -> void:
	if _cart.get(item, 0) + n <= 0:
		_cart.erase(item)
	elif not _with(item, n).is_empty():
		_cart = _with(item, n)
	refresh()


func _summary(c: Cellar) -> void:
	var total := maxi(0, c.cart_total(_cart))
	var left := c.cash + sim.money - total
	var h := _card(_foot)
	_text(h, "Total: %s" % Sim.euros(total), "Se paga primero con el dinero sucio")
	var after := _label(h, "Te quedarán %s" % Sim.euros(left) if left >= 0 else "Te faltan %s" % Sim.euros(-left), 23, GREEN if left >= 0 else Color("ff7b6b"))
	after.size_flags_vertical = SIZE_SHRINK_CENTER
	var empty := _button(h, "Vaciar", func() -> void:
		_cart.clear()
		refresh())
	empty.disabled = _cart.is_empty()
	var pay := _button(h, "Comprar", func() -> void:
		request.emit("market_cart", _cart.duplicate())
		_cart.clear()
		refresh())
	pay.disabled = _cart.is_empty() or left < 0
	for b in [empty, pay]:
		b.size_flags_vertical = SIZE_SHRINK_CENTER


func _cross(c: Cellar) -> void:
	# Recetas que ya sabes: un botón y listo.
	for k: String in Cellar.PLANTS:
		if not c.recipe_known(k):
			continue
		var from: Array = Cellar.PLANTS[k].from
		var r := _card(_body)
		_icon(r, from[0], 44)
		_label(r, "+", 21).size_flags_vertical = SIZE_SHRINK_CENTER
		_icon(r, from[1], 44)
		_label(r, "=", 21).size_flags_vertical = SIZE_SHRINK_CENTER
		_icon(r, k, 44)
		_text(r, Cellar.PLANTS[k].name, "Hojas: %d y %d.   Semillas que tienes: %d" % [c.leaves.get(from[0], 0), c.leaves.get(from[1], 0), c.seeds.get(k, 0)])
		var b := _button(r, "Hacer 2 semillas", func() -> void: request.emit("cross", from.duplicate()))
		b.disabled = from.any(func(f: String) -> bool: return c.leaves.get(f, 0) < Cellar.CROSS_LEAVES)
		b.size_flags_vertical = SIZE_SHRINK_CENTER
	_label(_body, "Probar un cruce nuevo: elige dos plantas. Gasta %d hojas de cada una de la estantería." % Cellar.CROSS_LEAVES, 19)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_body.add_child(row)
	for k: String in Cellar.PLANTS:
		if not Cellar.PLANTS[k].has("seed") or not c.known.has(k):
			continue
		var h := _card(row)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = SIZE_EXPAND_FILL
		h.add_child(v)
		_icon(v, k, 110)
		_label(v, Cellar.PLANTS[k].name, 19).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_label(v, "Hojas: %d" % c.leaves.get(k, 0), 16, DIM).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_button(v, "Elegida" if _mix.has(k) else "Elegir", _pick.bind(k))
	if _mix.size() == 2:
		var out := Cellar.hybrid(_mix[0], _mix[1])
		var h := _card(_body)
		_icon(h, out, 90, not c.known.has(out))
		_text(h, "2 semillas de %s" % (Cellar.PLANTS[out].name if c.known.has(out) else "???"), "")
		var b := _button(h, "Cruzar", func() -> void: request.emit("cross", _mix.duplicate()))
		b.disabled = _mix.any(func(k: String) -> bool: return c.leaves.get(k, 0) < Cellar.CROSS_LEAVES)
		b.size_flags_vertical = SIZE_SHRINK_CENTER


func _pick(k: String) -> void:
	if _mix.has(k):
		_mix.erase(k)
	else:
		_mix.append(k)
		if _mix.size() > 2:
			_mix.pop_front()
	refresh()


# Sobres ya comprados, arriba del todo para abrirlos.
func _packs(c: Cellar) -> void:
	var h := _card(_body)
	_picture(h, "sobre", 70)
	_text(h, "Sobres por abrir: %d" % c.packets, "Con suerte sale una BRILLANTE: esa planta se paga un 10 % más, para siempre.")
	_button(h, "¡Abrir!", func() -> void: request.emit("open_packet", null)).size_flags_vertical = SIZE_SHRINK_CENTER
