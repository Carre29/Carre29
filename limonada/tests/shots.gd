extends SceneTree
## Capturas. godot --path . --fixed-fps 60 --script tests/shots.gd -- <carpeta> <nombre,nombre...>
var main: Node
var s: Sim
var _freeze := []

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
	for i in 6:
		if not _freeze.is_empty():
			main._job = {"thing": {"pos": main.player.position, "action": "", "label": "", "arg": null}, "t": _freeze[1], "time": 1.0, "anim": _freeze[0]}
		await frames(1)
	_freeze = []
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
	if a.size() > 2:  # tamaño de pantalla: 1920x1080
		main.screen.sharp = 100; main.screen.apply()
		root.mode = Window.MODE_WINDOWED; root.size = Vector2i(int(a[2].split("x")[0]), int(a[2].split("x")[1])); await frames(5)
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
		if n.begins_with("s_"):
			_cellar_ready()
			if not main.inside:
				main._travel("cellar")
		elif n != "inicio":
			_grown()
			_crowd()
			await frames(16)
		main._resume()
		main.ui._fade.color.a = 0.0
		var job := ""
		var at := 0.5
		match n:
			"mesa": view(Vector3(2.5, 0, 6.0), Sim.STAND + Vector3(0.2, 0.75, 0))
			"cortar", "exprimir":
				view(Vector3(3.1, 0, 6.35), Garden.PRESS + Vector3(-0.1, 0.15, 0)); job = "cut" if n == "cortar" else "press"; main._press = 1
			"servir": view(Vector3(2.4, 0, 6.2), Sim.STAND + Vector3(0.1, 1.05, 1.2)); job = "serve"
			"regar": view(Vector3(-1.4, 0, 6.6), Vector3(-1.7, 0.7, 4.6)); job = "water"
			"recoger": view(Vector3(-0.2, 0, 6.0), Vector3(-1.7, 1.2, 4.7)); job = "harvest"; s.hands.lemons = 4
			"patada":
				s.thief = {"pos": Vector3(-1.6, 0, 6.1), "state": "steal", "plot": 0, "path": [], "t": 0.0, "loot": 0, "pro": false, "look": 3}
				view(Vector3(0.1, 0, 6.6), Vector3(-1.6, 1.0, 6.1))
				await frames(20)
				main.hands.kick(); main._kick_hit = true
				await frames(8)
			"caido":
				s.thief = {"pos": Vector3(-1.4, 0, 6.3), "state": "down", "plot": 0, "path": [], "t": 2.0, "loot": 0, "pro": false, "look": 3}
				view(Vector3(0.3, 0, 7.0), Vector3(-1.4, 0.4, 6.3))
				await frames(45)
			"camion":
				s.truck = {"x": Sim.TRUCK_STOP, "state": "unload", "t": 99.0, "load": []}
				s.boxes = [{"id": 1, "pos": Sim.DROP, "items": {"cups": 1}}, {"id": 2, "pos": Sim.DROP + Vector3(0.85, 0, 0), "items": {"juicer": 1}}]
				view(Vector3(2.6, 0, 9.6), Vector3(7.4, 0.9, 9.6))
				await frames(20)
			"caja": s.hands.box = {"cups": 1}; view(Vector3(3.6, 0, 6.2), Sim.SHELF + Vector3(0, 0.9, 0))
			"enfado":
				for c in s.customers:
					c.state = "react"; c.t = 9.0; c.mood = "angry" if c.id % 2 else "happy"; c.cup = c.mood == "happy"; c.say = "¡Me voy!" if c.id % 2 else "¡Qué rica!"; c.say_t = 9.0
				view(Vector3(3.2, 0, 6.6), Vector3(3.3, 1.35, 8.8))
				await frames(24)
			"calle": view(Vector3(26.0, 0, 9.3), Vector3(40, 1.6, 5.0))
			"tienda": view(Sim.shop_point("jardin", Vector3(0.8, 0, 2.5)), Sim.shop_point("jardin", Vector3(-0.3, 1.1, -1.8)))
			"trastero": view(Vector3(3.4, 0, 1.0), Garden.HATCH + Vector3(-1.0, 1.0, 0)); s.shed_open = true; await frames(60)
			"trampilla": s.shed_open = true; view(Garden.SHED_DOOR + Vector3(-0.6, 0, 0.1), Garden.HATCH + Vector3(0, 0.2, 0)); await frames(60)
			"papa":
				s.family = 1; view(Vector3(3.4, 0, -2.4), Garden.PORCH + Vector3(0, 1.35, 0)); main.garden.talking = true; main.ui.open_dad(); await frames(30)
			"tarde": s.day_t = Sim.DAY_TIME * 0.93; view(Vector3(6.5, 0, 9.7), Vector3(-1, 1.4, 4)); await frames(20)
			"noche": s.day_t = Sim.DAY_TIME + 30; s.customers.clear(); view(Vector3(7.5, 0, 10.0), Vector3(-1, 1.6, 4)); await frames(40)
			"net0": s.stats.served = 3; main.ui.open_shop("net"); await frames(3)
			"net9":
				s.stats.served = 90; s.family = 2; s.up.merge({"juicer": 1, "fence": 3, "can": 1, "basket": 2}, true); s.money = 60000; main.ui.open_shop("net"); await frames(3)
			"net": main.ui.open_shop("net"); main.ui._add_to_cart("cups", 2); main.ui._selected = "sign"; await frames(3)
			"nivel": s.staff.picker = 2; s.staff.seller = 1; s.levels = {"picker": 3, "seller": 2, "helper": 1}; view(Vector3(6.0, 0, 8.9), Vector3(3.4, 1.4, 6.0)); await frames(60)
			"personal": s.staff.picker = 2; s.staff.seller = 1; s.levels = {"picker": 3, "seller": 2, "helper": 1}; s.cellar.up.helper = 1; s.money = 25000; main.ui.open_shop("net"); main.ui.show_tab(GameUI.HOME)
			"negocio": main.ui.open_shop("net"); main.ui.show_tab(GameUI.HOME)
			"bolsa": view(Vector3(2.4, 0, 6.3), Vector3(2.4, 1.2, 9)); s.hands.lemons = 3; main.ui.toggle_bag(); await frames(4)
			"ajustes": main.ui.open_pause(); main.ui._show_settings(true)
			"informe": main.ui.open_report({"day": 3, "served": 41, "sales": 6150, "loose": 100, "laundered": 0, "spent": 2750, "wages": 2500, "lost": 2, "stolen": 4, "dirty": 0, "profit": 1000, "money": 5350, "quit": []}); main.ui._fade.color.a = 0.0
			"todo":
				for item: String in Sim.SHOP:
					if not Sim.SHOP[item].has("stock"): s.up[item] = Sim.SHOP[item].cost.size()
				s.staff.picker = 2; s.staff.seller = 1; s.lemons = 36; s.cups = 90; s.spray = 25; s.saplings = 3
				for i in 8: s.plots[i].merge({"owned": true, "planted": true, "growth": 1.0, "ripe": 1 + i % 5, "protect": 99.0, "bugs": 0.0}, true)
				view(Vector3(7.0, 0, 10.0), Vector3(-0.5, 1.3, 5)); await frames(40)
			"s_sala": view(CellarView.AT + Vector3(3.3, 0, 1.6), CellarView.AT + Vector3(-1.6, 0.9, -1.4))
			"s_estante":
				s.cellar.bags = {"azul": 4, "globo": 2, "roja": 6, "verde": 1}; s.cellar.leaves = {"azul": 6, "verde": 3, "globo": 4}; s.cellar.bags_empty = 24
				view(CellarView.AT + Vector3(-2.2, 0, 1.2), CellarView.AT + Vector3(-4.2, 0.95, 1.2))
			"s_mesa":
				s.cellar.bags_empty = 34; view(CellarView.AT + Vector3(-1.7, 0, 1.9), CellarView.AT + CellarView.PACK + Vector3(0, 0.85, 0)); await frames(4)
			"escalera": s.rug_moved = true; s.shed_open = true; s.hatch_open = true; main.garden._lid.rotation.x = -1.9; view(Garden.SHED_DOOR + Vector3(0.45, 0, 0.0), Garden.HATCH + Vector3(0.1, -0.3, 0)); await frames(40)
			"coger":
				s.customers[0].state = "take"; s.customers[0].t = 0.62; view(Vector3(1.2, 0, 6.3), Vector3(2.5, 1.05, 8.4)); await frames(24); s.customers[0].t = 0.62
			"almacen": s.shed_open = true; s.has_key = true; s.store = 7; view(Garden.SHED_DOOR + Vector3(0.45, 0, -0.2), Garden.STORE_AT + Vector3(0, -0.15, -0.4)); await frames(40)
			"alfombra": s.shed_open = true; s.has_key = true; s.store = 3; view(Garden.SHED_DOOR + Vector3(0.5, 0, 0.3), Garden.HATCH + Vector3(0, 0.1, 0)); await frames(40)
			"lluvia": s.start_happening("lluvia"); view(Vector3(6.5, 0, 9.7), Vector3(-1, 1.4, 4)); await frames(60)
			"e_globo", "e_siesta", "e_opera", "e_azul":
				s.shed_open = true; s.hatch_open = true; s.rug_moved = true
				s.cellar.leaving.assign([{"id": 800, "pos": Cellar.PLACES[0].pos, "to": Cellar.PLACES[0].from, "place": 0, "look": 1, "plant": n.trim_prefix("e_"), "t": 9.99, "happy": true}])
				view(Cellar.PLACES[0].pos + Vector3(1.6, 0, 2.6), Cellar.PLACES[0].pos + Vector3(0, 1.3 if n in ["e_siesta", "e_azul"] else 2.9, 0))
				await frames(290)
			"calle2": view(Vector3(9.0, 0, 9.6), Vector3(18, 1.7, 4.5)); await frames(10)
			"hogar": view(Sim.SHOPS.hogar.pos + Vector3(-0.8, 0, 2.6), Sim.SHOPS.hogar.pos + Vector3(0.4, 1.2, -1.8)); await frames(10)
			"fachadas": view(Vector3(9.5, 0, 9.6), Vector3(3.0, 2.0, 22)); await frames(10)
			"acera": view(Vector3(12.5, 0, 12.6), Vector3(24, 1.8, 1)); await frames(10)
			"desde": view(Vector3(3.6, 0, 3.5), Vector3(3.4, 1.8, 22)); await frames(10)
			"terreno":
				s.flat = true; s.up.sprinkler = 1; s.staff.picker = 4; s.up.flavor = 3; s.lemons = 36; s.cellar.delivered = 9; s.special = {"plant": "globo", "left": 9, "on": true}
				for h in s.herbs: h.growth = 1.0
				for k: String in Sim.HOME: s.home[k] = true
				for i in 16: s.plots[i].merge({"owned": i < 14, "planted": i < 13, "growth": 1.0, "ripe": i % 5, "water": 1.0, "protect": 99.0}, true)
				view(Vector3(6.2, 0, 10.6), Vector3(0.2, 1.2, 0.0)); await frames(40)
			"vecinos": s.flat = true; view(Vector3(-4.0, 0, 12.5), Vector3(-10, 1.8, -5)); await frames(20)
			"mesa2":
				s.up.flavor = 3; s.cellar.delivered = 9; s.special = {"plant": "globo", "left": 9, "on": true}; view(Vector3(1.6, 0, 5.3), Vector3(1.5, 1.0, 8.0)); await frames(10)
			"bancal": s.up.flavor = 3; s.herbs[0].growth = 1.0; s.herbs[1].growth = 1.0; view(Vector3(7.6, 0, 7.6), Vector3(8.2, 0.4, 5.2)); await frames(10)
			"vacia", "casa", "casa2", "casa3", "casa4", "colocar":
				s.flat = true; s.money = 900000; s._add_piece("desk", [-4.64, 0.0, 1.6, PI / 2])
				if n != "vacia":
					for f: Array in [["bed", -3.9, -2.85, 0.0], ["sofa", 0.6, -0.6, PI], ["coffee", 0.6, -1.9, 0.0], ["tv", 0.6, -3.72, 0.0], ["rug", 0.6, -2.1, 0.0], ["lamp", -0.75, -3.6, 0.0], ["plants", 2.3, -3.6, 0.0], ["table", -1.9, 1.9, 0.0], ["chair", -2.3, 1.15, 0.0], ["chair", -1.5, 2.65, PI], ["kitchen", 4.64, -1.0, -PI / 2], ["fridge", 4.6, -3.0, -PI / 2], ["books", -4.8, -0.4, PI / 2], ["arcade", 1.0, 3.55, PI], ["bar", 2.4, 3.6, PI], ["armchair", 2.4, -1.6, -PI / 2], ["guitar", -2.4, -3.6, 0.3], ["dresser", -4.7, 3.2, PI / 2]]:
						s._add_piece(f[0], [f[1], 0.0, f[2], f[3]])
					s._add_piece("pictures", [-3.9, 1.75, -3.95, 0.0]); s._add_piece("neon", [2.6, 1.9, -3.95, 0.0]); s._add_piece("shelf", [4.95, 1.6, 1.4, -PI / 2])
				if n == "casa4": s.day_t = Sim.DAY_TIME * 0.98
				if n == "casa": s.day_t = Sim.DAY_TIME * 0.6
				main._travel("home"); main.ui._fade.color.a = 0.0; s.customers.clear()
				var look: Array = {"vacia": [Vector3(3.9, 0, 2.7), Vector3(-1.5, 0.8, -1.2)], "casa": [Vector3(3.4, 0, 2.6), Vector3(-1.5, 0.9, -1.8)], "casa2": [Vector3(-3.6, 0, -1.0), Vector3(3.6, 1.1, 1.6)], "casa3": [Vector3(1.6, 0, 1.2), Vector3(3.6, 1.2, 4.0)], "casa4": [Vector3(3.4, 0, 1.4), Vector3(-0.6, 0.9, -2.6)], "colocar": [Vector3(3.2, 0, 1.6), Vector3(1.6, 0.0, 1.0)]}[n]
				view(HomeView.AT + look[0], HomeView.AT + look[1])
				if n == "colocar": s._add_piece("billiard"); main._start_placing(s.stored("billiard")[0].id)
				await frames(30)
			"movil", "movil2":
				if not s.hatch_open: main._trial_start()
				s.cellar.up.phone = 1; s.cellar.bags = {"azul": 3, "globo": 2}; s.cellar.leaves = {"azul": 4}; s.hands.bags = {"azul": 2}
				s.cellar.orders.assign([{"id": 1, "plant": "azul", "qty": 2, "place": 1, "pay": 1850, "accepted": true, "t": 170.0, "pos": Cellar.PLACES[1].pos, "look": 1}, {"id": 2, "plant": "globo", "qty": 1, "place": 5, "pay": 4150, "accepted": false, "t": 90.0, "pos": Cellar.PLACES[5].from, "look": 2}])
				s.cellar.cop = {"pos": Vector3(18, 0, 10), "dir": -1.0}
				view(Vector3(7.0, 0, 8.0), Vector3(9.2, 1.3, -9.0)); main.ui._phone_tab = "Pedidos" if n == "movil" else GameUI.STOCK_TAB; main.ui.open_phone(); await frames(20)
			"tabcasa": s.money = 90000; s.flat = true; s.home = {"bed": true}; main.ui.open_shop("net"); main.ui.show_tab(GameUI.HOUSE_TAB)
			"tabterreno": s.family = 2; main.ui.open_shop("net"); main.ui.show_tab(GameUI.HOUSE_TAB)
			"s_comprar": main.ui.open_terminal("Comprar"); main.ui.terminal._cart = {"seed:azul": 2, "bags": 1, "phone": 1}; await frames(3)
			"libro", "libro2":
				if not s.hatch_open: main._trial_start()
				s.cellar.known = ["azul", "verde", "roja", "globo", "opera"]; s.cellar.seeds = {"azul": 3, "globo": 2}; s.cellar.leaves = {"azul": 4}; s.cellar.delivered = 5; s.cellar.story = {"paquita": 3, "rulo": 1}
				main.ui._book_page = "Plantas" if n == "libro" else "Vecinos"; main.ui.open_book(); await frames(4)
			"s_elegir": s.cellar.seeds = {"azul": 3, "globo": 2}; main._pick_pot(5); await frames(4)
			"s_cruces": main.ui.open_terminal("Cruces"); await frames(3)
			"s_grande":
				s.cellar.up.merge({"pot": 6, "room": 2, "helper": 3}, true); s.cellar.story = {"abuelo": 1}; s.cellar.known.append("opera"); s.cellar.seeds = {}
				for i in 24: s.cellar.pots[i] = {"plant": ["azul", "verde", "roja", "globo", "opera", "sol"][i / 4], "growth": 0.6 + 0.07 * (i % 6), "water": 1.0, "want": "azul", "dry": 0.0, "trim": true}
				view(CellarView.AT + Vector3(2.0, 0, -0.6), CellarView.AT + Vector3(-1.0, 1.0, -7.0)); await frames(120)
			"yo":
				s.style = "playa"; s.wear = {"head": "corona", "face": "gafas", "body": "limon", "hand": ""}; s.customers.clear()
				view(Vector3(0.8, 0, 9.9), Vector3(2.0, 1.2, 7.0)); main._set_view(true); await frames(30)
				var cam: Camera3D = main._far_cam
				main.me.rotation.y = 0.5
				await frames(2)
			"ropa1", "ropa2", "ropa3":
				s.wear = {"ropa1": {"head": "gorra", "face": "", "body": "", "hand": ""}, "ropa2": {"head": "paja", "face": "gafas", "body": "", "hand": ""}, "ropa3": {"head": "corona", "face": "gafas", "body": "limon", "hand": ""}}[n]
				s.customers.clear(); view(Vector3(-1.0, 0, 11.0), Vector3(-1.0, 1.3, 9.0)); main.me.dress(s.wear); main.me.show(); main.me.position = Vector3(-1.0, 0, 9.2); main.me.rotation.y = 0.35; await frames(6)
			"st_playa", "st_retro", "st_fiesta", "st_magico": s.style = n.trim_prefix("st_"); view(Vector3(0.2, 0, 12.2), Vector3(0.4, 1.2, 7.4)); await frames(10)
			"agua": s.wear.hand = "pistola_agua"; view(Vector3(-1.4, 0, 7.6), Vector3(-1.7, 0.9, 4.6)); main.hands.squirting = true; Input.action_press("kick"); await frames(30)
			"bate": s.wear.hand = "bate"; view(Vector3(-1, 0, 8.0), Vector3(-1, 1.2, 12)); main.hands.kick(); await frames(14)
			"imagen": main.ui.open_pause(); main.ui._show_picture(); await frames(3)
			"arc0", "arc_maze", "arc_rocks", "arc_bricks", "arc_pong":
				main.ui.arcade.records = {"maze": 2450, "rocks": 0, "bricks": 880, "pong": 415}; main.ui.arcade.open()
				if n != "arc0":
					main.ui.arcade.start(n.trim_prefix("arc_")); await frames(12)
					for i in 150: main.ui.arcade.game.tick(0.03, Vector2(1 if i % 40 < 20 else -1, -1 if n == "arc_rocks" else 0), i % 12 == 0)
				await frames(6)
			"billar", "billar2":
				s.flat = true; s._add_piece("billiard", [0.4, 0.0, 0.3, 0.0]); s._add_piece("sofa", [-3.4, 0.0, -1.0, PI / 2])
				main._travel("home"); await frames(4); main.ui._fade.color.a = 0.0; view(HomeView.AT + Vector3(0.4, 0, 2.4), HomeView.AT + Vector3(0.4, 0.8, 0.3)); await frames(4)
				main._play_pool(s.furni[-2].id); main.pool_game.start("rulo"); main.pool_game.aim = Vector2(1, 0.02).normalized()
				if n == "billar2":
					main.pool_game.shoot(Vector2(1, 0.03), 0.95)
					while main.pool_game.phase == "roll": main.pool_game._process(0.05)
					main.pool_game.turn = 0; main.pool_game.phase = "aim"; main.pool_game.mine = 1
				await frames(60)
			"contrato", "contrato2":
				main.ui.open_contract(); await frames(60); var k: Contract = main.ui.contract
				k._strokes.assign([PackedVector2Array(range(90).map(func(i: int) -> Vector2: return Vector2(150 + i * 2.6, 520 + 26 * sin(i * 0.33) * cos(i * 0.05))))]); k._long = 400.0
				if n == "contrato2": k._deliver(); await frames(50)
				await frames(3)
			"baul": s.flat = true; s.up.kit = 2; s.saplings = 3; main.ui.chest.open(); await frames(4)
			"baul2": s.saplings = 2; view(Vector3(2.4, 0, 2.4), Sim.CHEST + Vector3(0, 0.4, 0)); s.hands.tool = "hacha"; await frames(10)
			"mudanza", "vacio":
				s.flat = true; s.money = 900000; s.act("store_buy"); main._resume(); main.ui.close_all(); s.customers.clear()
				if n == "vacio": s.act("movers"); s.act("clear_orchard"); main._resume(); main.ui.close_all()
				view(Vector3(3.6, 0, 11.5) if n == "mudanza" else Vector3(6.5, 0, 12.5), Vector3(0.6, 0.5, 4)); await frames(20)
			"barrio1": s.flat = true; view(Vector3(6.0, 0, -14.5), Vector3(-8, 2.5, -60)); await frames(20)
			"barrio2": view(Vector3(-14, 0, 14.4), Vector3(60, 2.0, 15)); await frames(20)
			"barrio3": main._far_cam.make_current(); main._far_cam.position = Vector3(-40, 42, -70); main._far_cam.look_at(Vector3(10, 0, 20)); main._far_cam.environment = main.camera.environment; await frames(20)
			"tala": s.flat = true; s.hands.tool = "hacha"; s.customers.clear(); s.plots[0].merge({"owned": true, "planted": true, "growth": 1.0}, true); view(Sim.PLOTS[0] + Vector3(2.2, 0, 1.4), Sim.PLOTS[0] + Vector3(0, 0.9, 0)); await frames(4); s.act("chop", 0); await frames(46)
			"d_cortar", "d_exprimir":
				s.rival.on = true; s.act("duel_start", "reto"); s.rival.duel.game = n.trim_prefix("d_"); main.ui.duel.start(); s.rival.duel.wait = 0.0; await frames(2)
				s.rival.duel.merge({"mine": 21, "theirs": 17, "t": 24.0, "fill": 0.6, "press": 8, "side": "a", "lemons": [{"x": 0.92, "bad": false, "cut": 0.0}, {"x": 0.71, "bad": true, "cut": 0.0}, {"x": 0.5, "bad": false, "cut": 0.12}, {"x": 0.22, "bad": false, "cut": 0.0}]}, true)
				if n == "d_cortar": main.ui.duel.note("duel_mine", {"extra": true}); s.rival.duel.cut = "¡Por la mitad!"; main.ui.duel._flash = "¡Por la mitad!"
				main.ui.paused; await frames(2)
			"venta", "local", "local2", "local3", "obrador", "obrador2", "campo", "caja1", "caja2":
				s.flat = true; s.money = 900000; s.customers.clear(); s._next_happening = 1e9
				if n != "venta":
					s.act("store_buy"); s.act("movers"); main._resume(); main._resume(); var p := s.shop; s.money = 5000000
					for k in ["menta", "rosa", "gas", "granizado"] + (["sorbete", "tarta"] if n != "caja1" else []): s.act("store_recipe", k)
					for k in ["machine", "machine", "machine", "rows", "rows", "deco", "deco", "deco"]: s.act("store_up", k)
					for k in ["clerk", "maker", "farmer", "farmer"]: s.act("store_hire", k)
					for k in ["menta", "rosa", "gas", "granizado", "sorbete", "tarta"]: p.stock[k] = 5 + k.length()
					s.glasses = 12; p.lemons = 480; s.special.on = false
					for i in 4: p.machines[i].merge({"product": ["clasica", "rosa", "granizado", "tarta"][i], "was": ["clasica", "rosa", "granizado", "tarta"][i], "tray": [7, 0, 11, 4][i]}, true)
					for i in 4: p._spawn(s, 9.0); p.clients[-1].merge({"pos": Store.AT + Vector3(0, 0, 3.6 - i), "path": []}, true); p.clients[-1].state = "queue"
					for i in 3: s.tick(0.1)
				main.ui.close_all(); main.ui._fade.color.a = 0.0
				var O := Store.AT
				var look: Array = {"venta": [Vector3(-5.5, 0, -7.0), Vector3(-0.5, 1.6, 0)], "local": [Vector3(5.0, 0, -7.5), Vector3(0, 1.8, 0)], "local2": [Vector3(-3.4, 0, 1.0), Vector3(1.0, 1.3, 7.0)], "local3": [Vector3(1.6, 0, 6.3), Vector3(-1.2, 1.2, 0.5)], "obrador": [Vector3(4.6, 0, 9.4), Vector3(-2.6, 1.0, 13.4)], "obrador2": [Vector3(-3.0, 0, 12.3), Vector3(3.4, 1.0, 8.3)], "campo": [Vector3(7.8, 0, 16.4), Vector3(-2.0, 0.9, 23.0)], "caja1": [Vector3(1.9, 0, 6.3), Vector3(1.9, 1.1, 5.0)], "caja2": [Vector3(1.9, 0, 6.3), Vector3(1.9, 1.1, 5.0)]}[n]
				view(O + look[0], O + look[1]); await frames(50)
				if n.begins_with("caja"): main.ui.till._tab = "Carta" if n == "caja1" else "Mejoras"; main.ui.till.open(); await frames(4)
			"cultivo", "cultivo2":
				if not s.hatch_open: main._trial_start()
				main.ui.close_all()
				s.cellar.up.merge({"pot": 6, "room": 1, "helper": 2, "lamp": 3, "drip": 1, "fan": 2, "trimmer": 1, "planter": 1, "cutter": 1, "packer": 1}, true)
				for i in 16: s.cellar.pots[i] = {"plant": ["azul", "verde", "roja", "globo"][i / 4] if i != 6 else "", "growth": 0.4 + 0.07 * (i % 6), "water": 1.0, "want": "azul", "dry": 0.0, "trim": i < 9}
				main._travel("cellar"); await frames(3); main.ui.close_all(); main.ui._fade.color.a = 0.0
				view(CellarView.AT + (Vector3(2.1, 0, 0.6) if n == "cultivo" else Vector3(1.6, 0, -3.4)), CellarView.AT + (Vector3(-2.6, 0.9, -2.6) if n == "cultivo" else Vector3(-2.4, 1.0, -7.0))); await frames(70)
			"tienda_sotano": s.cellar.cash = 90000; s.cellar.delivered = 9; main.ui.open_terminal("Comprar"); await frames(4)
			"agrios", "ataque", "duelo", "duelo2", "barrio", "agrios3":
				s.flat = true; s.hatch_open = true; s.money = 60000; s.cellar.up.phone = 1; s.rival.on = true; s.customers.clear()
				if n in ["duelo2", "agrios3"]: s.rival.level = 2
				if n == "ataque": s.rival.attack = {"place": 4, "t": 90.0}; view(Vector3(-6.2, 0, 16.4), Vector3(-8, 1.2, 19.7)); await frames(10)
				else: view(Vector3(-1.6, 0, 15.2), Garden.RIVAL + Vector3(0, 1.2, 0)); await frames(60)
				if n == "barrio": s.rival.hold.assign([0.82, 0.7, 0.45, 0.6, 0.0, 0.24]); s.rival.targets = [1, 4]; main.ui._phone_tab = "Barrio"; main.ui.open_phone(); await frames(10)
				if n.begins_with("duelo"):
					s.act("duel_start", "reto"); s.rival.duel.wait = 0.0; await frames(2)
					for k in 2: s.act("duel_add", s.rival.duel.order[k])
					s.rival.duel.merge({"mine": 6, "theirs": 4, "t": 31.0, "fill": 0.7, "streak": 3, "seen": 9.0 if n == "duelo2" else 0.0}, true); await frames(20)
			"jardin", "jardin2", "dentro", "fiesta", "fiesta2":
				s.flat = true; s.home = {"pool": true, "bbq": true}; s.hatch_open = true; s.glasses = 50; s.cellar.bags = {"globo": 9, "azul": 9, "opera": 5}; s.money = 90000
				if n.begins_with("fiesta"):
					s.day_t = Sim.DAY_TIME * (0.72 if n == "fiesta" else 0.95); s.party_day = 0; s.act("party_start")
					for i in 300: s.party.tick(0.1, s)
					s.party.t = 90.0
					for i in 12:
						s.party.guests[i].merge({"want": ["limonada", "", "flor", "hamburguesa", "", ""][i % 6], "t": 20.0}, true)
					for p: Array in [[1, "azul"], [4, "opera"], [6, "globo"], [8, "karaoke"]]: s.party.guests[p[0]].merge({"fx": p[1], "fx_t": 3.0, "want": "", "mood": "happy"}, true)
				if n == "dentro": view(Vector3(-1.0, -1.23, -20.4), Vector3(2.5, 0.2, -24.0))
				elif n == "jardin2": view(Vector3(0.6, 0, -13.6), Vector3(0, 0.0, -21))
				else: view(Vector3(-6.6, 0, -15.0), Vector3(1.5, 0.6, -21.5))
				await frames(50)
			"correo":
				s.up.flavor = 1; s.glasses = 13
				s.jobs = [{"id": 1, "who": "Marta y Luis", "text": Sim.LETTERS[0][1], "kind": "", "n": 40, "given": 18, "pay": 12000, "days": 3, "until": 3, "accepted": true, "auto": true}, {"id": 2, "who": "Club de petanca", "text": Sim.LETTERS[2][1], "kind": "0", "n": 20, "given": 0, "pay": 7500, "days": 2, "until": 0, "accepted": false, "auto": false}, {"id": 3, "who": "Cine de verano", "text": Sim.LETTERS[6][1], "kind": "box", "n": 3, "given": 0, "pay": 8500, "days": 1, "until": 0, "accepted": false, "auto": false}]
				main.ui.open_shop("net"); main.ui.show_tab(GameUI.MAIL_TAB); await frames(3)
			"buzon": s.jobs = [{"id": 1, "who": "Marta y Luis", "text": "", "kind": "", "n": 40, "given": 18, "pay": 12000, "days": 3, "until": 3, "accepted": true, "auto": true}, {"id": 2, "who": "Club de petanca", "text": "", "kind": "0", "n": 20, "given": 0, "pay": 7500, "days": 2, "until": 0, "accepted": false, "auto": false}]; view(Garden.MAILBOX + Vector3(-0.9, 0, 1.9), Garden.MAILBOX + Vector3(0, 1.1, 0)); await frames(10)
			"tabestilo": s.styles = {"playa": true}; s.style = "playa"; s.closet = {"gorra": true}; main.ui.open_shop("net"); main.ui.show_tab(GameUI.FUN_TAB)
			"cinta": s.hatch_open = true; view(Garden.TAPES[0] + Vector3(0.3, 0, 1.3), Garden.TAPES[0] + Vector3(0, 0.12, 0)); await frames(10)
			"s_sobres": s.cellar.packets = 3; s.cellar.shiny = {"roja": true, "globo": true}; main.ui.open_terminal("Comprar"); await frames(3)
			"s_sobre1", "s_sobre2", "s_sobre3", "s_sobre4":
				s.cellar.packets = 2
				main.ui.open_packet([{"plant": "azul", "n": 2, "kind": ""}, {"plant": "opera", "n": 2, "kind": "shiny"}, {"plant": "pluma", "n": 1, "kind": "new"}]); await frames(40)
				var pk: PackOpening = main.ui.pack
				if n == "s_sobre1": pk._drag = true; pk._strip.rotation = -0.16; pk._strip.position.y = -8
				else:
					pk._rip(); await frames(70)
					for i in {"s_sobre2": 0, "s_sobre3": 2, "s_sobre4": 3}[n]: pk._next(1.0); await frames(30)
					await frames(40)
			"s_sala_b", "s_banco", "s_meter":
				s.cellar.up.washer = 3; s.cellar.wash = {"amount": 18250, "t": 0.0, "done": 100}
				await frames(4)
				if n == "s_banco": view(CellarView.AT + Vector3(6.6, 0, 1.3), CellarView.AT + Vector3(5.7, 1.1, 2.9))
				else: view(CellarView.AT + Vector3(5.1, 0, 2.05), CellarView.AT + Vector3(7.6, 0.85, 1.1))
				await frames(20)
				if n == "s_meter": main.ui.open_wash(); await frames(4)
			"s_entrada": s.cellar.up.washer = 1; view(CellarView.AT + Vector3(1.6, 0, 1.6), CellarView.AT + Vector3(6, 1.2, 1.5)); await frames(10)
			"s_caja": s.cellar.tapes = {0: true, 1: true}; s.cellar.safe_open = true; view(CellarView.AT + Vector3(-0.3, 0, 1.7), CellarView.AT + CellarView.SAFE); await frames(90)
			"s_flores", "s_llenar", "s_sellar":
				s.cellar.leaves = {"azul": 12, "verde": 7, "roja": 9, "globo": 4, "opera": 3, "oro": 14, "karaoke": 2, "siesta": 5}; s.cellar.bags_empty = 34; s.hands.leaves = {}
				view(CellarView.AT + CellarView.PACK + Vector3(0, 0, -1.1), CellarView.AT + CellarView.PACK + Vector3(0, 0.95, 0))
				await frames(3)
				main._sit_at_table(); await frames(60)
				var g: PackGame = main.pack_game
				g.plant = "roja"; g._set_amount(7)
				if n != "s_flores":
					g.start(); await frames(40)
					for i in (2 if n == "s_llenar" else 5): g._flowers[i].bag = i; g._bags[i].full = true
					if n == "s_llenar": g._held = 3; g._mouse = Vector3(0.18, 0, 0.05)
					else: g._to_seal(); g._sealer.position.x = 0.1
				await frames(30)
			"s_maquinas":
				s.cellar.up.merge({"packer": 1, "cutter": 1, "helper": 1}, true); s.cellar.leaves = {"azul": 30}; s.cellar.bags_empty = 60
				view(CellarView.AT + Vector3(1.6, 0, 0.6), CellarView.AT + Vector3(-1.2, 1.0, 1.6)); await frames(70)
			"s_dron":
				s.cellar.up.merge({"cutter": 1}, true); view(CellarView.AT + Vector3(0.6, 0, 1.2), CellarView.AT + Vector3(-1.2, 1.2, -2.0)); await frames(75)
			"s_llevo": s.hands.leaves = {"azul": 3, "globo": 3}; view(CellarView.AT + Vector3(-1.9, 0, 1.4), CellarView.AT + Vector3(-4.2, 1.2, 1.5)); await frames(4)
			"s_regar": view(CellarView.AT + Vector3(-1.2, 0, 1.0), CellarView.AT + CellarView.POTS[4] + Vector3(0, 0.6, 0)); job = "pot_water"
		if job != "":
			for i in 14:
				main._job = {"thing": {"pos": main.player.position, "action": "", "label": "", "arg": null}, "t": at, "time": 1.0, "anim": job}
				await frames(1)
			_freeze = [job, at]
		await snap(a[0], n)
	quit()

func _cellar_ready() -> void:
	if not s.hatch_open:
		main._trial_start()
	var c := s.cellar
	c.up.pot = 4
	c.cash = 4250
	c.known = ["azul", "verde", "globo", "roja"]
	c.delivered = 4
	c.seeds = {"azul": 1, "globo": 2}
	c.leaves = {"azul": 4, "verde": 2}
	c.bags = {"azul": 2}
	c.stats.planted = 3
	var plants := ["azul", "globo", "roja", "oro", "verde", "opera"]
	for i in 6:
		c.pots[i] = {"plant": plants[i], "growth": [1.0, 0.95, 0.8, 1.0, 0.7, 0.1][i], "water": 0.0 if i == 4 else 1.0, "want": plants[i], "dry": 0.0, "trim": i % 2 == 0}

func _crowd() -> void:
	if not s.customers.is_empty():
		return
	for i in 5:
		s.customers.append({"id": 900 + i, "pos": Vector3(Sim.STAND.x + i * 1.1, 0, Sim.QUEUE_Z) if i < 3 else Vector3(-4.0 - i * 1.6, 0, Sim.WALK_Z), "dir": 1.0, "mood": "", "cup": false, "t": 0.0,
			"state": "queue" if i < 3 else "walk", "patience": 0.9, "say": "", "say_t": 0.0, "max_price": 500, "look": i * 2, "price": 150, "vip": false})

func _grown() -> void:
	if s.started:
		return
	s.act("start")
	s.day_t = 90.0
	s.cups = 29; s.glasses = 5; s.lemons = 14; s.spray = 9; s.saplings = 1; s.rep = 3.0; s.money = 11350
	s.stats.merge({"planted": 2, "watered": 4, "harvested": 20, "squeezed": 9, "served": 26}, true)
	s.plots[0].merge({"planted": true, "growth": 1.0, "ripe": 5, "water": 0.9, "protect": 99.0}, true)
	s.plots[1].merge({"planted": true, "growth": 0.62, "water": 0.0}, true)
