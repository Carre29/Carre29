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

func hold(k: Key, seconds: float) -> void:
	key(k, true)
	await create_timer(seconds).timeout
	key(k, false)
	await frames(3)

func mouse(rel: Vector2) -> void:
	var m := InputEventMouseMotion.new()
	m.position = root.get_visible_rect().size / 2
	m.global_position = m.position
	m.relative = rel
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

func click(b: Button) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT; e.pressed = down
		e.position = b.get_global_rect().get_center(); e.global_position = e.position
		Input.parse_input_event(e)
		await frames(2)

func find_button(root_: Node, text: String) -> Button:
	for b: Button in root_.find_children("*", "Button", true, false):
		if b.text == text and b.is_visible_in_tree() and not b.disabled: return b
	return null

func _cellar(s: Sim) -> void:
	var c := s.cellar
	var V := CellarView
	await look_at(Garden.HATCH + Vector3(0, 0.2, 0))
	await hold(KEY_E, 0.6)
	check(main.inside and main.ui.busy(), "bajar al sótano y leer la nota")
	await hold(KEY_ESCAPE, 0.05)
	check(not main.ui.busy(), "cerrar la nota")
	check(not get_nodes_in_group("sol")[0].visible, "abajo no entra el sol")
	c.seeds = {"azul": 1, "verde": 1}
	for i in 2:
		var at := V.AT + V.POTS[i]
		await stand_at(at + Vector3(0, 0, 1.2), at + Vector3(0, 0.6, 0))
		if i == 0:
			await hold(KEY_Q, 0.05)
			check(main.seed_pick == "verde", "Q cambia de semilla")
		await hold(KEY_E, 1.0)
		await hold(KEY_E, 1.0)
		check(c.pots[i].plant != "" and c.pots[i].water > 0.8, "plantar y regar maceta %d" % (i + 1))
	for k in 5:
		for i in 2: s.act("pot_water", i)
		for n in 200: s.tick(0.1)
	for i in 2:
		var at := V.AT + V.POTS[i]
		await stand_at(at + Vector3(0, 0, 1.2), at + Vector3(0, 0.6, 0))
		await hold(KEY_E, 1.0)
	check(c.leaves.size() == 2 and c.known.size() == 2, "cosechar y descubrir")
	await stand_at(V.AT + V.CROSS + Vector3(0, 0, -1.1), V.AT + V.CROSS + Vector3(0, 1.05, 0))
	await hold(KEY_E, 0.1)
	check(main.ui.terminal.visible, "abrir la mesa de cruces")
	check(absf(main.ui.terminal.get_child(0).get_child(0).get_global_rect().get_center().x - root.get_visible_rect().size.x / 2) < 3.0, "el ordenador sale centrado")
	await click(find_button(main.ui.terminal, "Elegir"))
	await click(find_button(main.ui.terminal, "Elegir"))
	await click(find_button(main.ui.terminal, "Cruzar"))
	check(c.seeds.get("globo") == 2, "cruzar con el ratón")
	for t in TerminalUI.TABS:
		main.ui.terminal.open(t)
		await frames(3)
	await hold(KEY_ESCAPE, 0.05)
	await stand_at(V.AT + V.PACK + Vector3(0, 0, -1.1), V.AT + V.PACK + Vector3(0, 0.95, 0))
	await hold(KEY_E, 1.9)
	check(c.bags.size() >= 1, "embolsar")
	c.orders.assign([{"id": 700, "plant": "azul", "qty": 1, "place": 0, "pay": 900, "accepted": false, "t": 100.0, "pos": Cellar.PLACES[0].from, "look": 1}])
	c.bags = {"azul": 1}
	await stand_at(V.AT + V.DESK + Vector3(-1.1, 0, 0), V.AT + V.DESK + Vector3(0, 1.15, 0))
	await hold(KEY_E, 0.1)
	await click(find_button(main.ui.terminal, "Aceptar"))
	check(c.orders[0].accepted, "aceptar el pedido")
	await hold(KEY_ESCAPE, 0.05)
	await stand_at(V.AT + V.ENTRY, V.AT + V.LADDER + Vector3(0, 1.4, -0.4))
	await hold(KEY_E, 0.6)
	check(not main.inside and get_nodes_in_group("sol")[0].visible and main.player.position.distance_to(Garden.HATCH) < 3.0, "subir al jardín")
	for n in 200: s.tick(0.1)
	c.cop = {}
	var spot: Vector3 = Cellar.PLACES[0].pos
	await stand_at(spot + Vector3(0, 0, 1.6), spot + Vector3(0, 1.3, 0))
	check(absf(main.player.position.z - spot.z) < 2.0, "se puede llegar detrás de la casa")
	await hold(KEY_E, 0.9)
	check(c.delivered == 1 and c.cash == 900, "entregar el pedido")

func _initialize() -> void:
	_run()

func _run() -> void:
	await process_frame
	root.size = Vector2i(1280, 720)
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
	print("      la introducción dura %d s" % secs)
	check(secs < 90 and main._intro == null and main.camera.current and main.ui.visible, "la introducción termina y devuelve el control")
	await mouse(Vector2(120, 60))
	check(main.player.rotation.y < yaw - 0.05 and main.camera.rotation.x < -0.13, "el ratón gira la cámara")
	check(not main.garden._business.visible, "la mesa empieza vacía")
	var at: Vector3 = main.player.position
	main.player.rotation.y = PI / 2
	await hold(KEY_W, 0.4)
	check(main.player.position.x < at.x - 0.8, "W avanza")
	await stand_at(Vector3(2.4, 0, 5.9), Vector3(2.4, 1.6, 9))
	await hold(KEY_W, 1.0)
	check(main.player.position.z < 7.3, "la mesa no se atraviesa")
	await look_at(Sim.STAND + Vector3(0, 0.8, 0))
	await hold(KEY_E, 0.9)
	check(s.started and s.money == Sim.START_MONEY, "empezar el negocio")
	check(main.garden._business.visible, "aparece el portátil")
	await look_at(Garden.LAPTOP + Vector3(0, 0.15, 0))
	await hold(KEY_E, 0.1)
	check(main.ui.busy(), "abrir el portátil")
	for item in ["sapling", "sapling", "cups", "cups"]:
		await click(main.ui._tabs[Sim.SHOP[item].tab])
		await click(main.ui._rows[item].button)
	check(s.money == 1500 and main.ui._cart == {"sapling": 2, "cups": 2}, "añadir al carrito no cobra")
	await click(main.ui._cart_list.get_child(1).get_child(1))
	await click(main.ui._pay)
	check(main.ui._cart.is_empty(), "el carrito se vacía al comprar")
	check(s.saplings == 2 and s.cups == 10 and s.money == 1500 - 750, "comprar con el ratón")
	await hold(KEY_ESCAPE, 0.05)
	check(not main.ui.busy(), "Esc cierra el portátil")
	for i in 2:
		var p := Sim.PLOTS[i]
		await stand_at(p + Vector3(0, 0, -1.7), p + Vector3(0, 0.3, 0))
		await hold(KEY_E, 1.0)
		check(s.plots[i].planted, "plantar %d" % (i + 1))
		await hold(KEY_E, 1.4)
		check(s.plots[i].water > 0.9, "regar %d" % (i + 1))
	for i in 500: s.tick(0.1)
	check(s.customers.is_empty(), "nadie viene antes de tener limonada")
	var p0 := Sim.PLOTS[0]
	await stand_at(p0 + Vector3(0, 0, -1.7), p0 + Vector3(0, 1.0, 0))
	await hold(KEY_E, 0.6)
	check(s.lemons >= 1, "recoger")
	s.lemons = 8
	await stand_at(Vector3(3.2, 0, 6.4), Garden.PRESS + Vector3(0, 0.25, 0))
	await hold(KEY_E, 3.5)
	check(s.glasses >= 2, "exprimir a mano")
	s.act("price", 50)
	s.stats.served = 12
	for i in 900:
		s.tick(0.1)
		if s.queue().size() >= 1 and s.queue()[0].pos.distance_to(Vector3(Sim.STAND.x, 0, Sim.QUEUE_Z)) < 0.2: break
	await stand_at(Vector3(2.4, 0, 6.3), Sim.STAND + Vector3(0, 0.95, 0.1))
	var m := s.money
	await hold(KEY_E, 0.5)
	check(s.money == m + 50, "servir y cobrar")
	await hold(KEY_ESCAPE, 0.05)
	check(main.ui.paused(), "Esc abre la pausa")
	var t0 := s.time
	await create_timer(0.3).timeout
	check(s.time == t0, "la pausa para el tiempo")
	await click(main.ui._quality)
	check(not main.ui.high_quality and root.scaling_3d_scale < 1.0, "calidad baja")
	await click(main.ui._quality)
	check(main.ui.high_quality, "calidad alta")
	await hold(KEY_ESCAPE, 0.05)
	s.stats.served = 40; s._next_thief = 0.0; s.plots[0].ripe = 5
	s.tick(0.1)
	s.thief.pos = Vector3(-4, 0, 1.0)
	await stand_at(Vector3(-2.6, 0, 0.0), s.thief.pos + Vector3(0, 1.2, 0))
	await look_at(s.thief.pos + Vector3(0, 1.2, 0))
	await hold(KEY_E, 0.3)
	check(s.thief.is_empty() or s.thief.state == "flee", "echar al ladrón")
	for item in Sim.SHOP:
		s.money = 1000000
		while s.cost(item) >= 0 and not Sim.SHOP[item].has("stock"): s.act("buy", item)
	await frames(5)
	check(main.garden._fence != null and main.garden._awning.visible and main.garden._juicer.visible, "las mejoras se ven")
	await stand_at(Garden.HATCH + Vector3(0, 0, 2.3), Garden.HATCH + Vector3(0, 0.3, 0))
	await hold(KEY_E, 2.3)
	check(s.hatch_open, "abrir la trampilla")
	await _cellar(s)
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
