extends SceneTree
## Capturas. godot --path . --fixed-fps 60 --script tests/shots.gd -- <carpeta> <nombre,nombre...>
var main: Node
var s: Sim

func frames(n: int) -> void:
	for i in n: await process_frame

func view(pos: Vector3, target: Vector3) -> void:
	main.player.position = pos
	var to: Vector3 = target - (pos + Vector3(0, 1.62, 0))
	main.player.rotation.y = atan2(-to.x, -to.z)
	main.camera.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())

func snap(out: String, n: String) -> void:
	# Solo se dibuja para las capturas: ahorra mucho sin tarjeta gráfica.
	# Necesita --fixed-fps; quitar si el juego usa partículas de GPU.
	RenderingServer.render_loop_enabled = true
	await frames(6)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/" + n + ".png")
	RenderingServer.render_loop_enabled = false

func _initialize() -> void:
	_run()

func _run() -> void:
	RenderingServer.render_loop_enabled = false
	var a := OS.get_cmdline_user_args()
	await process_frame
	main = load("res://main.tscn").instantiate()
	main.save_path = "user://fotos_%d.save" % OS.get_process_id()
	root.add_child(main)
	s = main.sim
	await frames(5)
	for n in a[1].split(","):
		if n.begins_with("intro"):
			main._intro._line = int(n.trim_prefix("intro")) - 1
			main._intro._next()
			main._intro._t = 3.0
			await frames(12)
			await snap(a[0], n)
			continue
		if main._intro:
			main._intro._line = 99
			main._intro.finished.emit()
			await frames(3)
		if n in ["mesa", "huerto", "servir", "lejos", "portatil", "puesto", "negocio", "calle"]:
			_grown()
			_crowd()
			await frames(20)
		if n in ["avanzada", "trampilla", "aerea"]:
			_grown()
			s.up.merge({"plot": 6, "sign": 2, "juicer": 1, "sprinkler": 1, "fence": 1, "key": 1}, true)
			for i in 8:
				s.plots[i].merge({"owned": true, "planted": true, "growth": 1.0, "ripe": 1 + i % 5, "bugs": 0.0, "protect": 99.0}, true)
			_crowd()
			await frames(20)
		if n.begins_with("s_"):
			_cellar_ready()
			if not main.inside and n not in ["s_entrega", "s_poli"]:
				main._travel(true)
				main._resume()
				main.ui._fade.color.a = 0.0
		match n:
			"s_sala": view(CellarView.AT + Vector3(3.3, 0, 1.6), CellarView.AT + Vector3(-1.6, 0.9, -1.4))
			"s_macetas": view(CellarView.AT + Vector3(-1.2, 0, 1.3), CellarView.AT + Vector3(-1.3, 0.85, -1.6))
			"s_mesas": view(CellarView.AT + Vector3(-0.6, 0, 0.6), CellarView.AT + Vector3(0.0, 0.9, 3.0))
			"s_pedidos": main.ui.open_terminal("Pedidos")
			"s_comprar": main.ui.open_terminal("Comprar")
			"s_cruces":
				main.ui.terminal._mix.assign(["azul", "verde"])
				main.ui.open_terminal("Cruces")
			"s_album": main.ui.open_terminal("Álbum")
			"s_nota": main.ui.open_note()
			"s_entrega":
				s.cellar.orders[0].pos = Cellar.PLACES[0].pos
				view(Vector3(-0.6, 0, -13.0), Cellar.PLACES[0].pos + Vector3(0, 1.45, 0))
				await frames(30)
			"s_poli":
				s.cellar.cop = {"pos": Vector3(-1.5, 0, 9.9), "dir": 1.0}
				view(Vector3(2.0, 0, 6.2), Vector3(-0.6, 1.4, 9.9))
				await frames(20)
			"mesa": view(Vector3(2.3, 0, 5.7), Sim.STAND + Vector3(0, 0.75, 0))
			"servir": view(Vector3(2.0, 0, 6.2), Sim.STAND + Vector3(0.1, 1.1, 1.2))
			"huerto": view(Vector3(0.6, 0, 1.6), Vector3(-2.7, 0.7, 4.4))
			"lejos": view(Vector3(6.5, 0, 9.7), Vector3(-1, 1.2, 4))
			"calle": view(Vector3(2, 0, 4), Vector3(-9, 1.0, 13))
			"avanzada": view(Vector3(6.0, 0, 10.0), Vector3(-1, 1.3, 5))
			"aerea":
				main.camera.top_level = true
				main.camera.look_at_from_position(Vector3(9, 7, 15), Vector3(-1, 0, 2))
			"portatil": main.ui.open_laptop()
			"puesto":
				main.ui.open_laptop()
				main.ui.show_tab("Puesto")
				main.ui._add_to_cart("cups", 1)
				main.ui._add_to_cart("cups", 1)
				main.ui._add_to_cart("sign", 1)
			"negocio":
				main.ui.open_laptop()
				main.ui.show_tab(GameUI.HOME)
			"trampilla":
				s.hatch_open = true
				view(Garden.HATCH + Vector3(-0.8, 0, 2.3), Garden.HATCH + Vector3(0, 0.2, 0))
				main.garden._lid.rotation.x = -1.9
		await snap(a[0], n)
	quit()

func _cellar_ready() -> void:
	if s.hatch_open:
		return
	main._trial_start()
	var c := s.cellar
	c.up.pot = 4
	c.cash = 4250
	c.known = ["azul", "verde", "globo", "roja"]
	c.delivered = 4
	c.seeds = {"azul": 1, "globo": 2}
	c.leaves = {"azul": 4, "verde": 2}
	c.bags = {"azul": 2}
	var plants := ["azul", "globo", "roja", "oro", "verde", "opera"]
	for i in 6:
		c.pots[i] = {"plant": plants[i], "growth": [1.0, 0.95, 0.8, 1.0, 1.0, 0.1][i], "water": 1.0}
	c.orders.assign([{"id": 1, "plant": "azul", "qty": 2, "place": 0, "pay": 1750, "accepted": true, "t": 171.0, "pos": Cellar.PLACES[0].from, "look": 1},
		{"id": 2, "plant": "globo", "qty": 1, "place": 2, "pay": 4100, "accepted": false, "t": 96.0, "pos": Cellar.PLACES[2].from, "look": 2}])

func _crowd() -> void:
	if not s.customers.is_empty():
		return
	for i in 5:
		s.customers.append({"id": 900 + i, "pos": Vector3(Sim.STAND.x + i * 1.1, 0, Sim.QUEUE_Z) if i < 3 else Vector3(-4.0 - i * 1.6, 0, Sim.WALK_Z), "dir": 1.0,
			"state": "queue" if i < 3 else "walk", "patience": 0.9, "say": "", "say_t": 0.0, "max_price": 500, "look": i * 2})

func _grown() -> void:
	if s.started:
		return
	s.act("start")
	s.stats.merge({"planted": 2, "watered": 4, "harvested": 20, "squeezed": 9, "served": 6}, true)
	s.up.plot = 0
	s.cups = 9; s.glasses = 5; s.lemons = 14; s.spray = 4; s.rep = 3.0; s.money = 4350
	s.plots[0].merge({"planted": true, "growth": 1.0, "ripe": 4, "water": 0.9, "protect": 99.0}, true)
	s.plots[1].merge({"planted": true, "growth": 0.62, "water": 0.2, "bugs": 0.7}, true)
