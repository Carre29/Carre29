class_name Scenery
## Lo que no cambia durante la partida: casas, calle, césped, luz.

const CELL := 2.1


static func build(root: Node3D) -> void:
	_light(root)
	Props.box(root, Vector3(130, 0.2, 46), Vector3(0, -0.1, -16), Props.mat("grass"))
	Props.box(root, Vector3(130, 0.2, 3.3), Vector3(0, -0.09, 8.65), Props.mat("paving"))
	Props.box(root, Vector3(130, 0.24, 0.16), Vector3(0, -0.1, 10.38), Props.mat("T_concrete"))
	Props.box(root, Vector3(130, 0.2, 8.0), Vector3(0, -0.22, 14.4), Props.mat("asphalt"))
	Props.box(root, Vector3(130, 0.24, 0.16), Vector3(0, -0.1, 18.42), Props.mat("T_concrete"))
	Props.box(root, Vector3(130, 0.2, 2.6), Vector3(0, -0.09, 19.8), Props.mat("paving"))
	Props.box(root, Vector3(130, 0.2, 40), Vector3(0, -0.1, 41), Props.mat("grass"))
	for i in range(-12, 13):
		Props.box(root, Vector3(2.2, 0.01, 0.13), Vector3(i * 5.0, -0.117, 14.4), Props.color(Color(0.78, 0.77, 0.72)))

	Props.make("props/casa", root, Vector3(0, 0, -9))
	Props.wall(root, Vector3(12.4, 6, 7), Vector3(0, 3, -9))
	Props.wall(root, Vector3(2.4, 2, 2.2), Vector3(3.6, 1, -4.7))
	Props.make("props/casa4", root, Vector3(-21, 0, -10))
	Props.make("props/casa2", root, Vector3(21, 0, -10))
	var across := ["casa2", "casa3", "casa4", "casa3", "casa2"]
	for i in 5:
		Props.make("props/" + across[i], root, Vector3(-36 + i * 18, 0, 28), PI)

	var trees := [Vector3(-13.5, 0, -3), Vector3(13.8, 0, -4), Vector3(-9.5, 0, -17), Vector3(9, 0, -18), Vector3(0.5, 0, -19),
		Vector3(-30, 0, -4), Vector3(31, 0, -3), Vector3(-27, 0, 23), Vector3(-9, 0, 23.2), Vector3(9, 0, 22.8), Vector3(27, 0, 23),
		Vector3(-18, 0, -21), Vector3(19, 0, -20), Vector3(-38, 0, -16), Vector3(38, 0, -15), Vector3(-45, 0, 24), Vector3(45, 0, 24),
		Vector3(-20, 0, 38), Vector3(0, 0, 39), Vector3(20, 0, 38), Vector3(-30, 0, -24), Vector3(30, 0, -24)]
	for i in trees.size():
		Props.make("props/arbol", root, trees[i], i * 1.9, 0.95 + 0.35 * fposmod(i * 0.37, 1.0))
	# Fondo: más casas y arbolado para cerrar el horizonte.
	for x in [-39, 39]:
		Props.make("props/casa3", root, Vector3(x, 0, -10))
	var far := RandomNumberGenerator.new()
	far.seed = 3
	for i in 64:
		var a := TAU * i / 64.0
		var at := Vector3(cos(a) * far.randf_range(56, 64), 0, sin(a) * far.randf_range(44, 52) + 4)
		if at.z < 9.0 or at.z > 20.0:
			Props.make("props/arbol", root, at, i * 2.4, far.randf_range(1.5, 2.3))
	for x in [-58, 58]:
		Props.make("props/casa2", root, Vector3(x, 0, 14), -PI / 2 if x > 0 else PI / 2)
	for side in [-1, 1]:
		for i in 5:
			Props.make("props/seto", root, Vector3(11.0 * side, 0, -11.5 + i * 1.95), PI / 2, 1.05)
		for x in [-5.0, -1.1]:
			if side > 0:
				Props.make("props/seto", root, Vector3(x, 0, -5.0), 0.0, 0.62)
	for i in 3:
		Props.make("props/farola", root, Vector3(-14 + i * 22, 0, 10.05), PI)
	Props.make("props/buzon", root, Vector3(6.9, 0, 6.95))
	Props.make("props/coche1", root, Vector3(-9.5, -0.12, 11.7), PI / 2)
	Props.make("props/coche2", root, Vector3(13.5, -0.12, 17.1), -PI / 2)
	Props.make("props/coche2", root, Vector3(25.5, 0, -4.2), 0.0)
	Props.make("room/bench_painted", root, Vector3(-3.6, 0, 7.45), PI / 2)

	# Camino de losas de la puerta a la acera
	for i in 8:
		var s := Props.box(root, Vector3(0.95, 0.06, 0.62), Vector3(3.6 + smoothstep(0, 7, i) * 1.1, 0.0, -3.0 + i * 1.32), Props.mat("T_concrete"))
		s.rotation.y = sin(i * 2.3) * 0.12
	_lawn(root)

	for side in [-1, 1]:
		Props.wall(root, Vector3(1, 6, 40), Vector3(13.0 * side, 3, 2))
	Props.wall(root, Vector3(30, 6, 1), Vector3(0, 3, 10.9))
	Props.wall(root, Vector3(40, 1, 60), Vector3(0, -0.5, 0))
	Props.wall(root, Vector3(30, 6, 1), Vector3(0, 3, -6.0))


static func _light(root: Node3D) -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 38, 0)
	sun.light_color = Color(1.0, 0.93, 0.80)
	sun.light_energy = 1.9
	sun.shadow_enabled = true
	sun.shadow_blur = 1.2
	sun.shadow_bias = 0.03
	sun.shadow_normal_bias = 0.6
	sun.directional_shadow_max_distance = 48
	sun.directional_shadow_split_1 = 0.12
	root.add_child(sun)
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = load("res://assets/sky.gdshader")
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.82
	env.tonemap_white = 6.0
	env.ssao_enabled = true
	env.ssao_radius = 0.9
	env.ssao_intensity = 2.2
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.02
	env.fog_enabled = true
	env.fog_light_color = Color(0.66, 0.77, 0.87)
	env.fog_density = 0.0022
	env.fog_sky_affect = 0.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.06
	var we := WorldEnvironment.new()
	we.environment = env
	we.add_to_group("ambiente")
	root.add_child(we)


# Matas de césped alrededor del jugador. Cada trozo se deja de dibujar de lejos.
static func _lawn(root: Node3D) -> void:
	for gx in range(-3, 3):
		for gz in range(-1, 2):
			var c := Vector3(gx * 6.0 + 3.0, 0, gz * 4.6 + 0.1)
			grass_patch(root, c, Vector2(6.0, 4.6), 1500, func(p: Vector3) -> bool: return not _blocked(p))


static func _blocked(p: Vector3) -> bool:
	if p.z > 6.95 or p.z < -5.5:
		return true
	if absf(p.x - 4.1) < 1.0 and p.z > -5.4:
		return true
	if p.distance_to(Garden.HATCH) < 1.45 or p.distance_to(Sim.STAND) < 0.6:
		return true
	return p.x > -9.0 and p.x < -0.5 and p.z > 1.7 and p.z < 6.0


static func grass_patch(root: Node3D, center: Vector3, size: Vector2, count: int, ok: Callable) -> MultiMeshInstance3D:
	var r := RandomNumberGenerator.new()
	r.seed = hash(center)
	var xf: Array[Transform3D] = []
	for i in count:
		var p := center + Vector3(r.randf_range(-0.5, 0.5) * size.x, 0, r.randf_range(-0.5, 0.5) * size.y)
		if ok.call(p):
			var s := r.randf_range(0.6, 1.2)
			xf.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(s, s * r.randf_range(0.6, 1.1), s)), p - center))
	var quad := QuadMesh.new()
	quad.size = Vector2(0.2, 0.13)
	quad.center_offset = Vector3(0, 0.06, 0)
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/blades.gdshader")
	m.set_shader_parameter("tex", load("res://assets/tex/grass_blades.png"))
	quad.material = m
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
		var k := r.randf_range(0.8, 1.15)
		mm.set_instance_custom_data(i, Color(k * r.randf_range(0.95, 1.15), k * 0.92, k * 0.9))
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.position = center
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.visibility_range_end = 24.0
	n.add_to_group("cesped")
	root.add_child(n)
	return n


## Calidad baja: para gráficas integradas.
static func set_quality(tree: SceneTree, high: bool) -> void:
	for we: WorldEnvironment in tree.get_nodes_in_group("ambiente"):
		we.environment.ssao_enabled = high
		we.environment.glow_enabled = high
	for g: GeometryInstance3D in tree.get_nodes_in_group("cesped"):
		g.visibility_range_end = 24.0 if high else 7.0
	tree.root.msaa_3d = Viewport.MSAA_4X if high else Viewport.MSAA_DISABLED
	tree.root.scaling_3d_scale = 1.0 if high else 0.75
	RenderingServer.directional_shadow_atlas_set_size(4096 if high else 2048, true)


## Valla del jardín. Hueco para salir a la acera entre x = 0 y x = 6.
static func fence(root: Node3D) -> Node3D:
	var f := Node3D.new()
	root.add_child(f)
	for i in 5:
		Props.make("props/valla", f, Vector3(-9 + i * 2, 0, 6.72))
	for i in 2:
		Props.make("props/valla", f, Vector3(7 + i * 2, 0, 6.72))
	for i in 6:
		Props.make("props/valla", f, Vector3(-10, 0, 5.7 - i * 2), -PI / 2)
		Props.make("props/valla", f, Vector3(10, 0, 5.7 - i * 2), PI / 2)
	Props.wall(f, Vector3(10, 3, 0.2), Vector3(-5, 1.5, 6.72))
	Props.wall(f, Vector3(4, 3, 0.2), Vector3(8, 1.5, 6.72))
	for x in [-10, 10]:
		Props.wall(f, Vector3(0.2, 3, 12), Vector3(x, 1.5, 0.7))
	return f
