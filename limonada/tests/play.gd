extends SceneTree
## Juega de principio a fin con teclado y ratón simulados, sin dibujar.
## godot --headless --path . --fixed-fps 60 --script tests/play.gd
var main: Node
var fails := 0

func check(ok: bool, what: String) -> void:
	print("ok    " if ok else "FALLA ", what)
	if not ok: fails += 1

func frames(n: int) -> void:
	for i in n: await process_frame

func key(k: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k; e.keycode = k; e.pressed = down
	Input.parse_input_event(e)

## Pulsa una vez y espera a que acabe la acción.
func tap(k: Key, wait := 0.0) -> void:
	key(k, true)
	await create_timer(0.05).timeout
	key(k, false)
	await create_timer(wait).timeout
	await frames(3)

func hold(k: Key, seconds: float) -> void:
	key(k, true)
	await create_timer(seconds).timeout
	key(k, false)
	await frames(3)

func mouse(rel: Vector2) -> void:
	var m := InputEventMouseMotion.new()
	m.position = root.get_visible_rect().size / 2
	m.global_position = m.position
	m.relative = rel; m.screen_relative = rel
	Input.parse_input_event(m)
	await frames(2)

func look_at(target: Vector3) -> void:
	var to: Vector3 = target - main.camera.global_position
	main.player.rotation.y = atan2(-to.x, -to.z)
	main.camera.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
	await frames(3)

func stand_at(pos: Vector3, target: Vector3) -> void:
	main.player.position = pos
	main.player.velocity = Vector3.ZERO
	await frames(2)
	await look_at(target)

func click(b: Control) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT; e.pressed = down
		e.position = b.get_global_rect().get_center(); e.global_position = e.position
		Input.parse_input_event(e)
		await frames(2)
	await frames(2)

func find_button(text: String) -> Button:
	for b: Button in main.ui.find_children("*", "Button", true, false):
		if b.text == text and b.is_visible_in_tree() and not b.disabled: return b
	print("      (no hay botón «%s»)" % text)
	return null

## Baja la lista hasta que se vea un botón.
func _scroll_to(text: String) -> void:
	await frames(3)
	for b: Button in main.ui.find_children("*", "Button", true, false):
		if b.text == text and b.is_visible_in_tree():
			var n: Node = b
			while n and not n is ScrollContainer: n = n.get_parent()
			if n: n.ensure_control_visible(b)
	await frames(3)

func press_button(text: String) -> void:
	var b := find_button(text)
	if b: await click(b)

func skip(s: Sim, seconds: float) -> void:
	for i in int(seconds * 10): s.tick(0.1)

func _initialize() -> void:
	_run()

# A 144 Hz las reglas avanzan solo en algunos fotogramas: la animación no puede cortarse.
func _walk_smooth() -> void:
	var p := Person.create("ana")
	root.add_child(p)
	var x := 0.0; var tick := 0.0; var walking := 0
	for i in 288:
		tick += 1.0 / 144.0
		while tick >= 1.0 / 60.0:
			tick -= 1.0 / 60.0
			x += Sim.WALK_SPEED / 60.0
		p.move(Vector3(x, 0, 0), 1.0 / 144.0)
		if i > 40 and p.anim.current_animation == "walk": walking += 1
	check(walking == 247, "la gente anda sin cortes a 144 Hz (%d de 247)" % walking)
	p.move(Vector3(x, 0, 0), 0.5); p.move(Vector3(x, 0, 0), 0.5); p.move(Vector3(x, 0, 0), 0.5)
	check(p.anim.current_animation == "idle", "y se para al llegar")
	p.set_mood("angry"); p.gesture = "angry"; p.move(Vector3(x, 0, 0), 0.5)
	check(p.anim.current_animation == "angry" and p._mood.angry == 1.0 and not p._faces.is_empty(), "se enfada con la cara y el cuerpo")
	p.hold_cup()
	check(p._cup != null, "se lleva el vaso en la mano")
	p.free()

func _run() -> void:
	await process_frame
	root.size = Vector2i(1280, 720)
	_walk_smooth()
	main = load("res://main.tscn").instantiate()
	main.save_path = "user://prueba.save"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(main.save_path))
	root.add_child(main)
	await frames(30)
	var s: Sim = main.sim
	check(main._intro != null and not main.ui.visible, "empieza la introducción")
	var yaw: float = main.player.rotation.y
	await mouse(Vector2(100, 0))
	check(main.player.rotation.y == yaw, "en la introducción no se mueve la cámara")
	var secs := 0
	while main._intro and secs < 120:
		await create_timer(1.0).timeout
		secs += 1
	check(secs < 90 and main._intro == null and main.camera.current and main.ui.visible, "la introducción termina sola (%d s)" % secs)
	await mouse(Vector2(120, 60))
	check(main.player.rotation.y < yaw - 0.05 and main.camera.rotation.x < -0.13, "el ratón gira la cámara")
	check(not main.garden._business.visible, "la mesa empieza vacía")
	check(not main.garden._hatch_root.visible, "la trampilla no se ve")
	# Moverse y saltar
	var at: Vector3 = main.player.position
	main.player.rotation.y = PI / 2
	await hold(KEY_W, 0.4)
	check(main.player.position.x < at.x - 0.8, "W avanza")
	key(KEY_SPACE, true)
	await create_timer(0.3).timeout
	check(main.player.position.y > 0.4, "Espacio salta (%.2f m)" % main.player.position.y)
	key(KEY_SPACE, false)
	await create_timer(0.8).timeout
	check(main.player.position.y < 0.03, "y vuelve al suelo")
	await stand_at(Vector3(2.4, 0, 5.9), Vector3(2.4, 1.6, 9))
	await hold(KEY_W, 1.0)
	check(main.player.position.z < 7.3, "la mesa no se atraviesa")
	# Empezar y comprar por internet
	await stand_at(Vector3(2.4, 0, 6.3), Sim.STAND + Vector3(0, 0.8, 0))
	await tap(KEY_E, 0.5)
	check(s.started and s.money == Sim.START_MONEY and main.garden._business.visible, "empezar el negocio")
	await look_at(Garden.LAPTOP + Vector3(0, 0.15, 0))
	await tap(KEY_E)
	check(main.ui._shop.visible, "abrir el portátil")
	for item in ["sapling", "sapling", "cups", "cups"]:
		await click(main.ui._rows[item].button)
	check(main.ui._tabs.keys() == ["Comprar", "Mi negocio"], "al empezar solo hay dos pestañas")
	check(s.money == 1500 and main.ui._cart == {"sapling": 2, "cups": 2} and main.ui._selected == "cups", "añadir al carrito no cobra")
	(main.ui._shop_body.find_children("*", "ScrollContainer", true, false)[0] as ScrollContainer).ensure_control_visible(main.ui._rows["juicer"].card)
	await frames(3)
	await click(main.ui._rows["juicer"].card)
	check(main.ui._selected == "juicer", "tocar un producto lo explica")
	await click(main.ui._cart_list.get_child(1).get_child(2))
	await click(main.ui._pay)
	check(main.ui._cart.is_empty() and s.money == 1500 - 750 and s.shipped == 1 and s.fee() == Sim.FEE and s.cups == 0, "comprar; el primer envío es gratis")
	await tap(KEY_ESCAPE)
	check(not main.ui.busy(), "Esc cierra el portátil")
	skip(s, 5)
	await frames(5)
	check(main.garden._truck.visible, "viene el camión")
	skip(s, 20)
	await frames(5)
	check(s.boxes.size() == 1 and main.garden._boxes.size() == 1, "deja la caja en la acera")
	var box: Vector3 = s.boxes[0].pos
	await stand_at(box + Vector3(0, 0, 1.2), box + Vector3(0, 0.3, 0))
	await tap(KEY_E, 0.4)
	check(not s.hands.box.is_empty() and main.hands._box.visible, "coger la caja")
	await tap(KEY_Q)
	check(s.hands.box.is_empty() and s.boxes.size() == 1, "Q la suelta")
	await look_at(s.boxes[0].pos + Vector3(0, 0.3, 0))
	await tap(KEY_E, 0.4)
	await stand_at(Sim.SHELF + Vector3(-1.5, 0, 0), Sim.SHELF + Vector3(0, 1.0, 0))
	await tap(KEY_E, 1.6)
	check(s.cups == 10 and main.garden._shelf.cups[0].visible and not main.garden._shelf.cups[1].visible, "a la estantería, y se ve")
	await stand_at(Sim.CHEST + Vector3(1.6, 0, 0), Sim.CHEST + Vector3(0, 0.5, 0))
	await tap(KEY_E, 1.5)
	check(s.saplings == 2 and s.hands.box.is_empty() and main.garden._shelf.sapling[0].visible, "los limoneros, al baúl del huerto")
	# Huerto
	for i in 2:
		var p := Sim.PLOTS[i]
		await stand_at(p + Vector3(0, 0, -1.7), p + Vector3(0, 0.3, 0))
		await hold(KEY_E, 3.0)
		check(s.plots[i].planted and s.plots[i].water == 0.0, "mantener E no encadena acciones (%d)" % (i + 1))
		await tap(KEY_E, 1.1)
		check(s.plots[i].water > 0.9, "regar %d" % (i + 1))
	skip(s, 90)
	check(s.customers.is_empty(), "nadie viene antes de tener limonada")
	s.act("water", 0)
	var p0 := Sim.PLOTS[0]
	await stand_at(p0 + Vector3(0, 0, -1.7), p0 + Vector3(0, 1.0, 0))
	await tap(KEY_E, 0.7)
	check(s.hands.lemons >= 2 and s.lemons == 0, "recoger a mano")
	key(KEY_E, true)
	s.plots[0].water = 0.0
	await frames(12)
	check(main.ui._work_box.visible and main.ui._work_bar.value > 0.05, "sale la barra mientras trabajas")
	key(KEY_E, false)
	await create_timer(1.2).timeout
	check(not main.ui._work_box.visible, "y se quita al acabar")
	await stand_at(Sim.CRATE + Vector3(0, 0, -1.4), Sim.CRATE + Vector3(0, 0.35, 0))
	await tap(KEY_E, 0.6)
	check(s.hands.lemons == 0 and s.lemons >= 2, "dejar en el cajón")
	await stand_at(Vector3(3.2, 0, 6.4), Garden.PRESS + Vector3(0, 0.25, 0))
	await tap(KEY_E, 0.6)
	check(main._press == 1 and s.glasses == 0 and main.garden._halves.visible, "primero se cortan")
	await tap(KEY_E, 0.6)
	await tap(KEY_E, 0.6)
	check(s.glasses == 1 and main._press == 0, "y se exprimen con dos golpes de palanca")
	# Clientes
	s.glasses = 5; s.act("price", 50); s.stats.served = 12
	for i in 900:
		s.tick(0.1)
		if s._first_ready(): break
	await stand_at(Vector3(2.4, 0, 6.3), Sim.STAND + Vector3(0, 0.95, 0.1))
	check(main.looked_at().get("action", "") == "serve", "mirar a la mesa ofrece servir")
	await look_at(s.queue()[0].pos + Vector3(0, 1.35, 0))
	check(main.looked_at().get("action", "") == "serve", "mirar al cliente también")
	var m := s.money
	await tap(KEY_E, 0.55)
	check(s.money == m + 50, "servir y cobrar")
	var him: Dictionary = s.customers.filter(func(c: Dictionary) -> bool: return c.state == "take")[0]
	check(main.garden._people[him.id].gesture == "take" and not him.cup, "el cliente alarga la mano")
	await create_timer(1.0).timeout
	check(him.cup and main.garden._people[him.id]._cup != null and main.garden._people[him.id].gesture == "happy", "coge el vaso y se alegra")
	# Inventario, pausa y controles
	await tap(KEY_TAB)
	check(main.ui._bag.visible and not main.ui.busy() and root.get_visible_rect().encloses(main.ui._bag.get_global_rect()), "Tab abre el inventario, entero en pantalla")
	await tap(KEY_TAB)
	check(not main.ui._bag.visible, "Tab lo cierra")
	await tap(KEY_ESCAPE)
	check(main.ui.paused(), "Esc abre la pausa")
	var t0 := s.time
	await create_timer(0.3).timeout
	check(s.time == t0, "la pausa para el tiempo")
	await press_button("Ajustes")
	main.ui._show_picture(); await frames(2)
	await click(main.ui._options.high)
	check(not main.screen.high and root.msaa_3d == Viewport.MSAA_DISABLED, "calidad baja")
	await click(main.ui._options.high)
	await press_button("Volver")
	await click(main.ui._keys["jump"])
	await tap(KEY_G)
	check(Keys.label("jump") == "G" and Keys.bound.jump == KEY_G, "cambiar la tecla de saltar")
	await click(main.ui._keys["jump"])
	await tap(KEY_E)
	check(Keys.bound.jump == KEY_E and Keys.bound.use == KEY_G, "si está ocupada, se intercambian")
	await press_button("Controles de fábrica")
	check(Keys.bound.jump == KEY_SPACE and Keys.bound.use == KEY_E, "controles de fábrica")
	await tap(KEY_ESCAPE)
	# Ladrón
	s.stats.served = 40; s.stats.squeezed = 0; s._next_thief = 0.0; s.plots[0].ripe = 5
	s.tick(0.1)
	s.thief.pos = Vector3(-1.6, 0, 6.4); s.thief.path.assign([Vector3(-1.6, 0, 6.0)])
	await stand_at(Vector3(0.2, 0, 6.5), Vector3(-1.6, 1.2, 6.2))
	await tap(KEY_F, 0.4)
	check(s.thief.get("state", "") == "down" and main.garden._thief.gesture == "fall", "patada y al suelo")
	# Tienda de la calle
	s.money = 9000; s.boxes.clear(); s.stats.served = 45; s._next_happening = 1e9; s.happening = {}; s.customers.clear()
	main.player.position = Vector3(3.5, 0, 17.0); main.player.rotation.y = PI
	await hold(KEY_W, 1.6)
	check(main.player.position.z > 22.5, "se entra en la tienda de enfrente (z %.1f)" % main.player.position.z)
	await look_at(Sim.shop_point("jardin", Vector3(0, 1.3, -1.0)))
	await tap(KEY_E)
	check(main.ui._shop.visible and main.ui._rows.has("sapling"), "La Regadera vende plantas")
	await tap(KEY_ESCAPE)
	var shop: Vector3 = Sim.SHOPS.hogar.pos
	await stand_at(shop + Vector3(0, 0, 0.6), shop + Vector3(0, 1.3, -1.0))
	await tap(KEY_E)
	check(main.ui._shop.visible and main.ui._rows.has("cups") and not main.ui._rows.has("sapling"), "la tienda vende lo suyo")
	s.hands.lemons = 2
	await click(main.ui._rows["juicer"].button)
	await click(main.ui._pay)
	var seen: Control = main.ui._toasts.get_child(-1)
	check(main.ui.busy() and seen.is_visible_in_tree() and s.money == 9000, "los avisos se ven con la tienda abierta")
	s.hands.lemons = 0
	await click(main.ui._pay)
	check(not main.ui.busy() and s.hands.box == {"juicer": 1} and s.money == 6000, "sin transporte y con la caja en la mano")
	await stand_at(Vector3(2.4, 0, 6.2), Sim.STAND + Vector3(0, 0.9, 0))
	await tap(KEY_E, 1.8)
	check(s.up.juicer == 1 and main.garden._juicer.visible, "cambiar la exprimidora")
	main.player.position = Vector3(12, 0, 9); main.player.rotation.y = -PI / 2
	await hold(KEY_W, 3.0)
	check(main.player.position.x > 24.0, "se puede andar por la calle")
	# Papá, llave y trastero
	s.family = 0; s.money = 9000; s.rep = 1.0
	await stand_at(Vector3(3.6, 0, -3.1), Garden.PORCH + Vector3(0, 1.0, -0.3))
	await tap(KEY_E)
	check(main.ui._dad.visible and main.garden._dad != null, "papá abre la puerta")
	await press_button("Toma, tus 15 €")
	check(s.has_key and s.money == 7500, "te da la llave del trastero")
	await tap(KEY_ESCAPE)
	await stand_at(Garden.SHED_DOOR + Vector3(-1.3, 0, 0), Garden.SHED_DOOR + Vector3(0, 1.1, 0))
	main.player.rotation.y = -PI / 2
	await hold(KEY_W, 0.7)
	check(main.player.position.x < Garden.SHED_DOOR.x, "la puerta cerrada no se atraviesa")
	await look_at(Garden.SHED_DOOR + Vector3(0, 1.1, 0))
	await tap(KEY_E, 0.7)
	check(s.shed_open and not main.garden._hatch_root.visible, "abrir el trastero: la trampilla sigue tapada")
	# Llenar una caja y guardarla
	s.lemons = 130
	await stand_at(Sim.CRATE + Vector3(0, 0, -1.4), Sim.CRATE + Vector3(0, 0.35, 0))
	await tap(KEY_E, 1.6)
	check(s.lemons == 30 and main.hands._lemon_box.visible, "llenar una caja de 100")
	await stand_at(Garden.SHED_DOOR + Vector3(-0.9, 0, 0), Garden.SHED_DOOR + Vector3(3, 1.0, 0.4))
	await hold(KEY_W, 0.6)
	check(main.player.position.x > Garden.SHED_DOOR.x + 0.3, "se entra con la caja")
	await look_at(Garden.STORE_AT)
	await tap(KEY_E, 1.1)
	check(s.store == 1 and main.garden._store[0].visible, "y se guarda en la estantería")
	await tap(KEY_E, 0.8)
	check(s.store == 0 and s.hands.box.has(Sim.LEMON_BOX), "y se vuelve a coger")
	await tap(KEY_E, 1.1)
	await look_at(Garden.HATCH + Vector3(0, 0.1, 0))
	await tap(KEY_E, 1.1)
	check(s.rug_moved and main.garden._hatch_root.visible, "bajo la alfombra hay una trampilla")
	await create_timer(1.0).timeout
	await look_at(Garden.HATCH + Vector3(0, 0.2, 0))
	await tap(KEY_E, 1.0)
	check(s.hatch_open, "abrir la trampilla")
	await _cellar(s)
	# Terminar el día
	s.staff.seller = 1; s.money = 9000; s.day_t = Sim.DAY_TIME * 0.5
	await stand_at(Vector3(3.6, 0, -3.1), Garden.PORCH + Vector3(0, 1.0, -0.3))
	await tap(KEY_E)
	check(find_button("Terminar el día 1") == null, "a mediodía no se puede terminar el día")
	await tap(KEY_ESCAPE)
	s.day_t = Sim.DAY_TIME * 0.8
	await look_at(Garden.PORCH + Vector3(0, 1.0, -0.3))
	await tap(KEY_E)
	await press_button("Terminar el día 1")
	check(s.day == 1, "por la tarde pide confirmar")
	await press_button("Aún es de día. ¿Seguro? Pulsa otra vez")
	check(main.ui._report.visible and s.day == 2 and s.money == 6000, "resumen del día")
	await press_button("Empezar el día 2")
	check(not main.ui.busy(), "empieza el día 2")
	s.day_t = Sim.DAY_TIME + 20.0
	await frames(5)
	check(get_nodes_in_group("farolas")[0].visible and s.is_night(), "de noche se encienden las farolas")
	for item: String in Sim.SHOP:
		if not Sim.SHOP[item].has("stock"): s.up[item] = Sim.SHOP[item].cost.size()
	for p in s.plots: p.owned = true
	s.flat = true
	await frames(5)
	check(main.garden._fence != null and main.garden._alarm != null and main.garden._bulbs.visible, "todas las mejoras se ven")
	# Mudanza
	s.day_t = Sim.DAY_TIME * 0.5; s.money = 900000; s.flat = false; s.family = 2
	await frames(3)
	var old_house: Node3D = get_nodes_in_group("sin_mudar")[0]; var new_house: Node3D = get_nodes_in_group("mudado")[0]
	check(old_house.visible and not new_house.visible, "vives con tus padres")
	await stand_at(Garden.LAPTOP + Vector3(0, -0.76, -1.2), Garden.LAPTOP + Vector3(0, 0.15, 0))
	await tap(KEY_E)
	await press_button("Mi casa")
	await press_button("Comprar\n" + Sim.euros(Sim.DREAM))
	check(s.flat and main.ui._report.visible, "comprar la casa de al lado")
	await press_button("Empezar aquí")
	await frames(3)
	check(new_house.visible and not old_house.visible, "y te mudas")
	await stand_at(Garden.PORCH + Vector3(0, -0.14, 2.1), Garden.PORCH + Vector3(0, 1.0, -0.3))
	await tap(KEY_E, 0.5)
	check(main.where == "home" and main.home_view._mattress.visible, "entrar en tu casa")
	# Portátil de casa: comprar y colocar donde quieras
	await stand_at(HomeView.AT + Vector3(-3.3, 0, 1.6), HomeView.AT + Vector3(-4.64, 0.7, 1.6))
	await tap(KEY_E)
	check(main.ui._shop.visible, "el portátil de casa")
	await press_button("Mi casa")
	await press_button("Comprar  " + Sim.euros(Sim.HOME.bed.cost))
	check(s.stored("bed").size() == 1, "comprar la cama")
	await press_button("Colocar (1)")
	check(not main.ui.busy() and main._placing.get("k", "") == "bed", "llevarla en la mano")
	await stand_at(HomeView.AT + Vector3(0, 0, 0), HomeView.AT + Vector3(-1.5, 0, -2.2))
	await tap(KEY_R); await tap(KEY_R)
	check(absf(main._placing.r - PI / 2) < 0.01 and main.home_view._ghost != null and main.home_view._pad.material_override == main.home_view._ok, "girarla con R")
	await tap(KEY_E)
	var bed: Dictionary = s.furni.filter(func(f: Dictionary) -> bool: return f.k == "bed")[0]
	await frames(3)
	check(bed.on and absf(bed.x + 1.5) < 0.2 and main._placing.is_empty() and main.home_view._ghost == null and not main.home_view._mattress.visible, "colocarla donde miras")
	await stand_at(HomeView.AT + Vector3(1.0, 0, -2.2), HomeView.AT + Vector3(-1.5, 0.5, -2.2))
	await stand_at(HomeView.AT + Vector3(0.5, 0, -2.2), HomeView.AT + Vector3(-1.5, 0.5, -2.2))
	await tap(KEY_Q)
	check(main._placing.get("id", -1) == bed.id, "volver a cogerla")
	await tap(KEY_Q)
	check(not bed.on and main._placing.is_empty(), "y guardarla")
	s.money = 9000000
	for k: String in Sim.HOME: s.act("furnish", k)
	s.act("furnish", "sofa")
	await frames(3)
	check(main.ui._report.visible, "casa terminada")
	await press_button("Seguir jugando")
	await frames(5)
	check(main.home_view._guests.size() == 2 and main.garden._outside.size() == 3, "todo aparece en su sitio")
	s.money = 900000
	await stand_at(HomeView.AT + HomeView.ENTRY, HomeView.AT + HomeView.EXIT)
	await tap(KEY_E, 0.5)
	check(main.where == "" and main.player.position.distance_to(Garden.PORCH) < 2.5, "salir a la calle")
	await _backyard(s)
	await _rivals(s)
	# Menta y jarra especial
	s.up.flavor = 1; s.herbs[0] = {"growth": 1.0, "stock": 0}
	await stand_at(Sim.HERBS[0] + Vector3(0, 0, 1.3), Sim.HERBS[0] + Vector3(0, 0.45, 0))
	await tap(KEY_E, 0.9)
	check(s.herbs[0].stock >= 17 and main.garden._herbs[0][0].visible, "recoger menta")
	s.hands.box = {}; s.hands.bags = {"azul": 2, "globo": 1}; s.cellar.delivered = 9; s.cellar.cop = {}
	await stand_at(Garden.JAR + Vector3(0, 0, -1.4), Garden.JAR + Vector3(0, 1.0, 0))
	await tap(KEY_E)
	await press_button("Globo Loco")
	check(s.special.plant == "globo" and s.special.left == 5 and main.ui.busy() == false, "elegir de qué es la jarra")
	await frames(3)
	check(main.garden._jar.visible, "se ve la jarra")
	await look_at(Garden.JAR + Vector3(0, 1.0, 0))
	await tap(KEY_E, 0.8)
	check(not s.special.on and not main.garden._jar.visible, "esconderla")
	s.act("special_toggle"); s.glasses = 4
	s.customers.assign([{"id": 950, "pos": Vector3(Sim.STAND.x, 0, Sim.QUEUE_Z), "dir": 1.0, "state": "queue", "patience": 1.0, "say": "", "say_t": 0.0, "max_price": 500, "look": 1, "price": 200, "vip": false, "mood": "", "cup": false, "t": 0.0}])
	s.act("serve")
	await create_timer(5.0).timeout
	check(main.garden._people.has(950) and main.garden._people[950].position.y > 1.0, "el cliente sale volando")
	# Libro
	await tap(KEY_B)
	check(main.ui.book_open(), "B abre el libro")
	for page in ["Vecinos", "Cómo se hace", "Plantas"]: await press_button(page)
	check(root.get_visible_rect().encloses(main.ui._book_body.get_global_rect()), "el libro cabe en pantalla")
	await tap(KEY_B)
	check(not main.ui.busy(), "y B lo cierra")
	main.ui.open_story({"who": "paquita", "name": "Doña Paquita", "done": true, "gift": "x", "page": "y", "pages": 1})
	await frames(3)
	await press_button("Guardar la página")
	check(not main.ui.busy(), "leer la página del diario y seguir")
	await _extras(s)
	# Sótano ampliado con ayudantes y el abuelo
	s.cellar.up.merge({"pot": 6, "room": 2, "helper": 3}, true); s.cellar.story = {"abuelo": 1}; s.cellar.seeds = {"azul": 30}
	for i in 24: s.cellar.pots[i] = {"plant": "", "growth": 0.0, "water": 0.0, "want": "azul", "dry": 0.0, "trim": false}
	main._travel("cellar")
	await create_timer(6.0).timeout
	s.cellar.up.merge({"packer": 1, "cutter": 1}, true); s.cellar.pots[23].merge({"plant": "azul", "growth": 1.0}, true); s.cellar.pots[22].want = ""
	await create_timer(2.0).timeout
	check(main.cellar_view._arms.size() == 3 and main.cellar_view._packer.visible, "la embolsadora y el brazo")
	check(main.cellar_view._crew.size() == 3 and main.cellar_view._grandpa != null and main.cellar_view._pots[23].root.visible, "24 macetas, tres ayudantes y el abuelo")
	check(s.cellar.pots.filter(func(p: Dictionary) -> bool: return p.plant != "").size() >= 5, "los ayudantes plantan")
	await stand_at(CellarView.AT + Vector3(1.8, 0, -2.6), CellarView.AT + Vector3(1.8, 1.5, -12))
	await hold(KEY_W, 1.6)
	check(main.player.position.z < CellarView.AT.z - 8.0 and main.player.position.y < 0.1, "se anda hasta el fondo")
	main._travel("")
	s.act("hire", "picker"); s.act("hire", "picker"); s.act("hire", "picker")
	await frames(5)
	check(s.staff.picker == 3 and main.garden._staff.has("picker2"), "se ven los tres jardineros")
	main._save()
	var saved := s.to_dict()
	var again: Node = load("res://main.tscn").instantiate()
	again.save_path = main.save_path
	again._load()
	check(again.sim.to_dict() == saved, "guardar y cargar")
	again.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(main.save_path))
	print("FALLOS: ", fails)
	quit(1 if fails else 0)

func _mouse_at(at: Vector3, press := 0) -> void:
	var g: PackGame = main.pack_game
	var p := g.camera.unproject_position(g.to_global(at))
	var e: InputEventMouse
	if press == 0:
		e = InputEventMouseMotion.new()
	else:
		e = InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT; e.pressed = press > 0
	e.position = p; e.global_position = p
	Input.parse_input_event(e)
	await frames(2)

func _drag(a: Vector3, b: Vector3, steps := 8) -> void:
	await _mouse_at(a); await _mouse_at(a, 1)
	for i in steps: await _mouse_at(a.lerp(b, (i + 1.0) / steps))
	await _mouse_at(b, -1)

## Los Agrios: resumen, puesto enfrente, duelo con ratón y teclas, y el mapa del móvil.
func _rivals(s: Sim) -> void:
	var r := s.rival
	s.hatch_open = true; s.hands.bags = {}; s.customers.clear()
	r.begin()
	await tap(KEY_ESCAPE)
	if main.ui.busy() and not main.ui._report.visible: await tap(KEY_ESCAPE)
	await frames(3)
	check(main.ui._report.visible and find_button("Que vengan") != null, "se presentan los Agrios")
	await press_button("Que vengan")
	s.day_t = Sim.DAY_TIME * 0.2
	await frames(5)
	check(not main.ui.busy() and main.garden._rival.visible and main.garden._agrios.has("stand"), "su puesto, enfrente")
	await stand_at(Garden.RIVAL + Vector3(0, 0, -1.9), Garden.RIVAL + Vector3(0, 1.2, -0.45))
	await tap(KEY_E, 0.5)
	var g: DuelGame = main.ui.duel
	check(g.visible and not r.duel.is_empty() and r.duel.kind == "reto" and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED, "retarles")
	await create_timer(3.2).timeout
	await click(g._buttons[r.duel.order[0]])
	check(r.duel.glass.size() == 1, "echar un ingrediente con el ratón")
	while r.duel.mine == 0:
		await tap(KEY_1 + Rival.INGREDIENTS.find(r.duel.order[r.duel.glass.size()]))
	check(r.duel.mine == 1, "y con las teclas, hasta llenar un vaso")
	r.duel.t = 0.05; r.duel.theirs = 0
	await frames(8)
	check(not g.visible and main.ui._report.visible, "resultado")
	await press_button("Seguir")
	check(not main.ui.busy() and r.challenges == 1, "y a seguir")
	s.cellar.up.phone = 1; s.money = 900000
	await tap(KEY_M)
	await press_button("Barrio")
	var had := r.hold[0]
	await press_button("Invitar  " + Sim.euros(r.gift_cost()))
	check(r.hold[0] > had and s.money < 900000, "invitar a una zona desde el móvil")
	main.ui._phone_tab = "Pedidos"
	await tap(KEY_ESCAPE)
	r.attack = {"place": 4, "t": 60.0}
	await frames(4)
	check(main.garden._agrios.has("attack"), "se ve al que ataca")
	await stand_at(Cellar.PLACES[4].pos + Vector3(0, 0, -1.7), Cellar.PLACES[4].pos + Vector3(0, 1.3, 0))
	await tap(KEY_E, 0.5)
	check(r.duel.get("kind", "") == "defensa", "defender la zona")
	await press_button("Rendirse")
	await press_button("Seguir")
	r.on = false; s.day_t = Sim.DAY_TIME * 0.5
	await frames(3)

func _backyard(s: Sim) -> void:
	# Bañarse
	check(main.garden._pool.visible and not main.garden._pool_lid.visible, "la piscina está en el jardín de atrás")
	await stand_at(Vector3(0, 0, -15.0), Vector3(0, 0.5, -21))
	await hold(KEY_W, 1.6)
	var low: float = main.player.position.y
	check(low < -1.0 and main._wet, "te metes en el agua (%.2f m)" % low)
	await hold(KEY_W, 3.5)
	check(main.player.position.y > -0.01 and main.player.position.z < -22.8 and not main._wet, "y sales por el otro lado")
	# Dar la vuelta entera sin quedarse atrapado
	await stand_at(Vector3(-2.0, 0, -13.4), Vector3(-6.3, 1.5, -13.4))
	await hold(KEY_W, 0.6)
	check(main.player.position.x < -3.5, "se pasa bien entre la casa y la piscina")
	# Fiesta
	s.day_t = Sim.DAY_TIME * 0.72; s.party_day = 0; s.glasses = 60; s.cellar.bags = {"globo": 9, "azul": 9}
	await stand_at(Garden.MUSIC + Vector3(1.5, 0, 0), Garden.MUSIC + Vector3(0, 1.0, 0))
	await tap(KEY_E, 1.0)
	check(s.party != null, "montar la fiesta en la gramola")
	skip(s, 26)
	await frames(5)
	check(main.garden._guests.size() == Party.GUESTS, "llegan los invitados")
	var g: Dictionary = s.party.guests[3]
	g.want = "limonada"; g.t = 20.0
	await stand_at(Garden.BAR + Vector3(-1.5, 0, 0), Garden.BAR + Vector3(0, 1.0, 0))
	await tap(KEY_E, 0.5)
	check(s.party.hold == "limonada" and main.hands._held.size() == 1, "coger limonada en la barra")
	await stand_at(g.pos + Vector3(0, 0, 1.4), g.pos + Vector3(0, 1.3, 0))
	await tap(KEY_E, 0.5)
	check(s.party.given >= 1 and g.want == "" and s.party.hold == "", "dársela al invitado")
	var fan: Dictionary = s.party.guests[4]
	fan.want = "flor"; fan.t = 20.0; s.act("party_take", "flor"); s.act("party_give", 4)
	await create_timer(2.5).timeout
	check(main.garden._guests[4].who.lift > 0.1 or main.garden._guests[4].who.position.y > 0.1, "la flor hace su efecto")
	s.party.t = 0.2
	await create_timer(0.6).timeout
	check(s.party == null and main.ui._report.visible, "resumen de la fiesta")
	await frames(3)
	await press_button("Recoger los vasos")
	check(not main.ui.busy(), "y a seguir")
	s.day_t = Sim.DAY_TIME * 0.5

func _swipe(from: Vector2, to: Vector2) -> void:
	for k in 8:
		var e: InputEventMouse
		if k in [0, 7]:
			e = InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT; e.pressed = k == 0
		else:
			e = InputEventMouseMotion.new()
			e.button_mask = MOUSE_BUTTON_MASK_LEFT
		e.position = from.lerp(to, k / 7.0); e.global_position = e.position
		Input.parse_input_event(e)
		await frames(2)

func _extras(s: Sim) -> void:
	var c := s.cellar
	var V := CellarView
	s.hands.bags = {}; s.hands.leaves = {}; s.money = 900000; s.customers.clear(); s.thief = {}; s.special.on = false
	# Estilo y ropa
	await stand_at(Garden.LAPTOP + Vector3(0, -0.76, -1.2), Garden.LAPTOP + Vector3(0, 0.15, 0))
	await tap(KEY_E)
	check(main.ui._tabs.size() == 5, "y nunca más de cinco")
	await press_button("Estilo")
	await press_button("Comprar  " + Sim.euros(Sim.STYLES.playa.cost))
	check(s.style == "playa" and main.garden._style != null, "poner el estilo playa")
	var list: ScrollContainer = main.ui._shop_body.find_children("*", "ScrollContainer", true, false)[0]
	list.scroll_vertical = 220
	await frames(4)
	await press_button("Comprar  " + Sim.euros(Sim.CLOTHES.corona.cost))
	await frames(4)
	check(s.wear.head == "corona" and main.ui._shop_body.find_children("*", "ScrollContainer", true, false)[0].scroll_vertical > 150, "comprar la corona, y la lista no vuelve arriba")
	for k in ["limon", "gafas"]: s.act("wear", k)
	await tap(KEY_ESCAPE)
	await tap(KEY_V)
	check(main.me.visible and main._far_cam.current and not main.hands.visible and main.me._clothes.size() == 3, "V te enseña por fuera, vestido")
	await tap(KEY_E); await tap(KEY_ESCAPE)
	await tap(KEY_V)
	check(not main.me.visible and main.camera.current and main.hands.visible, "y V vuelve")
	# Subir de nivel pagando
	s.staff.picker = 2; s.levels.picker = 1; s.money = 900000
	await stand_at(Garden.LAPTOP + Vector3(0, -0.76, -1.2), Garden.LAPTOP + Vector3(0, 0.15, 0))
	await tap(KEY_E)
	await press_button("Mi negocio")
	await _scroll_to("Subir a nivel 2  (%s)" % Sim.euros(Sim.TRAIN.picker[0]))
	await press_button("Subir a nivel 2  (%s)" % Sim.euros(Sim.TRAIN.picker[0]))
	check(s.levels.picker == 2, "pagar para subir de nivel")
	await tap(KEY_ESCAPE)
	await frames(4)
	check(main.garden._staff.has("picker0") and main.garden._staff.picker0.say.text == "Nivel 2", "y se les ve el nivel")
	s.staff.picker = 0
	# Encargos por carta
	s.jobs = [{"id": 990, "who": "Club de petanca", "text": "Final del torneo.", "kind": "", "n": 20, "given": 0, "pay": 5000, "days": 2, "until": 0, "accepted": false, "auto": false}]
	await stand_at(Garden.MAILBOX + Vector3(0, 0, 1.4), Garden.MAILBOX + Vector3(0, 1.0, 0))
	check(main.garden._mail.visible, "el buzón avisa de que hay carta")
	await tap(KEY_E)
	check(main.ui._shop.visible and main.ui._tab == GameUI.MAIL_TAB, "abrir el buzón")
	await press_button("Aceptar")
	s.glasses = 20; s.up.juicer = 0; s.staff.seller = 0; var paid := s.money
	await frames(4)
	await press_button("Apartar 20")
	check(s.jobs.is_empty() and s.money == paid + 5000, "apartar las 20 y cobrar")
	await tap(KEY_ESCAPE)
	# Pistola y bate
	s.act("wear", "pistola_agua"); s.plots[0].merge({"planted": true, "growth": 1.0, "water": 0.1}, true); s.up.sprinkler = 0
	await stand_at(Sim.PLOTS[0] + Vector3(0, 0, 3.0), Sim.PLOTS[0] + Vector3(0, 1, 0))
	key(KEY_F, true); await create_timer(0.4).timeout
	check(main.hands.squirting and s.plots[0].water > 0.9, "la pistola de agua riega de lejos")
	key(KEY_F, false); await frames(4)
	check(not main.hands.squirting, "y para al soltar")
	s.act("wear", "bate")
	s.customers.assign([{"id": 960, "pos": Vector3(-1, 0, 9.65), "dir": 0.0, "state": "walk", "patience": 1.0, "say": "", "say_t": 0.0, "max_price": 1, "look": 1, "price": 0, "vip": false, "mood": "", "cup": false, "t": 0.0}])
	await stand_at(Vector3(-1, 0, 8.4), Vector3(-1, 1.2, 9.65))
	await tap(KEY_F, 0.9)
	check(s.customers[0].state == "down" and main.garden._people[960].position.y > 0.8, "con el bate salen volando")
	# Cinta
	s.customers.clear(); c.tapes = {}
	await stand_at(Garden.TAPES[0] + Vector3(0.2, 0, 1.4), Garden.TAPES[0] + Vector3(0, 0.12, 0))
	await tap(KEY_E, 0.6)
	check(c.tapes.has(0) and main.ui._report.visible, "encontrar una cinta")
	await frames(3)
	await press_button("Guardar la cinta")
	for i in 5: c.tapes[i] = true
	main._travel("cellar")
	await stand_at(V.AT + V.SAFE * Vector3(1, 0, 1) + Vector3(0, 0, -1.5), V.AT + V.SAFE)
	await tap(KEY_E, 1.7)
	check(c.safe_open and main.ui._report.visible, "abrir la caja fuerte")
	await frames(3)
	await press_button("Llevártela")
	# Sobres
	c.packets = 1
	await stand_at(V.AT + V.DESK + Vector3(-1.1, 0, 0), V.AT + V.DESK + Vector3(0, 1.15, 0))
	await tap(KEY_E)
	check(find_button("Hacer 2 semillas") == null and TerminalUI.TABS == ["Pedidos", "Comprar"], "en el ordenador ya no hay cruces")
	await press_button("Comprar")
	await _scroll_to("¡Abrir!")
	await press_button("¡Abrir!")
	await frames(3)
	var pk: PackOpening = main.ui.pack
	check(pk.visible and c.packets == 0 and pk.phase == "sobre", "el sobre sale a pantalla completa")
	await create_timer(0.6).timeout
	var mid: Vector2 = pk.size / 2
	await _swipe(mid + Vector2(-150, -180), mid + Vector2(150, -180))
	check(pk._tear >= 1.0, "rasgarlo arrastrando")
	await create_timer(1.1).timeout
	check(pk.phase == "cartas", "salen las cartas")
	await _swipe(mid, mid + Vector2(30, 0))
	await create_timer(0.3).timeout
	check(not pk._nodes[0].has_meta("seen"), "un tirón corto no la pasa")
	await _swipe(mid, mid + Vector2(200, 0))
	await create_timer(0.4).timeout
	check(pk._nodes[0].has_meta("seen") and not pk._nodes[1].has_meta("seen"), "deslizar pasa a la siguiente")
	for i in 2:
		await _swipe(mid, mid)
		await create_timer(0.5).timeout
	check(pk.phase == "final" and pk._buttons.visible, "al final, las tres juntas")
	await press_button("Guardar las semillas")
	check(not pk.visible and main.ui.terminal.visible, "y vuelves al ordenador")
	await tap(KEY_ESCAPE)
	# Sala de blanqueo
	check(main.cellar_view._laundry == null, "la sala de blanqueo no está hasta comprarla")
	c.up.washer = 1; c.cash = 30000; c.wash.amount = 0
	await frames(3)
	await stand_at(V.AT + Vector3(3.6, 0, 1.55), V.AT + Vector3(8, 1.5, 1.6))
	await hold(KEY_W, 0.7)
	check(main.player.position.x > V.AT.x + 5.2, "se entra por el hueco de la pared")
	await stand_at(V.AT + V.WASHERS[0] + Vector3(0, 0, 1.3), V.AT + V.WASHERS[0] + Vector3(0, 0.8, 0))
	await tap(KEY_E)
	check(main.ui._wash.visible, "abrir la máquina")
	var had := s.money
	await press_button("Meter 200 €")
	await press_button("Meter todo")
	check(c.cash == 0 and c.wash.amount > 28000, "meter dinero")
	await create_timer(3.0).timeout
	check(s.money > had + 700 and main.cellar_view._drums[0].visible and int(main.cellar_view._screen.text) > 200, "y va llegando al banco solo")
	await press_button("Volver")
	check(not main.ui.busy(), "sin quedarte esperando")
	main._travel("")

## Minijuego de la mesa, con el ratón de verdad.
func _pack(s: Sim) -> void:
	var c := s.cellar
	var g: PackGame = main.pack_game
	c.leaves = {"azul": 4, "roja": 9}; c.bags_empty = 10; c.bags = {}
	await tap(KEY_E)
	check(g.active() and main.ui.busy() and g.camera.current, "la cámara baja a la mesa")
	await create_timer(1.1).timeout
	check(g.phase == "choose" and g._piles.size() == 2 and g._ui.visible, "salen tus flores en la mesa")
	await _mouse_at(g._piles.roja.at, 1); await _mouse_at(g._piles.roja.at, -1)
	check(g.plant == "roja" and g.amount == 9, "tocar la Luna Roja la elige entera")
	for i in 2: await press_in(g, "−")
	check(g.amount == 7, "cambiar la cantidad")
	await press_in(g, "Empaquetar")
	await create_timer(0.6).timeout
	check(g.phase == "fill" and g._flowers.size() == 5 and g._bags.map(func(b: Dictionary) -> int: return b.n) == [2, 2, 1, 1, 1], "siete flores en cinco bolsas")
	await _drag(g._flowers[0].home, Vector3(0.0, 0, 0.06))
	check(g._misses == 1 and g._flowers[0].bag < 0, "fuera de la bolsa no vale")
	await create_timer(0.5).timeout
	for i in 5: await _drag(g._flowers[i].node.position, g._bags[4 - i].at)
	check(g.phase == "seal", "con todas llenas toca cerrarlas")
	await _mouse_at(g._sealer.position); await _mouse_at(g._sealer.position, 1)
	await _mouse_at(Vector3(0.70, 0, -0.225))
	await create_timer(0.9).timeout
	await _mouse_at(Vector3(0.70, 0, -0.225), -1)
	check(g.phase == "out" and g._bags.all(func(b: Dictionary) -> bool: return b.shut), "la selladora cierra todas")
	await create_timer(1.4).timeout
	check(s.hands.bags == {"roja": 7} and c.leaves == {"azul": 4, "roja": 2} and c.bags_empty == 3 and g.phase == "choose", "siete bolsas hechas, y se puede seguir")
	await tap(KEY_ESCAPE)
	await create_timer(1.1).timeout
	check(not g.active() and not main.ui.busy() and main.camera.current and main.hands.visible, "Esc devuelve la cámara")

func press_in(g: PackGame, text: String) -> void:
	for b: Button in g._ui.find_children("*", "Button", true, false):
		if b.text == text and not b.disabled:
			await click(b)
			return
	check(false, "falta el botón " + text)

func _cellar(s: Sim) -> void:
	var c := s.cellar
	var V := CellarView
	await look_at(Garden.HATCH + Vector3(0, 0.2, 0))
	await tap(KEY_E, 0.5)
	check(main.inside and main.ui.busy(), "bajar al sótano y leer la nota")
	await tap(KEY_ESCAPE)
	check(not main.ui.busy() and not get_nodes_in_group("sol")[0].visible, "cerrar la nota; abajo no entra el sol")
	c.seeds = {"azul": 1, "verde": 1}
	for i in 2:
		var at := V.AT + V.POTS[i]
		await stand_at(at + Vector3(0, 0, 1.2), at + Vector3(0, 0.6, 0))
		if i == 0:
			await tap(KEY_E)
			check(main.ui._pick.visible, "con la maceta vacía sale el menú de plantas")
			await press_button("Risa Verde")
		else:
			await tap(KEY_Q)
			await press_button("Nube Azul")
		await tap(KEY_E, 1.0)
		check(c.pots[i].plant != "" and c.pots[i].water > 0.8, "plantar y regar maceta %d" % (i + 1))
	for k in 5:
		for i in 2: s.act("pot_water", i)
		skip(s, 20)
	for i in 2:
		var at := V.AT + V.POTS[i]
		await stand_at(at + Vector3(0, 0, 1.2), at + Vector3(0, 0.6, 0))
		await tap(KEY_E, 1.0)
	check(s.hands.leaves.size() == 2 and c.leaves.is_empty() and c.known.size() == 2 and main.hands._held.size() == 6, "cosechar y descubrir: las hojas van en la mano")
	await stand_at(V.AT + V.LEAF_RACK + Vector3(1.4, 0, 0), V.AT + V.LEAF_RACK + Vector3(0, 0.95, 0))
	await tap(KEY_E, 0.8)
	check(s.hands.leaves.is_empty() and c.leaves.size() == 2 and main.hands._held.is_empty(), "guardar las hojas en la estantería")
	await stand_at(V.AT + V.CROSS + Vector3(0, 0, -1.1), V.AT + V.CROSS + Vector3(0, 1.05, 0))
	await tap(KEY_E)
	check(main.ui.terminal.visible and main.ui.terminal._title.visible and not main.ui.terminal._tabs.Comprar.visible, "la mesa de cruces solo hace cruces")
	await press_button("Elegir")
	await press_button("Elegir")
	await press_button("Cruzar")
	check(c.seeds.get("globo") == 2, "cruzar con el ratón")
	for t in TerminalUI.TABS:
		main.ui.terminal.open(t)
		await frames(3)
	await tap(KEY_ESCAPE)
	await stand_at(V.AT + V.PACK + Vector3(0, 0, -1.1), V.AT + V.PACK + Vector3(0, 0.95, 0))
	await _pack(s)
	await stand_at(V.AT + V.BAG_RACK + Vector3(1.4, 0, 0), V.AT + V.BAG_RACK + Vector3(0, 0.40, 0))
	await tap(KEY_E, 0.7)
	check(s.hands.bags.is_empty() and c.bags == {"roja": 7}, "guardar las bolsas")
	check(main.cellar_view._racks.bags[c.bags.keys()[0]][0][0].visible, "la bolsa se ve en la estantería")
	c.orders.assign([{"id": 700, "plant": "azul", "qty": 1, "place": 0, "pay": 900, "accepted": false, "t": 100.0, "pos": Cellar.PLACES[0].from, "look": 1}])
	c.bags = {"azul": 2}; c.cash = 0
	var spot_ := V.AT + V.slot(V.BAG_RACK, "azul")
	await stand_at(spot_ + Vector3(1.3, 0, 0), spot_ + Vector3(0, 0.06, 0))
	spot_.y = 0
	main.player.position = spot_ + Vector3(1.3, 0, 0)
	await look_at(V.AT + V.slot(V.BAG_RACK, "azul") + Vector3(0, 0.06, 0))
	await tap(KEY_E, 0.5)
	check(s.hands.bags == {"azul": 1} and c.bags == {"azul": 1}, "coger una bolsa de la estantería")
	await stand_at(V.AT + V.DESK + Vector3(-1.1, 0, 0), V.AT + V.DESK + Vector3(0, 1.15, 0))
	await tap(KEY_E)
	await press_button("Aceptar")
	check(c.orders[0].accepted, "aceptar el pedido")
	# Mercado negro con carrito
	c.cash = 6000; var had := s.money; var seeds_: int = c.seeds.get("azul", 0)
	main.ui.terminal.open("Comprar")
	await frames(3)
	var term: TerminalUI = main.ui.terminal
	term._change("seed:azul", 1); term._change("seed:azul", 1); term._change("phone", 1); term._change("phone", 1)
	await frames(3)
	check(term._cart == {"seed:azul": 2, "phone": 1} and c.cash == 6000, "el carrito no cobra, y el móvil solo una vez")
	await press_button("Comprar")
	check(c.up.phone == 1 and c.seeds.get("azul", 0) == seeds_ + 2 and c.cash == 6000 - 5400 and s.money == had and term._cart.is_empty(), "comprar todo de una vez")
	c.cash = 0
	await tap(KEY_ESCAPE)
	await stand_at(V.AT + V.ENTRY, V.AT + V.LADDER + Vector3(0, 1.4, -0.4))
	await tap(KEY_E, 0.5)
	check(not main.inside and get_nodes_in_group("sol")[0].visible and main.player.position.distance_to(Garden.HATCH) < 2.0, "subir al trastero")
	check(main.player.position.x > Garden.SHED_DOOR.x and main.player.position.z < Garden.SHED.z + 1.5, "apareces dentro del trastero")
	await stand_at(Garden.SHED_DOOR + Vector3(0.8, 0, 0), Garden.SHED_DOOR + Vector3(-3, 1.2, 0))
	await hold(KEY_W, 0.6)
	check(main.player.position.x < Garden.SHED_DOOR.x - 0.5, "salir por la puerta")
	# Móvil
	await tap(KEY_M)
	check(main.ui.phone_open() and root.get_visible_rect().encloses(main.ui._phone.get_child(0).get_global_rect()), "M abre el móvil")
	c.orders.append({"id": 701, "plant": "azul", "qty": 1, "place": 1, "pay": 900, "accepted": false, "t": 100.0, "pos": Cellar.PLACES[1].from, "look": 1})
	await frames(4)
	await press_button("Aceptar")
	check(c.orders[1].accepted, "aceptar desde el móvil")
	await press_button("Lo que tengo")
	await tap(KEY_M)
	check(not main.ui.busy(), "y M lo cierra")
	c.orders.remove_at(1)
	c.cop = {"pos": Cellar.PLACES[0].pos + Vector3(3, 0, 0), "dir": 1.0}
	await frames(4)
	check(main.ui._signal_box.visible and main.ui._signal_text.text.begins_with("¡Cuidado"), "avisa del policía")
	c.cop = {}
	await frames(4)
	check(main.ui._signal_text.text == "Sin policía", "y de que ya se puede")
	skip(s, 20)
	c.cop = {}
	var spot: Vector3 = Cellar.PLACES[0].pos
	await stand_at(spot + Vector3(0, 0, 1.6), spot + Vector3(0, 1.3, 0))
	await tap(KEY_E, 0.8)
	check(c.delivered == 1 and c.cash == int(900 * c.worth("azul") / 50.0) * 50, "entregar el pedido")
	var who: Person = main.garden._buyers[700]
	await create_timer(4.0).timeout
	check(who.position.y > 0.2 and who._cup != null, "Nube Azul: el comprador flota (%.2f m)" % who.position.y)
	# Todas las plantas tienen efecto propio, sin errores
	for k: String in Cellar.PLANTS:
		c.leaving.assign([{"id": 800, "pos": spot, "to": Cellar.PLACES[0].from, "place": 0, "look": 1, "plant": k, "t": Cellar.SHOW_TIME + 1.0, "happy": true}])
		var top := 0.0; var texts := {}
		for i in 40:
			await create_timer(0.2).timeout
			if main.garden._buyers.has(800):
				top = maxf(top, main.garden._buyers[800].position.y); texts[main.garden._buyers[800].say.text] = true
		check(texts.size() > 1 and (k not in ["azul", "globo", "opera", "pluma"] or top > 0.25), "efecto de %s (sube %.1f m)" % [Cellar.PLANTS[k].name, top])
		c.leaving.clear()
		await frames(3)
