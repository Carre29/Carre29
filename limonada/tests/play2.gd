extends "res://tests/play.gd"
## Segunda parte, para poder lanzarla a la vez que play.gd: el local, la recreativa y el billar.

func _run() -> void:
	await process_frame
	root.size = Vector2i(1280, 720)
	main = load("res://main.tscn").instantiate()
	main.save_path = "user://prueba2.save"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(main.save_path))
	root.add_child(main)
	await frames(10)
	if main._intro: main._intro.finished.emit()
	await frames(10)
	var s: Sim = main.sim
	s.started = true; s.stats.served = 70; s.stats.squeezed = 70; s.family = 2; s.has_key = true; s.shed_open = true; s.rug_moved = true; s.hatch_open = true
	s.flat = true; s._next_happening = 1e9; s.money = 100000; s.day_t = Sim.DAY_TIME * 0.2; s.cellar._next_order = 1e9; s.cellar._next_story = 1e9
	main.ui.close_all(); main._resume()
	await frames(10)
	await _picture(s)
	await _solid(s)
	await _chest_plan(s)
	await _local(s)
	await _arcade(s)
	await _pool(s)
	print("FALLOS: %d" % fails)
	quit()

## Imagen: ajustes, ratón a cualquier resolución y cámara suave entre pasos de física.
func _picture(s: Sim) -> void:
	main.screen.sharp = 0; main.screen.full = true
	await tap(KEY_ESCAPE); await press_button("Ajustes"); await press_button("Imagen y pantalla")
	check(main.ui._picture_page.visible and not main.ui._settings.visible and main.ui._options.size.disabled, "página de imagen")
	await press_button("Nitidez: automática"); check(main.screen.sharp == 100 and find_button("Nitidez: 100 %") != null, "elegir nitidez")
	await press_button("Nitidez: 100 %"); check(is_equal_approx(root.scaling_3d_scale, 0.85), "y se aplica")
	await press_button("Pantalla: completa"); check(not main.screen.full and not main.ui._options.size.disabled, "pasar a ventana")
	await tap(KEY_ESCAPE); await tap(KEY_F11); check(main.screen.full, "F11 vuelve a pantalla completa")
	var c := ConfigFile.new(); main.screen.write(c); var other := Screen.new(); other.read(c)
	check(other.sharp == 85 and other.full and other.fov == main.screen.fov, "se guardan"); other.free()
	check(Screen.fit(1.0, 33.0, 60) < 0.75 and Screen.fit(1.0, 5.0, 60) == 1.0 and Screen.fit(1.0, 500.0, 60) == Screen.LEAST, "la automática baja si la gráfica no llega")
	main.screen.sharp = 0; main.screen.apply()
	var turned := []
	for wide in [Vector2i(1280, 720), Vector2i(2560, 1440)]:
		root.size = wide; await frames(3); var was: float = main.player.rotation.y
		var m := InputEventMouseMotion.new(); m.position = Vector2(300, 300); m.relative = Vector2(100, 0); m.screen_relative = Vector2(100, 0)
		Input.parse_input_event(m); await frames(2); turned.append(was - main.player.rotation.y)
	root.size = Vector2i(1280, 720); await frames(2)
	check(absf(turned[0]) > 0.05 and is_equal_approx(turned[0], turned[1]), "el ratón gira igual a cualquier resolución")
	# A 144 imágenes por segundo la cámara tiene que avanzar en todas
	await stand_at(Vector3(-10, 0, 14.4), Vector3(20, 1.6, 14.4))
	key(KEY_W, true); await create_timer(0.5).timeout
	main.set_physics_process(false); var steps := []
	for i in 30:
		if i % 5 in [0, 2]: main._physics_process(1.0 / 60.0)  # dos pasos cada cinco imágenes: 144 Hz
		steps.append(main._cam_to.x - main._cam_from.x)
	key(KEY_W, false); main.set_physics_process(true); await frames(3)
	check(steps.min() > 0.02 and main._cam_from.distance_to(main._cam_to) < 0.2, "la cámara tiene recorrido que repartir entre pasos")
	await stand_at(Vector3(5, 0, 9), Vector3(5, 1.6, 20)); await frames(3)
	check(Vector2(main.camera.position.x, main.camera.position.z).length() < 0.01, "parado, la cámara está en su sitio")

func _local(s: Sim) -> void:
	var p := s.shop; var O := Store.AT
	check(main.store_view._closed.visible, "local en venta desde el principio")
	await stand_at(O + Vector3(0, 0, -2.0), O + Vector3(0, 1.5, 3)); await hold(KEY_W, 1.2)
	check(main.player.position.z < O.z + 0.1, "cerrado no se entra")
	s.plots[0].merge({"owned": true, "planted": true, "growth": 1.0, "ripe": 0}, true)
	for i in range(1, 16): s.plots[i].owned = false
	s.up.kit = 0; s.saplings = 0
	await stand_at(O + Vector3(-2.6, 0, -2.9), O + Vector3(-2.6, 1.7, -1.0))
	await tap(KEY_E, 0.3); check(not p.owned, "sin dinero no se compra")
	# Por el portátil: anuncio, contrato, firma con el ratón y sello
	await stand_at(Garden.LAPTOP + Vector3(0, -0.76, -1.2), Garden.LAPTOP + Vector3(0, 0.15, 0)); await tap(KEY_E)
	s.money = 900000; await frames(3); await press_button("Mi negocio")
	await press_button(Sim.euros(Store.COST) + "\nVer el contrato")
	var paper: Contract = main.ui.contract
	check(paper.visible and not main.ui._shop.visible and paper._ok.disabled, "el contrato sale en pantalla")
	await create_timer(0.8).timeout
	var o: Vector2 = paper._origin()
	await _swipe(o + Vector2(90, 510), o + Vector2(250, 540)); await _swipe(o + Vector2(250, 500), o + Vector2(430, 545))
	check(paper._strokes.size() == 2 and not paper._ok.disabled, "firmar con el ratón")
	await press_button("Entregar el contrato"); await create_timer(2.0).timeout
	check(p.owned and main.ui._report.visible and not paper.visible, "sellado: el local es tuyo")
	await press_button("A cargar cajas"); await frames(5)
	check(not main.garden._table.visible and not main.garden._shelf.root.visible and s.boxes.size() == 4, "la mesa se ha recogido en cuatro cajas")
	# Llevar una a mano y las demás en camión
	var b: Dictionary = s.boxes[0]
	await stand_at(b.pos + Vector3(0, 0, 1.4), b.pos + Vector3(0, 0.3, 0)); await tap(KEY_E, 0.5)
	check(Sim.MOVE.has(s.hands.box.keys()[0]), "coger una caja de la mudanza")
	await stand_at(O + StoreView.OFFICE + Vector3(0, 0, 1.6), O + StoreView.OFFICE + Vector3(0, 1.0, 0)); await tap(KEY_E, 1.3)
	check(p.placed.size() == 1 and s.hands.box.is_empty(), "colocarla en el despacho")
	b = s.boxes[0]; await stand_at(b.pos + Vector3(0, 0, 1.4), b.pos + Vector3(0, 0.3, 0)); await tap(KEY_Q, 0.3)
	check(p.placed.size() == 4 and s.boxes.is_empty() and main.ui._report.visible, "el camión lleva el resto")
	await press_button("Abrir la tienda"); await frames(4)
	# Cortar un limonero que quedaba
	await stand_at(Sim.CHEST + Vector3(1.4, 0, 0), Sim.CHEST + Vector3(0, 0.5, 0)); await tap(KEY_E)
	check(main.ui.chest.visible, "abrir el baúl"); await press_button("Coger el hacha")
	check(s.hands.tool == "hacha" and not main.ui.busy(), "hacha en mano")
	await stand_at(Sim.PLOTS[0] + Vector3(0, 0, 1.7), Sim.PLOTS[0] + Vector3(0, 1.0, 0)); await tap(KEY_E, 3.2)
	check(s.orchard() == 0 and s.hands.tool == "", "cortar el último limonero"); await frames(3)
	check(not main.garden._chest.visible, "y el baúl se va con el huerto")
	p._next_client = 1e9; p.rng.seed = 5
	# Andando: puerta, tienda, obrador y campo
	await stand_at(O + Vector3(0, 0, -2.0), O + Vector3(0, 1.5, 3)); await hold(KEY_W, 1.3)
	check(main.player.position.z > O.z + 1.5, "entrar por la puerta")
	await stand_at(O + Vector3(5.0, 0, 3.0), O + Vector3(5.0, 1.5, 20)); await hold(KEY_W, 4.6)
	check(main.player.position.z > O.z + 15.6, "cruzar el obrador y salir al campo")
	# Recoger y dejar
	await stand_at(O + Store.tree_at(1) + Vector3(0, 0, -1.7), O + Store.tree_at(1) + Vector3(0, 1.1, 0))
	await tap(KEY_E, 1.0); check(s.hands.lemons > 0, "coger limones del campo")
	await stand_at(O + Store.CRATE + Vector3(0, 0, 1.6), O + Store.CRATE + Vector3(0, 0.4, 0))
	await tap(KEY_E, 0.7); check(s.hands.lemons == 0 and p.lemons > 0, "dejarlos en el almacén")
	p.lemons = 200; await create_timer(16.0).timeout
	check(p.machines[0].tray >= 3, "la máquina trabaja")
	await stand_at(O + Store.machine_at(0) + Vector3(0, 0, -1.6), O + Store.machine_at(0) + Vector3(0, 1.1, -0.2))
	await tap(KEY_E, 0.6); check(p.hold.get("n", 0) >= 3 and main.hands._held.size() > 3, "coger la bandeja")
	await stand_at(O + Store.slot("clasica") + Vector3(0, 0, -1.3), O + Store.slot("clasica") + Vector3(0, 1.2, -0.2))
	await tap(KEY_E, 0.4); check(p.hold.is_empty() and s.glasses >= 3, "meterla en la nevera")
	p._spawn(s, 9.0); await create_timer(17.0).timeout
	check(not p.first().is_empty() and main.store_view._people.size() == 1, "un cliente en el mostrador")
	await stand_at(O + Store.slot("clasica") + Vector3(0, 0, -1.3), O + Store.slot("clasica") + Vector3(0, 1.2, -0.2))
	await tap(KEY_E, 0.4); check(p.hold.get("k", "") == "clasica", "coger lo que pide")
	await stand_at(O + Vector3(0, 0, 6.0), p.first().pos + Vector3(0, 1.35, 0))
	var had := s.money; await tap(KEY_E, 0.5); check(s.money == had + 300 and p.sold == 1, "dárselo y cobrar")
	# Caja registradora
	await stand_at(O + Store.REGISTER + Vector3(0, 0, 1.0), O + Store.REGISTER + Vector3(0, 1.2, 0))
	await tap(KEY_E); check(main.ui.till.visible and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "abrir la caja")
	s.money = 5000000; p.price.clasica = 300; await frames(4)
	await press_button("Comprar receta  " + Sim.euros(25000)); check(p.known.has("menta"), "comprar una receta")
	await press_button(" + "); check(p.price.clasica == 320, "subir un precio")
	await press_button("Mejoras"); await frames(3); await press_button("Comprar  " + Sim.euros(80000)); check(p.up.machine == 1 and p.machines[1].product == "menta", "otra máquina, y ya hace la receta nueva")
	await press_button("Equipo"); await frames(3); await press_button("Contratar  " + Sim.euros(12000)); check(p.staff.clerk == 1, "contratar")
	await tap(KEY_ESCAPE); check(not main.ui.busy(), "cerrar")
	await stand_at(O + Store.machine_at(1) + Vector3(0, 0, -1.6), O + Store.machine_at(1) + Vector3(0, 1.1, -0.2))
	p.machines[1].tray = 0; await frames(2); await tap(KEY_E); check(main.ui.till.machine == 1, "elegir qué hace la máquina")
	await press_button("Hacer esto"); check(p.machines[1].product == "clasica" and not main.ui.busy(), "cambiarla")
	# Día entero con el equipo, sin errores
	for k: String in Store.STAFF: while s.act("store_hire", k) == "": pass
	for k: String in Store.UPGRADES: while p.cost(k) >= 0: s.act("store_up", k)
	for k: String in Store.PRODUCTS: s.act("store_recipe", k)
	p._next_client = 1.0; await create_timer(50.0).timeout
	check(p.sold > 3 and main.store_view._crew.size() == 7 and main.store_view._deco_is == 3, "la tienda llena de gente (%d ventas)" % p.sold)
	main._save(); var again := Sim.new(1)
	check(again.from_dict(s.to_dict()) and again.shop.owned, "se guarda")

## Nada se atraviesa: se anda contra cada cosa y hay que quedarse fuera.
func _solid(s: Sim) -> void:
	s.home = {"pool": true, "bbq": true}; s.started = true; s.style = "playa"; s.up.flavor = 3; s.plots[5].merge({"owned": true, "planted": true, "growth": 1.0}, true); s.plots[0].planted = false
	await frames(4)
	var bad := []
	for it: Array in [["árbol", Vector3(13.8, 0, -4), 0.35], ["hidrante", Vector3(16, 0, 19.3), 0.2], ["farola", Vector3(8, 0, 10.05), 0.15], ["buzón", Garden.MAILBOX, 0.2], ["papelera", Vector3(-5.2, 0, 7.45), 0.25], ["banco", Vector3(-3.6, 0, 7.45), 0.25],
			["barra de la piscina", Garden.BAR, 0.5], ["mesa de flores", Garden.FLOWERS, 0.3], ["gramola", Garden.MUSIC, 0.3], ["tumbona", Vector3(0, 0, -20.5 - 4.35), 0.3], ["sombrilla", Vector3(1.3, 0, -20.5 - 4.7), 0.1], ["poste", Vector3(24, 0, 20.6), 0.15],
			["baúl", Sim.CHEST, 0.25], ["limonero", Sim.PLOTS[5], 0.2], ["bancal", Sim.HERBS[1], 0.3], ["adorno", Garden.STYLE_AT, 0.25], ["mesa", Sim.STAND, 0.35]]:
		var near := INF
		for side in 4:
			var d := Vector3(0, 0, 1).rotated(Vector3.UP, side * PI / 2)
			main.player.position = it[1] + d * 2.3; main.player.velocity = Vector3.ZERO; main.player.position.y = 0.02
			var body: CharacterBody3D = main.player
			for k in 40: body.velocity = -d * 5.0; body.move_and_slide(); near = minf(near, Vector2(body.position.x - it[1].x, body.position.z - it[1].z).length())
			await frames(1)
		if near < it[2]: bad.append("%s (%.2f)" % [it[0], near])
	check(bad.is_empty(), "nada se atraviesa: %s" % str(bad))
	s.home = {}; s.style = ""; s.up.flavor = 0; s.plots[5].planted = false; await frames(3)

func _chest_plan(s: Sim) -> void:
	s.up.kit = 1; s.saplings = 1; for p in s.plots: p.merge({"owned": false, "planted": false}, true)
	await stand_at(Sim.CHEST + Vector3(1.4, 0, 0), Sim.CHEST + Vector3(0, 0.5, 0)); await tap(KEY_E); await frames(4)
	var c: ChestUI = main.ui.chest
	check(c.visible and c.cells.size() == 16, "el plano del huerto")
	await click(c.cells[6]); check(s.plots[6].owned and s.up.kit == 0, "montar una parcela desde el baúl"); await frames(4)
	await press_button("Plantar limonero"); await frames(4); await click(c.cells[6]); check(s.plots[6].planted and s.saplings == 0, "y plantar")
	await tap(KEY_ESCAPE); check(not main.ui.busy(), "cerrar el baúl")
	# Escribir cantidades en el mercado
	s.cellar.cash = 900000; main._open(func() -> void: main.ui.open_terminal("Comprar")); await frames(4)
	var e: LineEdit = main.ui.terminal._body.find_children("*", "LineEdit", true, false)[0]
	await click(e); e.text = "20"; e.text_submitted.emit("20"); await frames(3)
	check(main.ui.terminal._cart.values() == [20], "escribir 20 en el mercado negro"); await tap(KEY_ESCAPE)
	s.money = 900000; main._open(func() -> void: main.ui.open_shop("net")); await frames(3); await press_button("Comprar")
	main.ui._add_to_cart("sapling", 1); await frames(3); e = main.ui._cart_list.find_children("*", "LineEdit", true, false)[0]
	await click(e); e.text = "12"; e.text_submitted.emit("12"); await frames(3)
	check(main.ui._cart.sapling == 12, "y en la tienda"); await tap(KEY_ESCAPE)
	s.cellar.cash = 0; s.money = 100000

func _arcade(s: Sim) -> void:
	s._add_piece("arcade", [0.0, 0.0, 0.0, 0.0]); s._add_piece("billiard", [-2.4, 0.0, 2.3, 0.0])
	main._travel("home"); await create_timer(0.6).timeout
	await stand_at(HomeView.AT + Vector3(0, 0, 1.6), HomeView.AT + Vector3(0, 1.2, 0))
	await tap(KEY_E)
	var a: Arcade = main.ui.arcade
	check(a.visible and a.game == null, "encender la recreativa")
	await tap(KEY_S); await tap(KEY_S); await tap(KEY_SPACE)
	check(a.game is Arcade.Bricks, "elegir juego con el teclado")
	var bar: float = a.game.bar; await hold(KEY_D, 0.4); check(a.game.bar > bar + 50, "la barra se mueve")
	a.game.score = 777; a.game.lives = 1; a.game.speed = Vector2(0, 900); a.game.ball = Vector2(20, 470); await create_timer(1.2).timeout
	check(a.game.over and s.stats.get("r_bricks", 0) >= 777, "se guarda el récord")
	await tap(KEY_ESCAPE); check(not main.ui.busy() and main.ui._hud.visible, "dejar la recreativa")

func _pool(s: Sim) -> void:
	var g: PoolGame = main.pool_game
	await stand_at(HomeView.AT + Vector3(-2.4, 0, 0.9), HomeView.AT + Vector3(-2.4, 0.7, 2.3))
	await tap(KEY_E); await create_timer(0.8).timeout
	check(g.active() and g.camera.current and g.phase == "", "acercarse al billar")
	await click(g._menu.get_child(1)); check(g.mode == "rulo" and g.phase == "aim", "contra Rulo")
	var at: Vector2 = g.camera.unproject_position(g.to_global(Vector3(0.45, PoolGame.HIGH, 0.0)))
	for down in [true, false]:
		var mv := InputEventMouseMotion.new(); mv.position = at; mv.global_position = at; Input.parse_input_event(mv); await frames(2)
		var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = down; e.position = at; e.global_position = at
		Input.parse_input_event(e); await create_timer(0.9 if down else 0.1).timeout
	check(g.shots == 1 and g.phase == "roll" and absf(g.aim.y) < 0.02, "apuntar, cargar y tirar con el ratón")
	var n := 0
	while g.shots < 2 and n < 40: n += 1; await create_timer(0.5).timeout; if g.phase == "aim": g.turn = 1; g.phase = "think"
	check(g.shots >= 2, "luego tira Rulo")
	await tap(KEY_ESCAPE); check(not g.active() and main.camera.current and not main.ui.busy(), "dejar el taco")
