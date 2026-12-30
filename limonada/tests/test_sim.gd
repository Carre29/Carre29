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
	check(s.act("unpack", "shelf") != "" and s.act("unpack", "garden") == "" and s.up.plot == 2 and s.plots[3].owned and s.hands.box.is_empty(), "montar en el huerto")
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
	check(s.act("flat") != "" and s.act("furnish", "bed") != "" and s.cost("plot2") < 0 and s.act("checkout", ["net", {"plot2": 1}]) != "", "sin terreno no hay casita ni muebles")
	s.money = Sim.LAND - 1
	check(s.act("land") != "", "el terreno no se regala")
	s.money = Sim.LAND + Sim.DREAM
	check(s.act("land") == "" and s.plots[8].owned and s.plots[9].owned and not s.plots[10].owned and s.act("land") != "", "comprar el terreno")
	check(s.act("flat") == "" and s.flat and s.money == 0 and s.act("flat") != "", "comprar la casita")
	s.money = 30000
	check(s.act("checkout", ["jardin", {"plot2": 1}]) == "" and s.act("unpack", "garden") == "" and s.plots[10].owned and s.up.plot == 0, "ampliar el terreno")
	s.money = 900000; s.rep = 0.0
	for k: String in Sim.HOME: check(s.act("furnish", k) == "" and s.act("furnish", k) != "", "comprar " + k)
	check(s.home_left() == 0 and s.fame_floor() == 3.0 and s.rep == 3.0 and s.act("furnish", "nada") != "", "casa completa: buena fama")
	s.stats.served = 5; s.day_t = Sim.DAY_TIME
	check(s.act("sleep", "home") == "" and is_equal_approx(s.rep, 3.2), "la cama da fama")
	# El terreno tiene su cajón, y sus jardineros
	s.hands.lemons = 5
	check(s.act("drop_lemons", 1) == "" and s.lemons2 == 5, "dejar limones en el terreno")
	s.lemons2 = 120
	check(s.act("fill_box", 1) == "" and s.lemons2 == 20 and s.hands.box.has(Sim.LEMON_BOX), "llenar allí una caja")
	s.hands.box = {}; s.has_key = true; s.shed_open = true; s.store = 0
	for i in 5: s.act("hire", "picker")
	check(s.staff.picker == 4, "con terreno, cuatro jardineros")
	s.up.sprinkler = 1; s.lemons2 = 95
	for i in range(8, 11): s.plots[i].merge({"planted": true, "growth": 1.0, "ripe": 5}, true)
	run(s, 40)
	check(s.store == 1, "el jardinero del terreno guarda la caja llena")
	var first := s.box_price(); s.act("sell_box")
	check(s.box_price() == first - Sim.BOX_DROP, "cada caja del día vale menos")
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
	check(not Sim.new().from_dict({}) and not Sim.new().from_dict({"version": 8}), "rechaza basura")
	var old := s.to_dict(); old.version = 3; old.erase("cellar")
	check(t.from_dict(old) and t.cellar.seeds == {"azul": 2}, "carga partidas de antes del sótano")
	old = s.to_dict(); old.version = 6; old.family = 2; old.hatch_open = true; old.up.erase("flavor")
	for k in ["rug_moved", "store", "flat", "shipped"]: old.erase(k)
	t = Sim.new(7)
	check(t.from_dict(old) and t.rug_moved and t.has_key and t.up.flavor == 0 and t.store == 0, "carga partidas de la versión 7")
	old = s.to_dict(); old.version = 7; old.flat = true; old.staff = {"picker": true, "seller": false}; old.plots = old.plots.slice(0, 8); old.hands = {"lemons": 2, "box": {}, "bags": {}}; old.up.erase("plot2"); old.cellar.up.erase("phone")
	for k in ["land", "home", "lemons2"]: old.erase(k)
	t = Sim.new(7)
	check(t.from_dict(old) and t.staff == {"picker": 1, "seller": 0} and t.plots.size() == 16 and t.land and t.plots[8].owned and t.hands.leaves == {} and t.cellar.up.phone == 0, "carga partidas de la versión 8")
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
	check(pairs.size() == 6, "seis cruces distintos")
	for i in 900:
		if not c.orders.is_empty(): break
		s.tick(0.1)
	check(c.orders.size() == 1, "llega un pedido")
	var id: int = c.orders[0].id
	check(s.act("deliver", id) != "", "no se entrega sin aceptar")
	check(s.act("accept", id) == "" and s.act("accept", id) != "" and s.act("reject", id) != "", "aceptar")
	run(s, 15)
	var pay: int = c.orders[0].pay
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

## Jugador que solo atiende el sótano: ¿cuánto se tarda en completar el álbum?
func cellar_bot(seed_value: int) -> void:
	var s := ready_sim(seed_value)
	s.hatch_open = true; s.money = 3000
	var c := s.cellar
	var busy := 0.0
	var t := 0.0
	var earned := 0
	while c.known.size() < Cellar.PLANTS.size() and t < 7200:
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
	check(c.known.size() == Cellar.PLANTS.size(), "álbum completable")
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
				if not s.box_for(t).is_empty(): s.act("unpack", t); busy = 4.0; break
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
