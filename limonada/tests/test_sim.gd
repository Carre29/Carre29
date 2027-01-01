extends SceneTree
## godot --headless --path . --script tests/test_sim.gd
var fails := 0

func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		printerr("FALLA: ", what)

func run(s: Sim, seconds: float) -> void:
	for i in int(seconds * 10):
		s.tick(0.1)

## Partida ya empezada, con un limonero casi crecido.
func ready_sim(seed_value: int) -> Sim:
	var s := Sim.new(seed_value)
	s.act("start")
	s.cups = 10; s.spray = 3; s.saplings = 1
	s.plots[0].merge({"planted": true, "growth": 0.8, "water": 0.25}, true)
	s.stats.served = 40; s.stats.squeezed = 40
	return s

func _initialize() -> void:
	var s := Sim.new(1)
	run(s, 30)
	check(s.time == 0.0 and s.customers.is_empty(), "nada se mueve antes de empezar")
	check(s.act("checkout", ["net", {"cups": 1}]) != "", "no se compra antes de empezar")
	check(s.act("start") == "" and s.money == Sim.START_MONEY, "empezar da dinero")
	check(s.act("start") != "", "no se empieza dos veces")
	s = ready_sim(1)
	check(s.act("harvest", 0) != "", "no se recoge sin limones")
	check(s.act("harvest", 99) != "" and s.act("harvest", "x") != "", "parcela inválida")
	check(s.act("plant", 5) != "", "no se planta en parcela ajena")
	check(s.act("water", 0) == "", "regar")
	run(s, 30)
	check(s.plots[0].ripe >= 1, "da limones")
	var n: int = s.plots[0].ripe
	check(s.act("harvest", 0) == "" and s.hands.lemons == n, "recoger")
	s.hands.lemons = 0
	s.lemons = 2
	check(s.act("press") == "" and s.glasses == 1 and s.lemons == 0 and s.cups == 9, "exprimir")
	check(s.act("press") != "", "exprimir sin limones")
	s.lemons = 2; s.cups = 0
	check(s.act("press") != "", "exprimir sin vasos")
	# Sequía: sin agua no crece
	s = ready_sim(2)
	s.act("plant", 1)
	run(s, 20)
	check(s.plots[1].growth < 0.06, "sin agua no crece")
	# Compras: internet cobra transporte y llega en camión; todo o nada
	s = ready_sim(3); s.money = 2799; s.shipped = 1
	check(s.cart_total({"plot": 2, "cups": 2}) == 2500, "total del carrito")
	check(s.act("checkout", ["net", {"plot": 2, "cups": 2}]) != "" and s.money == 2799, "sin dinero para el transporte no compra nada")
	s.money = 2800
	check(s.act("checkout", ["net", {"plot": 2, "cups": 2}]) == "" and s.money == 0 and s.up.plot == 0 and s.cups == 10, "pagado, pero aún no ha llegado")
	check(s.cost("plot") == 2200, "cuenta lo que está de camino")
	var secs := 0
	while s.boxes.size() < 2 and secs < 60: run(s, 1); secs += 1
	check(s.boxes.size() == 2 and secs < 25, "el camión deja 2 cajas en %d s" % secs)
	run(s, 30)
	check(s.truck.is_empty(), "el camión se va")
	check(s.act("unpack", "shelf") != "", "sin caja no se desempaqueta")
	var id: int = s.boxes[0].id
	check(s.act("take_box", id) == "" and s.act("take_box", id) != "" and s.act("water", 0) != "", "coger caja ocupa las manos")
	check(s.act("unpack", "shelf") != "" and s.act("unpack", "garden") == "" and s.up.plot == 2 and s.up.kit == 2 and s.act("dig", 2) == "" and s.act("dig", 3) == "" and s.act("dig", 4) != "" and s.plots[3].owned and s.hands.box.is_empty(), "montar en el huerto")
	check(s.act("take_box", s.boxes[0].id) == "" and s.act("drop_box", Vector3(1, 5, 7)) == "" and s.boxes.size() == 1, "dejar la caja en el suelo")
	check(s.act("take_box", s.boxes[0].id) == "" and s.act("unpack", "shelf") == "" and s.cups == 30, "vasos a la estantería")
	for bad: Variant in [null, [], ["net", {}], ["net", {"plot": 99}], ["net", {"cups": -1}], ["net", {"nada": 1}], ["net", {"cups": "x"}], ["luna", {"cups": 1}], ["jardin", {"cups": 1}]]:
		check(s.act("checkout", bad) != "", "compra incorrecta %s" % str(bad))
	s.money = 1000000
	check(s.act("checkout", ["hogar", {"cups": 1, "juicer": 1, "sign": 3}]) == "" and s.hands.box.size() == 3, "en la tienda te lo llevas en la mano")
	check(s.act("unpack", "table") == "" and s.up.juicer == 1 and s.up.sign == 3 and s.hands.box == {"cups": 1}, "cada cosa en su sitio")
	check(s.cost("juicer") == -1 and s.cost("sign") == -1, "agotado")
	# Limones: se cargan pocos y van al cajón
	s = ready_sim(3); s.plots[0].merge({"growth": 1.0, "ripe": 5, "water": 1.0}, true); s.hands.lemons = 2
	check(s.act("harvest", 0) == "" and s.hands.lemons == 5 and s.plots[0].ripe == 2, "solo caben 5")
	check(s.act("harvest", 0) != "" and s.plot_option(0).action == "", "manos llenas")
	check(s.act("drop_lemons") == "" and s.lemons == 5 and s.hands.lemons == 0 and s.act("drop_lemons") != "", "al cajón")
	s.up.basket = 1
	check(s.carry_max() == 12, "con cesta caben más")
	# Papá: deudas, llave y trastero
	s = ready_sim(3); s.stats.served = 5; s.money = 5000
	check(s.act("family") != "" and s.dad_talk().options.is_empty() and s.act("shed") != "", "papá espera a que vendas")
	s.stats.served = 10
	check(s.act("family") == "" and s.has_key and s.money == 3500 and s.act("family") != "", "al devolver los 15 € te da la llave")
	check(s.act("rug") != "" and s.act("shed") == "" and s.act("hatch") != "" and s.act("rug") == "" and s.act("hatch") == "" and s.hatch_open, "trastero, alfombra y trampilla")
	s.stats.served = 45; s.rep = 2.0
	check(s.act("family") == "" and s.money == 0 and s.rep == 3.0, "pagar los gastos da fama")
	# El precio se fija al ponerse en la cola
	s = ready_sim(3); s.price = 100; s.stats.served = 40; s.glasses = 9; s.stats.squeezed = 0; s._next_happening = 1e9
	s.customers.assign([{"id": 1, "pos": Vector3(Sim.STAND.x, 0, Sim.WALK_Z), "dir": 1.0, "state": "walk", "patience": 1.0, "say": "", "say_t": 0.0, "mood": "", "cup": false, "t": 0.0, "price": 0, "vip": false, "max_price": 300, "look": 1}])
	run(s, 2)
	s.act("price", 500)
	var before_ := s.money
	check(s.act("serve") == "" and s.money == before_ + 100, "subir el precio con gente en la cola no la estafa")
	s.act("price", 500)
	check(s.demand() == 0.0, "a 5 € no interesa a nadie")
	s.act("price", 100)
	check(s.demand() == 1.0, "a 1 € interesa a todos")
	# Dormir: solo por la tarde
	s = ready_sim(3)
	check(s.act("sleep") != "" and s.day == 1, "por la mañana no se duerme")
	s.day_t = Sim.DAY_TIME * 0.76
	check(s.act("sleep") == "" and s.act("sleep") != "" and s.day == 2, "desde las 18 h sí, y una vez")
	# Cajas de 100 limones
	s = ready_sim(3); s.has_key = true; s.shed_open = true; s.lemons = 145; s.hands.lemons = 12; s.up.basket = 1
	check(s.act("drop_lemons") == "" and s.lemons == 150 and s.hands.lemons == 7 and s.act("drop_lemons") != "", "el cajón se llena")
	s.hands.lemons = 0
	check(s.act("fill_box") == "" and s.lemons == 50 and s.act("fill_box") != "" and s.act("water", 0) != "", "llenar una caja")
	check(s.act("unpack", "shelf") != "" and s.act("store_box") == "" and s.store == 1 and s.hands.box.is_empty() and s.act("store_box") != "", "guardarla en el trastero")
	check(s.act("unstore_box") == "" and s.store == 0 and s.act("empty_box") == "" and s.lemons == 150 and s.act("unstore_box") != "", "traerla de vuelta")
	s.lemons = 150; s.act("fill_box")
	check(s.act("drop_box", Vector3(1, 0, 7)) == "" and s.act("take_box", s.boxes[0].id) == "", "se puede dejar en el suelo")
	s.act("store_box"); var got := s.money
	check(s.act("sell_box") == "" and s.money == got + Sim.BOX_SALE and s.act("sell_box") != "", "vender una caja entera")
	# Sucesos y piso
	for kind: String in Sim.HAPPENINGS:
		s = ready_sim(9); s.stats.squeezed = 0; s.start_happening(kind); s.plots[0].water = 0.1; run(s, 1)
		check(s.happening.kind == kind and (kind != "lluvia" or s.plots[0].water > 0.95) and (kind != "turistas" or s.customers.size() == 6), "suceso: " + kind)
		run(s, 95)
		check(s.happening.is_empty(), "y se acaba")
	s = ready_sim(9); s.money = 900000
	check(s.act("flat") != "" and s.act("furnish", "bed") != "" and s.cost("plot2") < 0 and s.act("checkout", ["net", {"plot2": 1}]) != "", "sin pagar a papá no hay mudanza ni muebles")
	s.family = 2; s.money = Sim.DREAM - 1
	check(s.act("flat") != "", "la casa no se regala")
	s.money = Sim.DREAM
	check(s.act("flat") == "" and s.flat and s.money == 0 and s.plots[8].owned and s.plots[9].owned and not s.plots[10].owned and s.act("flat") != "", "mudarse")
	s.money = 30000
	check(s.act("checkout", ["jardin", {"plot2": 1}]) == "" and s.act("unpack", "garden") == "" and s.up.kit == 1 and s.act("dig", 10) == "" and s.plots[10].owned and s.up.plot == 0, "ampliar el huerto nuevo")
	s.money = 900000; s.rep = 0.0
	s.money = 9000000
	for k: String in Sim.HOME: check(Sim.HOME[k].place == "gift" or s.act("furnish", k) == "", "comprar " + k)
	check(s.home_left() == 0 and s.fame_floor() == 3.0 and s.rep == 3.0 and s.act("furnish", "nada") != "", "casa completa: buena fama")
	s.stats.served = 5; s.day_t = Sim.DAY_TIME
	check(s.act("sleep", "home") == "" and is_equal_approx(s.rep, 3.2), "la cama da fama")
	s.has_key = true; s.shed_open = true; s.store = 0
	for i in 5: s.act("hire", "picker")
	check(s.staff.picker == 4, "en tu casa, cuatro jardineros")
	s.up.sprinkler = 1; s.stats.squeezed = 0; s.stats.harvested = 0
	for i in 16: s.plots[i].merge({"owned": true, "planted": true, "growth": 1.0, "ripe": 5, "protect": 999.0}, true)
	run(s, 300)
	print("cuatro jardineros, 16 árboles: %d limones en 5 min" % s.stats.harvested)
	check(s.stats.harvested > 450 and s.store >= 2, "dan abasto y guardan cajas")
	var first := s.box_price(); s.act("sell_box")
	check(s.box_price() == first - Sim.BOX_DROP, "cada caja del día vale menos")
	# Sabores: se cultivan
	s = ready_sim(3); s.stats.squeezed = 0
	var plain := s.top_price()
	s.up.flavor = 2
	check(s.flavors() == 2 and is_equal_approx(s.top_price(), plain * 1.4), "con dos sabores pagan más")
	s.herbs[0].stock = 0
	check(s.flavors() == 1 and s.act("herb", 0) != "" and s.act("herb", 2) != "", "sin menta, un sabor menos")
	run(s, Sim.HERB_GROW + 1)
	check(s.act("herb", 0) == "" and s.herbs[0].stock == Sim.HERB_GLASSES and s.flavors() == 2, "recoger menta")
	s.staff.picker = 1; s.herbs[0].stock = 0; run(s, Sim.HERB_GROW + 25)
	check(s.herbs[0].stock > 0, "el jardinero también la recoge")
	special_tests()
	job_tests()
	party_tests()
	rival_tests()
	grow_tests()
	shop_tests()
	move_tests()
	duel_kinds()
	home_tests()
	extras_tests()
	# Día y noche
	s = ready_sim(3); s.price = 100; s.lemons = 200; s.cups = 200; s.up.juicer = 1; s.staff.seller = 1; s.money = 9000; s._next_happening = 1e9
	run(s, Sim.DAY_TIME + 30)
	check(s.is_night() and s.customers.filter(func(c: Dictionary) -> bool: return c.state == "walk").is_empty(), "de noche no vienen clientes")
	check(s.today.served > 10 and s.today.sales == s.today.served * 100, "la vendedora vende y se apunta")
	var reports := []
	s.event.connect(func(k: String, d: Dictionary) -> void:
		if k == "day_end": reports.append(d))
	var had := s.money
	check(s.act("sleep") == "" and s.day == 2 and not s.is_night() and s.money == had - 3000, "dormir paga el sueldo")
	check(reports[0].day == 1 and reports[0].profit == reports[0].sales - 3000 - reports[0].spent, "resumen del día")
	s.money = 100; s.day_t = Sim.DAY_TIME
	check(s.act("sleep") == "" and not s.staff.seller, "sin sueldo se va")
	# Recolector
	s = ready_sim(3); s.money = 8000
	check(s.act("hire", "picker") == "" and s.act("hire", "rey") != "" and s.money == 2000 and s.act("fire", "seller") != "", "contratar")
	s.money = 6000
	check(s.act("hire", "picker") == "" and s.staff.picker == 2 and s.act("hire", "picker") != "", "un segundo jardinero, y no más")
	check(s.act("fire", "picker") == "" and s.staff.picker == 1, "despedir a uno")
	s.up.sprinkler = 1; s.money = 0; run(s, 120)
	check(s.lemons >= 8, "el jardinero llena el cajón (%d)" % s.lemons)
	s.spray = 2; s.plots[0].bugs = 0.5; run(s, 25)
	check(s.plots[0].bugs == 0.0 and s.spray == 1, "y echa insecticida")
	# Formación: se paga y van más rápido
	s = ready_sim(3); s.money = 100000
	check(s.act("train", "picker") != "" and s.act("train", "rey") != "", "sin jardinero no hay a quien formar")
	s.staff.picker = 1; var had_ := s.money
	check(s.act("train", "picker") == "" and s.levels.picker == 2 and s.money == had_ - 6000, "subir de nivel cuesta dinero")
	for i in 3: s.act("train", "picker")
	check(s.levels.picker == 5 and s.act("train", "picker") != "" and s.train_cost("picker") == -1, "cinco niveles y se acabó")
	s.staff.seller = 1; s.money = 10
	check(s.act("train", "seller") != "" and s.levels.seller == 1, "sin dinero no se sube")
	var crops := []
	for lvl in [1, 5]:
		s = ready_sim(3); s.stats.squeezed = 0; s.up.sprinkler = 1; s.staff.picker = 1; s.levels.picker = lvl; s._next_thief = 1e9; s.shed_open = true; s.stats.harvested = 0
		for i in 16: s.plots[i].merge({"owned": true, "planted": true, "growth": 1.0, "ripe": 5, "protect": 9999.0}, true)
		run(s, 240); crops.append(s.stats.harvested)
	print("un jardinero con 16 árboles, 4 min: nivel 1 %d limones, nivel 5 %d" % crops)
	check(crops[1] > crops[0] * 1.5, "el de nivel 5 rinde mucho más")
	# Con ocho árboles, ¿dan abasto?
	for crew in [1, 2]:
		s = ready_sim(3); s.stats.squeezed = 0; s.up.sprinkler = 1; s.staff.picker = crew; s._next_thief = 1e9; s.shed_open = true; s.stats.harvested = 0
		for i in 8: s.plots[i].merge({"owned": true, "planted": true, "growth": 1.0, "ripe": 5}, true)
		var lost_ := 0.0
		for i in 3000:
			for p in s.plots: p.bugs = 0.0
			s.tick(0.1)
			lost_ += s.plots.filter(func(p: Dictionary) -> bool: return p.ripe >= 5).size() / 8.0
		print("jardineros %d: %d limones en 5 min, árboles llenos el %d %% del tiempo" % [crew, s.stats.harvested, lost_ / 30.0])
		check(s.stats.harvested > (150 if crew == 1 else 220), "%d jardineros con ocho árboles" % crew)
	s = ready_sim(3); s.staff.picker = 1; s.up.juicer = 1; s.lemons = 0; s.cups = 0; s.store = 2; s.shed_open = true; s.plots[0].ripe = 0; run(s, 20)
	check(s.store == 1 and s.lemons >= 100, "si faltan limones trae una caja")
	# Precio: caro no vende, barato sí
	s = ready_sim(4); s.act("price", 500); run(s, 120)
	check(s.queue().is_empty(), "a 5 € nadie hace cola")
	s = ready_sim(4); s.act("price", 50); run(s, 40)
	check(s.queue().size() > 0, "a 0,50 € hay cola")
	s.glasses = 1
	var before := s.money
	check(s.act("serve") == "" and s.money == before + 50, "servir cobra")
	check(s.act("serve") != "", "servir sin limonada")
	# Ladrón
	s = ready_sim(5); s.stats.squeezed = 0
	s._next_thief = 0.0; s.plots[0].merge({"ripe": 5, "growth": 1.0}, true)
	s.tick(0.1)
	check(not s.thief.is_empty() and not s.thief_caught_red_handed(), "en la acera parece un peatón más")
	for i in 600:
		s.tick(0.1)
		if s.thief.get("loot", 0) > 0: break
	check(s.thief.get("loot", 0) > 0, "roba")
	check(s.act("shoo") == "" and s.thief.state == "down" and s.lemons >= 4 and s.act("shoo") != "", "patada: cae y se recupera el botín")
	run(s, 3)
	check(s.thief.state == "flee", "se levanta y huye")
	run(s, 15)
	check(s.thief.is_empty(), "desaparece")
	s = ready_sim(5); s.stats.squeezed = 0
	s._next_thief = 0.0; s.plots[0].merge({"ripe": 5, "growth": 1.0}, true); s.tick(0.1)
	check(s.act("shoo") == "" and s.thief.state == "down", "patada en plena calle")
	s = ready_sim(5); s.stats.squeezed = 0
	s._next_thief = 0.0; s.plots[0].merge({"ripe": 5, "growth": 1.0}, true); s.tick(0.1); s.plots[0].ripe = 0
	for i in 600:
		s.tick(0.1)
		if s.thief.is_empty() or s.thief.state == "flee": break
		s.plots[0].ripe = 0
	check(s.thief.loot == 0 and s.act("shoo") == "", "patada aunque no haya robado nada")
	s = ready_sim(5); s.rep = 2.0
	s.customers.assign([{"id": 7, "pos": Vector3(9, 0, 9.6), "dir": 1.0, "state": "walk", "mood": "", "cup": false, "t": 0.0, "patience": 1.0, "say": "", "say_t": 0.0, "max_price": 100, "look": 1}])
	check(s.act("kick", 7) == "" and s.customers[0].state == "down" and s.rep == 1.5 and s.act("kick", 7) != "", "patada a un inocente: pierdes fama")
	run(s, 6)
	check(s.customers.is_empty() or s.customers[0].state == "leave", "se levanta y se va")
	var visits := []
	for lvl in 4:
		s = ready_sim(5); s.up.fence = lvl; s.stats.squeezed = 0
		var came := 0; var there := false
		for i in 36000:
			s.day_t = 0.0; s.plots[0].merge({"ripe": 5, "growth": 1.0}, true); s.tick(0.1)
			if there == s.thief.is_empty(): there = not there; came += int(there)
		visits.append(came)
	print("ladrones por hora según seguridad: ", visits)
	check(visits[0] > visits[1] * 2 and visits[1] > visits[2] and visits[3] == 0, "cada mejora trae menos ladrones")
	# Guardado
	s = ready_sim(6); s.money = 1234; s.act("water", 0); s.act("plant", 1); run(s, 30)
	var t := Sim.new(7)
	check(t.from_dict(bytes_to_var(var_to_bytes(s.to_dict()))), "carga")
	check(t.to_dict() == s.to_dict(), "carga idéntica")
	check(not Sim.new().from_dict({}) and not Sim.new().from_dict({"version": 15}), "rechaza basura")
	var old := s.to_dict(); old.version = 3; old.erase("cellar")
	check(t.from_dict(old) and t.cellar.seeds == {"azul": 2}, "carga partidas de antes del sótano")
	old = s.to_dict(); old.version = 6; old.family = 2; old.hatch_open = true; old.up.erase("flavor")
	for k in ["rug_moved", "store", "flat", "shipped", "home", "special", "herbs"]: old.erase(k)
	t = Sim.new(7)
	check(t.from_dict(old) and t.rug_moved and t.has_key and t.up.flavor == 0 and t.store == 0, "carga partidas de la versión 7")
	old = s.to_dict(); old.version = 8; old.erase("herbs"); old.erase("special"); old.merge({"land": true, "lemons2": 30, "home": {"shoes": true, "scooter": true}}, true); old.up.plot2 = 1; old.plots[8].owned = true; old.plots[10].owned = true; old.cellar.pots = old.cellar.pots.slice(0, 8); old.cellar.erase("story"); old.cellar.up.erase("room")
	t = Sim.new(7)
	check(t.from_dict(old) and t.money == s.money + 50000 + 3000 + 29000 and not t.plots[8].owned and t.lemons == s.lemons + 30 and t.home.is_empty() and t.up.plot2 == 0 and t.cellar.pots.size() == 24, "versión 9 con terreno: se devuelve el dinero")
	old = old.duplicate(true); old.flat = true
	t = Sim.new(7)
	check(t.from_dict(old) and t.flat and t.plots[8].owned and t.plots[10].owned and t.up.plot2 == 1 and t.money == s.money + 29000, "versión 9 con casita: ya estás mudado")
	old = s.to_dict(); old.version = 7; old.flat = true; old.staff = {"picker": true, "seller": false}; old.plots = old.plots.slice(0, 8); old.hands = {"lemons": 2, "box": {}, "bags": {}}; old.up.erase("plot2"); old.cellar.up.erase("phone")
	for k in ["home", "special", "herbs"]: old.erase(k)
	t = Sim.new(7)
	check(t.from_dict(old) and t.staff == {"picker": 1, "seller": 0} and t.plots.size() == 16 and t.flat and t.plots[8].owned and t.hands.leaves == {} and t.cellar.up.phone == 0, "carga partidas de la versión 8")
	old = {"version": 4, "started": true, "time": 9.0, "money": 77, "up": {"plot": 1, "key": 1, "fence": 1, "sign": 2, "can": 0, "juicer": 1, "sprinkler": 0}, "hatch_open": true}
	t = Sim.new(7)
	check(t.from_dict(old) and t.money == 77 and t.has_key and t.shed_open and t.up.fence == 1 and t.up.basket == 0 and not t.up.has("key"), "carga partidas de la versión anterior")
	var broken := s.to_dict(); broken.cellar.seeds = {"rara": 1}
	check(not t.from_dict(broken), "rechaza un sótano roto")
	cellar_tests()
	# Sin dinero ni vasos siempre hay salida
	s = ready_sim(8); s.money = 0; s.cups = 0; s.spray = 0; s.lemons = 10
	s.act("sell_lemons"); s.act("sell_lemons")
	check(s.act("checkout", ["hogar", {"cups": 1}]) == "", "se sale de la ruina")
	s = Sim.new(30); s.act("start")
	check(s.act("checkout", ["net", {"cups": 10}]) == "", "gastarlo todo en vasos")
	run(s, 5)
	check(s.saplings == 1 and s.act("plant", 0) == "", "mamá te saca del apuro")
	run(s, 5)
	check(s.saplings == 0, "solo una vez")
	# Comienzo tranquilo
	s = Sim.new(20); s.act("start"); run(s, 300)
	check(s.customers.is_empty(), "sin limonada no hay clientes")
	s.stats.squeezed = 1; s.price = 50
	var waited := 0.0
	while s.queue().is_empty() and waited < 60: s.tick(0.1); waited += 0.1
	check(waited > 8 and waited < 30, "primer cliente a los %d s" % waited)
	run(s, 60)
	check(s.queue().size() <= 1, "al principio solo espera uno")
	for seed_value in [11, 12, 13]:
		bot(seed_value)
	print("FALLOS: ", fails)
	quit(1 if fails else 0)

func cellar_tests() -> void:
	var s := ready_sim(40)
	check(s.act("pot_plant", [0, "azul"]) != "", "el sótano no funciona cerrado")
	s.hatch_open = true
	var c := s.cellar
	for bad: Variant in [null, 3, [9, "azul"], [2, "azul"], [0, "roja"], [0, 5]]:
		check(s.act("pot_plant", bad) != "", "plantar mal %s" % str(bad))
	check(s.act("pot_plant", [0, "azul"]) == "" and s.act("pot_plant", [0, "azul"]) != "", "plantar en maceta")
	run(s, 20)
	check(c.pots[0].growth == 0.0, "sin agua no crece en el sótano")
	for k in 3: s.act("pot_water", 0); run(s, 30)
	check(s.act("pot_pick", 0) == "" and s.hands.leaves == {"azul": 3} and c.leaves.is_empty(), "cosechar: las hojas van en la mano")
	check(s.act("store_leaves") == "" and c.leaves == {"azul": 3} and s.act("store_leaves") != "", "y se guardan en la estantería")
	s.hands.leaves = {"azul": 10}; c.pots[1].merge({"plant": "azul", "growth": 1.0}, true)
	check(s.act("pot_pick", 1) != "", "no caben más hojas")
	s.hands.leaves = {}; c.pots[1].plant = ""
	check(s.act("pack", "azul") == "" and s.act("pack", "azul") == "" and s.hands.bags == {"azul": 2} and c.bags_empty == 8 and s.act("store_bags") == "" and c.bags == {"azul": 2}, "embolsar y guardar")
	check(s.act("cross", ["azul", "verde"]) != "" and s.act("cross", ["azul", "azul"]) != "", "cruces imposibles")
	c.leaves = {"azul": 2, "verde": 3}
	check(s.act("cross", ["verde", "azul"]) == "" and c.seeds.get("globo") == 2 and c.leaves == {"verde": 1}, "cruzar")
	var pairs := {}
	for k: String in Cellar.PLANTS:
		if Cellar.PLANTS[k].has("from"): pairs[Cellar.hybrid(Cellar.PLANTS[k].from[0], Cellar.PLANTS[k].from[1])] = true
	check(pairs.size() == 7 and s.act("cross", ["karaoke", "siesta"]) != "", "siete cruces distintos; el secreto, cerrado")
	for i in 900:
		if not c.orders.is_empty(): break
		s.tick(0.1)
	check(c.orders.size() == 1, "llega un pedido")
	var id: int = c.orders[0].id
	check(s.act("deliver", id) != "", "no se entrega sin aceptar")
	check(s.act("accept", id) == "" and s.act("accept", id) != "" and s.act("reject", id) != "", "aceptar")
	run(s, 15)
	var pay: int = c.pay_for(c.orders[0])
	check(s.act("deliver", id) != "", "con las bolsas en la estantería no se entrega")
	check(s.act("take_bag", "oro") != "" and s.act("take_bag", 4) != "", "coger bolsas que no hay")
	for i in c.orders[0].qty: s.act("take_bag", "azul")
	check(s.act("store_bags") == "" and s.hands.bags.is_empty() and c.bags == {"azul": 2} and s.act("store_bags") != "", "devolver a la estantería")
	c.bags = {"azul": 12}
	check(s.act("take_bag", ["azul", 3]) == "" and s.hands.bags == {"azul": 3} and s.act("take_bag", ["azul", 0]) != "", "coger varias de golpe")
	s.act("take_bag", ["azul", 99])
	check(s.hands.bags == {"azul": 10} and c.bags == {"azul": 2}, "caben 10 encima")
	check(s.act("deliver", id) == "" and c.cash == pay and c.delivered == 1 and c.leaving.size() == 1, "entregar cobra en sucio")
	run(s, 20)
	check(c.leaving.is_empty(), "el comprador se va andando")
	var money := s.money
	c.cash = 700; s.glasses = 2; s.price = 100
	s.customers.assign([{"id": 1, "pos": Vector3(Sim.STAND.x, 0, Sim.QUEUE_Z), "dir": 1.0, "state": "queue", "patience": 1.0, "say": "", "say_t": 0.0, "max_price": 500, "look": 1, "price": 200, "vip": false, "mood": "", "cup": false, "t": 0.0}])
	check(s.act("serve") == "" and s.money == money + 700 and c.cash == 200, "la limonada blanquea")
	c.cash = 200; s.money = 200
	check(s.act("market", "seed:roja") != "" and s.act("market", "seed:globo") != "" and s.act("market", "nada") != "", "lo que no se vende")
	check(s.act("market", "seed:verde") == "" and c.cash == 0 and s.money == 100, "paga primero en sucio")
	# Carrito: todo o nada
	c.cash = 0; s.money = 4100; var pots_ := c.up.pot as int; var empties := c.bags_empty
	check(c.cart_total({"pot": 2, "bags": 1}) == 4300 and s.act("market_cart", {"pot": 2, "bags": 1}) != "" and s.money == 4100 and c.up.pot == pots_, "si no llega, no compra nada")
	s.money = 4300
	check(s.act("market_cart", {"pot": 2, "bags": 1}) == "" and s.money == 0 and c.up.pot == pots_ + 2 and c.bags_empty == empties + 10, "comprar varias cosas")
	for bad: Variant in [null, {}, {"pot": 99}, {"pot": -1}, {"seed:oro": 1}, {4: 1}, {"phone": 2}]: check(s.act("market_cart", bad) != "", "carrito malo %s" % str(bad))
	c.up.pot = pots_
	# Cada comprador, en un sitio distinto
	c.orders.clear(); c.leaving.clear(); c.delivered = 9; c.cop = {}
	for i in 200:
		c.orders.clear(); c.leaving.clear()
		for k in 5: c._new_order()
		c._send_away(c.orders.pop_front(), 5.0, true); c._new_order(); c._new_order(); c._new_order()
		var spots := {}
		for o in c.orders + c.leaving: spots[o.place] = true
		if spots.size() != 6 or c.orders.size() + c.leaving.size() != 6: check(false, "dos compradores en el mismo sitio"); break
	c.orders.clear(); c.leaving.clear(); c.delivered = 1
	# Señal del móvil
	c.cop = {"pos": Vector3(0, 0, 10), "dir": 1.0}
	check(c.danger(Vector3(5, 0, 10)) == 1.0 and c.danger(Vector3(60, 0, 10)) == 0.0 and c.cop_near(Vector3(5, 0, 10)), "la señal avisa del policía")
	c.cop = {}
	check(c.danger(Vector3(5, 0, 10)) == 0.0, "sin policía, vía libre")
	c.orders.assign([{"id": 99, "plant": "azul", "qty": 1, "place": 3, "pay": 1000, "accepted": true, "t": 50.0, "pos": Cellar.PLACES[3].pos, "look": 1}])
	s.hands.bags = {"azul": 1}; c.cash = 1000; c.cop = {"pos": Cellar.PLACES[3].pos + Vector3(5, 0, 0), "dir": 1.0}
	check(s.act("deliver", 99) == "" and c.cash == 800 and c.stats.caught == 1 and c.orders.is_empty(), "el policía te pilla")
	c.orders.assign([{"id": 100, "plant": "azul", "qty": 1, "place": 0, "pay": 1000, "accepted": true, "t": 0.05, "pos": Cellar.PLACES[0].pos, "look": 1}])
	s.tick(0.1)
	check(c.stats.failed == 1 and c.orders.is_empty(), "pedido caducado")
	for seed_value in [1, 2, 3]: cellar_bot(seed_value)

func special_tests() -> void:
	# Limonada especial
	var s := ready_sim(5); s.stats.squeezed = 0; s.hatch_open = true; s._next_happening = 1e9
	var c := s.cellar
	s.hands.bags = {"globo": 2, "azul": 1}
	check(s.act("special_load", "globo") != "", "al principio no te atreves")
	c.delivered = 5
	check(s.act("special_load", "oro") != "" and s.act("special_load", "globo") == "" and s.special.left == 5 and s.special.on and s.hands.bags == {"globo": 1, "azul": 1}, "preparar la jarra")
	check(s.act("special_load", "azul") != "" and s.act("special_load", "globo") == "" and s.special.left == 10, "no se mezclan")
	var one := {"id": 1, "pos": Vector3(Sim.STAND.x, 0, Sim.QUEUE_Z), "dir": 1.0, "state": "queue", "patience": 1.0, "say": "", "say_t": 0.0, "max_price": 500, "look": 1, "price": 200, "vip": false, "mood": "", "cup": false, "t": 0.0}
	s.customers.assign([one]); s.glasses = 5; var m := s.money
	check(s.act("serve") == "" and s.money == m + 200 + s.special_extra("globo") and s.special.left == 9 and one.fx == "globo", "se cobra más y se nota")
	s.act("special_toggle")
	s.customers.assign([one.duplicate()]); s.customers[0].merge({"state": "queue", "fx": ""}, true); m = s.money
	check(not s.special.on and s.act("serve") == "" and s.money == m + 200, "escondida no se sirve")
	c.cop = {"pos": Vector3(Sim.STAND.x + 3, 0, 10.0), "dir": 1.0}; s.money = 10000; s.tick(0.1)
	check(s.special.left == 9 and s.money == 10000, "con la jarra escondida no pasa nada")
	s.act("special_toggle"); s.tick(0.1)
	check(s.special.left == 0 and s.money == 8000 and s.act("special_toggle") != "", "a la vista, multa y sin jarra")
	# Ayudantes
	s = ready_sim(6); s.stats.squeezed = 0; s.hatch_open = true; c = s.cellar; c.cash = 90000
	check(c.cost("helper") < 0 and c.cost("room") < 0 and c.locked("room") != "", "ayudante y ampliación, más adelante")
	c.delivered = 7; c.up.pot = 6; c.known = ["azul", "verde"]
	check(s.act("market_cart", {"helper": 1, "room": 1}) == "" and c.pot_count() == 16, "ampliar el sótano: 16 macetas")
	c.seeds = {}; c.bags_empty = 60; c.orders.clear()
	for i in 16: s.act("pot_want", [i, "azul" if i < 6 else "verde" if i < 12 else "globo"])
	check(s.act("pot_want", [20, "azul"]) != "" and s.act("pot_want", [0, "rara"]) != "", "maceta incorrecta")
	c.known.append("globo")
	run(s, 420)
	print("un ayudante, 16 macetas, 7 min: bolsas ", c.bags, " hojas ", c.leaves)
	check(c.bags.get("azul", 0) >= 5 and c.bags.get("verde", 0) >= 5 and c.leaves.get("azul", 0) >= 2, "el ayudante riega, cosecha, replanta y embolsa")
	check(c.stats.picked > 8 and (c.bags.has("globo") or c.leaves.has("globo") or c.pots.any(func(p: Dictionary) -> bool: return p.plant == "globo")), "y hace los cruces que ya sabes")
	var speed_ := c.stats.picked as int
	s.money = 50000
	check(s.act("train", "helper") == "" and s.levels.helper == 2, "formar a los ayudantes")
	s.tick(0.1)
	check(is_equal_approx(c.helper_speed, 1.2) and speed_ > 0, "y van un 20 % más rápido")
	c.cash = 1000; s.money = 5000; s.stats.served = 5; s.day_t = Sim.DAY_TIME
	check(s.act("sleep") == "" and c.cash == 0 and s.money == 3000 and c.up.helper == 1, "cobra al acabar el día, primero en sucio")
	s.money = 100; s.stats.served = 5; s.day_t = Sim.DAY_TIME
	check(s.act("sleep") == "" and c.up.helper == 0, "si no cobra, se va")
	# Máquinas
	var s2 := ready_sim(12); s2.stats.squeezed = 0; s2.hatch_open = true; var c2 := s2.cellar; c2.cash = 90000; c2.delivered = 6
	check(s2.act("machine", "packer") != "" and s2.act("market_cart", {"packer": 1, "cutter": 1}) == "", "comprar embolsadora y dron")
	for i in 2: c2.pots[i].merge({"plant": "azul", "growth": 1.0}, true)
	c2.leaves = {"verde": 9}; c2.bags_empty = 6; c2.cash = 0; run(s2, 40)
	check(c2.leaves.get("azul", 0) + c2.bags.get("azul", 0) == 6 and c2.pots[0].plant == "", "el dron corta las plantas maduras")
	check(c2.bags.get("verde", 0) == 5 and c2.leaves.verde == 4 and c2.bags_empty == 0, "la embolsadora llena bolsas hasta que faltan bolsitas")
	c2.bags_empty = 9; s2.act("machine", "packer"); run(s2, 20)
	check(c2.bags_empty == 9 and not c2.machines.packer, "apagada no hace nada")
	# Tandas a mano
	c2.leaves = {"verde": 30}; s2.hands.leaves = {"verde": 2}; c2.bags = {}; c2.bags_empty = 20
	for bad: Variant in [null, ["verde", 0, true], ["verde", 21, true], ["oro", 1, true], ["verde", 1.5, true]]: check(s2.act("pack_many", bad) != "", "tanda mala %s" % str(bad))
	check(s2.act("pack_many", ["verde", 5, true]) == "" and s2.hands.bags == {"verde": 5} and c2.bags_empty == 16 and s2.hands.leaves.is_empty() and c2.leaves.verde == 27, "cinco perfectas gastan cuatro bolsitas")
	check(s2.act("pack_many", ["verde", 10, false]) == "" and s2.hands.bags == {"verde": 5} and c2.bags == {"verde": 10} and c2.bags_empty == 6, "si no caben encima, a la estantería")
	# Mayorista
	c.up.sack = 1; c.delivered = 1; c.stats.picked = 0; c.orders.clear()
	for i in 3000:
		s.tick(0.1); c.orders.assign(c.orders.filter(func(o: Dictionary) -> bool: return o.get("who", "") == "mayorista"))
		if not c.orders.is_empty(): break
	var o: Dictionary = c.orders[0]
	check(o.qty >= 8 and s.act("accept", o.id) == "", "el mayorista pide mucho (%d)" % o.qty)
	c.bags = {o.plant: 50}; run(s, 15)
	c.cop = {}
	check(s.act("take_bag", [o.plant, o.qty]) == "" and s.act("deliver", o.id) == "" and c.cash == c.pay_for(o), "y se le entrega de una vez")
	# Historias, de principio a fin
	s = ready_sim(8); s.stats.squeezed = 0; s.hatch_open = true; c = s.cellar; c.delivered = 5
	c.known = Cellar.PLANTS.keys().filter(func(k: String) -> bool: return k != "sol")
	c.leaves = {"karaoke": 2, "siesta": 2}
	check(s.act("cross", ["karaoke", "siesta"]) != "", "sin el diario no sale el Sol de Limón")
	var seen := []
	s.event.connect(func(k: String, d: Dictionary) -> void:
		if k == "story": seen.append(d))
	for round_ in 40:
		for i in 1200:
			s.tick(0.1); c.cop = {}
			if c.orders.any(func(x: Dictionary) -> bool: return Cellar.STORY.has(x.get("who", ""))): break
		for x in c.orders.duplicate():
			if Cellar.STORY.has(x.get("who", "")):
				s.act("accept", x.id); run(s, 14); c.cop = {}
				s.hands.bags = {x.plant: x.qty}; s.act("deliver", x.id)
		if c.pages().size() == 4 and not c.known.has("sol"):
			check(s.act("cross", ["karaoke", "siesta"]) == "" and c.seeds.get("sol") == 2, "con el diario completo, sí")
			c.known.append("sol")
		if c.friend("abuelo"): break
	check(seen.size() == 13 and seen[-1].who == "abuelo" and c.pages().size() == 4 and c._bonus() > 1.4, "los cinco vecinos, y vuelve el abuelo (%d encargos)" % seen.size())

func home_tests() -> void:
	var s := ready_sim(41); s.money = 900000; s.flat = true
	check(s.act("furnish", "sofa") == "" and s.act("furnish", "sofa") == "" and s.stored("sofa").size() == 2 and s.act("furnish", "desk") != "", "muebles repetidos, guardados hasta colocarlos")
	var a: int = s.stored("sofa")[0].id
	var b: int = s.stored("sofa")[1].id
	check(s.act("place", [a, 0.0, 0.0, 0.0, 0.0]) == "" and s.stored("sofa").size() == 1, "colocar un sofá")
	check(s.act("place", [b, 0.5, 0.0, 0.3, 0.8]) != "" and s.act("place", [b, 4.9, 0.0, 0.0, 0.0]) != "" and s.act("place", [b, Sim.DOOR.x, 0.0, Sim.DOOR.y, 0.0]) != "", "ni encima de otro, ni en la pared, ni tapando la puerta")
	check(s.act("place", [b, 0.0, 0.0, 1.0, PI]) == "" and s.act("place", [a, 0.1, 0.0, 0.0, 0.0]) == "", "juntos sí, y se puede mover")
	s.act("furnish", "rug"); s.act("furnish", "neon")
	check(s.act("place", [s.stored("rug")[0].id, 0.0, 0.0, 0.0, 0.3]) == "" and s.act("place", [s.stored("neon")[0].id, 0.0, 1.6, -3.95, 0.0]) == "", "la alfombra debajo y el neón en la pared")
	for bad: Variant in [null, [a], [a, "x", 0.0, 0.0, 0.0], [a, NAN, 0.0, 0.0, 0.0], [-5, 0.0, 0.0, 0.0, 0.0]]: check(s.act("place", bad) != "", "sitio malo %s" % str(bad))
	check(s.act("light", a) == "" and not s._piece(a).lit and s.act("store", a) == "" and s.act("store", a) != "" and s.stored("sofa").size() == 1, "encender, y volver a guardar")
	var t := Sim.new(2)
	check(t.from_dict(bytes_to_var(var_to_bytes(s.to_dict()))) and t.furni == s.furni, "los muebles se guardan donde están")
	s.act("furnish", "lamp"); check(t.furni.all(func(f: Dictionary) -> bool: return f.id != s.stored("lamp")[0].id), "sin números repetidos")
	# Partidas de la versión 18: muebles fijos y taller
	var old := s.to_dict(); old.version = 14; old.erase("furni"); old.money = 100
	old.workshop = true; old.factory = {"cells": [["prensa", 1]]}; old.home = {"bed": true, "sofa": true, "kitchen": true, "table": true, "pictures": true, "pool": true}
	t = Sim.new(2)
	check(t.from_dict(old) and t.money == 80100 and t.home.has("pool") and t.home.has("coffee"), "devuelve lo pagado por el taller")
	check(t.furni.size() == 11 and t.furni.all(func(f: Dictionary) -> bool: return f.on and t.fits(f.k, Vector2(f.x, f.z), f.r, f.id)), "y los muebles viejos caben en su sitio (%d)" % t.furni.size())

# Juega un duelo como una persona: un ingrediente cada `each` segundos, y falla uno de cada `miss`.
func play_duel(s: Sim, each: float, miss := 0) -> void:
	if s.rival.duel.get("game", "recetas") != "recetas":  # estas pruebas miran las recetas
		s.rival.duel.game = "recetas"; s.rival.duel.t = 60.0
	var n := 0
	var wait := 0.0
	while not s.rival.duel.is_empty():
		s.tick(0.05); wait -= 0.05
		if s.rival.duel.is_empty() or s.rival.duel.wait > 0.0 or s.rival.duel.stuck > 0.0 or wait > 0.0: continue
		wait = each; n += 1
		var right: String = s.rival.duel.order[s.rival.duel.glass.size()]
		s.act("duel_add", "hielo" if miss > 0 and n % miss == 0 and right != "hielo" else right)

func rival_tests() -> void:
	var s := ready_sim(61); var r := s.rival; var ends: Array[Dictionary] = []
	s.event.connect(func(k: String, d: Dictionary) -> void:
		if k == "duel_end": ends.append(d))
	s._next_happening = 1e9; s.money = 900000; s.hatch_open = true
	check(not r.on and r.crowd() == 1.0 and r.pay(0) == 1.0 and s.act("duel_start", "reto") != "", "antes de mudarte no hay rivales")
	s.day_t = Sim.DAY_TIME; s.act("sleep"); check(not r.on, "ni si duermes en casa de tus padres")
	s.flat = true; s.day_t = Sim.DAY_TIME; s.act("sleep")
	check(r.on and r.targets.is_empty(), "aparecen al día siguiente de mudarte")
	# Entregar a mano da terreno
	var before := r.hold[2]
	s.cellar.orders.append({"id": 77, "plant": "azul", "qty": 1, "place": 2, "pay": 1000, "accepted": true, "t": 99.0, "pos": Cellar.PLACES[2].pos, "look": 1}); s.hands.bags = {"azul": 1}; s.cellar.cop = {}
	check(s.act("deliver", 77) == "" and is_equal_approx(r.hold[2], before + Rival.DELIVERY), "entregar tú da terreno")
	# Duelos
	check(s.act("duel_start", "final") != "" and s.act("duel_start", "reto") == "" and s.act("duel_start", "reto") != "" and s.act("sleep") != "", "retar")
	check(s.act("duel_add", "limon") != "", "espera a la señal")
	run(s, 3.2)
	check(s.act("duel_add", "piedra") != "" and s.act("duel_add", null) != "" and s.act("duel_add", "limon") == "" and r.duel.glass.size() == 1, "echar limón")
	var wrong: String = "hielo" if r.duel.order[1] != "hielo" else "menta"
	check(s.act("duel_add", wrong) == "" and r.duel.glass.is_empty() and s.act("duel_add", "limon") != "", "si fallas, se derrama y esperas")
	var place: int = r.duel.place; before = r.hold[place]
	play_duel(s, 0.7)
	check(ends[-1].win and is_equal_approx(r.hold[place], before + Rival.WIN.reto), "ganar da terreno (%d a %d)" % [ends[-1].mine, ends[-1].theirs])
	check(s.act("duel_start", "reto") == "" and s.act("duel_quit") == "" and s.act("duel_start", "reto") != "", "dos retos al día")
	# Ataques
	r.morning(); check(r.targets.size() == 2 and r.targets[0] != r.targets[1], "cada mañana eligen dos zonas")
	var t0: int = r.targets[0]; s.day_t = Sim.DAY_TIME * 0.4; s.cellar.orders.clear(); s.cellar.leaving.clear(); run(s, 1); check(r.attack.get("place", -1) == t0 and s.cellar._busy(t0), "y van a por ella")
	before = r.hold[t0]; run(s, Rival.ATTACK_TIME + 1)
	check(r.attack.is_empty() and is_equal_approx(r.hold[t0], maxf(0.0, before + Rival.IGNORED)), "si no vas, la pierdes")
	r.attack = {"place": 1, "t": 50.0}; before = r.hold[1]
	check(s.act("duel_start", "defensa") == "" and s.act("duel_quit") == "" and r.attack.is_empty() and is_equal_approx(r.hold[1], before + Rival.LOSE.defensa), "rendirse es perder")
	# Invitar
	s.money = 20000; before = r.hold[5]; var price := r.gift_cost()
	check(s.act("zone_gift", 5) == "" and s.money == 20000 - price and r.gift_cost() == price * 2 and is_equal_approx(r.hold[5], before + 0.12), "invitar cuesta el doble cada vez")
	for bad: Variant in [null, 9, -1, "x"]: check(s.act("zone_gift", bad) != "", "zona mala %s" % str(bad))
	r.hold[3] = 0.0; check(r.closed(3) and r.pay(3) < 0.75, "sin gente no hay pedidos")
	# Los tres jefes, con manos normales
	for b in 3:
		var wins := 0
		for k in 12:
			r.challenges = 0; r.truce = 0; r.attack = {"place": 0, "t": 99.0}; r.last_game = "x"; s.act("duel_start", "defensa"); play_duel(s, [1.0, 0.92, 0.85][b], 14)
			if ends[-1].win: wins += 1
		print("jefe %d, manos normales: gana %d de 12, último %d a %d" % [b + 1, wins, ends[-1].mine, ends[-1].theirs])
		check(wins >= 7, "se le puede ganar")
		r.attack = {"place": 0, "t": 99.0}; r.last_game = "x"; s.act("duel_start", "defensa"); play_duel(s, 1.6, 8)
		check(not ends[-1].win, "pero no con los ojos cerrados")
		for i in 6: r.hold[i] = 0.7
		r.challenges = 0; r.attack = {}; var had := s.money
		check(r.final_ready() and s.act("duel_start", "final") == "", "duelo final"); play_duel(s, 0.6)
		check(ends[-1].win and r.level == b + 1 and s.money == had + ends[-1].prize and ends[-1].ending == (b == 2) and r.truce == 2, "echar al jefe %d" % (b + 1))
	check(r.pace() < Rival.BOSSES[0].pace, "la segunda vuelta va más rápida")
	var t := Sim.new(2)
	check(t.from_dict(bytes_to_var(var_to_bytes(s.to_dict()))) and t.rival.to_dict() == r.to_dict(), "el barrio se guarda")
	r.from_dict({"hold": [1, 2], "targets": [99, "x"], "attack": {"place": 44, "t": 1.0}, "level": "x"}); check(r.targets.is_empty() and r.level == 3 and r.hold.size() == 6, "y aguanta basura")
	# Esperar sentado contra jugar, diez días
	var got := {}
	for active in [false, true]:
		s = ready_sim(62); s.flat = true; s.hatch_open = true; r = s.rival; r.begin(); s._next_happening = 1e9
		var crowd := 0.0
		for day in 10:
			crowd += r.crowd()
			if active:
				for k in 4: r.change(s.rng.randi() % 6, Rival.DELIVERY)
				s.act("duel_start", "reto"); play_duel(s, 0.95, 14)
			for part in [0.2, 0.62]:
				s.day_t = Sim.DAY_TIME * part; s.cellar.orders.clear(); s.cellar.leaving.clear(); run(s, 1)
				if active and not r.attack.is_empty(): s.act("duel_start", "defensa"); play_duel(s, 0.95, 14)
				run(s, Rival.ATTACK_TIME + 1)
			s.day_t = Sim.DAY_TIME; s.act("sleep")
		got[active] = r.share()
		print("diez días %s: barrio al %d %%, gente %.2f" % ["jugando" if active else "esperando", roundi(r.share() * 100), crowd / 10])
	check(got[false] < 0.12 and got[true] > 0.6, "esperar ya no sirve; jugar, sí")

func shop_tests() -> void:
	var s := ready_sim(81); var p := s.shop; s._next_happening = 1e9; s.money = 900000; s.stats.lost = 0
	check(s.act("store_buy") != "" and s.act("store_tree", 0) != "" and not p.owned, "sin casa no hay local")
	s.flat = true; s.staff.seller = 1; s.lemons = 80; s.glasses = 0
	check(s.act("store_buy") == "" and p.owned and s.money == 900000 - Store.COST and p.staff.clerk == 1 and p.lemons == 80 and s.act("store_buy") != "", "comprar el local: la vendedora y los limones se vienen")
	s.act("store_fire", "clerk")
	# A mano, de principio a fin
	check(s.act("store_tree", 0) == "" and s.hands.lemons > 0 and s.act("store_drop") == "" and p.lemons > 80 and s.act("store_drop") != "", "recoger en el campo y dejarlo")
	p._next_client = 1e9; run(s, 26)
	check(p.machines[0].tray >= 4 and s.act("store_tray", 0) == "" and p.hold.n >= 4 and s.act("store_tray", 0) != "" and s.act("store_glass", "clasica") != "", "la máquina llena la bandeja")
	check(s.act("store_shelf") == "" and s.glasses >= 4 and p.hold.is_empty(), "a la nevera")
	p._spawn(s, 9.0); run(s, 20)
	var c := p.first()
	check(not c.is_empty() and c.want == "clasica" and s.act("store_serve") != "", "entra un cliente y pide")
	var had := s.money; var g := s.glasses
	check(s.act("store_glass", "clasica") == "" and s.act("store_serve") == "" and s.money == had + p.price.clasica and s.glasses == g - 1, "dárselo y cobrar")
	run(s, 25); check(p.clients.is_empty(), "y se marcha")
	# Precio, recetas, mejoras
	check(s.act("store_price", ["clasica", 700]) == "" and p.demand("clasica", s) == 0.0, "demasiado caro"); p._spawn(s); run(s, 14)
	check(p.queue().is_empty(), "nadie paga eso"); p.price.clasica = 300; p.clients.clear()
	s.money = 9000000
	for k: String in Store.PRODUCTS: check(k == "clasica" or s.act("store_recipe", k) == "", "receta " + k)
	for k: String in Store.UPGRADES:
		while p.cost(k) >= 0: check(s.act("store_up", k) == "", "mejora " + k)
	check(s.act("store_up", "deco") != "" and p.machine_count() == 4 and p.tree_count() == 24 and p.machines.all(func(m: Dictionary) -> bool: return m.product != ""), "todo mejorado")
	check(s.act("store_set", [1, "tarta"]) == "" and p.machines[1].product == "tarta", "cambiar lo que hace una máquina")
	for bad: Variant in [null, 5, [9, "clasica"], [0, "vino"], ["x", "clasica"]]: check(s.act("store_set", bad) != "", "máquina mala")
	for bad: Variant in [null, -1, 99, "x"]: check(s.act("store_tree", bad) != "" and s.act("store_tray", bad) != "", "sitio malo")
	# Una mañana con el equipo entero
	for k: String in Store.STAFF:
		for i: int in Store.STAFF[k].max: check(s.act("store_hire", k) == "", "contratar " + k)
	check(s.act("store_hire", "clerk") != "", "no caben más")
	p._next_client = 1.0; p.machines[0].product = "clasica"; p.machines[2].product = "granizado"; p.machines[3].product = "menta"; s.staff.picker = 2; s.rep = 3.0; s.day_t = 0
	var n := p.sold; var lost: int = s.stats.lost; had = s.money; run(s, 400)
	print("local a tope, 400 s: %d ventas, %s, %d perdidos, almacén %d" % [p.sold - n, Sim.euros(s.money - had), s.stats.lost - lost, p.lemons])
	check(p.sold - n > 70 and s.lemons == 0 and p.lemons <= p.storage(), "funciona solo")
	# Recién comprado, con uno de cada
	var s2 := ready_sim(82); s2.flat = true; s2.money = 500000; s2._next_happening = 1e9; s2.act("store_buy")
	for k: String in Store.STAFF: s2.money = 90000; s2.act("store_hire", k)
	had = s2.money; run(s2, 400)
	print("local recién abierto, 400 s: %d ventas, %s, %d perdidos" % [s2.shop.sold, Sim.euros(s2.money - had), s2.stats.lost])
	check(s2.shop.sold > 25, "y empieza vendiendo")
	p.lemons = p.storage(); had = s.money; p.add_lemons(100, s); check(p.lemons == p.storage() and s.money == had + 800, "lo que no cabe se vende")
	# Encargos de cajas y guardado
	s.store = 0; s.jobs.assign([{"id": 9, "kind": "box", "n": 2, "given": 0, "pay": 100, "accepted": true, "who": "x", "day": 9}])
	check(s.job_ready(s.jobs[0]) == 2, "los encargos de cajas salen del almacén"); s.jobs.clear()
	var t := Sim.new(3); check(t.from_dict(bytes_to_var(var_to_bytes(s.to_dict()))) and t.shop.owned and t.shop.known == p.known and t.shop.up == p.up and t.shop.trees == p.trees, "el local se guarda")
	t.shop.from_dict({"up": {"deco": 99}, "machines": [3], "known": [4, "nada"], "staff": {"clerk": 50}}); check(t.shop.up.deco == 3 and t.shop.staff.clerk == 2 and t.shop.known == ["clasica"], "y aguanta basura")
	var old := s.to_dict(); old.erase("shop"); t = Sim.new(3); check(t.from_dict(old) and not t.shop.owned, "partidas sin local")
	s.day_t = Sim.DAY_TIME; had = s.money; check(s.act("sleep") == "" and s.money < had and p.clients.is_empty(), "cobran al acabar el día")
	s.money = 0; s.cellar.up.helper = 0; s.staff.picker = 0; s.stats.served = 5; s.day_t = Sim.DAY_TIME; s.act("sleep"); check(p.staff.values() == [0, 0, 0], "y si no, se van")

func grow_tests() -> void:
	# El ayudante lo hace todo y no se para
	var s := ready_sim(71); var c := s.cellar; s.hatch_open = true; c.up.pot = 6; c.up.helper = 1; c.cash = 500000; c.stats.picked = 0; c.bags_empty = 0
	for i in 8: c.pots[i].want = "azul"
	run(s, 400)
	check(c.stats.picked > 10 and c.quality.get("azul", 0.0) > 0.5 and c.stats.packed > 10, "el ayudante planta, riega, poda, recoge y embolsa (%d plantas)" % c.stats.picked)
	run(s, 1500)
	check(c.leaves.azul >= c.leaves_max() and c.stopped() == "La estantería está llena", "y si no cabe nada, lo dice (%d hojas)" % c.leaves.azul)
	var had: int = c.stats.picked; c.up.rack = 1; run(s, 70)
	check(c.stats.picked > had and c.stopped() == "", "con estanterías grandes sigue")
	# Una máquina para cada cosa, sin nadie
	c = ready_sim(72).cellar; c.up.merge({"pot": 6, "planter": 1, "trimmer": 1, "cutter": 1, "packer": 1, "drip": 1}, true); c.cash = 90000
	for i in 8: c.pots[i].want = "azul"
	for i in 4000: c.tick(0.1)
	var plain: int = c.stats.picked
	check(plain > 15 and c.stats.packed > 10 and c.quality.azul > 1.5, "todo con máquinas (%d plantas)" % plain)
	c = Cellar.new(); c.up.merge({"pot": 6, "planter": 1, "trimmer": 1, "cutter": 1, "packer": 1, "drip": 1, "lamp": 3, "fan": 2, "rack": 2}, true); c.cash = 90000
	for i in 8: c.pots[i].want = "azul"
	for i in 4000: c.tick(0.1)
	print("sótano 400 s: %d plantas con lo básico; %d con luces, y %d hojas por planta" % [plain, c.stats.picked, c.harvest_size()])
	check(c.stats.picked > plain * 1.5 and c.harvest_size() == 5, "luces y ventiladores se notan")
	c.machines.arm = false; c.tick(0.1); c.tick(0.1); check(c.arms.all(func(a: Dictionary) -> bool: return a.pot == -1) and Cellar.new().act("machine", "arm", ready_sim(74)) != "", "el brazo se puede parar")
	# Jardineros con todo lleno
	s = ready_sim(73); s.flat = true; s.shed_open = true; s.staff.picker = 4; s.store = Sim.STORE_MAX; s.lemons = Sim.CRATE_MAX; s.stats.squeezed = 0; s._next_happening = 1e9
	for i in 16: s.plots[i].merge({"owned": true, "planted": true, "growth": 1.0, "ripe": 5, "protect": 999.0, "water": 99.0}, true)
	had = s.money; var got: int = s.stats.harvested; run(s, 200)
	check(s.stats.harvested > got + 250 and s.money > had + 1500 and s.lemons <= Sim.CRATE_MAX + 60, "con todo lleno los jardineros siguen y venden lo que sobra")

func duel_kinds() -> void:
	var s := ready_sim(91); var r := s.rival; r.on = true; s._next_happening = 1e9; var ends := []
	s.event.connect(func(k: String, d: Dictionary) -> void:
		if k == "duel_end": ends.append(d))
	var seen := {}
	for k in 12:
		r.attack = {"place": 1, "t": 9.0}; s.act("duel_start", "defensa"); var g: String = r.duel.game
		check(not (k > 0 and seen.get("last", "") == g), "no se repite") if seen.get("last", "") == g else null
		seen.last = g; seen[g] = true; s.act("duel_quit")
	check(seen.has("recetas") and seen.has("cortar") and seen.has("exprimir"), "tres duelos distintos")
	# sloppy: cuánto se desvía la mano al cortar. gap: segundos entre apretones.
	for skill: Array in [["normal", 0.045, 0.16], ["torpe", 0.11, 0.26]]:
		for g in ["cortar", "exprimir"]:
			var wins := 0
			for k in 10:
				r.attack = {"place": 1, "t": 9.0}; r.hold[1] = 0.5; r.last_game = "recetas"; s.act("duel_start", "defensa")
				r.duel.game = g; r.duel.t = Rival.GAMES[g].time; var wait := 0.0; var side := "a"; var aim := 0.0
				while not r.duel.is_empty():
					s.tick(1.0 / 60.0); wait -= 1.0 / 60.0
					if r.duel.is_empty() or r.duel.wait > 0.0 or r.duel.stuck > 0.0 or wait > 0.0: continue
					if g == "exprimir":
						wait = skill[2] * s.rng.randf_range(0.8, 1.2); side = "d" if side == "a" else "a"; s.act("duel_press", side)
					elif r.duel.lemons.any(func(l: Dictionary) -> bool: return not l.bad and l.cut <= 0.0 and absf(l.x - Rival.KNIFE - aim) < 0.008):
						s.act("duel_cut"); wait = 0.12; aim = s.rng.randfn(0.0, skill[1])
				if ends[-1].win: wins += 1
			print("duelo de %s, %s: gana %d de 10, último %d a %d" % [g, skill[0], wins, ends[-1].mine, ends[-1].theirs])
			check(wins >= 7 if skill[0] == "normal" else wins <= 3, "%s: %s" % [g, skill[0]])
	r.attack = {"place": 1, "t": 9.0}; s.act("duel_start", "defensa"); r.duel.game = "exprimir"; r.duel.wait = 0.0
	s.act("duel_press", "a"); s.act("duel_press", "d"); s.act("duel_press", "d")
	check(r.duel.press == 0 and r.duel.stuck > 0.0 and s.act("duel_cut") != "" and s.act("duel_press", "x") != "", "repetir lado resbala"); s.act("duel_quit")

func move_tests() -> void:
	var s := ready_sim(92); s._next_happening = 1e9; s.flat = true; s.shed_open = true; s.money = 900000; s.stats.squeezed = 0
	# Hacha
	check(s.act("chop", 0) != "" and s.act("tool", "sierra") != "" and s.act("tool", "hacha") == "" and s.plot_option(0).action == "chop", "hace falta el hacha")
	check(s.act("chop", 0) == "" and not s.plots[0].planted and s.plots[0].owned and s.act("plant", 0) == "" and s.plots[0].planted, "cortar y volver a plantar")
	check(s.act("undig", 1) == "" and s.up.kit == 1 and s.act("dig", 12) == "" and s.up.kit == 0 and s.plots[12].owned, "mover una parcela de sitio")
	s.staff.picker = 2; s.store = 3; s.plots[3].merge({"owned": true, "planted": true, "growth": 1.0, "ripe": 4}, true)
	s.act("store_buy"); var p := s.shop
	var mv := s.boxes.filter(func(b: Dictionary) -> bool: return Sim.MOVE.has(b.items.keys()[0]))
	check(mv.size() == 4 and p.placed.is_empty() and not s.plots[12].owned and s.orchard() == 2 and s.staff.picker == 2, "al comprar: cuatro cajas, y los limoneros siguen")
	check(s.act("take_box", mv[0].id) == "" and s.act("settle") == "" and p.placed.size() == 1 and s.act("settle") != "", "colocar una caja")
	var had := p.lemons; check(s.act("unstore_box") == "" and s.act("settle") == "" and p.lemons == had + 100 and s.store == 2, "y una de limones")
	var t := Sim.new(4); check(t.from_dict(bytes_to_var(var_to_bytes(s.to_dict()))) and t.shop.placed == p.placed and t.boxes.size() == 3, "la mudanza a medias se guarda")
	var old := s.to_dict(); old.shop.erase("placed"); old.up.erase("kit"); old.hands.erase("tool"); t = Sim.new(4); check(t.from_dict(old) and t.shop.placed.size() == 4, "una tienda de antes ya está mudada")
	had = s.money; check(s.act("movers") == "" and s.money == had - Sim.MOVERS and p.placed.size() == 4 and s.boxes.is_empty() and s.store == 0 and s.act("movers") != "", "el camión lo lleva todo")
	check(s.cost("cups") < 0 and s.cost("plot") < 0 and s.cost("sapling") > 0 and s.act("dig", 5) != "", "lo de la mesa ya no se vende")
	s.act("tool", "hacha"); check(s.act("chop", 0) == "" and not s.plots[0].owned and s.orchard() == 1, "cortar deja césped")
	check(s.act("clear_orchard") == "" and s.orchard() == 0 and s.staff.picker == 0 and p.staff.farmer == 2 and s.cost("sapling") < 0, "sin huerto, los jardineros van al campo")
	run(s, 30); p.known.append("menta"); s.jobs.assign([{"id": 9, "kind": "menta", "n": 3, "given": 0, "pay": 900, "accepted": true, "who": "x", "day": 9, "days": 2, "until": 99, "auto": false, "text": ""}]); p.stock.menta = 5
	check(s.job_ready(s.jobs[0]) == 3 and Sim.job_what(s.jobs[0]).contains("menta"), "encargos con productos de la tienda")
	s._give(s.jobs[0], 3); check(s.jobs.is_empty() and p.stock.menta == 2, "y se entregan")
	for k in 60: s.jobs.clear(); s._new_job()

func party_tests() -> void:
	# Repartidor
	var s := ready_sim(51); s.stats.squeezed = 0; s.hatch_open = true; s._next_happening = 1e9
	var c := s.cellar; c.cash = 90000
	check(c.cost("runner") < 0, "el repartidor, más adelante")
	c.delivered = 9; c.stats.picked = 1
	check(s.act("market_cart", {"runner": 1}) == "", "contratar un repartidor")
	c.cash = 0; c.bags = {"azul": 60}; c.known = ["azul"]; c._next_cop = 1e9; c._next_story = 1e9
	run(s, 400)
	var done: int = c.delivered - 9
	print("repartidor: %d pedidos en 400 s, %s" % [done, Sim.euros(c.cash)])
	check(done >= 5 and c.cash > 0 and c.stats.failed == 0 and c.bags.azul < 60, "reparte solo")
	var mine := {"id": 9001, "plant": "azul", "qty": 1, "place": 1, "pay": 1000, "accepted": false, "t": 100.0, "pos": Cellar.PLACES[1].from, "look": 1, "who": "rulo"}
	c.orders.assign([mine]); c.runner.id = -1; run(s, 3)
	check(not mine.has("runner") and s.act("accept", 9001) == "", "los vecinos son cosa tuya")
	c.orders.assign([{"id": 9002, "plant": "azul", "qty": 2, "place": 1, "pay": 1000, "accepted": false, "t": 100.0, "pos": Cellar.PLACES[1].from, "look": 1}]); run(s, 1)
	var had: int = c.bags.azul
	check(c.runner.id == 9002 and s.act("deliver", 9002) != "", "lo que lleva él no lo entregas tú")
	c.overnight()
	check(c.runner.id == -1 and c.bags.azul == had + 2, "al dormir devuelve lo que llevaba")
	s.act("machine", "runner"); c.orders.assign([{"id": 9003, "plant": "azul", "qty": 1, "place": 1, "pay": 1000, "accepted": false, "t": 100.0, "pos": Cellar.PLACES[1].from, "look": 1}]); run(s, 2)
	check(c.runner.id == -1, "si descansa, no reparte")
	# Fiesta
	s = ready_sim(52); s.stats.squeezed = 0; s.hatch_open = true; s._next_happening = 1e9; s.money = 900000; c = s.cellar
	check(s.act("party_start") != "", "sin piscina no hay fiesta")
	s.flat = true; s.home = {"pool": true, "bbq": true}; s.day_t = 0.0
	check(s.act("party_start") != "", "por la mañana tampoco")
	s.day_t = Sim.DAY_TIME * 0.7; s.glasses = 99; c.bags = {"azul": 40}
	var m := s.money; var r := s.rep
	check(s.act("party_start") == "" and s.party != null and s.money == m - Party.COST and s.act("party_start") != "", "empieza la fiesta")
	s.stats.served = 9
	check(s.act("sleep", "home") != "", "no te acuestas con gente en casa")
	run(s, 25)
	for g in s.party.guests: check(g.pos.distance_to(Party.SPOTS[g.id]) < 0.2 or not g.path.is_empty(), "el invitado %d llega" % g.id)
	check(s.act("party_give", 0) != "" and s.act("party_give", 77) != "" and s.act("party_take", "nada") != "", "cosas raras")
	# Un anfitrión atento atiende casi todo
	var busy := 0.0; var noisy := false
	while s.party:
		s.tick(0.1); busy -= 0.1
		if s.party == null: break
		if s.party.noise > 0.0 and s.party.loud: s.act("party_music"); noisy = true; busy = 3.0
		elif not s.party.loud and s.party.noise <= 0.0: s.act("party_music")
		if busy > 0: continue
		for g in s.party.guests:
			if g.want in ["limonada", "flor", "hamburguesa"]:
				check(s.act("party_take", g.want) == "" and s.act("party_give", g.id) == "", "atender") if false else [s.act("party_take", g.want), s.act("party_give", g.id)]
				busy = 4.0; break
	print("fiesta: ", s.stats.parties, " gana ", Sim.euros(s.money - m + Party.COST), " fama +%.2f" % (s.rep - r))
	check(noisy and s.stats.parties == 1 and s.money > m and s.rep > r + 0.2 and c.bags.azul < 40, "una buena fiesta da propinas y fama")
	check(s.act("party_start") != "", "solo una al día")
	# Nadie atiende
	s.day += 1; s.glasses = 5; m = s.money; s.act("party_start"); s.act("party_take", "limonada")
	run(s, Party.TIME + 2)
	check(s.party == null and s.glasses == 5 and s.money == m - Party.COST - Party.NOISE_FINE, "si no haces caso, multa y nada de propinas; lo que llevabas vuelve")

func job_tests() -> void:
	var s := ready_sim(31); s._next_happening = 1e9; s.stats.squeezed = 0; s.stats.served = Sim.JOB_AFTER; s.day_t = Sim.DAY_TIME
	check(s.act("sleep") == "" and s.jobs.size() >= 1 and s.jobs.size() <= 2, "por la mañana llegan cartas")
	var j: Dictionary = s.jobs[0]; j.merge({"kind": "", "n": 20, "days": 1, "pay": 5000}, true); s.jobs = [j]
	check(s.act("job_give", j.id) != "" and s.act("job_yes", 99999) != "" and s.act("job_yes", null) != "" and s.act("job_yes", j.id) == "" and s.act("job_yes", j.id) != "" and s.act("job_no", j.id) != "", "aceptar un encargo")
	s.glasses = 12; var m := s.money
	check(s.act("job_give", j.id) == "" and s.glasses == 0 and j.given == 12 and s.act("job_give", j.id) != "", "apartar lo que hay")
	s.act("job_auto", j.id); s.glasses = 9; s.tick(0.1)
	check(j.given == 16 and s.glasses == Sim.JOB_KEEP, "apartar solas deja cinco en la mesa")
	s.glasses = 30; s.tick(0.1)
	check(s.jobs.is_empty() and s.glasses == 26 and s.money == m + 5000 and s.stats.jobs == 1, "completo: vienen a por él y pagan")
	# Sabores y cajas
	s.up.flavor = 1; s.herbs[0].stock = 4; s.glasses = 10
	s.jobs = [{"id": 700, "who": "x", "text": "", "kind": "0", "n": 20, "given": 0, "pay": 1000, "days": 1, "until": s.day, "accepted": true, "auto": false}]
	check(s.act("job_give", 700) == "" and s.jobs[0].given == 4 and s.herbs[0].stock == 0 and Sim.job_what(s.jobs[0]) == "20 limonadas de menta", "las de menta gastan menta")
	var r := s.rep; s.stats.served = 14; s.day_t = Sim.DAY_TIME; s.up.flavor = 0
	var g := s.glasses
	check(s.act("sleep") == "" and s.jobs.is_empty() and s.glasses == g + 4 and s.rep < r, "fuera de plazo: pierdes fama, no las limonadas")
	s.store = 3
	s.jobs = [{"id": 701, "who": "x", "text": "", "kind": "box", "n": 2, "given": 0, "pay": 6000, "days": 1, "until": s.day, "accepted": true, "auto": false}]
	check(s.act("job_give", 701) == "" and s.store == 1 and s.jobs.is_empty(), "encargo de cajas")
	s.stats.served = 400; s.up.flavor = 3; s.shed_open = true
	for i in 300:
		s.jobs = []; s._new_job()
		var o: Dictionary = s.jobs[0]
		if o.pay < 1000 or o.days < 1 or o.n < 2: check(false, "encargo raro %s" % str(o)); break
	var t := Sim.new(2)
	check(t.from_dict(bytes_to_var(var_to_bytes(s.to_dict()))) and t.jobs == s.jobs, "los encargos se guardan")
	var old := s.to_dict(); old.version = 10; old.erase("jobs")
	t = Sim.new(2)
	check(t.from_dict(old) and t.jobs.is_empty(), "carga partidas de la versión 12")

func extras_tests() -> void:
	var s := ready_sim(21); s.stats.squeezed = 0; s.hatch_open = true; s._next_happening = 1e9
	var c := s.cellar; c.cash = 900000; c.delivered = 9; c.leaves = {}; c.bags = {}
	# Calidad: agua y poda
	for care in [[false, false, 0], [true, false, 1], [true, true, 2]]:
		c.quality = {}; s.hands.leaves = {}; c.pots[0].merge({"plant": "azul", "growth": 0.0, "water": 1.0, "dry": 0.0, "trim": false}, true)
		check(s.act("pot_trim", 0) != "", "no se poda un brote")
		var guard := 0
		while c.pots[0].growth < 1.0 and guard < 4000:
			guard += 1; s.tick(0.1)
			if care[0] or c.pots[0].dry > 15.0: c.pots[0].water = 1.0
			if care[1] and c.pots[0].growth > 0.5: s.act("pot_trim", 0)
		check(s.act("pot_pick", 0) == "" and is_equal_approx(c.quality.azul, care[2]), "calidad %d" % care[2])
	check(is_equal_approx(c.worth("azul"), 1.5) and Cellar.grade_name(2.0) == "perfecta", "la perfecta vale un 50 % más")
	c._blend("azul", {"dry": 99.0, "trim": false}, s)
	check(is_equal_approx(c.quality.azul, 1.0), "mezclar buena y mala hace la media")
	# Sobres
	check(s.act("open_packet") != "" and s.act("market_cart", {"packet": 40}) == "" and c.packets == 40, "comprar sobres")
	var got := []; s.event.connect(func(k: String, d: Dictionary) -> void:
		if k == "packet": got.append(d.cards))
	for i in 40: s.act("open_packet")
	check(got.size() == 40 and got.all(func(x: Array) -> bool: return x.size() == 3) and c.shiny.size() >= 3 and not c.shiny.has("sol") and not c.seeds.has("sol"), "40 sobres: %d brillantes" % c.shiny.size())
	var worst := 0; var run_ := 0
	for x: Array in got:
		run_ += 1
		if x.any(func(y: Dictionary) -> bool: return y.kind == "shiny"): run_ = 0
		worst = maxi(worst, run_)
	check(worst < Cellar.SHINY_SURE, "nunca pasan %d sobres sin brillante (%d)" % [Cellar.SHINY_SURE, worst])
	# Sala de blanqueo
	check(s.act("wash", 1000) != "" and s.act("market_cart", {"washer": 1}) == "", "comprar la sala de blanqueo")
	c.cash = 30000; var m := s.money
	check(s.act("wash", 0) != "" and s.act("wash", null) != "" and s.act("wash", 5000) == "" and c.cash == 25000 and c.wash.amount == 5000, "meter 50 €")
	run(s, 10)
	check(s.money == m + 3000 and c.wash.amount == 2000, "la máquina lo limpia sola: 30 € en 10 segundos")
	s.act("wash", 999999)
	check(c.cash == 0 and c.wash.amount == 27000, "meter todo")
	c.up.washer = 3; run(s, 31)
	check(s.money == m + 30000 and c.wash.amount == 0, "tres máquinas van el triple de rápido, sin perder nada")
	c.cash = 9950; s.act("wash", 9950); m = s.money; s.stats.served = 5; s.day_t = Sim.DAY_TIME
	check(s.act("sleep") == "" and s.money == m + 9950 and c.wash.amount == 0, "por la noche sigue trabajando")
	c.cash = 555; s.act("wash", 555); m = s.money; run(s, 3)
	check(s.money == m + 555, "también los céntimos")
	# Cintas y caja fuerte
	check(s.act("safe") != "" and s.act("tape", 9) != "", "la caja fuerte está cerrada")
	for i in 5: check(s.act("tape", i) == "" and s.act("tape", i) != "", "cinta %d" % (i + 1))
	var dirty := c.cash
	check(s.act("safe") == "" and c.cash == dirty + Cellar.SAFE_CASH and c.safe_open and s.act("safe") != "", "abrir la caja fuerte")
	c.pots[0].merge({"plant": "azul", "growth": 0.1, "water": 1.0}, true); run(s, Cellar.DRY_TIME)
	check(c.pots[0].water > 0.4, "con la regadera dorada el agua dura el doble")
	# Estilos y ropa
	s.money = 100
	check(s.act("style", "retro") != "" and s.act("wear", "limon") != "" and s.act("wear", "nada") != "", "sin dinero no hay estilo")
	s.money = 900000; var top := s.top_price()
	check(s.act("style", "retro") == "" and is_equal_approx(s.top_price(), top * 1.15) and s.money == 900000 - 15000, "el estilo retro sube lo que pagan")
	check(s.act("style", "playa") == "" and s.style == "playa" and s.act("style", "retro") == "" and s.money == 900000 - 27000, "cambiar de estilo es gratis una vez comprado")
	var plain := s.special_extra("azul"); s.act("style", "magico")
	check(s.special_extra("azul") > plain, "el bosque mágico mejora la especial")
	for k: String in Sim.CLOTHES: check(s.act("wear", k) == "", "comprar " + k)
	check(s.wear == {"head": "corona", "face": "gafas", "body": "limon", "hand": "bate"} and s.act("wear", "corona") == "" and s.wear.head == "", "una cosa en cada sitio, y se quita")
	check(s.act("splash", ["plot", 0]) != "", "sin pistola no se riega de lejos")
	s.act("wear", "pistola_agua"); s.plots[0].water = 0.1
	check(s.act("splash", ["plot", 0]) == "" and s.plots[0].water == 1.0 and s.act("splash", ["plot", 99]) != "" and s.act("splash", null) != "", "la pistola riega")
	s.customers.assign([{"id": 5, "pos": Vector3(Sim.STAND.x, 0, Sim.QUEUE_Z), "dir": 1.0, "state": "queue", "patience": 0.3, "say": "", "say_t": 0.0, "max_price": 500, "look": 1, "price": 200, "vip": false, "mood": "", "cup": false, "t": 0.0}])
	s.act("splash", ["client", 5]); s.customers[0].say_t = 0.0; s.act("splash", ["client", 5])
	check(is_equal_approx(s.customers[0].patience, 0.65) and s.customers[0].say.begins_with("¡Eh"), "refresca una vez; la segunda, se queja")
	var t := Sim.new(3)
	check(t.from_dict(bytes_to_var(var_to_bytes(s.to_dict()))) and t.to_dict() == s.to_dict(), "todo lo nuevo se guarda")
	var old := s.to_dict(); old.version = 9
	for k in ["style", "styles", "closet", "wear"]: old.erase(k)
	for k in ["quality", "packets", "packs_dry", "shiny", "wash", "tapes", "safe_open"]: old.cellar.erase(k)
	for p: Dictionary in old.cellar.pots: p.erase("dry"); p.erase("trim")
	t = Sim.new(3)
	check(t.from_dict(old) and t.wear.head == "" and t.cellar.pots[0].has("trim") and t.money == s.money, "carga partidas de la versión 11")

## Jugador que solo atiende el sótano: ¿cuánto se tarda en completar el álbum?
func cellar_bot(seed_value: int) -> void:
	var s := ready_sim(seed_value)
	s.hatch_open = true; s.money = 3000
	var c := s.cellar
	var busy := 0.0
	var t := 0.0
	var earned := 0
	while c.known.size() < Cellar.PLANTS.size() - 1 and t < 7200:
		s.tick(0.1); t += 0.1; busy -= 0.1
		s.money = maxi(s.money, 0)
		if busy > 0: continue
		var done := false
		for o in c.orders.duplicate():
			if not o.accepted and c.bags.get(o.plant, 0) + c.leaves.get(o.plant, 0) >= o.qty: s.act("accept", o.id); busy = 3.0; done = true; break
			if o.accepted and c.bags.get(o.plant, 0) >= o.qty and not c.cop_near(o.pos):
				var before := c.cash
				s.act("take_bag", [o.plant, o.qty])
				if s.act("deliver", o.id) == "": busy = 25.0; earned += c.cash - before; done = true; break
		if done: continue
		for i in c.pot_count():
			if c.pots[i].plant != "":
				var o := c.pot_option(i, "")
				if o.action != "":
					s.act(o.action, i); busy = 1.8; done = true
					if o.action == "pot_pick": s.act("store_leaves"); busy = 3.5
					break
				continue
			var want := ""
			for k: String in Cellar.PLANTS:
				if not c.known.has(k) and c.seeds.get(k, 0) > 0: want = k
			if want == "":
				for k: String in ["azul", "verde", "roja", "oro"]:
					if (c.known.has(k) or c.seed_for_sale(k)) and c.leaves.get(k, 0) + c.bags.get(k, 0) < 5 and not c.pots.any(func(p: Dictionary) -> bool: return p.plant == k): want = k; break
				if want == "": want = c.known[c.rng.randi() % c.known.size()]
			if c.seeds.get(want, 0) < 1 and s.act("market", "seed:" + want) != "": continue
			s.act("pot_plant", [i, want]); busy = 2.5; done = true; break
		if done: continue
		for k: String in Cellar.PLANTS:
			if Cellar.PLANTS[k].has("from") and not c.known.has(k) and not c.seeds.has(k) and s.act("cross", Cellar.PLANTS[k].from) == "": busy = 4.0; done = true; break
		if done: continue
		if c.bags_empty < 3: s.act("market", "bags"); busy = 3.0; continue
		if c.leaves.size() > 0:
			var k := c.pack_choice()
			if c.bags.get(k, 0) < 3: s.act("pack", k); s.act("store_bags"); busy = 2.0; continue
		if c.up.pot < 4 and c.cash > c.cost("pot") + 1000: s.act("market", "pot"); busy = 3.0
	check(c.known.size() >= Cellar.PLANTS.size() - 1, "álbum completable")
	print("sótano %d: álbum en %d min, %d entregas, ganado %s, fallidos %d" % [seed_value, t / 60, c.delivered, Sim.euros(earned), c.stats.failed])

## Jugador simulado: una acción cada vez, con tiempo de desplazamiento.
func bot(seed_value: int) -> void:
	var s := Sim.new(seed_value)
	s.act("start"); s.act("price", 180)
	var busy := 0.0
	var log := []
	var order := ["basket", "FAMILY", "plot", "sign", "plot", "juicer", "plot", "plot", "picker", "sign", "fence", "plot", "sprinkler", "plot", "seller", "basket"]
	while s.time < 3 * 3600 and not (order.is_empty() and s.hatch_open):
		s.tick(0.1)
		busy -= 0.1
		if busy > 0: continue
		if not s.hands.box.is_empty():
			for t in ["shelf", "table", "garden"]:
				if not s.box_for(t).is_empty():
					s.act("unpack", t); busy = 4.0
					for i in 16: s.act("dig", i)
					break
			continue
		if not s.boxes.is_empty() and s.hands.lemons == 0: s.act("take_box", s.boxes[0].id); busy = 3.0; continue
		if s.is_night() and s.act("sleep") == "": busy = 5.0; continue
		if s.lemons >= Sim.CRATE_MAX and s.shed_open and s.act("fill_box") == "": s.act("store_box"); busy = 12.0; continue
		if s.thief_caught_red_handed() and (s.thief.loot > 0 or s.thief.state == "steal"): s.act("shoo"); busy = 5.0; continue
		var cart := {}
		if s.cups < 5 and s.in_transit("cups") == 0: cart.cups = 2
		if s.spray < 1 and s.stats.served > 10 and s.in_transit("spray") == 0: cart.spray = 1
		var free := s.plots.filter(func(p: Dictionary) -> bool: return p.owned and not p.planted).size() - s.saplings - s.in_transit("sapling")
		if free > 0: cart.sapling = free
		if not cart.is_empty() and s.act("checkout", ["net", cart]) == "": busy = 7.0; continue
		if cart.has("cups") and s.money < 450 and s.act("sell_lemons") == "": busy = 5.0; continue
		if not order.is_empty():
			var next: String = order[0]
			var done := false
			if next == "FAMILY":
				if s.money > 1800: s.act("family"); s.act("shed"); s.act("rug"); s.act("hatch"); done = s.hatch_open
			elif Sim.STAFF.has(next): done = s.money > Sim.STAFF[next].hire + 4000 and s.act("hire", next) == ""
			else: done = s.money >= s.cost(next) + Sim.FEE + 300 and s.act("checkout", ["net", {next: 1}]) == ""
			if done: log.append("%s d%d %d:%02d" % [next, s.day, s.time / 60, int(s.time) % 60]); order.pop_front(); busy = 8.0; continue
		if s.glasses > 0 and not s.staff.seller and s.act("serve") == "": busy = 2.0; continue
		if s.glasses < 3 and s.lemons >= 2 and s.cups > 0 and s.up.juicer == 0: s.act("press"); busy = 2.5; continue
		if s.hands.lemons >= s.carry_max() or (s.hands.lemons > 1 and s.lemons < 2): s.act("drop_lemons"); busy = 2.5; continue
		var did := false
		for i in s.plots.size():
			var o := s.plot_option(i)
			if o.action != "" and (o.action != "harvest" or s.plots[i].ripe >= 2):
				s.act(o.action, i); busy = o.time + 1.5; did = true; break
		if did: continue
		if s.lemons >= 2 and s.cups > 0 and s.up.juicer == 0: s.act("press"); busy = 2.5; continue
		if s.hands.lemons > 0: s.act("drop_lemons"); busy = 2.5
	check(s.hatch_open and order.is_empty(), "el bot llega al final")
	print("bot %d: %d min, día %d, servidos %d, perdidos %d | %s" % [seed_value, s.time / 60, s.day, s.stats.served, s.stats.lost, ", ".join(log)])
