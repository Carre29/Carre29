extends SceneTree
## 100 jugadores simulados con estilos distintos juegan 90 minutos con las reglas reales.
## godot --headless --path . --script tests/players.gd
const MINUTES := 90.0

func _initialize() -> void:
	var all := []
	for i in 100: all.append(play(i))
	report(all)
	quit()

func style(r: RandomNumberGenerator) -> Dictionary:
	return {"slow": r.randf_range(0.8, 2.6), "price": [100, 150, 150, 200, 250, 300][r.randi() % 6], "forget": r.randf_range(0.0, 0.35), "save": r.randf_range(0, 1500),
		"cellar": r.randf() < 0.75, "first": r.randf() < 0.5, "shops": r.randf() < 0.4, "sleeps": r.randf() < 0.75, "hires": r.randf() < 0.5, "seed": r.randi()}

func play(n: int) -> Dictionary:
	var r := RandomNumberGenerator.new(); r.seed = 1000 + n
	var st := style(r)
	var s := Sim.new(n)
	var m := {"st": st, "first_sale": -1.0, "cellar": -1.0, "news": [0.0], "idle": 0.0, "m30": 0, "served": 0, "gap": 0.0, "acts": {}, "bored": 0.0, "night_wait": 0.0}
	s.act("start"); s.act("price", st.price)
	s.event.connect(func(k: String, _d: Dictionary) -> void:
		if k in ["happening", "discovered"]: m.news.append(s.time))
	var busy: float = 20.0 * st.slow
	var wish := ["basket", "plot", "sign", "juicer", "plot", "fence", "plot", "sprinkler", "can", "sign", "plot", "fence", "plot", "basket", "plot", "sign", "fence", "flavor", "flavor", "flavor"]
	# Cada uno compra en un orden algo distinto
	wish.insert(4, "flavor"); wish.pop_back()
	for k in 6:
		var a := r.randi() % (wish.size() - 1); var x: String = wish[a]; wish[a] = wish[a + 1]; wish[a + 1] = x
	var end := MINUTES * 60.0
	while s.time < end:
		s.tick(0.1); busy -= 0.1
		if m.first_sale < 0 and s.stats.served > 0: m.first_sale = s.time
		if m.m30 == 0 and s.time > 1800: m.m30 = s.money
		if busy > 0: continue
		var did := step(s, st, r, wish, m)
		if did.t <= 0: m.idle += 0.1; busy = 0.0; continue
		m.acts[did.a] = m.acts.get(did.a, 0) + 1
		busy = did.t * st.slow
		if r.randf() < st.forget * 0.15: busy += r.randf_range(4, 14)  # se distrae
	m.news.append(end)
	for i in m.news.size() - 1: m.gap = maxf(m.gap, m.news[i + 1] - m.news[i])
	m.money = s.money; m.earned = s.stats.earned; m.served = s.stats.served; m.lost = s.stats.lost; m.stolen = s.stats.stolen; m.day = s.day
	m.known = s.cellar.known.size(); m.delivered = s.cellar.delivered; m.failed = s.cellar.stats.failed; m.wish = wish.size(); m.laundered = s.cellar.stats.laundered; m.dirty = s.cellar.cash
	return m

func act(a: String, t: float) -> Dictionary: return {"a": a, "t": t}

func step(s: Sim, st: Dictionary, r: RandomNumberGenerator, wish: Array, m: Dictionary) -> Dictionary:
	var c := s.cellar
	if not s.hands.box.is_empty():
		for t in ["shelf", "table", "garden"]:
			if not s.box_for(t).is_empty():
				s.act("unpack", t)
				for i in 16: s.act("dig", i)
				return act("colocar", 4.0)
	if not s.boxes.is_empty():
		if s.hands.lemons > 0: s.act("drop_lemons"); return act("dejar limones", 2.5)
		s.act("take_box", s.boxes[0].id); return act("coger caja", 3.0)
	if s.is_night() and (st.sleeps or s.day_t > Sim.DAY_TIME + 240):
		if s.act("sleep") == "": return act("dormir", 8.0)
	if s.thief_caught_red_handed() and s.thief.state != "flee" and r.randf() > st.forget: s.act("shoo"); return act("patada", 5.0)
	var urgent: bool = s._first_ready() and not s.staff.seller and not s.is_night()
	if urgent and s.glasses > 0: s.act("serve"); return act("servir", 2.0)
	if s.glasses < 2 and s.up.juicer == 0 and s.lemons >= 2 and s.cups > 0: s.act("press"); return act("exprimir", 2.6)
	# Compras
	var cart := {}
	if s.cups < 5 and s.in_transit("cups") == 0 and r.randf() > st.forget: cart.cups = 2
	if s.stats.served > 15 and s.spray < 1 and s.in_transit("spray") == 0: cart.spray = 1
	var free := s.plots.filter(func(p: Dictionary) -> bool: return p.owned and not p.planted).size() - s.saplings - s.in_transit("sapling")
	if free > 0: cart.sapling = free
	if not cart.is_empty():
		var fee := s.fee()
		if s.money >= s.cart_total(cart) + fee: s.act("checkout", ["net", cart]); return act("comprar suministros", 8.0)
		if cart.has("cups") and s.lemons >= 5: s.act("sell_lemons"); return act("vender limones", 5.0)
	if s.family < 2 and s.stats.served >= Sim.FAMILY_AFTER[s.family] and s.money > Sim.FAMILY[s.family] + 600: s.act("family"); m.news.append(s.time); return act("papá", 12.0)
	if s.has_key and not s.shed_open: s.act("shed"); m.news.append(s.time); return act("trastero", 12.0)
	if s.shed_open and not s.hatch_open and st.cellar: s.act("rug"); s.act("hatch"); m.cellar = s.time; m.news.append(s.time); return act("trastero", 15.0)
	if s.shed_open and s.lemons >= Sim.CRATE_MAX and s.hands.lemons == 0 and s.act("fill_box") == "":
		s.act("store_box")
		if s.store > 4: s.act("sell_box")
		return act("guardar cajas", 14.0)
	if s.lemons < 10 and s.store > 0 and s.hands.lemons == 0 and s.act("unstore_box") == "": s.act("empty_box"); return act("guardar cajas", 12.0)
	if st.first and s.hatch_open and s.queue().size() < 2:
		var d := cellar(s, s.cellar, m)
		if d.t > 0: return d
	if st.hires:
		for k: String in Sim.STAFF:
			if not s.staff[k] and s.money > Sim.STAFF[k].hire * 1.6 + 3000 and not s.is_night(): s.act("hire", k); m.news.append(s.time); return act("contratar", 8.0)
	if not wish.is_empty() and s.cost(wish[0]) >= 0 and s.money >= s.cost(wish[0]) + 300 + st.save:
		var item: String = wish.pop_front()
		m.news.append(s.time)
		if st.shops and s.hands.lemons == 0: s.act("checkout", [Sim.SHOP[item].shop, {item: 1}]); return act("ir a la tienda", 26.0)
		s.act("checkout", ["net", {item: 1}]); return act("comprar mejora", 8.0)
	# Huerto
	if s.hands.lemons >= s.carry_max() or (s.hands.lemons > 1 and s.lemons < 4): s.act("drop_lemons"); return act("dejar limones", 3.0)
	for i in s.plots.size():
		var o := s.plot_option(i)
		if o.action in ["", "harvest"] and o.action == "": continue
		if o.action == "harvest" and (s.plots[i].ripe < 2 or s.staff.picker or s.lemons > 60): continue
		if o.action != "harvest" and r.randf() < st.forget * 0.5: continue
		s.act(o.action, i); return act({"harvest": "recoger", "water": "regar", "plant": "plantar", "spray": "insecticida", "squash": "bichos a mano"}[o.action], o.time + 1.8)
	# Sótano
	if s.hatch_open and (s.is_night() or not urgent):
		var d := cellar(s, c, m)
		if d.t > 0: return d
	if s.hands.lemons > 0: s.act("drop_lemons"); return act("dejar limones", 3.0)
	return act("", 0.0)

func cellar(s: Sim, c: Cellar, m: Dictionary) -> Dictionary:
	for o in c.orders:
		var have: int = c.bags.get(o.plant, 0) + s.hands.bags.get(o.plant, 0)
		if not o.accepted and have >= o.qty: s.act("accept", o.id); return act("aceptar pedido", 4.0)
		if o.accepted and have >= o.qty and not c.cop_near(o.pos):
			for k in o.qty - s.hands.bags.get(o.plant, 0): s.act("take_bag", o.plant)
			if s.act("deliver", o.id) == "": return act("entregar", 30.0)
	for i in c.pot_count():
		if c.pots[i].plant != "":
			var o := c.pot_option(i, "")
			if o.action != "":
				var before := c.known.size()
				s.act(o.action, i)
				s.act("store_leaves")
				if c.known.size() > before: m.news.append(s.time)
				return act("macetas", 2.6)
			continue
		var want := ""
		for k: String in Cellar.PLANTS:
			if c.seeds.get(k, 0) > 0: want = k
		if want == "":
			for k: String in ["azul", "verde", "roja", "oro"]:
				if c.seed_for_sale(k) and c.leaves.get(k, 0) + c.bags.get(k, 0) < 5: want = k; break
		if want == "": continue
		if c.seeds.get(want, 0) < 1 and s.act("market", "seed:" + want) != "": continue
		s.act("pot_plant", [i, want]); return act("macetas", 4.0)
	for k: String in Cellar.PLANTS:
		if Cellar.PLANTS[k].has("from") and not c.known.has(k) and not c.seeds.has(k) and s.act("cross", Cellar.PLANTS[k].from) == "": return act("cruzar", 6.0)
	if c.bags_empty < 2 and s.act("market", "bags") == "": return act("mercado negro", 5.0)
	for k: String in c.leaves:
		if c.bags.get(k, 0) < 3 and c.bags_empty > 0: s.act("pack", k); s.act("store_bags"); return act("embolsar", 2.2)
	if c.up.pot < 6 and c.cash > c.cost("pot") + 1000 and s.act("market", "pot") == "": m.news.append(s.time); return act("mercado negro", 5.0)
	return act("", 0.0)

func pct(a: Array, q: float) -> float:
	var b := a.duplicate(); b.sort(); return b[int(q * (b.size() - 1))]

func line(name_: String, a: Array, f := "%.1f") -> void:
	print(("%-46s mín " + f + "   normal " + f + "   máx " + f) % [name_, pct(a, 0.05), pct(a, 0.5), pct(a, 0.95)])

func report(all: Array) -> void:
	line("Primera venta (min)", all.map(func(m): return m.first_sale / 60.0))
	line("Limonadas servidas", all.map(func(m): return m.served), "%d")
	line("Clientes perdidos (%)", all.map(func(m): return 100.0 * m.lost / maxf(1, m.lost + m.served)))
	line("Dinero a los 30 min (€)", all.map(func(m): return m.m30 / 100.0))
	line("Dinero al final (€)", all.map(func(m): return m.money / 100.0))
	line("Rato más largo sin nada nuevo (min)", all.map(func(m): return m.gap / 60.0))
	line("Tiempo sin nada que hacer (%)", all.map(func(m): return 100.0 * m.idle / (MINUTES * 60)))
	line("Mejoras que faltan por comprar", all.map(func(m): return m.wish), "%d")
	line("Días jugados", all.map(func(m): return m.day), "%d")
	var c := all.filter(func(m): return m.cellar > 0)
	print("Llegan al sótano: %d de %d que querían" % [c.size(), all.filter(func(m): return m.st.cellar).size()])
	if not c.is_empty():
		line("  minuto en que lo abren", c.map(func(m): return m.cellar / 60.0)); line("  plantas descubiertas", c.map(func(m): return m.known), "%d"); line("  entregas", c.map(func(m): return m.delivered), "%d")
		line("  pedidos fallidos", c.map(func(m): return m.failed), "%d"); line("  dinero sucio sin blanquear (€)", c.map(func(m): return m.dirty / 100.0)); line("  blanqueado (€)", c.map(func(m): return m.laundered / 100.0))
	for p in [100, 150, 200, 250, 300]:
		var g := all.filter(func(m): return m.st.price == p)
		if not g.is_empty(): print("Precio %.2f €: ganan %.0f € de media (%d jugadores)" % [p / 100.0, g.reduce(func(a, m): return a + m.earned / 100.0, 0.0) / g.size(), g.size()])
	for k in ["hires", "shops", "cellar", "first", "sleeps"]:
		var y := all.filter(func(m): return m.st[k]); var n := all.filter(func(m): return not m.st[k])
		print("%s: sí ganan %.0f €, no %.0f €" % [k, y.reduce(func(a, m): return a + m.earned / 100.0, 0.0) / y.size(), n.reduce(func(a, m): return a + m.earned / 100.0, 0.0) / n.size()])
	var acts := {}; var total := 0.0
	for m in all:
		for a in m.acts: acts[a] = acts.get(a, 0) + m.acts[a]; total += m.acts[a]
	var names := acts.keys(); names.sort_custom(func(a, b): return acts[a] > acts[b])
	print("Qué hacen: ", ", ".join(names.map(func(a): return "%s %.0f %%" % [a, 100.0 * acts[a] / total])))
	var stuck := all.filter(func(m): return m.served < 60)
	print("Atascados (menos de 60 ventas): %d" % stuck.size())
	for m in stuck.slice(0, 4): print("   ", m.st, " servidas ", m.served, " perdidos ", m.lost, " dinero ", m.money)
