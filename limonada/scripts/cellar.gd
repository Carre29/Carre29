class_name Cellar
extends RefCounted
## Reglas del sótano: macetas, cruces, pedidos secretos y policía.
## Igual que Sim, no sabe nada de gráficos. Sim la hace avanzar y le pasa las acciones.
## Todas las plantas son inventadas.

signal event(kind: String, data: Dictionary)

# price: lo que pagan por bolsita, en céntimos. cred: entregas necesarias para que te vendan la semilla.
const PLANTS := {
	"azul": {"name": "Nube Azul", "fx": "Flotas a un palmo del suelo", "price": 800, "grow": 50.0, "seed": 200, "cred": 0},
	"verde": {"name": "Risa Verde", "fx": "Te ríes hasta de las facturas", "price": 1100, "grow": 60.0, "seed": 300, "cred": 0},
	"roja": {"name": "Luna Roja", "fx": "Solo puedes hablar cantando", "price": 1500, "grow": 70.0, "seed": 500, "cred": 3},
	"oro": {"name": "Oro Lento", "fx": "Lo ves todo a cámara lenta", "price": 2000, "grow": 80.0, "seed": 800, "cred": 7},
	"globo": {"name": "Globo Loco", "fx": "Te ríes y sales volando", "price": 2600, "grow": 80.0, "from": ["azul", "verde"]},
	"opera": {"name": "Ópera Celeste", "fx": "Cantas ópera a tres metros de altura", "price": 3000, "grow": 85.0, "from": ["azul", "roja"]},
	"karaoke": {"name": "Karaoke Salvaje", "fx": "Nadie puede quitarte el micrófono", "price": 3300, "grow": 85.0, "from": ["verde", "roja"]},
	"pluma": {"name": "Pluma Eterna", "fx": "Caes... pero tardas una hora", "price": 3700, "grow": 90.0, "from": ["azul", "oro"]},
	"siesta": {"name": "Siesta Feliz", "fx": "Duermes diez minutos, parecen diez días", "price": 4000, "grow": 90.0, "from": ["verde", "oro"]},
	"eco": {"name": "Eco Dorado", "fx": "Todo lo que dices se repite, bonito", "price": 4500, "grow": 95.0, "from": ["roja", "oro"]},
}
const MARKET := {
	"bags": {"name": "10 bolsitas", "cost": [300], "stock": true},
	"pot": {"name": "Otra maceta", "cost": [1500, 2500, 4000, 6000, 9000, 13000]},
	"lamp": {"name": "Focos potentes", "cost": [12000]},
	"drip": {"name": "Riego por goteo", "cost": [15000]},
	"phone": {"name": "Móvil de segunda mano", "cost": [5000]},
}
# pay: multiplicador. Cuanto más a la vista, mejor pagan.
const PLACES := [
	{"name": "Detrás de la casa", "pos": Vector3(-2.0, 0, -14.2), "from": Vector3(-20, 0, -14.2), "pay": 1.0, "face": 0.0},
	{"name": "Junto al seto", "pos": Vector3(9.2, 0, -9.0), "from": Vector3(9.2, 0, -21), "pay": 1.15, "face": -PI / 2},
	{"name": "Detrás de las tiendas", "pos": Vector3(21.0, 0, -2.2), "from": Vector3(21.0, 0, -21), "pay": 1.2, "face": 0.0},
	{"name": "Al lado del coche naranja", "pos": Vector3(-8.6, 0, 9.95), "from": Vector3(-22, 0, 9.95), "pay": 1.5, "face": PI},
	{"name": "Al otro lado de la calle", "pos": Vector3(1.0, 0, 19.7), "from": Vector3(-23, 0, 19.7), "pay": 1.4, "face": PI},
	{"name": "En la farola de las tiendas", "pos": Vector3(30.6, 0, 9.3), "from": Vector3(51, 0, 9.3), "pay": 1.6, "face": PI},
]
const YIELD := 3
const LEAF_CARRY := 12  # hojas que te caben encima
const CARRY := 10  # bolsas que te puedes llevar encima
const TAKE_TIME := 1.0
const SHOW_TIME := 9.0  # lo prueba allí mismo, y se nota
const DRY_TIME := 45.0
const CROSS_LEAVES := 2
const LAUNDER := 500  # céntimos sucios que limpia cada limonada servida
const OFFER_TIME := 150.0
const DELIVER_TIME := 240.0
const MAX_ORDERS := 3
const COP_SIGHT := 12.0
const COP_SPEED := 1.25

var rng: RandomNumberGenerator
var cash := 0  # dinero sucio
var bags_empty := 10
var seeds := {"azul": 2}
var leaves := {}
var bags := {}
var known: Array = ["azul"]
var delivered := 0
var up := {"pot": 0, "lamp": 0, "drip": 0, "phone": 0}
var stats := {"planted": 0, "picked": 0, "packed": 0, "failed": 0, "caught": 0, "laundered": 0}
var pots: Array = []

# No se guardan: los pedidos y el policía vuelven a aparecer solos.
var orders: Array[Dictionary] = []
var leaving: Array[Dictionary] = []  # compradores que ya se van
var cop := {}
var _next_order := 8.0
var _next_cop := 60.0
var _next_id := 1


func _init(random: RandomNumberGenerator = null) -> void:
	rng = random if random else RandomNumberGenerator.new()
	for i in 8:
		pots.append({"plant": "", "growth": 0.0, "water": 0.0})


func pot_count() -> int:
	return 2 + up.pot


# ---------------------------------------------------------------- Avance ---

func tick(dt: float) -> void:
	for p: Dictionary in pots:
		if p.plant == "" or p.growth >= 1.0:
			continue
		p.water = 1.0 if up.drip > 0 else maxf(0.0, p.water - dt / DRY_TIME)
		if p.water > 0.0:
			p.growth = minf(1.0, p.growth + dt * (1.5 if up.lamp > 0 else 1.0) / PLANTS[p.plant].grow)
	_tick_orders(dt)
	for l in leaving:
		l.t -= dt
		if l.t <= 0.0:
			l.pos = l.pos.move_toward(l.to, (0.5 if l.plant == "oro" else 1.8) * dt)
	leaving = leaving.filter(func(l: Dictionary) -> bool: return l.pos != l.to)
	_tick_cop(dt)


func _tick_orders(dt: float) -> void:
	if stats.picked > 0 and orders.size() < MAX_ORDERS:
		_next_order -= dt
		if _next_order <= 0.0:
			_next_order = rng.randf_range(35, 65)
			_new_order()
	for o in orders:
		o.t -= dt
		if o.accepted:
			var spot: Vector3 = PLACES[o.place].pos
			var there: bool = o.pos == spot
			o.pos = o.pos.move_toward(spot, 2.0 * dt)
			if not there and o.pos == spot:
				event.emit("arrived", {"name": PLACES[o.place].name})
		if o.t <= 0.0:
			if o.accepted:
				stats.failed += 1
				_send_away(o, 0.0, false)
				event.emit("order_failed", {"name": PLACES[o.place].name})
	orders = orders.filter(func(o: Dictionary) -> bool: return o.t > 0.0)


func _send_away(o: Dictionary, wait: float, happy: bool) -> void:
	leaving.append({"id": o.id, "pos": o.pos, "to": PLACES[o.place].from, "place": o.place, "look": o.look, "plant": o.plant if happy else "", "t": wait, "happy": happy})


func _new_order() -> void:
	# Solo piden plantas que ya sabes cultivar.
	var plant: String = known[rng.randi() % known.size()]
	var qty := rng.randi_range(1, clampi(1 + delivered / 3, 1, 4))
	# Cada comprador, en un sitio distinto. Las primeras entregas, en los más tranquilos.
	var free := range(3 if delivered < 2 else PLACES.size()).filter(func(i: int) -> bool: return not _busy(i))
	if free.is_empty():
		return
	var place: int = free[0] if delivered < 2 else free[rng.randi() % free.size()]
	var pay := int(PLANTS[plant].price * qty * PLACES[place].pay * rng.randf_range(0.95, 1.25) / 50.0) * 50
	orders.append({"id": _next_id, "plant": plant, "qty": qty, "place": place, "pay": pay,
		"accepted": false, "t": OFFER_TIME, "pos": PLACES[place].from, "look": rng.randi()})
	_next_id += 1
	event.emit("order", {"text": "%d × %s" % [qty, PLANTS[plant].name]})


func _busy(place: int) -> bool:
	var here := func(o: Dictionary) -> bool: return o.place == place
	return orders.any(here) or leaving.any(here)


func _tick_cop(dt: float) -> void:
	if cop.is_empty():
		if delivered < 2:
			return
		_next_cop -= dt
		if _next_cop <= 0.0:
			_next_cop = rng.randf_range(70, 130)
			var side := 1.0 if rng.randf() < 0.5 else -1.0
			cop = {"pos": Vector3(Sim.STREET_X * side, 0, Sim.WALK_Z + 0.35), "dir": -side}
			event.emit("cop", {})
	else:
		cop.pos.x += cop.dir * COP_SPEED * dt
		if absf(cop.pos.x) > Sim.STREET_X + 1.0:
			cop = {}


func cop_near(pos: Vector3) -> bool:
	return not cop.is_empty() and cop.pos.distance_to(pos) < COP_SIGHT


## Lo que marca el móvil para un sitio: 0 sin peligro, 1 no se puede vender.
func danger(pos: Vector3) -> float:
	return 0.0 if cop.is_empty() else clampf(1.0 - (cop.pos.distance_to(pos) - COP_SIGHT) / 18.0, 0.0, 1.0)


# Al dormir se olvidan los pedidos y las plantas regadas crecen.
func overnight() -> void:
	orders.clear()
	leaving.clear()
	cop = {}
	_next_order = 15.0
	for p: Dictionary in pots:
		if p.plant != "" and p.growth < 1.0 and p.water > 0.0:
			p.growth = minf(1.0, p.growth + 0.5)


# -------------------------------------------------------------- Acciones ---

func pot_option(i: int, seed_pick: String) -> Dictionary:
	if i >= pot_count():
		return {"action": "", "label": "", "time": 0.0}
	var p: Dictionary = pots[i]
	if p.plant == "":
		if seeds.get(seed_pick, 0) > 0:
			return {"action": "pot_plant", "label": "Plantar %s" % PLANTS[seed_pick].name, "time": 0.8}
		return {"action": "", "label": "Necesitas semillas (ordenador viejo)", "time": 0.0}
	if p.growth >= 1.0:
		return {"action": "pot_pick", "label": "Cosechar %s" % PLANTS[p.plant].name, "time": 0.8}
	if p.water < 0.5:
		return {"action": "pot_water", "label": "Regar", "time": 0.8}
	return {"action": "", "label": "%s, %d %%" % [PLANTS[p.plant].name, int(p.growth * 100)], "time": 0.0}


## Devuelve "" si ha ido bien o el motivo por el que no.
func act(action: String, arg: Variant, sim: Sim) -> String:
	match action:
		"pot_plant":
			if not (arg is Array and arg.size() == 2 and _pot_ok(arg[0]) and arg[1] is String):
				return "Maceta incorrecta"
			if pots[arg[0]].plant != "" or seeds.get(arg[1], 0) < 1:
				return "Ahora no se puede"
			_add(seeds, arg[1], -1)
			pots[arg[0]].merge({"plant": arg[1], "growth": 0.0, "water": 0.0}, true)
			stats.planted += 1
			event.emit("plant", {})
		"pot_water":
			if not _pot_ok(arg) or pots[arg].plant == "":
				return "Ahora no se puede"
			pots[arg].water = 1.0
			event.emit("water", {})
		"pot_pick":
			if not _pot_ok(arg) or pots[arg].plant == "" or pots[arg].growth < 1.0:
				return "Todavía no está lista"
			var plant: String = pots[arg].plant
			if _count(sim.hands.leaves) + YIELD > LEAF_CARRY:
				return "No te caben más hojas: guárdalas en la estantería"
			_add(sim.hands.leaves, plant, YIELD)
			pots[arg].merge({"plant": "", "growth": 0.0, "water": 0.0}, true)
			stats.picked += 1
			_learn(plant)
			event.emit("harvest", {})
		"pack":
			if not arg is String or leaf_total(arg, sim) < 1:
				return "No tienes nada que embolsar"
			if bags_empty < 1:
				return "No te quedan bolsitas"
			if carried(sim) >= CARRY:
				return "Llevas %d bolsas: guárdalas en la estantería" % CARRY
			_add(sim.hands.leaves if sim.hands.leaves.has(arg) else leaves, arg, -1)
			bags_empty -= 1
			_add(sim.hands.bags, arg, 1)
			stats.packed += 1
			event.emit("packed", {})
		"take_bag":
			# arg: planta, o [planta, cuántas]
			var want: Array = arg if arg is Array and arg.size() == 2 and arg[1] is int and arg[1] > 0 else [arg, 1]
			if not want[0] is String or bags.get(want[0], 0) < 1:
				return "No quedan bolsas de esa planta"
			if carried(sim) >= CARRY:
				return "No puedes llevar más de %d bolsas" % CARRY
			var n := mini(want[1], mini(bags[want[0]], CARRY - carried(sim)))
			_add(bags, want[0], -n)
			_add(sim.hands.bags, want[0], n)
			event.emit("take_bag", {})
		"store_bags":
			if sim.hands.bags.is_empty():
				return "No llevas bolsas"
			for k: String in sim.hands.bags:
				_add(bags, k, sim.hands.bags[k])
			sim.hands.bags = {}
			event.emit("take_bag", {})
		"store_leaves":
			if sim.hands.leaves.is_empty():
				return "No llevas hojas"
			for k: String in sim.hands.leaves:
				_add(leaves, k, sim.hands.leaves[k])
			sim.hands.leaves = {}
			event.emit("take_bag", {})
		"cross":
			return _cross(arg)
		"market_cart":
			return _market_cart(arg, sim)
		"market":
			return _market(arg, sim)
		"accept":
			var o := _order(arg)
			if o.is_empty() or o.accepted:
				return "Ese pedido ya no está"
			o.accepted = true
			o.t = DELIVER_TIME
			event.emit("accepted", {"name": PLACES[o.place].name})
		"reject":
			var o := _order(arg)
			if o.is_empty() or o.accepted:
				return "Ese pedido ya no está"
			orders.erase(o)
		"deliver":
			return _deliver(arg, sim)
		_:
			return "Acción desconocida"
	return ""


static func carried(sim: Sim) -> int:
	return _count(sim.hands.bags)


static func _count(d: Dictionary) -> int:
	var n := 0
	for k: String in d:
		n += d[k]
	return n


## Hojas de una planta entre las que llevas y las de la estantería.
func leaf_total(plant: String, sim: Sim) -> int:
	return leaves.get(plant, 0) + sim.hands.leaves.get(plant, 0)


## Cuántas bolsas de esa planta faltan por coger para los pedidos aceptados.
func bags_needed(plant: String, sim: Sim) -> int:
	var n := 0
	for o in orders:
		if o.accepted and o.plant == plant:
			n += o.qty
	return maxi(0, n - sim.hands.bags.get(plant, 0))


func _pot_ok(i: Variant) -> bool:
	return i is int and i >= 0 and i < pot_count()


func _order(id: Variant) -> Dictionary:
	for o in orders:
		if id is int and o.id == id:
			return o
	return {}


static func _add(d: Dictionary, k: String, n: int) -> void:
	d[k] = d.get(k, 0) + n
	if d[k] <= 0:
		d.erase(k)


func _learn(plant: String) -> void:
	if not known.has(plant):
		known.append(plant)
		event.emit("discovered", {"name": PLANTS[plant].name, "fx": PLANTS[plant].fx})


## Planta que sale al cruzar dos, o "" si no combinan.
static func hybrid(a: String, b: String) -> String:
	for k: String in PLANTS:
		if PLANTS[k].has("from") and PLANTS[k].from.has(a) and PLANTS[k].from.has(b) and a != b:
			return k
	return ""


func _cross(arg: Variant) -> String:
	if not (arg is Array and arg.size() == 2 and arg[0] is String and arg[1] is String):
		return "Elige dos plantas"
	var result := hybrid(arg[0], arg[1])
	if result == "":
		return "Esas dos no combinan"
	for k: String in arg:
		if leaves.get(k, 0) < CROSS_LEAVES:
			return "Necesitas %d hojas de cada planta en la estantería" % CROSS_LEAVES
	for k: String in arg:
		_add(leaves, k, -CROSS_LEAVES)
	_add(seeds, result, 2)
	event.emit("crossed", {"name": PLANTS[result].name if known.has(result) else "una semilla desconocida"})
	return ""


func seed_for_sale(plant: String) -> bool:
	return PLANTS[plant].has("seed") and delivered >= PLANTS[plant].cred


## Precio de un artículo del mercado o de una semilla ("seed:azul"). -1 si no se vende.
func cost(item: String) -> int:
	if item.begins_with("seed:"):
		var k := item.trim_prefix("seed:")
		return PLANTS[k].seed if PLANTS.has(k) and seed_for_sale(k) else -1
	if not MARKET.has(item):
		return -1
	if MARKET[item].has("stock"):
		return MARKET[item].cost[0]
	return MARKET[item].cost[up[item]] if up[item] < MARKET[item].cost.size() else -1


# Se paga primero con el dinero sucio y, si no llega, con el limpio.
func _market(item: Variant, sim: Sim, quiet := false) -> String:
	if not item is String:
		return "Ese producto no existe"
	var c := cost(item)
	if c < 0:
		return "Eso no está a la venta"
	if cash + sim.money < c:
		return "Te faltan %s" % Sim.euros(c - cash - sim.money)
	var dirty := mini(cash, c)
	cash -= dirty
	sim.money -= c - dirty
	sim.today.spent += c - dirty
	if item.begins_with("seed:"):
		_add(seeds, item.trim_prefix("seed:"), 1)
	elif item == "bags":
		bags_empty += 10
	else:
		up[item] += 1
	if not quiet:
		event.emit("market", {"phone": item == "phone"})
	return ""


## Total de un carrito {artículo: cantidad}, o -1 si pide algo imposible.
func cart_total(cart: Dictionary) -> int:
	var total := 0
	for item: Variant in cart:
		if not item is String or not cart[item] is int or cart[item] < 1 or cart[item] > 99 or cost(item) < 0:
			return -1
		if item.begins_with("seed:") or MARKET[item].has("stock"):
			total += cost(item) * cart[item]
			continue
		if up[item] + cart[item] > MARKET[item].cost.size():
			return -1
		for k in cart[item]:
			total += MARKET[item].cost[up[item] + k]
	return total


# Todo o nada: si no llega el dinero, no se compra nada.
func _market_cart(cart: Variant, sim: Sim) -> String:
	if not cart is Dictionary or cart.is_empty():
		return "No has elegido nada"
	var total := cart_total(cart)
	if total < 0:
		return "Hay algo que no se puede comprar"
	if total > cash + sim.money:
		return "Te faltan %s" % Sim.euros(total - cash - sim.money)
	for item: String in cart:
		for k in cart[item]:
			_market(item, sim, true)
	event.emit("market", {"phone": cart.has("phone")})
	return ""


func _deliver(id: Variant, sim: Sim) -> String:
	var o := _order(id)
	if o.is_empty() or not o.accepted:
		return "Aquí no hay nadie esperando"
	if o.pos.distance_to(PLACES[o.place].pos) > 0.3:
		return "Todavía está llegando"
	if sim.hands.bags.get(o.plant, 0) < o.qty:
		return "Tienes que llevar encima %d × %s" % [o.qty, PLANTS[o.plant].name]
	_add(sim.hands.bags, o.plant, -o.qty)
	_send_away(o, TAKE_TIME + SHOW_TIME, true)
	orders.erase(o)
	if cop_near(o.pos):
		var fine := cash / 5
		cash -= fine
		stats.caught += 1
		event.emit("caught", {"fine": fine})
		return ""
	cash += o.pay
	delivered += 1
	sim.today.dirty += o.pay
	event.emit("delivered", {"amount": o.pay})
	return ""


## Al servir una limonada, parte del dinero sucio pasa por la caja del puesto.
func launder(limit := LAUNDER) -> int:
	var n := mini(cash, mini(LAUNDER, limit))
	cash -= n
	stats.laundered += n
	return n


## Qué conviene embolsar: primero lo que falta para los pedidos aceptados.
func pack_choice(held := {}) -> String:
	var all := leaves.duplicate()
	for k: String in held:
		_add(all, k, held[k])
	for o in orders:
		if o.accepted and bags.get(o.plant, 0) < o.qty and all.get(o.plant, 0) > 0:
			return o.plant
	var best := ""
	for k: String in all:
		if best == "" or all[k] > all[best]:
			best = k
	return best


func goal(sim: Sim) -> String:
	if stats.planted == 0: return "Planta una semilla del abuelo en una maceta"
	if stats.picked == 0: return "Riega la planta y espera a que crezca"
	if stats.packed == 0 and not sim.hands.leaves.is_empty(): return "Guarda las hojas en su estantería"
	if stats.packed == 0: return "Mete las hojas en bolsitas en la mesa"
	if delivered == 0:
		if orders.is_empty(): return "Espera un pedido en el ordenador viejo"
		if not orders.any(func(o: Dictionary) -> bool: return o.accepted): return "Acepta el pedido en el ordenador viejo"
		var o: Dictionary = orders.filter(func(x: Dictionary) -> bool: return x.accepted)[0]
		if sim.hands.bags.get(o.plant, 0) < o.qty: return "Coge de la estantería %d × %s" % [o.qty, PLANTS[o.plant].name]
		return "Entrega el pedido: %s" % PLACES[o.place].name
	if stats.laundered == 0: return "Dinero sucio: sirve limonadas para blanquearlo"
	if known.size() < 2: return "Compra semillas de Risa Verde en el ordenador viejo"
	if known.size() < 3: return "Cruza Nube Azul y Risa Verde en la mesa de cruces"
	if known.size() < PLANTS.size(): return "Completa el álbum: %d de %d plantas" % [known.size(), PLANTS.size()]
	return "¡Álbum completo! El abuelo estaría orgulloso"


# --------------------------------------------------------------- Guardado ---

const SAVED: Array[String] = ["cash", "bags_empty", "seeds", "leaves", "bags", "known", "delivered", "up", "stats", "pots"]


func to_dict() -> Dictionary:
	var d := {}
	for k in SAVED:
		var v: Variant = get(k)
		d[k] = v.duplicate(true) if v is Dictionary or v is Array else v
	return d


func valid(d: Variant) -> bool:
	if not d is Dictionary:
		return false
	for k in SAVED:
		if typeof(d.get(k)) != typeof(get(k)):
			return false
	for k in ["seeds", "leaves", "bags"]:
		for plant: Variant in d[k]:
			if not PLANTS.has(plant):
				return false
	return d.pots.size() == pots.size() and d.pots.all(func(p: Variant) -> bool: return p is Dictionary and (p.get("plant") == "" or PLANTS.has(p.get("plant"))))


func from_dict(d: Dictionary) -> void:
	for k in SAVED:
		if k in ["up", "stats"]:
			get(k).merge(d[k], true)
		else:
			set(k, d[k].duplicate(true) if d[k] is Dictionary or d[k] is Array else d[k])
