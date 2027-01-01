class_name Props
## Carga modelos y les pone los materiales con textura.
## Los nombres que empiezan por "T_" vienen marcados desde Blender.

# nombre: [textura, metros por repetición, tinte]
const TEXTURED := {
	"T_oak": ["oak", 1.1, Color(1.0, 0.98, 0.95)],
	"T_dark": ["darkwood", 1.1, Color(1.05, 1.0, 0.95)],
	"T_veta": ["veta", 0.9, Color(0.86, 0.80, 0.74)],
	"T_bark": ["darkwood", 0.9, Color(0.95, 0.85, 0.78)],
	"T_fence": ["timber", 1.3, Color(0.96, 0.94, 0.88)],
	"T_brick": ["brick", 1.4, Color(0.95, 0.92, 0.9)],
	"T_siding1": ["siding", 1.5, Color(0.93, 0.78, 0.45)],
	"T_siding2": ["siding", 1.5, Color(0.60, 0.72, 0.62)],
	"T_siding3": ["siding", 1.5, Color(0.86, 0.60, 0.44)],
	"T_siding4": ["siding", 1.5, Color(0.58, 0.70, 0.80)],
	"T_shed": ["siding", 1.5, Color(0.55, 0.62, 0.50)],
	"T_concrete": ["plaster", 1.8, Color(0.72, 0.69, 0.64)],
	"T_soil": ["soil", 1.0, Color.WHITE],
	"grass": ["grass", 9.0, Color(1.0, 1.0, 0.95)],
	"paving": ["paving", 2.6, Color(0.95, 0.92, 0.88)],
	"asphalt": ["asphalt", 9.0, Color(1.0, 0.98, 0.98)],
	"parquet": ["parquet", 2.0, Color.WHITE],
	"carpet": ["carpet", 2.0, Color.WHITE],
	"cellarfloor": ["paving", 2.2, Color(0.72, 0.68, 0.66)],
	"cellarwall": ["brick", 1.6, Color(0.92, 1.05, 1.12)],
	"muro": ["plaster", 2.6, Color(0.74, 0.70, 0.60)],
	"viga": ["veta", 1.6, Color(0.62, 0.56, 0.50)],
	"zocalo": ["siding", 1.1, Color(0.50, 0.42, 0.33)],
	"suelo_casa": ["parquet", 2.2, Color(0.62, 0.58, 0.52)],
	"techo": ["plaster", 3.0, Color(0.72, 0.70, 0.64)],
	"hormigon": ["plaster", 2.2, Color(0.42, 0.42, 0.41)],
	"suelo_nave": ["paving", 2.8, Color(0.30, 0.30, 0.31)],
	"suelo_obrador": ["paving", 1.6, Color(0.78, 0.80, 0.80)],
	"ladrillo_claro": ["brick", 1.7, Color(0.78, 0.74, 0.68)],
	"ladrillo_viejo": ["brick", 1.6, Color(0.40, 0.46, 0.50)],
	"wallroom": ["plaster", 3.0, Color(0.93, 0.80, 0.62)],
}

static var _mats := {}
static var _scenes := {}


static func texture_set(m: StandardMaterial3D, tex: String) -> void:
	m.albedo_texture = load("res://assets/tex/%s_col.webp" % tex)
	m.normal_enabled = true
	m.normal_texture = load("res://assets/tex/%s_nrm.webp" % tex)
	m.roughness = 0.9


static func mat(n: String) -> Material:
	if _mats.has(n):
		return _mats[n]
	var m := StandardMaterial3D.new()
	if TEXTURED.has(n):
		var d: Array = TEXTURED[n]
		texture_set(m, d[0])
		m.albedo_color = d[2]
		m.uv1_triplanar = true
		m.uv1_world_triplanar = n in ["grass", "paving", "asphalt", "parquet", "suelo_casa", "suelo_nave", "suelo_obrador"]
		m.uv1_scale = Vector3.ONE / float(d[1])
		if n == "grass":
			m.normal_scale = 0.3
	elif n == "T_roof":
		texture_set(m, "shingle")
		m.albedo_color = Color(0.52, 0.36, 0.30)
	elif n == "T_roofcap":
		m.albedo_color = Color(0.36, 0.24, 0.20)
	elif n == "T_leafcore":
		m.albedo_color = Color(0.10, 0.17, 0.06)
		m.roughness = 1.0
	elif n == "T_lemon":
		m.albedo_color = Color(0.98, 0.80, 0.10)
		m.roughness = 0.45
		m.rim_enabled = true
		m.rim = 0.25
	elif n.begins_with("T_leaf_"):
		var s := ShaderMaterial.new()
		s.shader = load("res://assets/leaves.gdshader")
		s.set_shader_parameter("tex", load("res://assets/tex/%s.png" % n.trim_prefix("T_")))
		_mats[n] = s
		return s
	_mats[n] = m
	return m


static func color(c: Color, rough := 0.8) -> StandardMaterial3D:
	var key := [c, rough]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = rough
		_mats[key] = m
	return _mats[key]


static func make(path: String, parent: Node3D = null, pos := Vector3.ZERO, turn := 0.0, size := 1.0) -> Node3D:
	if not _scenes.has(path):
		_scenes[path] = load("res://assets/%s.glb" % path)
	var n: Node3D = _scenes[path].instantiate()
	_dress(n)
	n.position = pos
	n.rotation.y = turn
	n.scale = Vector3.ONE * size
	if parent:
		parent.add_child(n)
	return n


static func _dress(n: Node) -> void:
	if n is MeshInstance3D:
		for i in n.mesh.get_surface_count():
			var old: Material = n.mesh.surface_get_material(i)
			if old and old.resource_name.begins_with("T_"):
				n.set_surface_override_material(i, mat(old.resource_name))
	for c in n.get_children():
		_dress(c)


static func box(parent: Node3D, size: Vector3, pos: Vector3, material: Material) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	var n := MeshInstance3D.new()
	n.mesh = m
	n.material_override = material
	n.position = pos
	parent.add_child(n)
	return n


static func label(parent: Node3D, text: String, pos: Vector3, size := 48, col := Color.WHITE, billboard := true) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.modulate = col
	l.pixel_size = 0.004
	l.position = pos
	if billboard:
		l.outline_size = size / 4
		l.outline_modulate = Color(0.08, 0.08, 0.1, 0.9)
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	else:
		l.outline_size = 0
		l.shaded = true
	parent.add_child(l)
	return l


## Muro invisible para que el jugador no atraviese las cosas.
## Objeto macizo: caja de colisión que se quita si el objeto se esconde.
static func solid(n: Node3D, size: Vector3, off := Vector3.ZERO) -> Node3D:
	wall(n, size / maxf(0.01, n.scale.x), Vector3(off.x, size.y / 2 / maxf(0.01, n.scale.x), off.z))
	return n


## Muestra u oculta algo junto con sus colisiones.
static func toggle(n: Node3D, on: bool) -> void:
	n.visible = on
	n.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED


static func wall(parent: Node3D, size: Vector3, pos: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	shape.shape = b
	body.position = pos
	body.add_child(shape)
	parent.add_child(body)
