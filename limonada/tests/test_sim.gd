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
	check(s.act("buy", "cups") != "", "no se compra antes de empezar")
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
	check(s.act("harvest", 0) == "" and s.lemons == n, "recoger")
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
	# Compras
	s = ready_sim(3)
	s.money = 799
	check(s.act("buy", "plot") != "" and s.money == 799, "sin dinero no compra")
	s.money = 1000000
	for i in 6: check(s.act("buy", "plot") == "", "parcela %d" % i)
	check(s.act("buy", "plot") != "", "no hay más parcelas")
	check(s.plots.all(func(p: Dictionary) -> bool: return p.owned), "todas las parcelas")
	check(s.act("buy", "nada") != "", "producto inexistente")
	# Carrito: todo o nada, con precios que suben por nivel
	s = ready_sim(3); s.money = 2499
	check(s.cart_total({"plot": 2, "cups": 2}) == 2500, "total del carrito")
	check(s.act("checkout", {"plot": 2, "cups": 2}) != "" and s.money == 2499 and s.up.plot == 0, "sin dinero no compra nada")
	s.money = 2500
	check(s.act("checkout", {"plot": 2, "cups": 2}) == "" and s.money == 0 and s.up.plot == 2 and s.cups == 30, "compra completa")
	for bad: Variant in [{}, null, {"plot": 99}, {"cups": -1}, {"nada": 1}, {"cups": "x"}]:
		check(s.act("checkout", bad) != "", "carrito incorrecto %s" % str(bad))
	check(s.act("family") != "", "sin dinero no se paga a los padres")
	s.money = 7500
	check(s.act("family") == "" and s.act("family") == "" and s.money == 0 and s.act("family") != "", "etapas de los padres")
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
	s = ready_sim(5)
	s.time = 1000.0; s._next_thief = 0.0; s.plots[0].ripe = 5; s.plots[0].growth = 1.0
	s.tick(0.1)
	check(s.shoo_possible(), "aparece ladrón")
	for i in 400:
		s.tick(0.1)
		if s.thief.get("loot", 0) > 0: break
	check(s.thief.get("loot", 0) > 0, "roba")
	check(s.act("shoo") == "" and s.lemons >= 4 and not s.shoo_possible(), "se recupera el botín")
	s = ready_sim(5); s.up.fence = 1; s.time = 1000.0; s._next_thief = 0.0; s.plots[0].ripe = 5
	run(s, 60)
	check(s.thief.is_empty(), "la valla frena ladrones")
	# Guardado
	s = ready_sim(6); s.money = 1234; s.act("water", 0); s.act("plant", 1); run(s, 30)
	var t := Sim.new(7)
	check(t.from_dict(bytes_to_var(var_to_bytes(s.to_dict()))), "carga")
	check(t.to_dict() == s.to_dict(), "carga idéntica")
	check(not Sim.new().from_dict({}) and not Sim.new().from_dict({"version": 4}), "rechaza basura")
	var old := s.to_dict(); old.version = 3; old.erase("cellar")
	check(t.from_dict(old) and t.cellar.seeds == {"azul": 2}, "carga partidas de antes del sótano")
	var broken := s.to_dict(); broken.cellar.seeds = {"rara": 1}
	check(not t.from_dict(broken), "rechaza un sótano roto")
	cellar_tests()
	# Sin dinero ni vasos siempre hay salida
	s = ready_sim(8); s.money = 0; s.cups = 0; s.spray = 0; s.lemons = 10
	s.act("sell_lemons"); s.act("sell_lemons")
	check(s.act("buy", "cups") == "", "se sale de la ruina")
	s = Sim.new(30); s.act("start")
	check(s.act("family") != "" and s.money == 1500, "no se devuelve el dinero nada más empezar")
	check(s.act("checkout", {"cups": 10}) == "", "gastarlo todo en vasos")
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
	check(s.act("pot_pick", 0) == "" and c.leaves == {"azul": 3}, "cosechar")
	check(s.act("pack", "azul") == "" and s.act("pack", "azul") == "" and c.bags == {"azul": 2} and c.bags_empty == 8, "embolsar")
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
	check(s.act("deliver", id) == "" and c.cash == pay and c.delivered == 1, "entregar cobra en sucio")
	var money := s.money
	c.cash = 700; s.glasses = 2; s.price = 100
	s.customers.assign([{"id": 1, "pos": Vector3(Sim.STAND.x, 0, Sim.QUEUE_Z), "dir": 1.0, "state": "queue", "patience": 1.0, "say": "", "say_t": 0.0, "max_price": 500, "look": 1}])
	check(s.act("serve") == "" and s.money == money + 600 and c.cash == 200, "la limonada blanquea")
	c.cash = 200; s.money = 200
	check(s.act("market", "seed:roja") != "" and s.act("market", "seed:globo") != "" and s.act("market", "nada") != "", "lo que no se vende")
	check(s.act("market", "seed:verde") == "" and c.cash == 0 and s.money == 100, "paga primero en sucio")
	c.orders.assign([{"id": 99, "plant": "azul", "qty": 1, "place": 2, "pay": 1000, "accepted": true, "t": 50.0, "pos": Cellar.PLACES[2].pos, "look": 1}])
	c.bags = {"azul": 1}; c.cash = 1000; c.cop = {"pos": Cellar.PLACES[2].pos + Vector3(5, 0, 0), "dir": 1.0}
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
				if s.act("deliver", o.id) == "": busy = 25.0; earned += c.cash - before; done = true; break
		if done: continue
		for i in c.pot_count():
			if c.pots[i].plant != "":
				var o := c.pot_option(i, "")
				if o.action != "": s.act(o.action, i); busy = 1.8; done = true; break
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
			if c.bags.get(k, 0) < 3: s.act("pack", k); busy = 1.5; continue
		if c.up.pot < 4 and c.cash > c.cost("pot") + 1000: s.act("market", "pot"); busy = 3.0
	check(c.known.size() == Cellar.PLANTS.size(), "álbum completable")
	print("sótano %d: álbum en %d min, %d entregas, ganado %s, fallidos %d" % [seed_value, t / 60, c.delivered, Sim.euros(earned), c.stats.failed])

## Jugador simulado: una acción cada vez, con tiempo de desplazamiento.
func bot(seed_value: int) -> void:
	var s := Sim.new(seed_value)
	s.act("start"); s.act("price", 180)
	var busy := 0.0
	var log := []
	var order := ["plot", "sign", "plot", "juicer", "fence", "plot", "can", "plot", "sign", "sprinkler", "plot", "plot", "key"]
	while s.time < 3 * 3600 and not s.hatch_open:
		s.tick(0.1)
		busy -= 0.1
		if busy > 0: continue
		var item := ""
		if s.cups < 4: item = "cups"
		elif s.spray < 1: item = "spray"
		elif s.saplings < 1 and s.plots.any(func(p: Dictionary) -> bool: return p.owned and not p.planted): item = "sapling"
		elif not order.is_empty(): item = order[0]
		if item != "" and s.money >= s.cost(item) + (0 if s.SHOP[item].has("stock") else 300):
			s.act("buy", item); busy = 6.0
			if not s.SHOP[item].has("stock"):
				log.append("%s %d:%02d" % [item, s.time / 60, int(s.time) % 60]); order.pop_front()
			continue
		if s.up.key > 0: s.act("hatch"); continue
		if s.cups == 0 and s.money < 150 and s.act("sell_lemons") == "": busy = 6.0; continue
		if s.shoo_possible(): s.act("shoo"); busy = 4.0; continue
		if s.glasses > 0 and s.act("serve") == "": busy = 2.0; continue
		var did := false
		for i in s.plots.size():
			var o := s.plot_option(i)
			if o.action != "" and (o.action != "harvest" or s.plots[i].ripe >= 3):
				s.act(o.action, i); busy = o.time + 1.5; did = true; break
		if did: continue
		if s.lemons >= 2 and s.cups > 0 and s.up.juicer == 0: s.act("press"); busy = 2.0
	if not s.hatch_open: print(s.to_dict())
	check(s.hatch_open, "el bot termina el prototipo")
	print("bot %d: fin en %d min, servidos %d, perdidos %d, robados %d | %s" % [seed_value, s.time / 60, s.stats.served, s.stats.lost, s.stats.stolen, ", ".join(log)])
