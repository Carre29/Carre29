extends SceneTree
## Fotos de producto para la tienda. xvfb-run godot --path . --script tests/icons.gd
# artículo: [modelo, giro, tamaño en metros que debe caber, altura del centro]
const ITEMS := {"cups": ["vaso", 0.5, 0.24, 0.09], "spray": ["insecticida", 0.7, 0.30, 0.125], "sapling": ["plantel", 0.4, 0.82, 0.34],
	"plot": ["", 0.6, 2.9, 0.1], "can": ["regadera", 0.9, 0.50, 0.17], "sign": ["toldo", 0.5, 3.6, 1.35], "juicer": ["exprimidora", 0.5, 0.68, 0.29],
	"fence": ["valla", 0.45, 2.2, 0.55], "sprinkler": ["aspersor", 0.5, 0.42, 0.18], "key": ["llave", 0.5, 0.46, 0.17]}

func _initialize() -> void:
	_run()

func _run() -> void:
	await process_frame
	var vp := SubViewport.new()
	vp.size = Vector2i(384, 384)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.92, 0.95, 1.0)
	env.ambient_light_energy = 0.75
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 35, 0)
	sun.light_energy = 1.1
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	vp.add_child(cam)
	var items := ITEMS.duplicate()
	for k: String in Cellar.PLANTS:
		items["p_" + k] = ["p_" + k, 0.4, 1.32, 0.52]
	for k: String in items:
		var d: Array = items[k]
		var n: Node3D
		if d[0] == "":
			n = Node3D.new()
			vp.add_child(n)
			var soil := MeshInstance3D.new()
			soil.mesh = Garden._soil_mesh()
			var m := StandardMaterial3D.new()
			Props.texture_set(m, "soil")
			soil.material_override = m
			n.add_child(soil)
			for a in [[Vector3(2.15, 0.22, 0.06), Vector3(0, 0.08, 1.05)], [Vector3(2.15, 0.22, 0.06), Vector3(0, 0.08, -1.05)], [Vector3(0.06, 0.22, 2.15), Vector3(1.05, 0.08, 0)], [Vector3(0.06, 0.22, 2.15), Vector3(-1.05, 0.08, 0)]]:
				Props.box(n, a[0], a[1], Props.mat("T_dark"))
		else:
			n = Props.make("props/" + d[0])
			vp.add_child(n)
		n.rotation.y = d[1]
		cam.size = d[2]
		cam.look_at_from_position(Vector3(0, d[3] + 3.0, 7.0), Vector3(0, d[3], 0))
		for i in 4: await process_frame
		await RenderingServer.frame_post_draw
		var im := vp.get_texture().get_image()
		im.resize(192, 192, Image.INTERPOLATE_LANCZOS)
		im.save_png("res://assets/ui/%s.png" % k)
		n.free()
	quit()
