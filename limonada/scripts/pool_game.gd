class_name PoolGame
extends Node3D
## Billar sobre la mesa de verdad. Solo (meterlas todas en pocos tiros) o a la bola 8 contra Rulo.
## Se mueve en el plano de la mesa: x a lo largo, y a lo ancho, en metros.

signal finished(mode: String, won: bool, shots: int)
signal closed

const R := 0.028
const HALF := Vector2(1.05, 0.52)
const HIGH := 0.863
const POCKETS: Array[Vector2] = [Vector2(-1.065, -0.535), Vector2(0, -0.55), Vector2(1.065, -0.535), Vector2(-1.065, 0.535), Vector2(0, 0.55), Vector2(1.065, 0.535)]
const MOUTH := 0.062
const DRAG := 0.62  # m/s que pierde una bola cada segundo
const FAST := 4.6
const STEP := 1.0 / 240.0
const TONES := [Color("e8c02a"), Color("234aa8"), Color("c23227"), Color("5b2f8a"), Color("e07a26"), Color("1f7a3f"), Color("7a1f24")]

var sounds: Sounds
var mode := ""  # "", "solo", "rulo"
var phase := ""  # aim, roll, think, end
var balls: Array[Dictionary] = []  # {n, p, v, in}. La 0 es la blanca; 1-7 lisas, 8, 9-15 rayadas
var mine := 0  # 1 lisas, 2 rayadas, 0 sin decidir
var turn := 0  # 0 tú, 1 Rulo
var shots := 0
var potted: Array[int] = []
var touched := false
var note := ""
var aim := Vector2.RIGHT
var power := 0.0
var camera := Camera3D.new()
var rng := RandomNumberGenerator.new()
var _charging := false
var _acc := 0.0
var _think := 0.0
var _nodes: Array[Node3D] = []
var _cue: Node3D
var _line: MeshInstance3D
var _ghost: MeshInstance3D
var _from: Transform3D
var _t := 0.0
var _ui: CanvasLayer
var _text: Label
var _sub: Label
var _menu: HBoxContainer
var _bar: ProgressBar


func _ready() -> void:
	rng.randomize()
	camera.fov = 50
	camera.near = 0.25
	add_child(camera)
	for i in 16:
		_nodes.append(_make_ball(i))
	_cue = Node3D.new()
	add_child(_cue)
	var stick := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.006
	c.bottom_radius = 0.013
	c.height = 1.25
	stick.mesh = c
	stick.rotation.x = -PI / 2
	stick.position.z = 0.625
	stick.material_override = Props.color(Color(0.72, 0.52, 0.30), 0.4)
	_cue.add_child(stick)
	_line = Props.box(self, Vector3(1, 0.002, 0.005), Vector3.ZERO, _flat(Color(1, 1, 1, 0.55)))
	var g := SphereMesh.new()
	g.radius = R
	g.height = R * 2
	_ghost = MeshInstance3D.new()
	_ghost.mesh = g
	_ghost.material_override = _flat(Color(1, 1, 1, 0.35))
	add_child(_ghost)
	_build_ui()
	hide()
	_ui.hide()
	set_process(false)


func _flat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


func _make_ball(n: int) -> Node3D:
	var root := Node3D.new()
	add_child(root)
	var tone: Color = Color("f4efe2") if n == 0 or n > 8 else Color("17181b") if n == 8 else TONES[n - 1]
	var s := SphereMesh.new()
	s.radius = R
	s.height = R * 2
	var b := MeshInstance3D.new()
	b.mesh = s
	b.material_override = Props.color(tone, 0.12)
	root.add_child(b)
	if n > 8:  # la franja de las rayadas
		var m := ShaderMaterial.new()
		m.shader = Shader.new()
		m.shader.code = "shader_type spatial; uniform vec3 tone : source_color; varying float h; void vertex() { h = VERTEX.y; } void fragment() { ALBEDO = abs(h) < 0.0155 ? tone : vec3(0.88, 0.85, 0.77); ROUGHNESS = 0.12; }"
		m.set_shader_parameter("tone", TONES[n - 9])
		b.material_override = m
	if n > 0:
		for side in [-1, 1]:
			var l := Props.label(root, str(n), Vector3(0, 0, R * 1.03 * side) if n <= 8 else Vector3(0, R * 1.03 * side, 0), 30, Color("17181b") if n > 8 else Color.WHITE, false)
			l.pixel_size = 0.0006
			l.rotation = Vector3(0, 0 if side > 0 else PI, 0) if n <= 8 else Vector3(-PI / 2 * side, 0, 0)
	return root


func _build_ui() -> void:
	_ui = CanvasLayer.new()
	add_child(_ui)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(root)
	for i in 2:
		var l := Label.new()
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 16 + i * 40)
		l.grow_horizontal = Control.GROW_DIRECTION_BOTH
		l.add_theme_font_size_override("font_size", 30 - i * 11)
		l.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.06))
		l.add_theme_constant_override("outline_size", 9)
		root.add_child(l)
		if i == 0:
			_text = l
		else:
			_sub = l
	_menu = HBoxContainer.new()
	_menu.add_theme_constant_override("separation", 14)
	_menu.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 34)
	_menu.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_menu.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.add_child(_menu)
	_button(_menu, "Jugar solo", func() -> void: start("solo"))
	_button(_menu, "Contra Rulo", func() -> void: start("rulo"))
	var x := _button(root, "Dejar el taco", func() -> void: closed.emit())
	x.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 18)
	x.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_bar = ProgressBar.new()
	_bar.max_value = 1.0
	_bar.step = 0.001
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(360, 18)
	_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 40)
	_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	for s: Array in [["background", Color("1c1f26")], ["fill", Color("e5603c")]]:
		var st := StyleBoxFlat.new()
		st.bg_color = s[1]
		st.set_corner_radius_all(8)
		_bar.add_theme_stylebox_override(s[0], st)
	root.add_child(_bar)


func _button(parent: Node, text: String, do: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 21)
	for s: Array in [["normal", Color("f2c230")], ["hover", Color("ffd95e")], ["pressed", Color("d9a91c")]]:
		var st := StyleBoxFlat.new()
		st.bg_color = s[1]
		st.set_corner_radius_all(10)
		st.set_content_margin_all(12)
		b.add_theme_stylebox_override(s[0], st)
	for s in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(s, Color("23272e"))
	b.pressed.connect(do)
	parent.add_child(b)
	return b


func active() -> bool:
	return visible


## from: la cámara del jugador, para llegar con un movimiento suave.
func open(at: Transform3D, from: Camera3D) -> void:
	global_transform = at
	_from = global_transform.affine_inverse() * from.global_transform
	_t = 0.0
	mode = ""
	phase = ""
	_rack()
	show()
	_ui.show()
	set_process(true)
	camera.make_current()


func close() -> void:
	hide()
	_ui.hide()
	set_process(false)


func _rack() -> void:
	balls.clear()
	balls.append({"n": 0, "p": Vector2(-0.55, 0), "v": Vector2.ZERO, "in": false})
	# La 8 en medio y las esquinas de abajo, una de cada.
	var order := [1, 9, 2, 10, 8, 3, 11, 4, 12, 5, 6, 13, 7, 14, 15]
	var k := 0
	for row in 5:
		for i in row + 1:
			balls.append({"n": order[k], "p": Vector2(0.45 + row * R * 1.76, (i - row / 2.0) * R * 2.03), "v": Vector2.ZERO, "in": false})
			k += 1
	balls.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.n < b.n)


func start(which: String) -> void:
	mode = which
	mine = 0
	turn = 0
	shots = 0
	power = 0.0
	_charging = false
	note = "Tú abres"
	_rack()
	phase = "aim"
	sounds.play("caja")


static func group(n: int) -> int:
	return 0 if n in [0, 8] else 1 if n < 8 else 2


func _group_of(who: int) -> int:
	return 0 if mine == 0 else mine if who == 0 else 3 - mine


func left(g: int) -> int:
	return balls.filter(func(b: Dictionary) -> bool: return not b.in and group(b.n) == g).size()


# --------------------------------------------------------------- Física ---

func shoot(dir: Vector2, force: float) -> void:
	balls[0].v = dir.normalized() * lerpf(0.35, FAST, clampf(force, 0.0, 1.0))
	potted.clear()
	touched = false
	shots += 1
	phase = "roll"
	_acc = 0.0
	sounds.play("soltar", 1.5)


func moving() -> bool:
	return balls.any(func(b: Dictionary) -> bool: return not b.in and b.v != Vector2.ZERO)


func step(dt: float) -> void:
	for b in balls:
		if b.in or b.v == Vector2.ZERO:
			continue
		b.p += b.v * dt
		b.v = b.v.move_toward(Vector2.ZERO, DRAG * dt)
		for h in POCKETS:
			if b.p.distance_to(h) < MOUTH:
				b.in = true
				b.v = Vector2.ZERO
				potted.append(b.n)
				sounds.play("caja", 1.3)
				break
		if b.in:
			continue
		# En la boca de una tronera no hay banda.
		var free := POCKETS.any(func(h: Vector2) -> bool: return b.p.distance_to(h) < MOUTH + 0.03)
		for a in 2:
			var lim: float = HALF[a] - R
			if absf(b.p[a]) > lim and not free:
				b.p[a] = signf(b.p[a]) * lim
				b.v[a] *= -0.78
			elif absf(b.p[a]) > HALF[a] + 0.05:  # nunca se sale de la mesa
				b.p[a] = signf(b.p[a]) * lim
				b.v[a] *= -0.5
	for i in balls.size():
		if balls[i].in:
			continue
		for j in range(i + 1, balls.size()):
			if balls[j].in or (balls[i].v == Vector2.ZERO and balls[j].v == Vector2.ZERO):
				continue
			var d: Vector2 = balls[j].p - balls[i].p
			var far := d.length()
			if far >= R * 2 or far < 0.0001:
				continue
			var n := d / far
			balls[i].p -= n * (R * 2 - far) / 2
			balls[j].p += n * (R * 2 - far) / 2
			var hit: float = (balls[i].v - balls[j].v).dot(n)
			if hit > 0.0:
				balls[i].v -= n * hit * 0.97
				balls[j].v += n * hit * 0.97
				touched = touched or i == 0
				if hit > 0.25:
					sounds.play("soltar", clampf(1.5 + hit * 0.2, 1.5, 2.2))


# ---------------------------------------------------------------- Reglas ---

## Cuando todo se para: quién sigue, quién gana.
func settle() -> void:
	var foul: bool = balls[0].in or not touched
	var others := potted.filter(func(n: int) -> bool: return n != 0)
	if balls[0].in:
		_spot()
	if mode == "solo":
		note = "Falta: la blanca ha entrado" if foul and potted.has(0) else ""
		if range(1, 16).all(func(n: int) -> bool: return balls[n].in):
			_end(true, "¡Mesa limpia en %d tiros!" % shots)
			return
		phase = "aim"
		return
	var own := _group_of(turn)
	if others.has(8):
		var clear := own != 0 and left(own) == 0 and not others.any(func(n: int) -> bool: return group(n) == own)
		var good := clear and not foul
		_end((turn == 0) == good, "La 8, dentro. ¡Has ganado!" if turn == 0 and good else "Rulo mete la 8 y gana" if good else "Has metido la 8 antes de tiempo" if turn == 0 else "Rulo ha metido la 8 antes de tiempo. ¡Ganas!")
		return
	if own == 0 and not foul and not others.is_empty():
		var g := group(others[0])
		mine = g if turn == 0 else 3 - g
		own = g
		note = "Tú vas a las %s" % ("lisas" if mine == 1 else "rayadas")
	else:
		note = "Falta" if foul else ""
	var again := not foul and others.any(func(n: int) -> bool: return own == 0 or group(n) == own)
	if not again:
		turn = 1 - turn
	phase = "aim" if turn == 0 else "think"
	_think = rng.randf_range(1.0, 1.9)


# La blanca vuelve a su punto, o al lado si está ocupado.
func _spot() -> void:
	var at := Vector2(-0.55, 0)
	for i in 40:
		var tryit := at + Vector2(0, (i / 2) * 0.03 * (1 if i % 2 else -1))
		if balls.slice(1).all(func(b: Dictionary) -> bool: return b.in or b.p.distance_to(tryit) > R * 2.1):
			at = tryit
			break
	balls[0].merge({"p": at, "v": Vector2.ZERO, "in": false}, true)


func _end(won: bool, text: String) -> void:
	phase = "end"
	note = text
	sounds.play("logro" if won else "no")
	finished.emit(mode, won, shots)


## A qué bola se puede dar.
func legal(who: int) -> Array:
	var g := _group_of(who)
	var out := balls.filter(func(b: Dictionary) -> bool: return b.n > 0 and not b.in and (g == 0 and b.n != 8 or group(b.n) == g and g != 0))
	return out if not out.is_empty() else balls.filter(func(b: Dictionary) -> bool: return b.n == 8 and not b.in)


func _blocked(a: Vector2, b: Vector2, skip: Array) -> bool:
	return balls.any(func(o: Dictionary) -> bool: return not o.in and not skip.has(o.n) and Geometry2D.get_closest_point_to_segment(o.p, a, b).distance_to(o.p) < R * 1.95)


## Busca el tiro más fácil: [dirección, fuerza].
func think() -> Array:
	var from: Vector2 = balls[0].p
	var best := []
	var top := 0.12
	for b: Dictionary in legal(1):
		for h in POCKETS:
			var out: Vector2 = (h - b.p).normalized()
			var spot: Vector2 = b.p - out * R * 2
			var way := (spot - from).normalized()
			var cut := way.dot(out)
			if cut < 0.2 or _blocked(from, spot, [0, b.n]) or _blocked(b.p, h, [0, b.n]):
				continue
			var far: float = from.distance_to(spot) + b.p.distance_to(h)
			var score: float = cut * cut / (0.5 + far)
			if score > top:
				top = score
				best = [way, clampf((0.16 + far * 0.17) / maxf(cut, 0.35), 0.2, 0.95)]
	if best.is_empty():
		var near: Dictionary = legal(1)[0]
		for b: Dictionary in legal(1):
			if b.p.distance_to(from) < near.p.distance_to(from):
				near = b
		best = [(near.p - from).normalized(), 0.6]
	return [best[0].rotated(rng.randfn(0.0, 0.016)), best[1]]


# ------------------------------------------------------------------ Ratón ---

func _unhandled_input(e: InputEvent) -> void:
	if not visible or phase != "aim" or turn != 0:
		return
	if e is InputEventMouse:
		var from := camera.project_ray_origin(e.position)
		var dir := camera.project_ray_normal(e.position)
		var a := to_local(from)
		var b := to_local(from + dir) - a
		if absf(b.y) > 0.001 and not _charging:
			var p := a + b * (HIGH - a.y) / b.y
			var to: Vector2 = Vector2(p.x, p.z) - balls[0].p
			if to.length() > 0.02:
				aim = to.normalized()
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_charging = true
			power = 0.0
		elif _charging:
			_charging = false
			shoot(aim, power)
			power = 0.0
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_RIGHT and e.pressed:
		_charging = false  # arrepentirse
		power = 0.0


func _process(dt: float) -> void:
	_t = minf(1.0, _t + dt * 1.8)
	var there := Transform3D(Basis(), Vector3(0, 2.42, 0.42)).looking_at(Vector3(0, HIGH, 0.03), Vector3.FORWARD)
	camera.transform = _from.interpolate_with(there, smoothstep(0.0, 1.0, _t))
	match phase:
		"aim":
			if _charging:
				power = minf(1.0, power + dt * 0.85)
		"think":
			_think -= dt
			if _think <= 0.0:
				var s := think()
				aim = s[0]
				shoot(s[0], s[1])
		"roll":
			_acc += minf(dt, 0.05)
			while _acc >= STEP and phase == "roll":
				_acc -= STEP
				step(STEP)
				if not moving():
					settle()
	_draw_all(dt)


func _draw_all(dt: float) -> void:
	for b in balls:
		var n := _nodes[b.n]
		n.visible = not b.in
		n.position = Vector3(b.p.x, HIGH, b.p.y)
		if b.v != Vector2.ZERO:
			var axis := Vector3(b.v.y, 0, -b.v.x).normalized()
			n.basis = (Basis(axis, b.v.length() / R * dt) * n.basis).orthonormalized()
	var aiming: bool = phase in ["aim", "think"]
	var cue: Vector2 = balls[0].p
	_cue.visible = aiming
	if phase == "think":
		var s := balls[0].p.direction_to(legal(1)[0].p) as Vector2
		aim = aim.slerp(s, minf(1.0, dt * 3.0)).normalized() if aim.dot(s) > -0.95 else s
	_cue.position = Vector3(cue.x, HIGH + 0.02, cue.y) - Vector3(aim.x, 0, aim.y) * (R + 0.02 + 0.22 * power)
	_cue.rotation = Vector3(-0.06, atan2(-aim.x, -aim.y), 0)
	_line.visible = phase == "aim"
	_ghost.visible = false
	if _line.visible:
		var far := _reach(cue, aim)
		var end: Vector2 = cue + aim * far[0]
		_line.position = Vector3((cue.x + end.x) / 2, HIGH, (cue.y + end.y) / 2)
		_line.scale.x = maxf(0.01, far[0])
		_line.rotation.y = -aim.angle()
		_ghost.visible = far[1]
		_ghost.position = Vector3(end.x, HIGH, end.y)
	_menu.visible = phase in ["", "end"]
	_bar.visible = phase == "aim"
	_bar.value = power
	match phase:
		"":
			_text.text = "Billar"
			_sub.text = "Apunta con el ratón. Mantén el clic para coger fuerza y suelta"
		"end":
			_text.text = note
			_sub.text = "¿Otra?"
		_:
			_text.text = "Tiros: %d     Quedan: %d" % [shots, left(1) + left(2) + (0 if balls[8].in else 1)] if mode == "solo" else "Te toca" if turn == 0 else "Juega Rulo"
			var g := _group_of(0)
			_sub.text = note if mode == "solo" else (note + "     " if note != "" else "") + ("Mete una para elegir lisas o rayadas" if g == 0 else "Tú: %s, %s     Rulo: %s" % ["lisas" if g == 1 else "rayadas", "te quedan %d" % left(g) if left(g) > 0 else "¡a por la 8!", "le quedan %d" % left(3 - g) if left(3 - g) > 0 else "va a por la 8"])


# Hasta dónde llega la blanca en línea recta: [metros, si da a una bola].
func _reach(from: Vector2, dir: Vector2) -> Array:
	var best := 9.0
	var hit := false
	for a in 2:
		if absf(dir[a]) > 0.0001:
			best = minf(best, (signf(dir[a]) * (HALF[a] - R) - from[a]) / dir[a])
	for b in balls:
		if b.n == 0 or b.in:
			continue
		var to: Vector2 = b.p - from
		var along := to.dot(dir)
		var side := to.length_squared() - along * along
		if along > 0.0 and side < 4 * R * R:
			var d := along - sqrt(4 * R * R - side)
			if d < best:
				best = d
				hit = true
	return [maxf(0.0, best), hit]
