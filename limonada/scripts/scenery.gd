class_name Scenery
## Lo que no cambia durante la partida: casa, calle, césped, vecinos.

const GRASS := Color("7ec850")
const WOOD := Color("a9713f")
const CREAM := Color("fff4d6")


static func build(root: Node3D) -> void:
	_light(root)
	Shapes.box(root, Vector3(120, 0.2, 60), Vector3(0, -0.1, -23), GRASS)
	Shapes.box(root, Vector3(120, 0.24, 4), Vector3(0, -0.1, 9), Color("d8d3c8"))
	Shapes.box(root, Vector3(120, 0.2, 8), Vector3(0, -0.14, 15), Color("5b5f68"))
	Shapes.box(root, Vector3(120, 0.2, 40), Vector3(0, -0.1, 39), GRASS)
	for i in range(-12, 13):
		Shapes.box(root, Vector3(2, 0.02, 0.18), Vector3(i * 4.5, -0.03, 15), Color("f5f0dc"))
		Shapes.box(root, Vector3(0.05, 0.02, 4), Vector3(i * 2.0, 0.02, 9), Color("b9b4a8"))
	_house(root, Vector3(0, 0, -10.5), Color("fbe3b4"), Color("c8553d"), 0.0)
	Shapes.wall(root, Vector3(15, 6, 6.6), Vector3(0, 3, -10.5))
	var walls := [Color("bfe0e8"), Color("f4c6c6"), Color("d7e8bf"), Color("e3d2ef")]
	for i in 4:
		_house(root, Vector3(-27 + i * 18, 0, 26), walls[i], Color("7a5c8c").lerp(Color("4f7f8f"), i / 3.0), PI)
	for x in [-21.0, 21.0]:
		_house(root, Vector3(x, 0, -10.5), walls[0] if x < 0 else walls[2], Color("8c6b4f"), 0.0)
	var r := RandomNumberGenerator.new()
	r.seed = 7
	for i in 26:
		var side := -1.0 if i % 2 else 1.0
		var pos := Vector3(r.randf_range(12.5, 50) * side, 0, r.randf_range(-30, -17))
		if i > 15:
			pos = Vector3(r.randf_range(-50, 50), 0, r.randf_range(33, 45))
		_tree(root, pos, r.randf_range(1.0, 1.7))
	for i in 60:
		var pos := Vector3(r.randf_range(-10, 10), 0.04, r.randf_range(-6.5, 6.5))
		if pos.x < 2.5 and pos.z < 1.5:
			continue
		Shapes.ball(root, 0.06, pos, [Color.WHITE, Color("ffd24a"), Color("f58fb0")][i % 3])
	# Camino de la casa a la acera
	for i in 7:
		Shapes.tube(root, 0.45, 0.45, 0.05, Vector3(3.6 + sin(i * 1.7) * 0.15, 0.01, -5.8 + i * 1.9), Color("cfc8b8"))
	# Límites de la zona de juego
	for side in [-1, 1]:
		Shapes.wall(root, Vector3(1, 6, 30), Vector3(13.5 * side, 3, 2))
	Shapes.wall(root, Vector3(30, 6, 1), Vector3(0, 3, 11.6))
	Shapes.wall(root, Vector3(40, 1, 60), Vector3(0, -0.5, 0))
	Shapes.wall(root, Vector3(30, 6, 1), Vector3(0, 3, -7.7))


static func _light(root: Node3D) -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, 35, 0)
	sun.light_color = Color("fff1d0")
	sun.light_energy = 0.62
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 45
	root.add_child(sun)
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("4fa8e8")
	sky_mat.sky_horizon_color = Color("cfeaf7")
	sky_mat.ground_horizon_color = Color("cfeaf7")
	sky_mat.ground_bottom_color = Color("9ccf7a")
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("dcebff")
	env.ambient_light_energy = 0.42
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)


static func _house(root: Node3D, pos: Vector3, wall: Color, roof: Color, turn: float) -> void:
	var h := Node3D.new()
	h.position = pos
	h.rotation.y = turn
	root.add_child(h)
	Shapes.box(h, Vector3(12, 4, 6), Vector3(0, 2, 0), wall)
	Shapes.box(h, Vector3(12.2, 0.4, 6.2), Vector3(0, 0.2, 0), Color("9b8f80"))
	var prism := PrismMesh.new()
	prism.size = Vector3(7.4, 2.6, 13)
	Shapes.add(h, prism, Vector3(0, 5.3, 0), roof).rotation.y = PI / 2
	Shapes.box(h, Vector3(0.9, 2.2, 0.9), Vector3(3.5, 6.0, -1), Color("b5654a"))
	Shapes.box(h, Vector3(1.5, 2.5, 0.12), Vector3(3.6, 1.25, 3.02), CREAM)
	Shapes.box(h, Vector3(1.2, 2.3, 0.14), Vector3(3.6, 1.15, 3.04), Color("5d8a66"))
	Shapes.ball(h, 0.07, Vector3(4.05, 1.15, 3.15), Color("ffd24a"))
	for x in [-4.0, -0.6]:
		Shapes.box(h, Vector3(2.0, 1.6, 0.12), Vector3(x, 2.1, 3.02), CREAM)
		Shapes.box(h, Vector3(1.7, 1.3, 0.14), Vector3(x, 2.1, 3.04), Color("8fcbe0"))
		Shapes.box(h, Vector3(0.08, 1.3, 0.16), Vector3(x, 2.1, 3.05), CREAM)
		Shapes.box(h, Vector3(2.0, 0.3, 0.4), Vector3(x, 1.2, 3.2), WOOD)
		for i in 5:
			Shapes.ball(h, 0.13, Vector3(x - 0.7 + i * 0.35, 1.45, 3.22), Color("f2708f") if i % 2 else Color("ffd24a"))


static func _tree(root: Node3D, pos: Vector3, s: float) -> void:
	var t := Node3D.new()
	t.position = pos
	t.scale = Vector3.ONE * s
	root.add_child(t)
	Shapes.tube(t, 0.3, 0.2, 2.4, Vector3(0, 1.2, 0), Color("7a5236"))
	Shapes.ball(t, 1.4, Vector3(0, 3.2, 0), Color("5fae4a"))
	Shapes.ball(t, 1.0, Vector3(0.7, 4.0, 0.2), Color("6fbd55"))


## Valla del jardín. Hueco para salir a la acera por x = 0..5.
static func fence(root: Node3D) -> Node3D:
	var f := Node3D.new()
	root.add_child(f)
	var runs := [[Vector3(-10, 0, -7), Vector3(-10, 0, 6.3)], [Vector3(10, 0, -7), Vector3(10, 0, 6.3)],
		[Vector3(-10, 0, 6.3), Vector3(0, 0, 6.3)], [Vector3(5, 0, 6.3), Vector3(10, 0, 6.3)]]
	for run in runs:
		var a: Vector3 = run[0]
		var b: Vector3 = run[1]
		var length := a.distance_to(b)
		var side := (b - a) / length
		for y in [0.45, 0.95]:
			var rail := Shapes.box(f, Vector3(length, 0.1, 0.06), (a + b) / 2 + Vector3(0, y, 0), CREAM)
			rail.rotation.y = atan2(-side.z, side.x)
		for i in int(length / 0.4) + 1:
			var post := Shapes.box(f, Vector3(0.2, 1.3, 0.08), a + side * i * 0.4 + Vector3(0, 0.65, 0), Color.WHITE)
			post.rotation.y = atan2(-side.z, side.x)
		var thick := Vector3(length if side.x > 0.5 else 0.3, 3, length if side.z > 0.5 else 0.3)
		Shapes.wall(f, thick, (a + b) / 2 + Vector3(0, 1.5, 0))
	return f
