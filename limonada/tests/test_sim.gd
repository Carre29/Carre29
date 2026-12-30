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
	check(not Sim.new().from_dict({}) and not Sim.new().from_dict({"version": 3}), "rechaza basura")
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
