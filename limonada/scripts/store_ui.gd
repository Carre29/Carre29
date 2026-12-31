class_name StoreUI
extends Control
## Pantalla de la caja registradora: carta y precios, mejoras y equipo. También elige qué hace cada máquina.

signal request(action: String, arg: Variant)
signal closed

const TABS: Array[String] = ["Carta", "Mejoras", "Equipo"]
const INK := Color("23272e")
const GREY := Color("6d6a61")
const TEAL := Color("14524d")
const CREAM := Color("f6efdd")
const GOLD := Color("f2c230")

var sim: Sim
var machine := -1  # si no es -1, se está eligiendo qué hace esa máquina
var _tab := "Carta"
var _shown := ""
var _money: Label
var _title: Label
var _tabs: HBoxContainer
var _scroll: ScrollContainer
var _body: VBoxContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var dark := ColorRect.new()
	dark.color = Color(0, 0, 0, 0.45)
	dark.set_anchors_preset(PRESET_FULL_RECT)
	add_child(dark)
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", _style(CREAM, 14, 0, 0, TEAL.darkened(0.3), 6))
	box.set_anchors_and_offsets_preset(PRESET_CENTER, PRESET_MODE_MINSIZE)
	box.grow_horizontal = GROW_DIRECTION_BOTH
	box.grow_vertical = GROW_DIRECTION_BOTH
	box.custom_minimum_size = Vector2(1080, 620)
	add_child(box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	box.add_child(v)
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", _style(TEAL, 8, 20, 10))
	v.add_child(bar)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	bar.add_child(h)
	_title = _label(h, "La Limonería", 27, CREAM)
	_tabs = HBoxContainer.new()
	_tabs.size_flags_horizontal = SIZE_EXPAND_FILL
	h.add_child(_tabs)
	for t in TABS:
		var b := _button(_tabs, t, func() -> void: show_tab(t), TEAL.lightened(0.15), CREAM)
		b.name = t
	_money = _label(h, "", 24, GOLD)
	_button(h, "X", func() -> void: closed.emit(), Color("b8453b"), Color.WHITE)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	v.add_child(_scroll)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 18)
	_scroll.add_child(pad)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 9)
	pad.add_child(_body)
	hide()


func _style(c: Color, r: int, mx: int, my: int, line := Color.TRANSPARENT, w := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(r)
	s.border_color = line
	s.set_border_width_all(w)
	s.content_margin_left = mx
	s.content_margin_right = mx
	s.content_margin_top = my
	s.content_margin_bottom = my
	return s


func _label(parent: Node, text: String, font := 18, color := INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l


func _button(parent: Node, text: String, do: Callable, back := GOLD, front := INK) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = FOCUS_NONE
	b.add_theme_font_size_override("font_size", 17)
	b.add_theme_stylebox_override("normal", _style(back, 8, 13, 6))
	b.add_theme_stylebox_override("hover", _style(back.lightened(0.12), 8, 13, 6))
	b.add_theme_stylebox_override("pressed", _style(back.darkened(0.12), 8, 13, 6))
	b.add_theme_stylebox_override("disabled", _style(Color("d9d3c3"), 8, 13, 6))
	for s in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(s, front)
	b.add_theme_color_override("font_disabled_color", Color("9c9686"))
	b.pressed.connect(do)
	b.size_flags_vertical = SIZE_SHRINK_CENTER
	parent.add_child(b)
	return b


func _picture(parent: Node, file: String, area := 62.0, dim := false) -> void:
	var t := TextureRect.new()
	t.texture = load("res://assets/ui/%s.png" % file)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(area, area)
	t.modulate = Color(1, 1, 1, 0.45) if dim else Color.WHITE
	parent.add_child(t)


func _card(parent: Node, back := Color.WHITE) -> HBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _style(back, 10, 14, 6))
	p.size_flags_horizontal = SIZE_EXPAND_FILL
	parent.add_child(p)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	p.add_child(h)
	return h


func _words(parent: Node, big: String, small: String) -> void:
	var v := VBoxContainer.new()
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	v.size_flags_vertical = SIZE_SHRINK_CENTER
	v.add_theme_constant_override("separation", 0)
	parent.add_child(v)
	_label(v, big, 20)
	var l := _label(v, small, 15, GREY)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 160


func open(which := -1) -> void:
	machine = which
	_shown = ""
	show()
	refresh()


func show_tab(t: String) -> void:
	_tab = t
	machine = -1
	_shown = ""
	_scroll.scroll_vertical = 0


func _process(_dt: float) -> void:
	if visible:
		refresh()


func refresh() -> void:
	var s := sim.shop
	_money.text = Sim.euros(sim.money)
	var now := str([_tab, machine, sim.money, s.known, s.price, s.up, s.staff, s.stock, sim.glasses, s.lemons / 50, s.machines.map(func(m: Dictionary) -> Array: return [m.product, m.tray]), roundi(sim.rep * 4)])
	if now == _shown or (_shown != "" and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)):
		return
	_shown = now
	_tabs.visible = machine < 0
	_title.text = "La Limonería" if machine < 0 else "Máquina %d: ¿qué hace?" % (machine + 1)
	for b: Button in _tabs.get_children():
		b.add_theme_stylebox_override("normal", _style(CREAM if String(b.name) == _tab else TEAL.lightened(0.15), 8, 13, 6))
		b.add_theme_color_override("font_color", INK if String(b.name) == _tab else CREAM)
	for c in _body.get_children():
		c.queue_free()
	if machine >= 0:
		_choose(s)
	elif _tab == "Carta":
		_menu(s)
	elif _tab == "Mejoras":
		_upgrades(s)
	else:
		_team(s)


func _choose(s: Store) -> void:
	for k: String in s.known:
		var h := _card(_body, Color("fff3c9") if s.machines[machine].product == k else Color.WHITE)
		_picture(h, "z_" + k)
		_words(h, Store.PRODUCTS[k].name, "%d limones y %d segundos cada una. En la nevera: %d" % [Store.PRODUCTS[k].lemons, roundi(Store.PRODUCTS[k].time / (1.0 + 0.35 * s.up.speed)), s.have(k, sim)])
		if s.machines[machine].product == k:
			_label(h, "Haciendo esto", 17, TEAL).size_flags_vertical = SIZE_SHRINK_CENTER
		else:
			_button(h, "Hacer esto", func() -> void:
				request.emit("store_set", [machine, k])
				closed.emit())
	_label(_body, "Las recetas nuevas se compran en la caja de la tienda.", 15, GREY)


func _menu(s: Store) -> void:
	_label(_body, "Limones en el almacén: %d de %d" % [s.lemons, s.storage()], 17, GREY)
	for k: String in Store.PRODUCTS:
		var d: Dictionary = Store.PRODUCTS[k]
		var has: bool = s.known.has(k)
		var h := _card(_body, Color.WHITE if has else Color("ebe4d2"))
		_picture(h, "z_" + k, 62, not has)
		if not has:
			_words(h, d.name, "%d limones cada una. Se vende a unos %s" % [d.lemons, Sim.euros(d.price)])
			_button(h, "Comprar receta  %s" % Sim.euros(d.recipe), func() -> void: request.emit("store_recipe", k)).disabled = sim.money < d.recipe
			continue
		var made: bool = range(s.machine_count()).any(func(i: int) -> bool: return s.machines[i].product == k)
		var want := s.demand(k, sim)
		_words(h, d.name, "Nevera: %d de %d.  %s.  %s" % [s.have(k, sim), s.display(), "La hace una máquina" if made else "Ninguna máquina la hace", "La compra casi todo el mundo" if want > 0.85 else "La compra bastante gente" if want > 0.55 else "La compra poca gente" if want > 0.15 else "Nadie paga tanto"])
		_button(h, " − ", func() -> void: request.emit("store_price", [k, -20]), Color("e2dbc8"))
		var p := _label(h, Sim.euros(s.price[k]), 22, TEAL if want > 0.55 else Color("b8453b"))
		p.custom_minimum_size.x = 84
		p.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		p.size_flags_vertical = SIZE_SHRINK_CENTER
		_button(h, " + ", func() -> void: request.emit("store_price", [k, 20]), Color("e2dbc8"))


func _upgrades(s: Store) -> void:
	for k: String in Store.UPGRADES:
		var d: Dictionary = Store.UPGRADES[k]
		var h := _card(_body)
		_picture(h, {"machine": "maquina_zumo", "speed": "maquina_zumo", "rows": "sapling", "storage": "caja_limones", "display": "nevera_tienda", "deco": "mesa_tienda"}[k])
		_words(h, d.name, d.desc)
		_label(h, "%d de %d" % [s.up[k], d.cost.size()], 18, GREY).size_flags_vertical = SIZE_SHRINK_CENTER
		var c := s.cost(k)
		_button(h, "Completo" if c < 0 else "Comprar  %s" % Sim.euros(c), func() -> void: request.emit("store_up", k)).disabled = c < 0 or sim.money < c


func _team(s: Store) -> void:
	_label(_body, "Cobran cada noche. Tus jardineros de casa siguen allí, y sus limones vienen al almacén.", 16, GREY)
	for k: String in Store.STAFF:
		var d: Dictionary = Store.STAFF[k]
		var h := _card(_body)
		_words(h, d.name, "%s Sueldo: %s al día." % [d.desc, Sim.euros(d.wage)])
		_label(h, "%d de %d" % [s.staff[k], d.max], 20).size_flags_vertical = SIZE_SHRINK_CENTER
		if s.staff[k] > 0:
			_button(h, "Despedir", func() -> void: request.emit("store_fire", k), Color("e2dbc8"))
		_button(h, "Contratar  %s" % Sim.euros(d.hire), func() -> void: request.emit("store_hire", k)).disabled = s.staff[k] >= d.max or sim.money < d.hire
