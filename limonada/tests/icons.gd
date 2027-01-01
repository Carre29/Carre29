extends SceneTree
## Fotos de producto para la tienda. xvfb-run godot --path . --script tests/icons.gd
# artículo: [modelo, giro, tamaño en metros que debe caber, altura del centro]
const ITEMS := {"cups": ["pila_vasos", 0.5, 0.30, 0.09], "limonada": ["vaso", 0.5, 0.24, 0.09], "spray": ["insecticida", 0.7, 0.30, 0.125], "sapling": ["plantel", 0.4, 0.82, 0.34],
	"plot": ["", 0.6, 2.9, 0.1], "can": ["regadera", 0.9, 0.50, 0.17], "sign": ["toldo", 0.5, 3.6, 1.35], "juicer": ["exprimidora", 0.5, 0.68, 0.29],
	"fence": ["valla", 0.45, 2.2, 0.55], "sprinkler": ["aspersor", 0.5, 0.42, 0.18], "cesta": ["cesta", 0.5, 0.50, 0.17], "mochila": ["mochila", 2.7, 0.72, 0.27], "camara": ["camara", 0.6, 0.62, -0.10], "alarma": ["alarma", 0.3, 0.46, 0.04],
	"pizarra": ["pizarra", 0.5, 1.45, 0.52], "luces": ["toldo", 0.5, 3.6, 1.35], "limones": ["caja_limones", 0.5, 0.66, 0.13],
	"g_gorra": ["g_gorra", 0.5, 0.5, 0.02], "g_paja": ["g_paja", 0.5, 0.8, 0.03], "g_corona": ["g_corona", 0.4, 0.5, 0.03], "g_gafas": ["g_gafas", 0.35, 0.36, 0.0], "g_limon": ["g_limon", 0.5, 0.95, -0.03], "g_pistola_agua": ["pistola_agua", 2.2, 0.42, 0.0], "g_bate": ["bate", 0.5, 0.85, 0.35],
	"e_playa": ["e_playa", 0.5, 3.0, 1.2], "e_retro": ["e_retro", 0.5, 1.8, 0.75], "e_fiesta": ["e_fiesta", 0.5, 2.6, 1.15], "e_magico": ["e_magico", 0.5, 1.7, 0.6], "sobre": ["sobre", 0.3, 0.34, 0.12], "lavadora": ["lavadora_ind", 0.5, 1.9, 0.7],
	"m_cama": ["m_cama", 0.6, 2.9, 0.5], "m_sofa": ["m_sofa", 0.45, 2.5, 0.4], "m_sillon": ["m_sillon", 0.5, 1.6, 0.4], "m_mesita": ["m_mesita", 0.5, 1.4, 0.25], "m_tele": ["m_tele", 0.4, 2.1, 0.7], "m_alfombra": ["m_alfombra", 0.5, 2.9, 0.0], "m_lampara": ["m_lampara", 0.0, 1.95, 0.82], "m_planta": ["m_planta", 0.3, 1.6, 0.65], "m_mesa": ["m_mesa", 0.5, 1.9, 0.42], "m_silla": ["m_silla", 0.6, 1.2, 0.48], "m_cocina": ["m_cocina", 0.4, 3.2, 1.05], "m_nevera": ["m_nevera", 0.5, 2.2, 0.92], "m_libreria": ["m_libreria", 0.4, 2.3, 1.0], "m_estante": ["m_estante", 0.4, 1.15, 0.08], "m_comoda": ["m_comoda", 0.5, 1.6, 0.55], "m_cuadro": ["m_cuadro", 0.3, 1.1, 0.0], "m_neon": ["m_neon", 0.3, 1.0, 0.0], "m_acuario": ["m_acuario", 0.4, 1.7, 0.6], "m_recreativa": ["m_recreativa", 0.6, 2.2, 0.9], "m_guitarra": ["m_guitarra", 0.4, 1.4, 0.6], "m_billar": ["m_billar", 0.5, 3.0, 0.45], "m_bar": ["m_bar", 0.4, 1.9, 0.7], "m_escritorio": ["m_escritorio", 0.5, 1.7, 0.55], "ing_limon": ["ing_limon", 0.35, 0.50, 0.14], "ing_menta": ["ing_menta", 0.3, 0.52, 0.20], "ing_fresa": ["ing_fresa", 0.3, 0.42, 0.15], "ing_frambuesa": ["ing_frambuesa", 0.3, 0.38, 0.14], "ventilador": ["ventilador", 0.4, 0.85, 0.0], "podadora": ["podadora", 0.4, 1.1, 0.35], "sembradora": ["sembradora", 0.6, 1.0, 0.32], "estanteria": ["m_libreria", 0.4, 2.3, 1.0], "z_clasica": ["z_clasica", 0.3, 0.24, 0.08], "z_menta": ["z_menta", 0.3, 0.24, 0.08], "z_rosa": ["z_rosa", 0.3, 0.24, 0.08], "z_gas": ["z_gas", 0.3, 0.24, 0.08], "z_granizado": ["z_granizado", 0.3, 0.26, 0.09], "z_sorbete": ["z_sorbete", 0.3, 0.22, 0.08], "z_tarta": ["z_tarta", 0.3, 0.2, 0.03], "maquina_zumo": ["maquina_zumo", 0.4, 2.3, 0.85], "nevera_tienda": ["nevera_tienda", 0.4, 2.5, 1.0], "mesa_tienda": ["mesa_tienda", 0.4, 1.7, 0.4], "caja_limones": ["caja_limones", 0.5, 0.8, 0.1], "brazo_recoger": ["pinza", 0.4, 0.62, 0.0], "brazo_podar": ["pinza", 1.2, 0.62, 0.0], "brazo_sembrar": ["pinza", 2.0, 0.62, 0.0], "azucar": ["azucar", 0.4, 0.46, 0.10], "hielo": ["hielo", 0.5, 0.42, 0.13], "hamburguesa": ["hamburguesa", 0.5, 0.19, 0.045], "repartidor": ["caja_envio", 0.6, 0.85, 0.2], 	"menta": ["mata_menta", 0.5, 1.15, 0.28], "fresa": ["mata_fresa", 0.5, 1.15, 0.24], "frambuesa": ["mata_frambuesa", 0.5, 1.2, 0.4], "embolsadora": ["embolsadora", 0.5, 1.45, 0.55], "dron": ["dron", 0.6, 0.6, -0.05], "sala": ["maceta", 0.5, 0.8, 0.2], "ayudante": ["regadera", 0.6, 0.55, 0.17], "cama": ["cama", 0.6, 2.7, 0.5], "sofa": ["sofa", 0.4, 2.5, 0.42], "mueble_tv": ["mueble_tv", 0.4, 2.1, 0.6], "lampara": ["lampara", 0.0, 1.9, 0.8],
	"planta": ["planta", 0.3, 1.3, 0.5], "cuadro1": ["cuadro1", 0.3, 1.1, 0.0], "mesa_comedor": ["mesa_comedor", 0.5, 1.8, 0.45], "cocina": ["cocina", 0.4, 4.0, 1.0], "libreria": ["libreria", 0.4, 2.3, 1.0], "acuario": ["acuario", 0.4, 1.7, 0.65],
	"recreativa": ["recreativa", 0.5, 2.2, 0.95], "gnomo": ["gnomo", 0.4, 0.95, 0.38], "barbacoa": ["barbacoa", 0.5, 1.7, 0.6], "piscina": ["piscina", 0.5, 5.4, 0.2], "coche2": ["coche2", 0.7, 4.6, 0.7], "casita": ["casa5", 0.5, 13.5, 2.4],
	"bolsa": ["b_azul", 0.4, 0.17, 0.06], "maceta": ["maceta", 0.5, 0.62, 0.18], "foco": ["foco", 0.5, 1.2, 0.0], "movil": ["movil", 0.5, 0.21, 0.075]}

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
		if k == "luces":
			for i in 13:
				var mt := StandardMaterial3D.new()
				mt.albedo_color = [Color(1.0, 0.7, 0.2), Color(1.0, 0.3, 0.2), Color(0.3, 0.8, 0.4)][i % 3]
				mt.emission_enabled = true
				mt.emission = mt.albedo_color
				var sp := SphereMesh.new()
				sp.radius = 0.09
				sp.height = 0.18
				var b := MeshInstance3D.new()
				b.mesh = sp
				b.material_override = mt
				n.add_child(b)
				b.position = Vector3(-1.4 + i * 0.233, 1.92 - 0.10 * absf(sin(i * PI / 4.0)), 0.72)
		n.rotation.y = d[1]
		cam.size = d[2]
		cam.look_at_from_position(Vector3(0, d[3] + 3.0, 7.0), Vector3(0, d[3], 0))
		for i in 4: await process_frame
		await RenderingServer.frame_post_draw
		var im := vp.get_texture().get_image()
		im.resize(384, 384, Image.INTERPOLATE_LANCZOS)
		im.save_png("res://assets/ui/%s.png" % k)
		n.free()
	quit()
