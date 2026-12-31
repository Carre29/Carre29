class_name FactoryView
extends Node3D
## Dibuja el taller y permite diseñarlo desde arriba, con el ratón.

signal closed

const AT := Vector3(-300, 0, 160)
const ENTRY := Vector3(0.0, 0.02, 4.4)
const EXIT := Vector3(0.0, 1.2, 5.35)
const PANEL := Vector3(2.2, 1.35, 5.3)
const FLY := 0.8
const TOP := 0.47  # altura de la cinta

var sim: Sim
var sounds: Sounds
var ask: Callable  # pide una acción a las reglas
var camera := Camera3D.new()
var tool := ""  # pieza elegida; "quitar" para borrar
var turn := 1
var _on := false
var _leaving := false
var _t := 0.0
var _from: Transform3D
var _shown := []  # lo dibujado en cada casilla
var _nodes: Array = []
var _items := {}
var _roof: Node3D
var _screen: Label3D
var _ghost: Node3D
var _ghost_is := ""
var _mark: MeshInstance3D
var _hover := -1
var _paint := -1  # última casilla pintada al arrastrar
var _erase := false
var _ui: CanvasLayer
var _money: Label
var _help: Label
var _buttons := {}
var _warn: Array[Sprite3D] = []


func _ready() -> void:
	position = AT
	var wall := Props.color(Color(0.80, 0.80, 0.76))
	var steel := Props.color(Color(0.36, 0.42, 0.48), 0.5)
	Props.box(self, Vector3(13, 0.2, 11), Vector3(0, -0.1, 0), Props.color(Color(0.30, 0.32, 0.35)))
	Props.wall(self, Vector3(16, 1, 14), Vector3(0, -0.5, 0))
	for s in [-1, 1]:
		Props.box(self, Vector3(13, 3.6, 0.15), Vector3(0, 1.8, 5.5 * s), wall)
		Props.box(self, Vector3(13, 0.9, 0.18), Vector3(0, 0.45, 5.5 * s), steel)
		Props.wall(self, Vector3(13, 4, 0.4), Vector3(0, 2, 5.6 * s))
		Props.box(self, Vector3(0.15, 3.6, 11), Vector3(6.5 * s, 1.8, 0), wall)
		Props.box(self, Vector3(0.18, 0.9, 11), Vector3(6.5 * s, 0.45, 0), steel)
		Props.wall(self, Vector3(0.4, 4, 11), Vector3(6.6 * s, 2, 0))
	# Suelo de trabajo con la cuadrícula pintada
	Props.box(self, Vector3(Factory.W, 0.012, Factory.H), Vector3(0, 0.006, 0), Props.color(Color(0.40, 0.43, 0.46)))
	var line := Props.color(Color(0.95, 0.75, 0.15))
	for x in Factory.W + 1:
		Props.box(self, Vector3(0.025, 0.004, Factory.H), Vector3(x - Factory.W / 2.0, 0.014, 0), line)
	for z in Factory.H + 1:
		Props.box(self, Vector3(Factory.W, 0.004, 0.025), Vector3(0, 0.014, z - Factory.H / 2.0), line)
	_roof = Node3D.new()
	add_child(_roof)
	Props.box(_roof, Vector3(13, 0.15, 11), Vector3(0, 3.65, 0), steel)
	for x in [-3.6, 0.0, 3.6]:
		Props.make("props/lampara_techo", _roof, Vector3(x, 3.5, 0))
		var o := OmniLight3D.new()
		o.position = Vector3(x, 2.75, 0)
		o.light_color = Color(1.0, 0.95, 0.86)
		o.light_energy = 0.95
		o.omni_range = 7.5
		o.shadow_enabled = x == 0.0
		add_child(o)
	Props.make("props/persiana", self, Vector3(EXIT.x, 0, 5.40), PI)
	Props.box(self, Vector3(1.5, 1.0, 0.06), PANEL + Vector3(0, 0, 0.08), Props.color(Color(0.12, 0.30, 0.55)))
	var plan := Props.label(self, "PLANOS", PANEL + Vector3(0, 0.30, 0.04), 50, Color(0.9, 0.96, 1.0), false)
	plan.rotation.y = PI
	plan.shaded = false
	for i in 3:
		Props.box(self, Vector3(1.1 - i * 0.2, 0.02, 0.01), PANEL + Vector3(0, 0.05 - i * 0.16, 0.045), Props.color(Color(0.65, 0.80, 0.95)))
	Props.box(self, Vector3(3.6, 1.2, 0.08), Vector3(0, 2.35, -5.38), Props.color(Color(0.03, 0.09, 0.06)))
	_screen = Props.label(self, "", Vector3(0, 2.35, -5.33), 40, Color(0.55, 1.0, 0.68), false)
	_screen.shaded = false
	for i in Factory.W * Factory.H:
		_shown.append("")
		_nodes.append(null)
		_warn.append(Garden.icon(self, spot(i) + Vector3(0, 1.9, 0), 0.42))
	_mark = Props.box(self, Vector3(0.98, 0.03, 0.98), Vector3.ZERO, Props.color(Color(1.0, 0.95, 0.5)))
	_mark.hide()
	camera.fov = 46
	camera.near = 0.05
	add_child(camera)
	_build_ui()


static func environment() -> Environment:
	var e := CellarView.environment()
	e.ambient_light_color = Color(0.90, 0.93, 1.0)
	e.ambient_light_energy = 0.55
	return e


static func spot(i: int) -> Vector3:
	return Vector3(i % Factory.W - Factory.W / 2.0 + 0.5, 0, i / Factory.W - Factory.H / 2.0 + 0.5)


# Los modelos miran a +Z; dir 0 es -Z.
static func angle(dir: int) -> float:
	return PI - dir * PI / 2


func update(dt: float) -> void:
	var f := sim.factory
	var now := Time.get_ticks_msec() / 1000.0
	for i in f.cells.size():
		var c: Dictionary = f.cells[i]
		var key: String = "" if c.is_empty() else c.type + str(c.dir)
		if key != _shown[i]:
			_shown[i] = key
			if _nodes[i]:
				_nodes[i].queue_free()
				_nodes[i] = null
			if key != "":
				_nodes[i] = Props.make("props/f_" + c.type, self, spot(i), angle(c.dir))
				Props.wall(_nodes[i], Vector3(0.95, 1.4, 0.95), Vector3(0, 0.7, 0))
		if _nodes[i]:
			var busy: bool = c.type not in ["cinta", "divisor", "salida"] and (c.t > 0.0)
			_nodes[i].scale = Vector3(1, 1.0 + (0.018 * sin(now * 26.0 + i) if busy else 0.0), 1)
		Garden.show_icon(_warn[i], "aviso" if f.trouble(i, sim) != "" else "", now)
	_draw_items(f)
	_screen.text = "%d botellas por minuto\n%s ganados     Cajas de limones: %d" % [f.per_minute(), Sim.euros(f.earned), sim.store]
	if _on:
		_fly(dt)


# Cada cosa que va por las cintas tiene su propio modelo, que se mueve suave.
func _draw_items(f: Factory) -> void:
	var seen := {}
	for i in f.cells.size():
		var c: Dictionary = f.cells[i]
		if c.is_empty():
			continue
		var belt: bool = c.type in ["cinta", "divisor"]
		var it: Dictionary = c.item if belt else c.out
		if it.is_empty():
			continue
		seen[it.id] = true
		var look: String = it.kind + str(it.flavor) + str(it.label)
		if not _items.has(it.id) or _items[it.id].look != look:
			if _items.has(it.id):
				_items[it.id].node.queue_free()
			_items[it.id] = {"node": _model(it), "look": look}
		var mid := spot(i) + Vector3(0, TOP, 0)
		var go := Vector3(Factory.STEP[c.dir].x, 0, Factory.STEP[c.dir].y) * 0.5
		var came := Vector3(Factory.STEP[it.from].x, 0, Factory.STEP[it.from].y) * 0.5
		var at := mid + go * 0.96
		if belt:
			at = (mid - came).lerp(mid, c.t * 2.0) if c.t < 0.5 else mid.lerp(mid + go, (c.t - 0.5) * 2.0)
		_items[it.id].node.position = at
	for id: int in _items.keys():
		if not seen.has(id):
			_items[id].node.queue_free()
			_items.erase(id)


func _model(it: Dictionary) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	var what: String = "i_" + it.kind + ("_sabor" if it.flavor else "")
	Props.make("props/" + what, n, Vector3.ZERO, 0.0, 1.5)
	if it.label:
		Props.make("props/i_etiqueta", n, Vector3.ZERO, 0.0, 1.5)
	return n


# ----------------------------------------------------------- Diseñar desde arriba ---

func _build_ui() -> void:
	_ui = CanvasLayer.new()
	add_child(_ui)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(root)
	_help = Label.new()
	_help.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 14)
	_help.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_help.add_theme_font_size_override("font_size", 20)
	_help.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.08))
	_help.add_theme_constant_override("outline_size", 9)
	root.add_child(_help)
	_money = Label.new()
	_money.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT, Control.PRESET_MODE_MINSIZE, 20)
	_money.add_theme_font_size_override("font_size", 28)
	_money.add_theme_color_override("font_color", Color("8fe388"))
	_money.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.08))
	_money.add_theme_constant_override("outline_size", 9)
	root.add_child(_money)
	var x := _button(root, "X", 24)
	x.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 20)
	x.pressed.connect(close)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _style(Color(0.09, 0.10, 0.12, 0.88), 14, 10))
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 12)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.add_child(panel)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 7)
	panel.add_child(h)
	for k: String in Factory.PIECES.keys() + ["quitar"]:
		var b := _button(h, "", 13)
		b.custom_minimum_size = Vector2(112, 104)
		b.pressed.connect(func() -> void: _choose("" if tool == k else k))
		var v := VBoxContainer.new()
		v.set_anchors_preset(Control.PRESET_FULL_RECT)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_theme_constant_override("separation", -2)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(v)
		if k != "quitar":
			var pic := TextureRect.new()
			pic.texture = load("res://assets/ui/f_%s.png" % k)
			pic.custom_minimum_size = Vector2(0, 58)
			pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			v.add_child(pic)
		for text: String in (["Quitar", "sin coste"] if k == "quitar" else [Factory.PIECES[k].name, Sim.euros(Factory.PIECES[k].cost)]):
			var l := Label.new()
			l.text = text
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.add_theme_font_size_override("font_size", 13)
			l.add_theme_color_override("font_color", Color("23272e"))
			v.add_child(l)
		_buttons[k] = b
	_ui.hide()


func _style(c: Color, r: int, m: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(r)
	s.set_content_margin_all(m)
	return s


func _button(parent: Node, text: String, size: int) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", size)
	for s: Array in [["normal", Color("e7eaee")], ["hover", Color("ffffff")], ["pressed", Color("f2c230")]]:
		b.add_theme_stylebox_override(s[0], _style(s[1], 9, 8))
	for s in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(s, Color("23272e"))
	parent.add_child(b)
	return b


func _choose(k: String) -> void:
	tool = k
	for name_: String in _buttons:
		_buttons[name_].add_theme_stylebox_override("normal", _style(Color("f2c230") if name_ == tool else Color("e7eaee"), 9, 8))


func open(eye: Camera3D) -> void:
	_from = global_transform.affine_inverse() * eye.global_transform
	camera.environment = eye.environment
	camera.transform = _from
	camera.make_current()
	_on = true
	_leaving = false
	_t = 0.0
	_choose("")


func active() -> bool:
	return _on


func close() -> void:
	if not _on or _leaving:
		return
	_leaving = true
	_t = 0.0
	_ui.hide()
	_mark.hide()
	_drop_ghost()


func _fly(dt: float) -> void:
	_t += dt
	var above := Transform3D(Basis(), Vector3(0, 9.0, 1.9)).looking_at(Vector3(0, 0, 0.55), Vector3(0, 0, -1))
	var k := smoothstep(0.0, 1.0, clampf(_t / FLY, 0.0, 1.0))
	camera.transform = _from.interpolate_with(above, 1.0 - k if _leaving else k)
	_roof.visible = camera.position.y < 3.2
	if _t < FLY:
		return
	if _leaving:
		_on = false
		_roof.show()
		closed.emit()
		return
	_ui.show()
	_money.text = Sim.euros(sim.money)
	var c: Dictionary = sim.factory.cells[_hover] if _hover >= 0 else {}
	var text := "Elige una pieza y colócala con el clic.   R: girar   Clic derecho: quitar"
	if tool == "quitar":
		text = "Haz clic en una pieza para quitarla. Te devuelven lo que costó"
	elif tool != "":
		text = Factory.PIECES[tool].desc + "   R: girar"
	if not c.is_empty():
		var why := sim.factory.trouble(_hover, sim)
		text = "%s: %s" % [Factory.PIECES[c.type].name, why if why != "" else "va bien"]
	_help.text = text + "\n%d botellas por minuto" % sim.factory.per_minute()
	_mark.visible = _hover >= 0
	if _hover >= 0:
		_mark.position = spot(_hover) + Vector3(0, 0.02, 0)
	_draw_ghost()


func _drop_ghost() -> void:
	if _ghost:
		_ghost.queue_free()
		_ghost = null
	_ghost_is = ""


# La pieza elegida, flotando sobre la casilla.
func _draw_ghost() -> void:
	var want := tool if tool not in ["", "quitar"] and _hover >= 0 else ""
	if want != _ghost_is:
		_drop_ghost()
		_ghost_is = want
		if want != "":
			_ghost = Props.make("props/f_" + want, self)
	if _ghost:
		_ghost.position = spot(_hover) + Vector3(0, 0.35, 0)
		_ghost.rotation.y = angle(turn)


func _unhandled_input(e: InputEvent) -> void:
	if not _on or _leaving or _t < FLY:
		return
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_R:
		# Gira lo que hay debajo o, si llevas una pieza, la pieza.
		if tool in ["", "quitar"] and _hover >= 0 and not sim.factory.cells[_hover].is_empty():
			var c: Dictionary = sim.factory.cells[_hover]
			ask.call("fac_place", [_hover, c.type, (c.dir + 1) % 4])
		else:
			turn = (turn + 1) % 4
		sounds.play("soltar")
		get_viewport().set_input_as_handled()
	elif e is InputEventMouse:
		_hover = _cell_at(e.position)
		if e is InputEventMouseButton:
			if e.button_index == MOUSE_BUTTON_RIGHT and e.pressed:
				_remove(_hover)
			elif e.button_index == MOUSE_BUTTON_LEFT:
				_paint = -1
				if e.pressed:
					_use(_hover)
		elif e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT and _paint >= 0 and _hover >= 0 and _hover != _paint:
			_drag_to(_hover)
		get_viewport().set_input_as_handled()


func _cell_at(at: Vector2) -> int:
	var a := camera.project_ray_origin(at)
	var d := camera.project_ray_normal(at)
	var p := to_local(a + d * ((AT.y - a.y) / d.y))
	return Factory.cell(floori(p.x + Factory.W / 2.0), floori(p.z + Factory.H / 2.0))


func _use(i: int) -> void:
	if i < 0 or tool == "":
		return
	if tool == "quitar":
		_remove(i)
		return
	ask.call("fac_place", [i, tool, turn])
	sounds.play("caja")
	_paint = i


func _remove(i: int) -> void:
	if i >= 0 and not sim.factory.cells[i].is_empty():
		ask.call("fac_remove", i)
		sounds.play("recoger")


# Arrastrando con la cinta se dibuja el camino: cada tramo apunta al siguiente.
func _drag_to(i: int) -> void:
	if tool == "quitar":
		_remove(i)
		_paint = i
		return
	if tool != "cinta":
		return
	for d in 4:
		if Factory.ahead(_paint, d) == i:
			turn = d
			if sim.factory.cells[_paint].get("type", "") == "cinta":
				ask.call("fac_place", [_paint, "cinta", d])
			# Al llegar a otra máquina, el camino termina ahí.
			if sim.factory.cells[i].get("type", "cinta") == "cinta":
				ask.call("fac_place", [i, "cinta", d])
				sounds.play("soltar")
				_paint = i
			else:
				_paint = -1
			return
	_paint = i
