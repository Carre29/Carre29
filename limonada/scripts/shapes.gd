class_name Shapes
## Formas simples con color plano. Todo el arte del prototipo sale de aquí.

static var _mats := {}


static func mat(color: Color, glow := false) -> StandardMaterial3D:
	var key := [color, glow]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = 0.9
		if color.a < 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		if glow:
			m.emission_enabled = true
			m.emission = color
			m.emission_energy_multiplier = 0.5
		_mats[key] = m
	return _mats[key]


static func add(parent: Node3D, mesh: Mesh, pos: Vector3, color: Color, glow := false) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = mat(color, glow)
	n.position = pos
	parent.add_child(n)
	return n


static func box(parent: Node3D, size: Vector3, pos: Vector3, color: Color, glow := false) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	return add(parent, m, pos, color, glow)


static func ball(parent: Node3D, r: float, pos: Vector3, color: Color, glow := false) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2
	m.radial_segments = 16
	m.rings = 8
	return add(parent, m, pos, color, glow)


static func tube(parent: Node3D, bottom: float, top: float, h: float, pos: Vector3, color: Color) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.bottom_radius = bottom
	m.top_radius = top
	m.height = h
	m.radial_segments = 14
	return add(parent, m, pos, color)


static func label(parent: Node3D, text: String, pos: Vector3, size := 48, color := Color.WHITE, billboard := true) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.outline_size = size / 4
	l.outline_modulate = Color(0.15, 0.12, 0.1)
	l.modulate = color
	l.pixel_size = 0.005
	l.position = pos
	if billboard:
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	parent.add_child(l)
	return l


## Muro invisible para que el jugador no atraviese las cosas.
static func wall(parent: Node3D, size: Vector3, pos: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	shape.shape = b
	body.position = pos
	body.add_child(shape)
	parent.add_child(body)


## Persona sencilla. Los hijos "LegL" y "LegR" se balancean al andar.
static func person(look: int, is_thief := false) -> Node3D:
	var r := RandomNumberGenerator.new()
	r.seed = look
	var root := Node3D.new()
	var shirt := Color(0.12, 0.12, 0.15) if is_thief else Color.from_hsv(r.randf(), 0.55, 0.9)
	var pants := Color(0.1, 0.1, 0.12) if is_thief else Color.from_hsv(r.randf(), 0.35, 0.45)
	var skin: Color = [Color("f2c9a1"), Color("d9a066"), Color("a56b43"), Color("6f4530")][r.randi() % 4]
	for side in [-1, 1]:
		var leg := Node3D.new()
		leg.name = "LegL" if side < 0 else "LegR"
		leg.position = Vector3(0.13 * side, 0.7, 0)
		root.add_child(leg)
		box(leg, Vector3(0.2, 0.7, 0.22), Vector3(0, -0.35, 0), pants)
		box(root, Vector3(0.14, 0.55, 0.16), Vector3(0.36 * side, 1.05, 0), shirt)
		ball(root, 0.09, Vector3(0.36 * side, 0.74, 0), skin)
	var body := CapsuleMesh.new()
	body.radius = 0.28
	body.height = 0.9
	add(root, body, Vector3(0, 1.05, 0), shirt)
	ball(root, 0.24, Vector3(0, 1.68, 0), skin)
	for side in [-1, 1]:
		ball(root, 0.035, Vector3(0.09 * side, 1.72, 0.22), Color(0.05, 0.05, 0.05))
	if is_thief:
		box(root, Vector3(0.46, 0.12, 0.1), Vector3(0, 1.72, 0.17), Color(0.05, 0.05, 0.05))
		for side in [-1, 1]:
			ball(root, 0.045, Vector3(0.09 * side, 1.72, 0.215), Color.WHITE)
		ball(root, 0.25, Vector3(0, 1.76, -0.03), Color(0.12, 0.12, 0.15))
	else:
		var hair := Color.from_hsv(0.08, 0.6, r.randf_range(0.1, 0.7))
		ball(root, 0.25, Vector3(0, 1.75, -0.05), hair)
		if r.randf() < 0.4:
			tube(root, 0.4, 0.4, 0.04, Vector3(0, 1.86, 0), Color("e8cf8a"))
			tube(root, 0.24, 0.2, 0.18, Vector3(0, 1.95, 0), Color("e8cf8a"))
	root.scale = Vector3.ONE * r.randf_range(0.92, 1.08)
	return root
