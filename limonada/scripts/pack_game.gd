class_name PackGame
extends Node3D
## Minijuego de la mesa: la cámara baja a la mesa, eliges flor y cantidad,
## arrastras cada una a su bolsita y pasas la selladora.

signal done(plant: String, amount: int, clean: bool)
signal closed

const TABLE := CellarView.AT + CellarView.PACK + Vector3(0, 0.885, 0)
const MOST := 5  # bolsas en la mesa; si pides más, cada una vale por varias
const FLY := 0.85

var sim: Sim
var sounds: Sounds
var phase := ""  # "", "choose", "fill", "seal", "out"
var plant := ""
var amount := 1
var camera := Camera3D.new()
var _from: Transform3D
var _t := 0.0
var _leaving := false
var _piles := {}  # planta: {node, label, at}
var _flowers: Array[Dictionary] = []  # {node, home, bag}
var _bags: Array[Dictionary] = []  # {node, at, full, shut}
var _sealer: Node3D
var _track: Node3D
var _held := -1  # flor en la mano; -2 es la selladora
var _mouse := Vector3.ZERO  # sobre la mesa
var _misses := 0
var _ui: CanvasLayer
var _title: Label
var _panel: PanelContainer
var _name: Label
var _count: Label
var _go: Button


func _ready() -> void:
	# Girada para que la derecha de la pantalla sea +X.
	position = TABLE
	rotation.y = PI
	camera.fov = 50
	camera.near = 0.02
	add_child(camera)
	Props.box(self, Vector3(1.62, 0.012, 0.72), Vector3(0, -0.004, 0), Props.color(Color(0.10, 0.30, 0.27)))
	for i in 9:
		Props.box(self, Vector3(0.003, 0.001, 0.70), Vector3(-0.72 + i * 0.18, 0.003, 0), Props.color(Color(0.20, 0.45, 0.40)))
	for i in 4:
		Props.box(self, Vector3(1.60, 0.001, 0.003), Vector3(0, 0.003, -0.27 + i * 0.18), Props.color(Color(0.20, 0.45, 0.40)))
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0.2, 0.9, 0.3)
	lamp.light_color = Color(1.0, 0.94, 0.84)
	lamp.light_energy = 0.7
	lamp.omni_range = 2.0
	add_child(lamp)
	_track = Props.box(self, Vector3(1.40, 0.004, 0.05), Vector3(0, 0.004, -0.115), Props.color(Color(0.95, 0.75, 0.15)))
	_sealer = Props.make("props/selladora", self, Vector3.ZERO, 0.0, 1.25)
	_build_ui()
	hide()
	_ui.hide()
	set_process(false)


func _build_ui() -> void:
	_ui = CanvasLayer.new()
	add_child(_ui)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(root)
	_title = Label.new()
	_title.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 20)
	_title.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_title.add_theme_font_size_override("font_size", 30)
	_title.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.12))
	_title.add_theme_constant_override("outline_size", 10)
	root.add_child(_title)
	var x := _button(root, "X", Color("d9534f"), Color.WHITE, close)
	x.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 20)
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", _style(Color("f4f5f6"), 16, 22, 14))
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 24)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.add_child(_panel)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	_panel.add_child(h)
	_name = _text(h, 22)
	_button(h, "−", Color("d5d8e0"), Color("23272e"), func() -> void: _set_amount(amount - 1))
	_count = _text(h, 28)
	_count.custom_minimum_size.x = 46
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_button(h, "+", Color("d5d8e0"), Color("23272e"), func() -> void: _set_amount(amount + 1))
	_button(h, "Todas", Color("d5d8e0"), Color("23272e"), func() -> void: _set_amount(999))
	_go = _button(h, "Empaquetar", Color("f2c230"), Color("23272e"), start)


func _text(parent: Node, size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color("23272e"))
	parent.add_child(l)
	return l


func _style(c: Color, r: int, mx: int, my: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(r)
	s.content_margin_left = mx
	s.content_margin_right = mx
	s.content_margin_top = my
	s.content_margin_bottom = my
	return s


func _button(parent: Node, text: String, back: Color, front: Color, do: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 21)
	for s: Array in [["normal", back], ["hover", back.lightened(0.2)], ["pressed", back.darkened(0.15)], ["disabled", Color("dcd8cc")]]:
		b.add_theme_stylebox_override(s[0], _style(s[1], 10, 16, 8))
	for s in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(s, front)
	b.pressed.connect(do)
	parent.add_child(b)
	return b


# ------------------------------------------------------------ Abrir y cerrar ---

func open(eye: Camera3D) -> void:
	_from = global_transform.affine_inverse() * eye.global_transform
	camera.environment = eye.environment
	camera.transform = _from
	camera.make_current()
	_t = 0.0
	_leaving = false
	show()
	set_process(true)
	_choose()
	_ui.hide()


func active() -> bool:
	return is_processing()


func close() -> void:
	if not active() or _leaving:
		return
	_leaving = true
	_t = 0.0
	_ui.hide()


static func _above() -> Transform3D:
	return Transform3D(Basis(), Vector3(0, 1.02, 0.16)).looking_at(Vector3(0, 0, 0.015), Vector3(0, 0, -1))


func _process(dt: float) -> void:
	_t += dt
	var k := smoothstep(0.0, 1.0, clampf(_t / FLY, 0.0, 1.0))
	if _leaving:
		k = 1.0 - k
	camera.transform = _from.interpolate_with(_above(), k)
	# Sube un poco y luego cae hacia la mesa.
	camera.position.y += 0.35 * sin(k * PI)
	if _t >= FLY:
		if _leaving:
			set_process(false)
			hide()
			_clear()
			phase = ""
			closed.emit()
			return
		_ui.show()
	_move_things(dt)


func _clear() -> void:
	for p: Dictionary in _piles.values():
		p.node.queue_free()
	_piles.clear()
	for list: Array in [_flowers, _bags]:
		for f: Dictionary in list:
			f.node.queue_free()
		list.clear()
	_held = -1
	_track.hide()
	_sealer.hide()


# ------------------------------------------------------------------- Fases ---

# Todas las flores que tienes, en montoncitos.
func _choose() -> void:
	_clear()
	phase = "choose"
	var list := Cellar.PLANTS.keys().filter(func(k: String) -> bool: return sim.cellar.leaf_total(k, sim) > 0)
	var cols := mini(6, maxi(1, list.size()))
	for i in list.size():
		var k: String = list[i]
		var row_n := mini(cols, list.size() - i / cols * cols)
		var at := Vector3((i % cols - (row_n - 1) / 2.0) * 0.25, 0.0, (-0.17 if list.size() > cols else -0.10) + i / cols * 0.25)
		var n := Node3D.new()
		add_child(n)
		n.position = at
		var have := sim.cellar.leaf_total(k, sim)
		for j in clampi(ceili(have / 4.0), 1, 4):
			Props.make("props/h_" + k, n, Vector3(0.03 * (j % 2) - 0.015, 0.02 * j, 0.03 * (j / 2) - 0.02), j * 1.9, 0.72)
		var l := Props.label(n, "%s\n×%d" % [Cellar.PLANTS[k].name, have], Vector3(0, 0.012, 0.115), 20, Color.WHITE, false)
		l.rotation.x = -PI / 2
		l.pixel_size = 0.0013
		l.shaded = false
		l.outline_size = 6
		l.outline_modulate = Color(0.05, 0.05, 0.08)
		_piles[k] = {"node": n, "at": at}
	if not _piles.has(plant):
		plant = list[0] if not list.is_empty() else ""
	_set_amount(999 if amount > 1 else 1)


func _set_amount(n: int) -> void:
	var most := sim.cellar.can_pack(plant, sim) if plant != "" else 0
	amount = clampi(n, mini(1, most), most)
	_count.text = str(amount)
	_go.disabled = amount < 1
	_name.text = Cellar.PLANTS[plant].name if plant != "" else ""
	_panel.visible = plant != ""
	_title.text = "No te quedan flores" if plant == "" else "No te quedan bolsitas: cómpralas en el ordenador" if sim.cellar.bags_empty < 1 else "¿Qué flor empaquetamos?   Bolsitas: %d" % sim.cellar.bags_empty
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 24)


func start() -> void:
	if phase != "choose" or amount < 1:
		return
	var many := mini(MOST, amount)
	var total := amount
	var kind := plant
	_clear()
	plant = kind
	phase = "fill"
	_misses = 0
	_panel.hide()
	_title.text = "Arrastra cada flor a su bolsita"
	for i in many:
		var each := total / many + (1 if i < total % many else 0)
		var x := (i - (many - 1) / 2.0) * 0.27
		var bag := Props.make("props/bolsa_abierta", self, Vector3(x, 0.004, -0.11), 0.0, 1.05)
		var f := Node3D.new()
		add_child(f)
		Props.make("props/h_" + kind, f, Vector3.ZERO, i * 1.7, 0.62)
		# Desordenadas, para que no sea siempre el mismo gesto.
		var home := Vector3((posmod(i * 2 + 1, many) - (many - 1) / 2.0) * 0.27 + randf_range(-0.03, 0.03), 0.006, 0.215 + randf_range(-0.03, 0.03))
		f.position = home + Vector3(0, 0, 0.5)
		_bags.append({"node": bag, "at": bag.position, "full": false, "shut": false, "n": each})
		_flowers.append({"node": f, "home": home, "bag": -1})
		if each > 1:
			for spot: Array in [[f, Vector3(0.07, 0.05, 0.05)], [bag, Vector3(0.0, 0.02, 0.135)]]:
				var l := Props.label(spot[0], "×%d" % each, spot[1], 26, Color.WHITE, false)
				l.name = "Cantidad"
				l.rotation.x = -PI / 2
				l.pixel_size = 0.0014
				l.shaded = false
				l.outline_size = 8
				l.outline_modulate = Color(0.05, 0.05, 0.08)


func _to_seal() -> void:
	phase = "seal"
	_title.text = "Pasa la selladora de un lado a otro"
	_track.position = Vector3(0, 0.012, -0.225)
	_track.show()
	_sealer.position = Vector3(-0.68, 0.012, -0.225)
	_sealer.show()


func _finish() -> void:
	phase = "out"
	_held = -1
	_t = FLY
	_title.text = "¡Perfecto!" if _misses == 0 else "¡Hecho!"
	var made := amount
	var kind := plant
	for i in _bags.size():
		var t: Tween = _bags[i].node.create_tween()
		t.tween_interval(0.35 + i * 0.07)
		t.tween_property(_bags[i].node, "position", Vector3(1.4, 0.2, -0.3), 0.35).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BACK)
	var wait := create_tween()
	wait.tween_interval(1.15)
	wait.tween_callback(func() -> void:
		done.emit(kind, made, _misses == 0)
		if phase == "out" and not _leaving:
			_choose())


# -------------------------------------------------------------------- Ratón ---

func _unhandled_input(e: InputEvent) -> void:
	if not active() or _leaving or _t < FLY or not e is InputEventMouse:
		return
	_mouse = _on_table(e.position)
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_grab()
		else:
			_drop()
	get_viewport().set_input_as_handled()


func _on_table(at: Vector2) -> Vector3:
	var a := camera.project_ray_origin(at)
	var d := camera.project_ray_normal(at)
	return to_local(a + d * ((TABLE.y - a.y) / d.y))


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _grab() -> void:
	match phase:
		"choose":
			for k: String in _piles:
				if _flat(_piles[k].at, _mouse) < 0.12:
					plant = k
					sounds.play("recoger")
					_set_amount(999)
		"fill":
			var best := 0.11
			for i in _flowers.size():
				var gap := _flat(_flowers[i].node.position, _mouse)
				if _flowers[i].bag < 0 and gap < best:
					best = gap
					_held = i
			if _held >= 0:
				sounds.play("recoger")
		"seal":
			if _flat(_sealer.position, _mouse) < 0.13:
				_held = -2


func _drop() -> void:
	if phase == "fill" and _held >= 0:
		var f := _flowers[_held]
		var hit := -1
		for i in _bags.size():
			if not _bags[i].full and _flat(_bags[i].at, _mouse) < 0.115:
				hit = i
		if hit >= 0:
			f.bag = hit
			if f.node.has_node("Cantidad"):
				f.node.get_node("Cantidad").hide()
			_bags[hit].full = true
			sounds.play("soltar")
			if _bags.all(func(b: Dictionary) -> bool: return b.full):
				_to_seal()
		else:
			_misses += 1
			sounds.play("no")
	_held = -1


func _move_things(dt: float) -> void:
	var k := 1.0 - exp(-16.0 * dt)
	for p: String in _piles:
		var n: Node3D = _piles[p].node
		var over: bool = _flat(_piles[p].at, _mouse) < 0.12
		n.scale = n.scale.lerp(Vector3.ONE * (1.22 if p == plant else 1.10 if over else 0.92), k)
		n.position.y = lerpf(n.position.y, 0.035 if p == plant else 0.0, k)
	for i in _flowers.size():
		var f := _flowers[i]
		if f.bag >= 0:
			# Dentro de la bolsa: se encoge y se queda.
			f.node.position = f.node.position.lerp(_bags[f.bag].node.position + Vector3(0, 0.004, 0.0), k)
			f.node.scale = f.node.scale.lerp(Vector3(0.74, 0.35, 0.74), k)
		elif i == _held:
			f.node.position = f.node.position.lerp(Vector3(_mouse.x, 0.09, _mouse.z), 1.0 - exp(-30.0 * dt))
			f.node.rotation.z = lerpf(f.node.rotation.z, clampf((f.node.position.x - _mouse.x) * 6.0, -0.5, 0.5), k)
		else:
			f.node.position = f.node.position.lerp(f.home, k * 0.7)
	if phase == "seal":
		if _held == -2:
			# Solo avanza, y no se puede ir de un salto al final.
			_sealer.position.x = move_toward(_sealer.position.x, clampf(maxf(_mouse.x, _sealer.position.x), -0.68, 0.68), 2.6 * dt)
		for b in _bags:
			if not b.shut and _sealer.position.x > b.at.x:
				b.shut = true
				sounds.play("cortar", 1.6)
				var t: Tween = b.node.create_tween()
				t.tween_property(b.node, "scale", Vector3(1.25, 1.0, 0.9), 0.07)
				t.tween_property(b.node, "scale", Vector3.ONE * 1.05, 0.12)
		if _sealer.position.x > 0.66:
			_finish()
