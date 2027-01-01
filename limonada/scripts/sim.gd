class_name Sim
extends RefCounted
## Reglas del juego. No sabe nada de gráficos ni de teclado: solo avanza con
## tick() y cambia con act(). En multijugador la ejecutará solo el anfitrión.
## El dinero va siempre en céntimos (int) para no arrastrar decimales.

signal event(kind: String, data: Dictionary)

const SAVE_VERSION := 15

# --- Equilibrio ---
const DAY_TIME := 900.0  # segundos con la calle abierta, de 9 a 21 h
const GROW_TIME := 35.0
const FRUIT_TIME := 8.0
const MAX_RIPE := 5
const DRY_TIME := 70.0
const BUG_EVERY := 80.0
const BUG_GROW := 30.0
const BUG_EAT := 6.0
const BUG_GRACE := 150.0
const SPRAY_PROTECT := 45.0
const LEMONS_PER_GLASS := 2
const JUICER_TIME := 3.0
const CUSTOMER_EVERY := 9.0
const FIRST_CUSTOMER := 1.0  # tras exprimir la primera limonada; más unos 17 s andando
const EASY_SERVES := 12  # los primeros clientes llegan más espaciados
const PATIENCE := 45.0
const MAX_QUEUE := 5
const TAKE_TIME := 1.0  # el cliente alarga la mano y coge el vaso
const REACT_TIME := 1.3
const CROWD: Array[float] = [1.0, 1.2, 1.5, 2.0]  # clientes según la mejora del puesto
const CARRY: Array[int] = [5, 12, 30]  # limones que caben en las manos, la cesta o la mochila
const THIEF_AFTER := 20  # clientes servidos
const THIEF_GAP: Array[float] = [1.0, 3.5, 8.0]  # nivel 3 (alarma): no vienen
const FEE := 300  # transporte de las compras por internet
const FAMILY_AFTER: Array[int] = [10, 45]  # limonadas servidas para cada conversación con papá
const FAMILY: Array[int] = [1500, 3500]
const DREAM := 150000  # mudarte a la casa de al lado, con el negocio entero
# Limonada especial: cada bolsa da para unas cuantas, y a la policía no le hace gracia.
const SPECIAL_AFTER := 4  # entregas
const SPECIAL_GLASSES := 5
const SPECIAL_MAX := 40
const SPECIAL_CROWD := 1.3
const BUST_AT := 7.0  # metros
const BUST_FINE := 20000
const PICKER_SPEED := 2.6
const PICKER_TIME := 1.2
const PICKER_LOAD := 12  # limones que junta antes de volver al cajón
# Para tu casa. place: "in" dentro, "out" en el jardín.
const HOME := {
	# size: hueco en el suelo (ancho, fondo). wall: va en la pared. flat: se puede pisar.
	"bed": {"name": "Cama de verdad", "desc": "Adiós al colchón. Si duermes en casa, tu fama sube 0,2 cada mañana.", "cost": 6000, "place": "in", "model": "cama", "size": Vector2(1.72, 2.12)},
	"sofa": {"name": "Sofá de cuero", "desc": "Tres plazas, algo gastado.", "cost": 7000, "place": "in", "model": "sofa", "size": Vector2(2.1, 0.95)},
	"armchair": {"name": "Sillón", "desc": "A juego con el sofá.", "cost": 3500, "place": "in", "model": "sillon", "size": Vector2(0.98, 0.95)},
	"coffee": {"name": "Mesa de centro", "desc": "Con revistas que nadie lee.", "cost": 2000, "place": "in", "model": "mesita", "size": Vector2(1.1, 0.6)},
	"tv": {"name": "Tele con mueble", "desc": "Se enciende y se apaga.", "cost": 12000, "place": "in", "model": "tele", "size": Vector2(1.7, 0.46)},
	"rug": {"name": "Alfombra", "desc": "Esta no esconde nada. De momento.", "cost": 2500, "place": "in", "model": "alfombra", "size": Vector2(2.6, 1.8), "flat": true},
	"lamp": {"name": "Lámpara de pie", "desc": "Da luz de verdad.", "cost": 2000, "place": "in", "model": "lampara", "size": Vector2(0.4, 0.4)},
	"plants": {"name": "Planta", "desc": "De las legales.", "cost": 1000, "place": "in", "model": "planta", "size": Vector2(0.5, 0.5)},
	"table": {"name": "Mesa de comedor", "desc": "Para comer sentado, como un adulto.", "cost": 4000, "place": "in", "model": "mesa", "size": Vector2(1.5, 0.85)},
	"chair": {"name": "Silla", "desc": "Compra las que quieras.", "cost": 800, "place": "in", "model": "silla", "size": Vector2(0.46, 0.5)},
	"kitchen": {"name": "Cocina", "desc": "Mamá ya no tiene que traerte táperes.", "cost": 12000, "place": "in", "model": "cocina", "size": Vector2(2.44, 0.68)},
	"fridge": {"name": "Nevera", "desc": "Con notas en la puerta.", "cost": 5000, "place": "in", "model": "nevera", "size": Vector2(0.76, 0.74)},
	"books": {"name": "Librería", "desc": "Algún libro caerá.", "cost": 4000, "place": "in", "model": "libreria", "size": Vector2(1.14, 0.34)},
	"shelf": {"name": "Estante", "desc": "Va colgado en la pared.", "cost": 1200, "place": "in", "model": "estante", "size": Vector2(1.0, 0.25), "wall": true},
	"dresser": {"name": "Cómoda", "desc": "Seis cajones y una foto.", "cost": 3000, "place": "in", "model": "comoda", "size": Vector2(1.14, 0.54)},
	"pictures": {"name": "Cuadro", "desc": "Un paisaje que no es de aquí.", "cost": 900, "place": "in", "model": "cuadro", "size": Vector2(0.92, 0.1), "wall": true},
	"neon": {"name": "Neón de limón", "desc": "Para la pared. Brilla.", "cost": 4500, "place": "in", "model": "neon", "size": Vector2(0.86, 0.1), "wall": true},
	"fish": {"name": "Acuario", "desc": "Tres peces que no te piden nada.", "cost": 9000, "place": "in", "model": "acuario", "size": Vector2(1.2, 0.46)},
	"arcade": {"name": "Máquina recreativa", "desc": "Con cuatro juegos. La que no te compraron de pequeño.", "cost": 20000, "place": "in", "model": "recreativa", "size": Vector2(0.72, 0.82)},
	"guitar": {"name": "Guitarra y ampli", "desc": "Los vecinos ya lo saben.", "cost": 6000, "place": "in", "model": "guitarra", "size": Vector2(0.56, 0.5)},
	"bar": {"name": "Mueble bar", "desc": "Aquí la limonada se sirve en copa.", "cost": 9000, "place": "in", "model": "bar", "size": Vector2(1.4, 0.56)},
	"billiard": {"name": "Billar", "desc": "Juega solo o contra Rulo. Ocupa medio salón.", "cost": 25000, "place": "in", "model": "billar", "size": Vector2(2.42, 1.36)},
	"desk": {"name": "Escritorio con portátil", "desc": "Para llevar el negocio desde casa.", "cost": 0, "place": "gift", "model": "escritorio", "size": Vector2(1.26, 0.64)},
	"gnome": {"name": "Gnomo", "desc": "Vigila el jardín. O eso dice.", "cost": 1000, "place": "out", "icon": "gnomo"},
	"bbq": {"name": "Barbacoa", "desc": "En el jardín de atrás. En las fiestas, los invitados piden hamburguesas.", "cost": 7000, "place": "out", "icon": "barbacoa"},
	"pool": {"name": "Piscina", "desc": "En el jardín de atrás, con agua de verdad: te puedes bañar. Y con ella puedes montar fiestas.", "cost": 30000, "place": "out", "icon": "piscina"},
	"car": {"name": "Coche", "desc": "Para presumir en la puerta.", "cost": 60000, "place": "out", "icon": "coche2"},
}
# Estilo del puesto: solo uno a la vez, y cada uno atrae de una manera.
const STYLES := {
	"playa": {"name": "Playa", "desc": "Sombrilla y arena. La gente espera más tranquila: un 40 % más de paciencia.", "cost": 12000},
	"retro": {"name": "Retro", "desc": "Con gramola. Se sienten generosos: pagan hasta un 15 % más.", "cost": 15000},
	"fiesta": {"name": "Fiesta", "desc": "Globos por todas partes. Viene un 25 % más de gente.", "cost": 15000},
	"magico": {"name": "Bosque mágico", "desc": "Setas gigantes. La limonada especial se paga un 30 % mejor.", "cost": 20000},
}
# Ropa y juguetes. slot: cabeza, cara, cuerpo o mano. Solo una cosa en cada sitio.
const CLOTHES := {
	"gorra": {"name": "Gorra de limón", "desc": "Uniforme oficial.", "cost": 1500, "slot": "head"},
	"paja": {"name": "Sombrero de paja", "desc": "De persona que madruga.", "cost": 2500, "slot": "head"},
	"corona": {"name": "Corona", "desc": "Rey de la limonada. Humildad ante todo.", "cost": 40000, "slot": "head"},
	"gafas": {"name": "Gafas de fiesta", "desc": "No se ve nada, pero mola.", "cost": 3000, "slot": "face"},
	"limon": {"name": "Traje de limón", "desc": "Llama tanto la atención que viene un 10 % más de gente.", "cost": 9000, "slot": "body"},
	"pistola_agua": {"name": "Pistola de agua", "desc": "Riega de lejos y moja a quien quieras. Con la tecla de la patada.", "cost": 6000, "slot": "hand"},
	"bate": {"name": "Bate de goma", "desc": "Como la patada, pero salen volando.", "cost": 8000, "slot": "hand"},
}
const ROOM := Vector2(10, 8)  # tamaño de la casa por dentro
const DOOR := Vector2(3.6, 3.3)  # delante de la puerta no se ponen muebles
const MOST_FURNITURE := 60
const HOME_FAME := 0.13  # fama mínima que da cada cosa de la casa
const SLEEP_FROM := 18.0  # hora a la que ya puedes terminar el día
const CRATE_MAX := 150  # limones que caben junto a la mesa
const BOX_LEMONS := 100
const STORE_MAX := 12  # cajas en las estanterías del trastero
const BOX_SALE := 2200
const BOX_DROP := 200  # cada caja vendida el mismo día vale 2 € menos
const BOX_LEAST := 800
const LOW_PRICE := 120  # lo que paga el cliente más tacaño, y abajo el más generoso
const HIGH_PRICE := 380
# Cosas que pasan de vez en cuando: [duración, clientes].
const HAPPENINGS := {"calor": [90.0, 1.8], "turistas": [40.0, 1.0], "vip": [30.0, 1.0], "lluvia": [80.0, 0.6]}
# Encargos por carta. kind: "" limonada normal, un sabor (número de bancal) o "box" cajas de limones.
const JOB_AFTER := 15  # limonadas servidas
const JOB_OFFERS := 3
const JOB_ACTIVE := 2
const JOB_KEEP := 5  # limonadas que se quedan siempre en la mesa al apartar solas
const LETTERS := [
	["Marta y Luis", "Nos casamos y el vino nos parece muy visto. Queremos brindar con limonada."],
	["Colegio Las Moreras", "Es la fiesta de fin de curso. Son muchos, son pequeños y tienen sed."],
	["Club de petanca", "Final del torneo. El año pasado dimos agua y casi hay heridos."],
	["Oficina de Correos", "Hoy se nos ha roto el aire acondicionado. Socorro."],
	["La abuela Remedios", "Vienen los nietos. Todos. A la vez."],
	["Gimnasio Titán", "Nuestros socios piden algo natural. No les diga que lleva azúcar."],
	["Cine de verano", "Ponen una del desierto y prevemos mucha sed."],
	["Asociación de vecinos", "Reunión de tres horas sobre los contenedores. Hace falta moral."],
]
const LEMON_BOX := "caja de limones"
# Lo que hay que llevar a la tienda al comprarla.
const MOVE := {"mv_portatil": "el portátil", "mv_vasos": "los vasos y las jarras", "mv_cocina": "los cuchillos y el exprimidor", "mv_abuelo": "las fotos del abuelo"}
const MOVERS := 6000
const STAFF := {
	"picker": {"name": "Jardinero", "desc": "Recoge los limones, los guarda en cajas y echa insecticida (del tuyo). Si no cabe nada más, vende la caja por 8 €. Si faltan limones en la mesa, trae una caja del trastero. No riega.", "hire": 6000, "wage": 2000},
	"seller": {"name": "Vendedora", "desc": "Atiende la cola mientras haya limonada.", "hire": 8000, "wage": 3000},
}

# Formación: se paga por oficio y mejora a todos los que lo tienen, también a los que vengan.
const TRAIN := {
	"picker": [6000, 12000, 20000, 32000],
	"seller": [5000, 10000, 18000, 28000],
	"helper": [8000, 15000, 25000, 40000],
}
const LEVEL_SPEED := 0.2  # más rápido por nivel
const LEVEL_LOAD := 4  # limones de más que carga un jardinero por nivel

# --- Lugares (metros). La calle está hacia +z ---
const PLOTS: Array[Vector3] = [
	Vector3(-1.6, 0, 4.9), Vector3(-3.7, 0, 4.9), Vector3(-1.6, 0, 2.8), Vector3(-3.7, 0, 2.8),
	Vector3(-5.8, 0, 4.9), Vector3(-5.8, 0, 2.8), Vector3(-7.9, 0, 4.9), Vector3(-7.9, 0, 2.8),
	# Las ocho de más que tiene el jardín de tu casa
	Vector3(-1.6, 0, 0.7), Vector3(-3.7, 0, 0.7), Vector3(-1.6, 0, -1.4), Vector3(-3.7, 0, -1.4),
	Vector3(-5.8, 0, 0.7), Vector3(-5.8, 0, -1.4), Vector3(-7.9, 0, 0.7), Vector3(-7.9, 0, -1.4)]
const FIRST := 8  # parcelas del jardín de tus padres
const STAND := Vector3(2.4, 0, 7.55)
const HERBS: Array[Vector3] = [Vector3(7.1, 0, 5.2), Vector3(8.2, 0, 5.2), Vector3(9.3, 0, 5.2)]
const HERB_NAMES: Array[String] = ["menta", "fresas", "frambuesas"]
const HERB_GROW := 70.0
const HERB_GLASSES := 20
const CRATE := Vector3(4.15, 0, 7.45)
const CHEST := Vector3(0.45, 0, 1.2)  # baúl con las herramientas del huerto
const SHED_FRONT := Vector3(5.6, 0, -0.65)
const SHELF := Vector3(5.72, 0, 5.3)
const SELLER_AT := Vector3(2.4, 0, 6.75)
const QUEUE_Z := 8.75
const WALK_Z := 9.65
const WALK_SPEED := 1.5
const STREET_X := 28.0
const START_MONEY := 1500
const TRUCK_STOP := 7.2
const TRUCK_FAR := 62.0
const DROP := Vector3(5.6, 0, 7.75)
const GATE: Array[Vector3] = [Vector3(0.35, 0, 8.9), Vector3(0.25, 0, 6.5)]
const SHOPS := {
	"jardin": {"name": "La Regadera", "pos": Vector3(3.5, 0, 24.2), "turn": PI},
	"hogar": {"name": "Hogar y Vasos", "pos": Vector3(29.5, 0, 3.4), "turn": 0.0},
}

# dest: dónde se coloca al abrir la caja. shop: en qué tienda de la calle se vende.
const SHOP := {
	"sapling": {"tab": "Plantas", "shop": "jardin", "dest": "garden", "name": "Limonero", "desc": "Va al baúl del huerto. Da limones hasta que lo cortes.", "cost": [300], "stock": 1},
	"spray": {"tab": "Plantas", "shop": "jardin", "dest": "garden", "name": "Insecticida", "desc": "Mata los bichos al instante y protege el árbol 45 segundos. Trae 5 usos.", "cost": [250], "stock": 5},
	"plot": {"tab": "Plantas", "shop": "jardin", "dest": "garden", "name": "Parcela de huerto", "desc": "Se guarda en el baúl y la montas donde tú quieras.", "cost": [800, 1400, 2200, 3200, 4500, 6000]},
	"plot2": {"tab": "Plantas", "shop": "jardin", "dest": "garden", "needs": "flat", "name": "Más parcelas", "desc": "Otra parcela para el jardín de tu casa. Se monta desde el baúl.", "cost": [3000, 4000, 5000, 6000, 7000, 8000]},
	"basket": {"tab": "Plantas", "shop": "jardin", "dest": "shelf", "levels": ["Cesta", "Mochila"], "descs": ["Llevas 12 limones a la vez, en lugar de 5.", "Llevas 30 limones a la vez."], "cost": [800, 3500]},
	"can": {"tab": "Riego", "shop": "jardin", "dest": "garden", "name": "Regadera grande", "desc": "El agua dura el doble.", "cost": [2000]},
	"sprinkler": {"tab": "Riego", "shop": "jardin", "dest": "garden", "name": "Riego automático", "desc": "No tienes que regar más el huerto.", "cost": [7000]},
	"cups": {"tab": "Puesto", "shop": "hogar", "dest": "shelf", "name": "Vasos", "desc": "10 vasos. Gastas uno por limonada.", "cost": [150], "stock": 10},
	"juicer": {"tab": "Puesto", "shop": "hogar", "dest": "table", "name": "Exprimidora", "desc": "Hace una limonada cada 3 segundos, sola, con los limones del cajón.", "cost": [3000]},
	"sign": {"tab": "Puesto", "shop": "hogar", "dest": "table", "levels": ["Pizarras", "Toldo", "Luces"], "descs": ["+20 % de clientes.", "+50 % de clientes en total.", "El doble de clientes en total."], "cost": [2500, 6000, 14000]},
	"flavor": {"tab": "Plantas", "shop": "jardin", "dest": "garden", "levels": ["Bancal de menta", "Bancal de fresas", "Bancal de frambuesas"], "descs": ["Crece solo en tu jardín. Cada cosecha da sabor a 20 limonadas, y la gente paga hasta un 20 % más.", "Otro sabor: con los dos, pagan hasta un 40 % más.", "Con los tres sabores, pagan hasta un 60 % más."], "cost": [1800, 4500, 9000]},
	"fence": {"tab": "Seguridad", "shop": "hogar", "dest": "garden", "levels": ["Valla", "Cámaras", "Alarma"], "descs": ["Vienen muchos menos ladrones, pero más espabilados.", "Casi nadie se atreve a entrar.", "No vuelve a venir ningún ladrón."], "cost": [2500, 5000, 9000]},
}

var rng := RandomNumberGenerator.new()
var started := false
var time := 0.0
var day := 1
var day_t := 0.0
var today := {}
var money := 0
var price := 150
var lemons := 0  # en el cajón
var cups := 0
var glasses := 0
var spray := 0
var saplings := 0
var rep := 1.0
var family := 0
var has_key := false
var shed_open := false
var rug_moved := false
var store := 0  # cajas de 100 limones en el trastero
var flat := false  # ya te has mudado a tu casa
var special := {"plant": "", "left": 0, "on": false}  # jarra especial del puesto
var home := {}  # lo comprado de HOME: {clave: true}
var shipped := 0  # envíos de hoy: el primero es gratis
var hatch_open := false
var up := {"kit": 0, "plot": 0, "plot2": 0, "can": 0, "sign": 0, "juicer": 0, "fence": 0, "sprinkler": 0, "basket": 0, "flavor": 0}
var stats := {"harvested": 0, "squeezed": 0, "served": 0, "lost": 0, "earned": 0, "watered": 0, "planted": 0, "stolen": 0, "kicked": 0}
var plots: Array[Dictionary] = []
var herbs: Array = []  # bancales de sabores: {growth, stock}; stock son limonadas con sabor
var style := ""  # estilo puesto ahora
var styles := {}  # estilos comprados
var closet := {}  # ropa y juguetes comprados
var wear := {"head": "", "face": "", "body": "", "hand": ""}
var jobs: Array = []  # {id, who, text, kind, n, given, pay, days, until, accepted, auto}
var staff := {"picker": 0, "seller": 0}  # cuántos hay de cada
# Lo que lleva el jugador. Con más jugadores habrá uno por persona.
var hands := {"tool": "", "lemons": 0, "box": {}, "bags": {}, "leaves": {}}
var boxes: Array = []  # {id, pos, items} en el suelo
var parcels: Array = []  # cajas pagadas que aún no han llegado
var cellar: Cellar
var furni: Array = []  # muebles: {id, k, x, y, z, r, on, lit}
var rival: Rival
var shop: Store  # el local de enfrente
var party: Party = null  # fiesta en marcha
var party_day := 0  # último día que hubo una

# Personas y vehículos: no se guardan, vuelven a aparecer solos.
var customers: Array[Dictionary] = []
var thief := {}
var truck := {}
var happening := {}
var _next_happening := 200.0
var levels := {"picker": 1, "seller": 1, "helper": 1}
var seller := {"pos": SELLER_AT, "state": "idle", "t": 0.0}
var pickers: Array[Dictionary] = []
var _next_id := 1
var _next_customer := FIRST_CUSTOMER
var _next_thief := 40.0
var _next_truck := 0.0
var _juicer_t := 0.0


func _init(seed_value := -1) -> void:
	if seed_value >= 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	cellar = Cellar.new(rng)
	rival = Rival.new(rng)
	shop = Store.new(rng)
	shop.event.connect(func(kind: String, data: Dictionary) -> void: event.emit(kind, data))
	cellar.rival = rival
	rival.event.connect(_on_rival)
	cellar.event.connect(func(kind: String, data: Dictionary) -> void: event.emit(kind, data))
	today = _new_log()
	for i in 3:
		herbs.append({"growth": 0.0, "stock": HERB_GLASSES})
	for i in 4:
		pickers.append({"pos": CRATE + Vector3(0.7 + 0.5 * i, 0, -0.9), "state": "idle", "plot": -1, "t": 0.0, "load": 0, "path": []})
	for i in PLOTS.size():
		plots.append({"owned": i < 2, "planted": false, "growth": 0.0, "water": 0.0,
			"ripe": 0, "fruit_t": 0.0, "bugs": 0.0, "eat_t": 0.0, "protect": 0.0})


## Punto de una tienda, medido desde su centro y mirando a la calle.
static func shop_point(k: String, local: Vector3) -> Vector3:
	return SHOPS[k].pos + local.rotated(Vector3.UP, SHOPS[k].turn)


static func _new_log() -> Dictionary:
	return {"served": 0, "sales": 0, "loose": 0, "laundered": 0, "spent": 0, "lost": 0, "stolen": 0, "dirty": 0, "boxes": 0}


# ---------------------------------------------------------------- Avance ---

func tick(dt: float) -> void:
	if not started:
		return
	time += dt
	var was_open := not is_night()
	day_t += dt
	if was_open and is_night():
		event.emit("night", {})
	for i in plots.size():
		_tick_plot(i, dt)
	for i: int in up.flavor:
		herbs[i].growth = minf(1.0, herbs[i].growth + dt / HERB_GROW)
	if _stranded():
		saplings += 1
		event.emit("rescue", {})
	if shop.owned:
		# Lo que se recoge en casa va al almacén del local.
		if lemons > 0:
			shop.add_lemons(lemons, self)
			lemons = 0
		shop.tick(dt, self)
	else:
		_tick_juicer(dt)
	_tick_jobs()
	if party:
		party.tick(dt, self)
		if party.over:
			_end_party()
	rival.tick(dt, self)
	_tick_happening(dt)
	_tick_customers(dt)
	_tick_thief(dt)
	_tick_truck(dt)
	_tick_staff(dt)
	if hatch_open:
		cellar.helper_speed = work_speed("helper")
		cellar.tick(dt, special.on)
		_tick_special()
		_bank(cellar.wash_step(dt))


func is_night() -> bool:
	return day_t >= DAY_TIME


func hour() -> float:
	return 9.0 + 12.0 * minf(1.0, day_t / DAY_TIME)


# Sin árboles y sin dinero para uno no habría forma de seguir.
func _stranded() -> bool:
	if saplings > 0 or in_transit("sapling") > 0 or money + (lemons + hands.lemons) / 5 * 100 + glasses * price >= SHOP.sapling.cost[0]:
		return false
	return not plots.any(func(p: Dictionary) -> bool: return p.planted)


func _tick_plot(i: int, dt: float) -> void:
	var p := plots[i]
	if not p.planted:
		return
	if up.sprinkler > 0:
		p.water = 1.0
	else:
		p.water = maxf(0.0, p.water - dt / (DRY_TIME * (1 + up.can) * (2.0 if cellar.safe_open else 1.0)))
	p.protect = maxf(0.0, p.protect - dt)
	var speed := 1.0 if p.water > 0.0 else 0.0
	if p.bugs > 0.0:
		speed *= 0.4
	if p.growth < 1.0:
		p.growth = minf(1.0, p.growth + dt * speed / GROW_TIME)
	elif p.ripe < MAX_RIPE:
		p.fruit_t += dt * speed
		if p.fruit_t >= FRUIT_TIME:
			p.fruit_t = 0.0
			p.ripe += 1
	if p.bugs > 0.0:
		p.bugs = minf(1.0, p.bugs + dt / BUG_GROW)
		if p.bugs >= 1.0:
			p.eat_t += dt
			if p.eat_t >= BUG_EAT:
				p.eat_t = 0.0
				# La planta nunca muere: así nadie se queda atascado sin dinero.
				if p.ripe > 0:
					p.ripe -= 1
				else:
					p.growth = maxf(0.4, p.growth - 0.1)
	elif time > BUG_GRACE and p.protect <= 0.0 and p.growth > 0.3 and rng.randf() < dt / BUG_EVERY:
		p.bugs = 0.05
		p.eat_t = 0.0
		event.emit("bugs", {"plot": i})


func _tick_juicer(dt: float) -> void:
	if not juicer_running():
		_juicer_t = 0.0
		return
	_juicer_t += dt
	if _juicer_t >= JUICER_TIME:
		_juicer_t = 0.0
		_squeeze(true)


func juicer_running() -> bool:
	return up.juicer > 0 and lemons >= LEMONS_PER_GLASS and cups > 0


func _tick_happening(dt: float) -> void:
	if not happening.is_empty():
		happening.t -= dt
		if happening.kind == "lluvia":
			for p in plots:
				if p.planted:
					p.water = 1.0
		if happening.t <= 0.0:
			happening = {}
		return
	if stats.served < 8 or is_night() or day_t > DAY_TIME - 100.0:
		return
	_next_happening -= dt
	if _next_happening <= 0.0:
		_next_happening = rng.randf_range(170, 280)
		start_happening(HAPPENINGS.keys()[rng.randi() % HAPPENINGS.size()])


func start_happening(kind: String) -> void:
	happening = {"kind": kind, "t": HAPPENINGS[kind][0]}
	if shop.owned and kind in ["turistas", "vip"]:
		for i in 6 if kind == "turistas" else 1:
			shop._spawn(self, 1.3, kind == "vip")
			shop.clients[-1].pos.x += i * 1.3 * shop.clients[-1].side
	elif kind == "turistas":
		for i in 6:
			_add_customer(-1.0, i * 1.3, 1.3)
	elif kind == "vip":
		_add_customer(1.0, 0.0, 9.0)
		customers[-1].vip = true
	event.emit("happening", {"kind": kind})


func _retro() -> float:
	return 1.15 if style == "retro" else 1.0


func _new_job() -> void:
	var letter: Array = LETTERS[rng.randi() % LETTERS.size()]
	if jobs.any(func(j: Dictionary) -> bool: return j.who == letter[0]):
		return
	var big: int = 0 if stats.served < 60 else 1 if stats.served < 250 else 2
	var n: int = [[15, 20], [20, 30, 40], [40, 60, 80]][big][rng.randi() % [2, 3, 3][big]]
	var kind := ""
	var each := top_price() * 0.75
	if shed_open and rng.randf() < 0.2:
		kind = "box"
		n = rng.randi_range(2, 3 + big)
		each = BOX_SALE * 1.35
	elif shop.owned and shop.known.size() > 1 and rng.randf() < 0.6:
		kind = shop.known[1 + rng.randi() % (shop.known.size() - 1)]
		each = shop.price[kind] * 0.9
	elif up.flavor > 0 and not shop.owned and rng.randf() < 0.4:
		kind = str(rng.randi() % up.flavor)
		each *= 1.3
	jobs.append({"id": _next_id, "who": letter[0], "text": letter[1], "kind": kind, "n": n, "given": 0, "pay": int(n * each / 500.0) * 500,
		"days": rng.randi_range(1, 2 + int(n >= 40)), "until": 0, "accepted": false, "auto": false})
	_next_id += 1
	event.emit("letter", {"who": letter[0]})


## Qué piden, en palabras.
static func job_what(j: Dictionary) -> String:
	if j.kind == "box":
		return "%d cajas de limones" % j.n
	if Store.PRODUCTS.has(j.kind):
		return "%d × %s" % [j.n, Store.PRODUCTS[j.kind].short]
	return "%d limonadas%s" % [j.n, "" if j.kind == "" else " de " + HERB_NAMES[int(j.kind)]]


## Cuánto se puede apartar ahora para un encargo.
func job_ready(j: Dictionary) -> int:
	var left: int = j.n - j.given
	if j.kind == "box":
		return mini(left, store + shop.lemons / BOX_LEMONS)
	if Store.PRODUCTS.has(j.kind):
		return mini(left, shop.stock[j.kind])
	if shop.owned:
		return mini(left, glasses)
	return mini(left, glasses if j.kind == "" else mini(glasses, herbs[int(j.kind)].stock))


func _give(j: Dictionary, n: int) -> void:
	if j.kind == "box":
		var own := mini(n, store)
		store -= own
		shop.lemons -= (n - own) * BOX_LEMONS
	elif Store.PRODUCTS.has(j.kind):
		shop.stock[j.kind] -= n
	else:
		glasses -= n
		if j.kind != "" and not shop.owned:
			herbs[int(j.kind)].stock -= n
	j.given += n
	if j.given >= j.n:
		# Vienen a recogerlo: aquí no se reparte nada.
		jobs.erase(j)
		_earn(j.pay)
		today.sales += j.pay
		rep = minf(5.0, rep + 0.3)
		stats.jobs = stats.get("jobs", 0) + 1
		event.emit("job_done", {"who": j.who, "amount": j.pay})


func _job_act(action: String, arg: Variant) -> String:
	var found := jobs.filter(func(j: Dictionary) -> bool: return arg is int and j.id == arg)
	if found.is_empty():
		return "Ese encargo ya no está"
	var j: Dictionary = found[0]
	match action:
		"job_yes":
			if j.accepted:
				return "Ya lo has aceptado"
			if jobs.filter(func(o: Dictionary) -> bool: return o.accepted).size() >= JOB_ACTIVE:
				return "Termina antes alguno de los que tienes"
			j.accepted = true
			j.until = day + j.days
			event.emit("job_yes", {"who": j.who})
		"job_no":
			if j.accepted:
				return "Ya te has comprometido"
			jobs.erase(j)
		"job_auto":
			j.auto = not j.auto
		"job_give":
			if not j.accepted:
				return "Primero acéptalo"
			if job_ready(j) < 1:
				return "No tienes nada que apartar"
			_give(j, job_ready(j))
	return ""


# Con "apartar solas", lo que sobra de la mesa va al encargo.
func _tick_jobs() -> void:
	for j: Dictionary in jobs.duplicate():
		if j.accepted and j.auto:
			var n := job_ready(j) if j.kind == "box" else mini(job_ready(j), glasses - JOB_KEEP)
			if n > 0:
				_give(j, n)


# Por la mañana llegan cartas nuevas y caducan los plazos.
func _post() -> void:
	for j: Dictionary in jobs.duplicate():
		if j.accepted and day > j.until:
			jobs.erase(j)
			rep = maxf(fame_floor(), rep - 0.3)
			# Lo apartado no se pierde.
			if j.kind == "box":
				store = mini(STORE_MAX, store + j.given)
			else:
				glasses += j.given
			event.emit("job_late", {"who": j.who})
		elif not j.accepted and rng.randf() < 0.5:
			jobs.erase(j)
	if stats.served >= JOB_AFTER:
		for i in rng.randi_range(1, 2):
			if jobs.filter(func(o: Dictionary) -> bool: return not o.accepted).size() < JOB_OFFERS:
				_new_job()


## Sabores que hay ahora mismo en la limonada.
func flavors() -> int:
	return range(up.flavor).filter(func(i: int) -> bool: return herbs[i].stock > 0).size()


func _pick_herb(i: Variant) -> String:
	if not i is int or i < 0 or i >= up.flavor or herbs[i].growth < 1.0:
		return "Todavía está creciendo"
	herbs[i].growth = 0.0
	herbs[i].stock = mini(60, herbs[i].stock + HERB_GLASSES)
	event.emit("harvest", {})
	return ""


## Lo más que puede llegar a pagar alguien ahora mismo.
func top_price() -> float:
	return HIGH_PRICE * (1.0 + 0.05 * rep) * (1.0 + 0.2 * flavors()) * _retro()


## Qué parte de la gente estaría dispuesta a pagar el precio actual (0 a 1).
func demand() -> float:
	var low: float = LOW_PRICE * (1.0 + 0.05 * rep) * (1.0 + 0.2 * flavors()) * _retro()
	return clampf((top_price() - price) / (top_price() - low), 0.0, 1.0)


func _add_customer(side: float, behind := 0.0, generous := 1.0) -> void:
	var k: float = (1.0 + 0.05 * rep) * (1.0 + 0.2 * flavors()) * _retro() * generous
	customers.append({"id": _next_id, "pos": Vector3((STREET_X + behind) * side, 0, WALK_Z), "dir": -side,
		"state": "walk", "patience": 1.0, "say": "", "say_t": 0.0, "mood": "", "cup": false, "t": 0.0, "price": 0, "vip": false,
		"max_price": int(rng.randf_range(LOW_PRICE, HIGH_PRICE) * k), "look": rng.randi()})
	_next_id += 1


## 0 al empezar, 1 cuando el jugador ya le ha cogido el truco.
func practice() -> float:
	return minf(1.0, float(stats.served) / EASY_SERVES)


func max_queue() -> int:
	return 1 + int(practice() * (MAX_QUEUE - 1))


# La fama (0 a 5) trae hasta un 50 % más de gente, que paga hasta un 25 % más.
func _tick_customers(dt: float) -> void:
	# Nadie viene hasta que haya limonada: antes hay que comprar y plantar con calma.
	if stats.squeezed > 0 and day_t < DAY_TIME - 8.0 and not shop.owned:
		_next_customer -= dt
	if _next_customer <= 0.0:
		var pace: float = CROWD[up.sign] * (1.0 + 0.1 * rep) * (HAPPENINGS[happening.kind][1] if not happening.is_empty() else 1.0) * (SPECIAL_CROWD if special.on else 1.0) * (1.25 if style == "fiesta" else 1.0) * (1.1 if wear.body == "limon" else 1.0)
		_next_customer = CUSTOMER_EVERY / (pace * rival.crowd()) * rng.randf_range(0.6, 1.4) * lerpf(2.4, 1.0, practice())
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		_add_customer(side)
	# El siguiente espera a que el de delante coja lo suyo y se aparte.
	var slot := 1 if customers.any(func(c: Dictionary) -> bool: return c.state in ["take", "react", "down"] and c.pos.distance_to(Vector3(STAND.x, 0, QUEUE_Z)) < 0.6) else 0
	for c in customers:
		c.say_t = maxf(0.0, c.say_t - dt)
		if c.get("fx", "") != "" and c.state in ["react", "leave"]:
			c.fx_t = c.get("fx_t", 0.0) + dt
		match c.state:
			"walk":
				c.pos.x += c.dir * WALK_SPEED * dt
				if absf(c.pos.x - STAND.x) < 0.6:
					_customer_decides(c)
			"queue":
				c.pos = c.pos.move_toward(Vector3(STAND.x + slot * 1.1, 0, QUEUE_Z), WALK_SPEED * dt)
				slot += 1
				c.patience -= dt / (PATIENCE * lerpf(2.0, 1.0, practice()) * (1.4 if style == "playa" else 1.0))
				if c.patience <= 0.0:
					_react(c, "¡Me voy!", "angry")
					rep = maxf(fame_floor(), rep - 0.1)
					stats.lost += 1
					today.lost += 1
					event.emit("lost", {"id": c.id, "look": c.look})
			"take":
				c.t -= dt
				if c.t <= TAKE_TIME * 0.5:
					c.cup = true
				if c.t <= 0.0:
					_react(c, c.say, "happy")
			"down":
				c.t -= dt
				if c.t <= 0.0:
					_react(c, "¡Pero tú de qué vas!", "angry")
			"react":
				c.t -= dt
				if c.t <= 0.0:
					c.state = "leave"
			"leave":
				c.pos.z = move_toward(c.pos.z, WALK_Z, WALK_SPEED * dt)
				c.pos.x += c.dir * WALK_SPEED * dt
	customers = customers.filter(func(c: Dictionary) -> bool: return absf(c.pos.x) <= STREET_X + 10.0 if c.state == "walk" else absf(c.pos.x) <= STREET_X + 1.0)


func _customer_decides(c: Dictionary) -> void:
	if practice() < 1.0 and queue().size() >= max_queue():
		c.state = "leave"  # sigue su camino sin protestar
	elif price > c.max_price:
		# Ven el precio en el cartel y pasan de largo; solo alguno protesta.
		c.state = "leave"
		if c.id % 4 == 0:
			c.say = "¿%s? ¡Qué caro!" % euros(price)
			c.say_t = 3.0
	elif queue().size() >= MAX_QUEUE:
		c.state = "leave"
		c.say = "Uf, cuánta cola"
		c.say_t = 3.0
	else:
		c.state = "queue"
		c.price = price * 4 if c.vip else price  # el del cartel cuando se puso en la cola


func _react(c: Dictionary, text: String, mood: String) -> void:
	c.state = "react"
	c.t = REACT_TIME
	c.mood = mood
	c.say = text
	c.say_t = 3.0


func queue() -> Array[Dictionary]:
	return customers.filter(func(c: Dictionary) -> bool: return c.state == "queue")


# ---------------------------------------------------------------- Ladrón ---
# Parece un peatón más: entra por el hueco de la acera, como cualquiera.

func _tick_thief(dt: float) -> void:
	if thief.is_empty():
		if up.fence >= THIEF_GAP.size() or stats.served < THIEF_AFTER or is_night():
			return
		_next_thief -= dt
		var target := _best_target()
		if _next_thief <= 0.0 and target >= 0:
			_next_thief = rng.randf_range(70, 120) * THIEF_GAP[up.fence]
			var side := 1.0 if rng.randf() < 0.5 else -1.0
			var path: Array[Vector3] = [GATE[0], GATE[1], PLOTS[target] + Vector3(0, 0, 1.0)]
			thief = {"pos": Vector3(STREET_X * side, 0, WALK_Z), "state": "walk", "plot": target, "path": path, "t": 0.0,
				"loot": 0, "pro": up.fence > 0, "look": rng.randi()}
		return
	match thief.state:
		"walk":
			if _follow_path(thief, (2.3 if thief.pro and thief.pos.z < 7.5 else WALK_SPEED) * dt):
				thief.state = "steal"
				event.emit("thief", {})
		"steal":
			thief.t += dt
			if thief.t >= (1.8 if thief.pro else 3.5):
				thief.loot = plots[thief.plot].ripe
				plots[thief.plot].ripe = 0
				stats.stolen += thief.loot
				today.stolen += thief.loot
				_thief_runs()
				event.emit("stolen", {"n": thief.loot})
		"down":
			thief.t -= dt
			if thief.t <= 0.0:
				_thief_runs()
		"flee":
			if _follow_path(thief, 4.4 * dt):
				thief = {}


func _thief_runs() -> void:
	thief.state = "flee"
	var path: Array[Vector3] = [GATE[1], GATE[0], Vector3(-STREET_X - 0.5, 0, WALK_Z)]
	thief.path = path


# Avanza por la ruta. Devuelve true al llegar al final.
static func _follow_path(who: Dictionary, step: float) -> bool:
	if who.path.is_empty():
		return true
	who.pos = who.pos.move_toward(who.path[0], step)
	if who.pos.distance_to(who.path[0]) < 0.05:
		who.path.pop_front()
	return who.path.is_empty()


func _best_target() -> int:
	var best := -1
	for i in plots.size():
		if plots[i].ripe >= 2 and not _taken(i) and (best < 0 or plots[i].ripe > plots[best].ripe):
			best = i
	return best


# Dos jardineros no van al mismo árbol.
func _taken(i: int) -> bool:
	for k: int in staff.picker:
		if pickers[k].plot == i:
			return true
	return false


## Se le puede dar una patada esté donde esté: en el huerto, en la acera o huyendo.
func shoo_possible() -> bool:
	return not thief.is_empty() and thief.state != "down"


## Si el ladrón ya se ha delatado: está dentro del jardín o huye.
func thief_caught_red_handed() -> bool:
	return shoo_possible() and (thief.state == "flee" or thief.pos.z < 7.2)


# Patada a alguien que no había hecho nada: se cae, se enfada y pierdes fama.
func _kick_customer(id: Variant) -> String:
	for c in customers:
		if id is int and c.id == id and c.state != "down":
			c.state = "down"
			c.t = 2.3
			c.fly = wear.hand == "bate"
			c.say = "¡Ay!"
			c.say_t = 2.0
			c.mood = "angry"
			rep = maxf(fame_floor(), rep - 0.5)
			event.emit("kicked", {"n": 0, "look": c.look, "innocent": true})
			return ""
	return "Ya no está"


func _shoo() -> String:
	if not shoo_possible():
		return "Ya no está"
	if thief.loot > 0:
		lemons += thief.loot
		stats.stolen -= thief.loot
		today.stolen -= thief.loot
	stats.kicked += 1
	event.emit("kicked", {"n": thief.loot, "look": thief.look})
	thief.loot = 0
	thief.state = "down"
	thief.fly = wear.hand == "bate"
	thief.t = 2.3
	return ""


# --------------------------------------------------------------- Reparto ---

func _tick_truck(dt: float) -> void:
	if truck.is_empty():
		if parcels.is_empty():
			return
		_next_truck -= dt
		if _next_truck <= 0.0:
			truck = {"x": TRUCK_FAR, "state": "coming", "t": 0.0, "load": parcels}
			parcels = []
			event.emit("truck", {})
		return
	match truck.state:
		"coming":
			# Frena al acercarse.
			var left: float = truck.x - TRUCK_STOP
			truck.x -= clampf(left * 1.1, 0.6, 12.0) * dt
			if truck.x <= TRUCK_STOP + 0.05:
				truck.state = "unload"
				truck.t = 0.7
		"unload":
			truck.t -= dt
			if truck.t <= 0.0:
				if truck.load.is_empty():
					truck.state = "leaving"
				else:
					var b: Dictionary = truck.load.pop_front()
					b.pos = _free_spot()
					boxes.append(b)
					truck.t = 0.7
					event.emit("box_down", {})
		"leaving":
			truck.x -= clampf((TRUCK_STOP - truck.x) * 1.5 + 1.0, 1.0, 12.0) * dt
			if truck.x < -TRUCK_FAR:
				truck = {}


func _free_spot() -> Vector3:
	for row in 3:
		for k in 4:
			var at := DROP + Vector3(k * 0.85, 0, row * 0.62)
			if not boxes.any(func(b: Dictionary) -> bool: return b.pos.distance_to(at) < 0.4):
				return at
	return DROP


## Unidades compradas que todavía van en una caja, en el suelo o de camino.
func in_transit(item: String) -> int:
	var n: int = hands.box.get(item, 0)
	for list: Array in [boxes, parcels, truck.get("load", [])]:
		for b: Dictionary in list:
			n += b.items.get(item, 0)
	return n


func level(item: String) -> int:
	return up.get(item, 0) + in_transit(item)


## Nombre y explicación de un artículo; los que van por niveles cambian en cada uno.
func info(item: String) -> Dictionary:
	var d: Dictionary = SHOP[item]
	if not d.has("levels"):
		return {"name": d.name, "desc": d.desc}
	var l := mini(level(item), d.levels.size() - 1)
	return {"name": d.levels[l], "desc": d.descs[l]}


## Hay cosas que solo se venden cuando ya te has mudado.
func on_sale(item: String) -> bool:
	if shop.owned:  # lo de la mesa ya no hace falta; lo del huerto, mientras quede huerto
		return item == "basket" or (orchard() > 0 and item in ["sapling", "spray", "can", "sprinkler", "fence"])
	return not SHOP[item].has("needs") or flat


## Precio actual en céntimos, o -1 si ya no se puede comprar más.
func cost(item: String) -> int:
	var d: Dictionary = SHOP[item]
	if not on_sale(item):
		return -1
	if d.has("stock"):
		return d.cost[0]
	var l := level(item)
	return d.cost[l] if l < d.cost.size() else -1


## Total de un carrito {artículo: cantidad}, sin transporte, o -1 si pide algo imposible.
## Las mejoras suben de precio en cada nivel, por eso se suman una a una.
func cart_total(cart: Dictionary, where := "net") -> int:
	var total := 0
	for item: Variant in cart:
		if not SHOP.has(item) or not cart[item] is int or cart[item] < 1 or cart[item] > 99:
			return -1
		var d: Dictionary = SHOP[item]
		if (where != "net" and d.shop != where) or not on_sale(item):
			return -1
		if d.has("stock"):
			total += d.cost[0] * cart[item]
			continue
		if level(item) + cart[item] > d.cost.size():
			return -1
		for k in cart[item]:
			total += d.cost[level(item) + k]
	return total


# arg = [dónde, carrito]. Todo o nada: si no llega el dinero, no se compra nada.
func _checkout(arg: Variant) -> String:
	if not (arg is Array and arg.size() == 2 and arg[0] is String and arg[1] is Dictionary) or not (arg[0] == "net" or SHOPS.has(arg[0])):
		return "Compra incorrecta"
	var cart: Dictionary = arg[1]
	if cart.is_empty():
		return "El carrito está vacío"
	var total := cart_total(cart, arg[0])
	if total < 0:
		return "Hay algo en el carrito que no se puede comprar"
	if arg[0] == "net":
		total += fee()
	elif hands.lemons > 0:
		return "Deja antes los limones en el cajón"
	if money < total:
		return "Te faltan %s" % euros(total - money)
	money -= total
	today.spent += total
	if arg[0] == "net":
		shipped += 1
		_send(cart)
	else:
		for item: String in cart:
			hands.box[item] = hands.box.get(item, 0) + cart[item]
	event.emit("bought", {"where": arg[0]})
	return ""


## El primer envío de cada día es gratis.
func fee() -> int:
	return FEE if shipped > 0 else 0


# Lo que va a la estantería viaja junto; cada mejora, en su propia caja.
func _send(cart: Dictionary) -> void:
	var small := {}
	if parcels.is_empty():
		_next_truck = 3.0
	for item: String in cart:
		if SHOP[item].has("stock") or SHOP[item].dest == "shelf":
			small[item] = cart[item]
		else:
			parcels.append({"id": _next_id, "pos": Vector3.ZERO, "items": {item: cart[item]}})
			_next_id += 1
	if not small.is_empty():
		parcels.append({"id": _next_id, "pos": Vector3.ZERO, "items": small})
		_next_id += 1


func box_for(target: String) -> Array:
	return hands.box.keys().filter(func(k: String) -> bool: return SHOP.has(k) and SHOP[k].dest == target)


# Caja de la mudanza, o de limones, que se deja en el obrador.
func _settle() -> String:
	if not shop.owned:
		return "Aquí no hay nada tuyo"
	if hands.box.has(LEMON_BOX):
		hands.box.erase(LEMON_BOX)
		shop.add_lemons(BOX_LEMONS, self)
		event.emit("box_down", {})
		return ""
	var mine: Array = hands.box.keys().filter(func(k: String) -> bool: return MOVE.has(k))
	if mine.is_empty():
		return "Eso no va aquí"
	for k: String in mine:
		hands.box.erase(k)
		shop.placed.append(k)
		event.emit("settled", {"name": MOVE[k], "left": MOVE.size() - shop.placed.size()})
	_moved_in()
	return ""


func _moved_in() -> void:
	if shop.placed.size() == MOVE.size():
		rep = minf(5.0, rep + 0.3)
		event.emit("move_done", {})


func _start_move() -> void:
	var i := 0
	for k: String in MOVE:
		boxes.append({"id": _next_id, "pos": Vector3(1.3 + (i % 2) * 0.95, 0, 7.15 + (i / 2) * 0.75), "items": {k: 1}})
		_next_id += 1
		i += 1


# El camión lo lleva todo de una vez.
func _movers() -> String:
	if not shop.owned or (shop.placed.size() == MOVE.size() and store == 0):
		return "No queda nada que llevar"
	if money < MOVERS:
		return "Te faltan %s" % euros(MOVERS - money)
	money -= MOVERS
	today.spent += MOVERS
	boxes = boxes.filter(func(b: Dictionary) -> bool: return not MOVE.has(b.items.keys()[0]))
	if MOVE.has(hands.box.keys()[0] if not hands.box.is_empty() else ""):
		hands.box = {}
	shop.add_lemons(store * BOX_LEMONS, self)
	store = 0
	if shop.placed.size() < MOVE.size():
		shop.placed = MOVE.keys()
		_moved_in()
	return ""


func _unpack(target: Variant) -> String:
	if not target is String:
		return "Sitio incorrecto"
	var items := box_for(target)
	if items.is_empty():
		return "Eso no va aquí"
	var names: Array[String] = []
	for item: String in items:
		names.append(info(item).name if SHOP[item].has("stock") else _level_name(item, up[item]))
		for k in hands.box[item]:
			match item:
				"cups": cups += 10
				"spray": spray += 5
				"sapling": saplings += 1
				_:
					up[item] += 1
					if item in ["plot", "plot2"]:
						up.kit += 1
		hands.box.erase(item)
	event.emit("unpacked", {"text": ", ".join(names), "items": items})
	return ""


static func _level_name(item: String, l: int) -> String:
	var d: Dictionary = SHOP[item]
	return d.levels[mini(l, d.levels.size() - 1)] if d.has("levels") else d.name


# -------------------------------------------------------------- Personal ---

func work_speed(k: String) -> float:
	return 1.0 + LEVEL_SPEED * (levels[k] - 1)


func _load_max() -> int:
	return PICKER_LOAD + LEVEL_LOAD * (levels.picker - 1)


## Cuántos hay de cada oficio, contando los del sótano.
func crew(k: String) -> int:
	return cellar.up.helper if k == "helper" else staff[k]


## Lo que cuesta el siguiente nivel, o -1 si ya están al máximo.
func train_cost(k: String) -> int:
	return TRAIN[k][levels[k] - 1] if levels[k] <= TRAIN[k].size() else -1


func _on_rival(kind: String, data: Dictionary) -> void:
	if kind == "duel_end" and data.has("prize"):
		money += data.prize
	event.emit(kind, data)


func _end_party() -> void:
	var p := party
	p._put_back(self)
	party = null
	_earn(p.tips)
	today.sales += p.tips
	rep = minf(5.0, rep + 0.6 * p.fun())
	stats.parties = stats.get("parties", 0) + 1
	event.emit("party_end", {"given": p.given, "missed": p.missed, "tips": p.tips, "fun": p.fun(), "fined": p.fined})


func _train(k: Variant) -> String:
	if not k is String or not TRAIN.has(k):
		return "Ese oficio no existe"
	if crew(k) < 1:
		return "Primero contrata a alguien"
	var c := train_cost(k)
	if c < 0:
		return "Ya están al máximo"
	if money < c:
		return "Te faltan %s" % euros(c - money)
	money -= c
	today.spent += c
	levels[k] += 1
	event.emit("trained", {"who": {"picker": "Jardineros", "seller": "Vendedora", "helper": "Ayudantes"}[k], "level": levels[k]})
	return ""


func _tick_staff(dt: float) -> void:
	for i: int in staff.picker:
		_tick_picker(pickers[i], dt * work_speed("picker"))
	if staff.seller:
		var w := seller
		if glasses > 0 and _first_ready():
			w.state = "serve"
			w.t += dt * work_speed("seller")
			if w.t >= 2.6:
				w.t = 0.0
				_serve()
		else:
			w.state = "idle"
			w.t = 0.0


# Recorre varios árboles, vuelve al cajón y, cuando se llena, guarda una caja en el trastero.
func _tick_picker(w: Dictionary, dt: float) -> void:
	match w.state:
		"idle":
			w.t -= dt
			if w.t > 0.0 or is_night():
				return
			_box_up()
			if lemons < 10 and store > 0 and up.juicer > 0 and not shop.owned and not pickers.any(func(o: Dictionary) -> bool: return o.state == "fetch"):
				w.path = [Vector3(4.6, 0, 2.0), SHED_FRONT]
				w.state = "fetch"
			elif (lemons >= CRATE_MAX and not shop.owned) or not _send_picker(w):
				w.t = 0.5
		"fetch":
			if _follow_path(w, PICKER_SPEED * dt):
				if store > 0:
					store -= 1
					w.load += BOX_LEMONS
				w.path = [Vector3(4.6, 0, 2.0), CRATE + Vector3(0.55, 0, -0.85)]
				w.state = "back"
		"go":
			if _follow_path(w, PICKER_SPEED * dt):
				w.state = "pick"
				w.t = PICKER_TIME
		"pick":
			w.t -= dt
			if w.t <= 0.0:
				var p := plots[w.plot]
				if p.bugs > 0.0 and spray > 0:
					spray -= 1
					p.bugs = 0.0
					p.protect = SPRAY_PROTECT
				var n := mini(p.ripe, _load_max() - w.load)
				w.load += n
				p.ripe -= n
				stats.harvested += n
				w.plot = -1
				if w.load >= _load_max() or not _send_picker(w):
					w.path = [CRATE + Vector3(0.55, 0, -0.85)]
					w.state = "back"
		"herb":
			if _follow_path(w, PICKER_SPEED * dt):
				w.t -= dt
				if w.t <= 0.0:
					_pick_herb(w.herb)
					w.herb = -1
					w.path = [CRATE + Vector3(0.55, 0, -0.85)]
					w.state = "back"
		"back":
			if _follow_path(w, PICKER_SPEED * dt):
				lemons += w.load
				w.load = 0
				w.state = "idle"
				w.t = 0.4


func _send_picker(w: Dictionary) -> bool:
	for i: int in up.flavor:
		if herbs[i].growth >= 1.0 and herbs[i].stock < 10 and not pickers.any(func(o: Dictionary) -> bool: return o.get("herb", -1) == i):
			w.herb = i
			w.path = [HERBS[i] + Vector3(0, 0, 0.8)]
			w.state = "herb"
			w.t = PICKER_TIME
			return true
	w.plot = _next_chore()
	if w.plot < 0:
		return false
	w.path = [PLOTS[w.plot] + Vector3(0, 0, 1.0)]
	w.state = "go"
	return true


## Donde se vende ahora: la mesa o el local.
func stall() -> Vector3:
	return Store.AT if shop.owned else STAND


# Venta en el local: cuenta igual que las de la mesa.
func _shop_sale(c: Dictionary) -> void:
	_earn(c.pay)
	stats.served += 1
	today.served += 1
	today.sales += c.pay
	rep = minf(5.0, rep + 0.02)
	var extra := 0
	if special.on and special.left > 0 and c.want != "tarta":
		extra = special_extra(special.plant)
		c.fx = special.plant
		special.left -= 1
		stats.special = stats.get("special", 0) + 1
		_earn(extra)
		today.sales += extra
		if special.left == 0:
			special.on = false
			event.emit("special_out", {})
	var clean := cellar.launder(c.pay * 3)
	_earn(clean)
	today.laundered += clean
	event.emit("served", {"id": c.id, "amount": c.pay + extra, "clean": clean, "look": c.look})


func _surplus(cents: int) -> void:
	_earn(cents)
	today.loose += cents
	if today.get("surplus", 0) == 0:
		event.emit("surplus", {})
	today.surplus = today.get("surplus", 0) + cents


func _box_up() -> void:
	if lemons < CRATE_MAX:
		return
	lemons -= BOX_LEMONS
	if shed_open and store < STORE_MAX:
		store += 1
	else:
		# Ya no cabe nada: la caja se vende barata en vez de parar a todos.
		_surplus(BOX_LEAST)


# Primero los bichos, luego el árbol más cargado.
func _next_chore() -> int:
	if spray > 0:
		for i in plots.size():
			if plots[i].bugs > 0.0 and not _taken(i):
				return i
	return _best_target()


func _first_ready() -> bool:
	var q := queue()
	return not q.is_empty() and q[0].pos.distance_to(Vector3(STAND.x, 0, QUEUE_Z)) <= 1.5


# ------------------------------------------------------------------- Día ---

func can_sleep() -> bool:
	return stats.served > 0 and hour() >= SLEEP_FROM


# Pasa la noche: resumen, sueldos y las plantas siguen creciendo.
func _sleep(arg: Variant = null) -> String:
	if not rival.duel.is_empty():
		return "Termina el duelo"
	if party:
		return "No puedes dejar a los invitados solos"
	if not can_sleep():
		return "Es pronto: puedes terminar el día a partir de las 18 h"
	# Las máquinas no paran por la noche: por la mañana está todo limpio.
	if cellar.wash.amount > 0:
		_bank(cellar._wash_out(cellar.wash.amount))
	var wages := 0
	var quit: Array[String] = []
	for k: String in staff:
		for i: int in staff[k]:
			if money >= STAFF[k].wage:
				money -= STAFF[k].wage
				wages += STAFF[k].wage
			else:
				_dismiss(k)
				quit.append(STAFF[k].name)
	var crew_ := shop.pay_staff(self)
	wages += crew_.paid
	quit.append_array(crew_.quit)
	var helpers := cellar.pay_helpers(self)
	wages += helpers.paid
	if helpers.left > 0:
		quit.append("Ayudante del sótano")
	var report := today.duplicate()
	report.merge({"day": day, "wages": wages, "quit": quit, "money": money, "rep": rep})
	report.profit = report.sales + report.loose + report.laundered - report.spent - wages
	day += 1
	day_t = 0.0
	today = _new_log()
	shipped = 0
	happening = {}
	customers.clear()
	thief = {}
	_next_customer = 6.0
	for p in plots:
		if not p.planted:
			continue
		if p.growth < 1.0:
			p.growth = minf(1.0, p.growth + 0.5)
		else:
			p.ripe = mini(MAX_RIPE, p.ripe + 3)
		p.water = maxf(p.water, 0.4)
		p.bugs = 0.0
	if arg == "home" and home.has("bed"):
		rep = minf(5.0, rep + 0.2)
	cellar.overnight()
	shop.overnight()
	event.emit("day_end", report)
	# A los Agrios les molesta que te vaya bien: aparecen a la mañana siguiente de mudarte.
	rival.morning()
	if flat and hatch_open and not rival.on:
		rival.begin()
	_post()
	return ""


# ----------------------------------------------------------------- Padre ---

## Lo que dice papá en la puerta y lo que puedes contestar: [{label, action}].
func dad_talk() -> Dictionary:
	var out: Array[Dictionary] = []
	var line := "¿Ya te has cansado de los limones? Cuando vendas %d limonadas, hablamos." % FAMILY_AFTER[0]
	if family == 0 and stats.served >= FAMILY_AFTER[0]:
		line = "Anda, si hasta vendes. ¿Y mis 15 €?"
		out.append({"label": "Toma, tus 15 €", "action": "family"})
	elif family == 1 and not shed_open:
		line = "Pues mira, me los devuelve. Toma la llave del trastero del abuelo y guarda ahí los limones, que tienes el jardín hecho un asco."
	elif family == 1 and stats.served >= FAMILY_AFTER[1]:
		line = "Ya que ganas dinero, podrías pagar tu parte de luz, agua y comida. Son 35 €."
		out.append({"label": "Pagar 35 € de luz, agua y comida", "action": "family"})
	elif family == 1:
		line = "El trastero era de tu abuelo. Se pasaba allí las horas... Nunca supimos qué hacía."
	elif family == 2:
		line = "Le he hablado de tu limonada a todo el barrio. No te acostumbres."
	return {"line": line, "options": out}


# -------------------------------------------------------------- Acciones ---

## Qué se puede hacer ahora en una parcela: {action, label, time}.
## Con action vacía, label solo informa.
func plot_option(i: int) -> Dictionary:
	var p := plots[i]
	if hands.tool == "hacha":
		return {"action": "chop", "label": "Cortar el limonero", "time": 2.6} if p.planted else {"action": "", "label": "", "time": 0.0}
	if not p.owned:
		return {"action": "", "label": "", "time": 0.0}
	if not p.planted:
		if saplings > 0:
			return {"action": "plant", "label": "Plantar limonero", "time": 0.9}
		return {"action": "", "label": "Parcela vacía: falta un limonero", "time": 0.0}
	if p.bugs > 0.0:
		if spray > 0:
			return {"action": "spray", "label": "Echar insecticida", "time": 0.6}
		return {"action": "squash", "label": "Quitar bichos a mano", "time": 2.2}
	var water := {"action": "water", "label": "Regar", "time": 1.0}
	if p.water <= 0.0:
		return water
	if p.ripe > 0:
		if hands.lemons >= carry_max():
			return {"action": "", "label": "Ya llevas %d limones, no puedes llevar más" % hands.lemons, "time": 0.0}
		return {"action": "harvest", "label": "Recoger", "time": 0.5}
	if p.water < 0.5:
		return water
	return {"action": "", "label": "", "time": 0.0}


func carry_max() -> int:
	return CARRY[up.basket]


## Única puerta de entrada para cambiar la partida. Devuelve "" si ha ido
## bien o el motivo por el que no se puede.
func act(action: String, arg: Variant = null) -> String:
	if not started and action != "start":
		return "Primero empieza el negocio en la mesa"
	if not hands.box.is_empty() and action in ["plant", "spray", "squash", "harvest", "water", "chop", "press", "serve", "drop_lemons", "shoo", "kick", "take_box"]:
		return "Tienes las manos ocupadas con la caja"
	match action:
		"start":
			if started:
				return "El negocio ya está en marcha"
			started = true
			money = START_MONEY
			event.emit("start", {})
		"plant", "spray", "squash", "harvest", "water", "dig", "undig", "chop":
			if not (arg is int) or arg < 0 or arg >= plots.size():
				return "Parcela incorrecta"
			if not _plot_allows(action, arg):
				return "Ahora no se puede"
			_do_plot(action, arg)
		"drop_lemons":
			if hands.lemons < 1:
				return "No llevas limones"
			if lemons >= CRATE_MAX:
				return "El cajón está lleno: llena una caja y llévala al trastero" if has_key else "El cajón está lleno"
			var n := mini(hands.lemons, CRATE_MAX - lemons)
			lemons += n
			hands.lemons -= n
			event.emit("drop_lemons", {"n": n})
		"tool":
			if not arg in ["", "hacha"] or not hands.box.is_empty():
				return "Tienes las manos ocupadas"
			hands.tool = arg
			event.emit("tool", {})
		"clear_orchard":
			# Cuando ya vendes enfrente, tus jardineros pueden vaciar lo que quede.
			if not shop.owned or orchard() == 0:
				return "No hay nada que quitar"
			for p in plots:
				p.merge({"owned": false, "planted": false, "growth": 0.0, "ripe": 0, "bugs": 0.0, "water": 0.0}, true)
			_orchard_gone()
			event.emit("orchard_gone", {})
		"fill_box":
			if lemons < BOX_LEMONS:
				return "Hacen falta %d limones para llenar una caja" % BOX_LEMONS
			if not hands.box.is_empty() or hands.lemons > 0:
				return "Tienes las manos ocupadas"
			lemons -= BOX_LEMONS
			hands.box = {LEMON_BOX: 1}
			event.emit("take_box", {})
		"store_box":
			if not hands.box.has(LEMON_BOX) or not shed_open:
				return "Aquí van las cajas de limones"
			if store >= STORE_MAX:
				return "No caben más cajas"
			store += 1
			hands.box.erase(LEMON_BOX)
			event.emit("box_down", {})
		"unstore_box":
			if store < 1 or not hands.box.is_empty() or hands.lemons > 0:
				return "Tienes las manos ocupadas" if store > 0 else "No quedan cajas"
			store -= 1
			hands.box = {LEMON_BOX: 1}
			event.emit("take_box", {})
		"empty_box":
			if not hands.box.has(LEMON_BOX):
				return "No llevas limones"
			if lemons + BOX_LEMONS > CRATE_MAX + 50:
				return "Todavía no caben en el cajón"
			lemons += BOX_LEMONS
			hands.box.erase(LEMON_BOX)
			event.emit("drop_lemons", {"n": BOX_LEMONS})
		"sell_box":
			if store < 1:
				return "No tienes cajas en el trastero"
			var pay := box_price()
			store -= 1
			_earn(pay)
			today.loose += pay
			today.boxes = today.get("boxes", 0) + 1
			event.emit("sold", {"amount": pay})
		"rug":
			if not shed_open or rug_moved:
				return "Ahora no"
			rug_moved = true
			event.emit("rug", {})
		"furnish":
			return _furnish(arg)
		"flat":
			if family < FAMILY.size():
				return "Antes tienes que estar en paz con papá"
			if flat or money < DREAM:
				return "Te faltan %s" % euros(DREAM - money)
			money -= DREAM
			today.spent += DREAM
			_move_in()
			event.emit("flat", {"day": day})
		"herb":
			return _pick_herb(arg)
		"job_yes", "job_no", "job_auto", "job_give":
			return _job_act(action, arg)
		"party_start":
			if not flat or not home.has("pool"):
				return "Para una fiesta hace falta piscina"
			if party or party_day == day or not rival.duel.is_empty():
				return "Por hoy ya ha habido bastante fiesta"
			if hour() < Party.FROM_HOUR:
				return "Las fiestas empiezan a partir de las 17 h"
			if money < Party.COST:
				return "Te faltan %s" % euros(Party.COST - money)
			money -= Party.COST
			today.spent += Party.COST
			party_day = day
			party = Party.new(rng)
			event.emit("party", {})
		"party_take", "party_give", "party_music":
			return party.act(action, arg, self) if party else "Ahora no hay fiesta"
		"duel_start", "duel_add", "duel_cut", "duel_press", "duel_quit", "zone_gift":
			return rival.act(action, arg, self)
		"record":
			# arg = [juego, puntos]. En el billar solo cuentan menos tiros.
			if not (arg is Array and arg.size() == 2 and arg[0] in ["maze", "rocks", "bricks", "pong", "pool_solo", "pool_rulo"] and arg[1] is int and arg[1] > 0):
				return "Récord incorrecto"
			var key: String = "r_" + arg[0]
			var was: int = stats.get(key, 0)
			if arg[0] == "pool_rulo":
				stats[key] = was + 1
			elif was == 0 or (arg[1] < was if arg[0] == "pool_solo" else arg[1] > was):
				stats[key] = arg[1]
				event.emit("record", {"game": arg[0], "score": arg[1]})
		"store_buy", "store_tree", "store_drop", "store_tray", "store_shelf", "store_glass", "store_serve", "store_set", "store_price", "store_recipe", "store_up", "store_hire", "store_fire":
			return shop.act(action, arg, self)
		"train":
			return _train(arg)
		"place":
			return _place(arg)
		"store":
			var f := _piece(arg)
			if f.is_empty() or not f.on:
				return "Ese mueble ya no está"
			f.on = false
		"light":
			var f := _piece(arg)
			if f.is_empty():
				return "Ese mueble ya no está"
			f.lit = not f.lit
		"style":
			return _choose_style(arg)
		"wear":
			return _wear(arg)
		"splash":
			return _splash(arg)
		"special_load":
			return _load_special(arg)
		"special_toggle":
			if special.left < 1:
				return "La jarra especial está vacía"
			special.on = not special.on
			event.emit("special", {"on": special.on})
		"press":
			if lemons < LEMONS_PER_GLASS:
				return "Faltan limones en el cajón"
			if cups < 1:
				return "No te quedan vasos"
			_squeeze(false)
		"serve":
			return _serve()
		"shoo":
			return _shoo()
		"kick":
			return _kick_customer(arg)
		"checkout":
			return _checkout(arg)
		"take_box":
			var found := boxes.filter(func(b: Dictionary) -> bool: return arg is int and b.id == arg)
			if found.is_empty():
				return "Esa caja ya no está"
			if hands.lemons > 0:
				return "Deja antes los limones en el cajón"
			hands.box = found[0].items
			boxes.erase(found[0])
			event.emit("take_box", {})
		"drop_box":
			if hands.box.is_empty() or not arg is Vector3 or not arg.is_finite():
				return "No llevas ninguna caja"
			boxes.append({"id": _next_id, "pos": Vector3(clampf(arg.x, -12.0, 52.0), 0, clampf(arg.z, -15.0, 48.0)), "items": hands.box})
			_next_id += 1
			hands.box = {}
			event.emit("box_down", {})
		"unpack":
			return _unpack(arg)
		"settle":
			return _settle()
		"movers":
			return _movers()
		"hire":
			if not STAFF.has(arg) or staff[arg] >= staff_max(arg):
				return "No necesitas más gente"
			if money < STAFF[arg].hire:
				return "Te faltan %s" % euros(STAFF[arg].hire - money)
			money -= STAFF[arg].hire
			today.spent += STAFF[arg].hire
			staff[arg] += 1
			event.emit("hired", {"name": STAFF[arg].name})
		"fire":
			if not STAFF.has(arg) or not staff[arg]:
				return "No trabaja para ti"
			_dismiss(arg)
		"family":
			if family >= FAMILY.size() or stats.served < FAMILY_AFTER[family]:
				return "Ahora no"
			if money < FAMILY[family]:
				return "Te faltan %s" % euros(FAMILY[family] - money)
			money -= FAMILY[family]
			today.spent += FAMILY[family]
			family += 1
			if family == 1:
				has_key = true
			else:
				rep = minf(5.0, rep + 1.0)
			event.emit("family", {"step": family})
		"shed":
			if not has_key:
				return "Cerrado. La llave la tendrá papá"
			shed_open = true
			event.emit("door", {})
		"hatch":
			if not rug_moved:
				return "Aquí no hay nada"
			if not hatch_open:
				hatch_open = true
				event.emit("hatch", {})
		"sleep":
			return _sleep(arg)
		"sell_lemons":
			if lemons < 5:
				return "Necesitas 5 limones en el cajón"
			lemons -= 5
			_earn(100)
			today.loose += 100
			event.emit("sold", {"amount": 100})
		"price":
			price = clampi(int(arg), 50, 500)
		_:
			return cellar.act(action, arg, self) if hatch_open else "Acción desconocida"
	return ""


# Regar se permite aunque haya limones o bichos: con varios jugadores la
# planta puede cambiar mientras uno está haciendo la acción.
## Huecos del jardín donde cabe una parcela.
func plot_room(i: int) -> bool:
	return i >= 0 and i < plots.size() and (i < FIRST or flat) and not (shop.owned and not plots[i].owned)


## Limoneros y parcelas que quedan en casa.
func orchard() -> int:
	return plots.filter(func(p: Dictionary) -> bool: return p.owned).size()


func _plot_allows(action: String, i: int) -> bool:
	var p := plots[i]
	match action:
		"dig": return not p.owned and up.kit > 0 and plot_room(i) and not shop.owned
		"undig": return p.owned and not p.planted
		"chop": return p.planted and hands.tool == "hacha"
		"plant": return p.owned and not p.planted and saplings > 0
		"spray": return p.planted and p.bugs > 0.0 and spray > 0
		"squash": return p.planted and p.bugs > 0.0
		"harvest": return p.ripe > 0 and hands.lemons < carry_max()
		"water": return p.planted
	return false


# Sin huerto no hay jardineros: los que caben se van al campo de la tienda.
func _orchard_gone() -> void:
	if not shop.owned or orchard() > 0:
		return
	hands.tool = ""
	while staff.picker > 0:
		_dismiss("picker")
		if shop.staff.farmer < Store.STAFF.farmer.max:
			shop.staff.farmer += 1


func _do_plot(action: String, i: int) -> void:
	var p := plots[i]
	match action:
		"plant":
			saplings -= 1
			p.planted = true
			p.growth = 0.05
			p.water = 0.0
			stats.planted += 1
		"spray":
			spray -= 1
			p.bugs = 0.0
			p.protect = SPRAY_PROTECT
		"squash":
			p.bugs = 0.0
		"harvest":
			var n := mini(p.ripe, carry_max() - hands.lemons)
			hands.lemons += n
			stats.harvested += n
			p.ripe -= n
		"water":
			p.water = 1.0
			stats.watered += 1
		"dig":
			up.kit -= 1
			p.owned = true
		"undig":
			p.owned = false
			if not shop.owned:
				up.kit += 1
		"chop":
			# Con el negocio ya enfrente, donde se corta vuelve a haber césped.
			hands.lemons = mini(carry_max(), hands.lemons + p.ripe)
			p.merge({"planted": false, "growth": 0.0, "ripe": 0, "bugs": 0.0, "water": 0.0, "owned": not shop.owned}, true)
			stats.chopped = stats.get("chopped", 0) + 1
			_orchard_gone()
	event.emit(action, {"plot": i})


func _squeeze(auto: bool) -> void:
	lemons -= LEMONS_PER_GLASS
	cups -= 1
	glasses += 1
	stats.squeezed += 1
	event.emit("squeezed", {"auto": auto})


func _serve() -> String:
	var q := queue()
	if q.is_empty():
		return "No hay nadie en la cola"
	if glasses < 1:
		return "No te queda limonada"
	if not _first_ready():
		return "Todavía está llegando"
	var c := q[0]
	glasses -= 1
	_earn(c.price)
	stats.served += 1
	today.served += 1
	if stats.served == JOB_AFTER and jobs.is_empty():
		_new_job()
	today.sales += c.price
	rep = minf(5.0, rep + 0.05)
	c.state = "take"
	c.t = TAKE_TIME
	c.say = ["¡Qué rica!", "¡Gracias!", "Mmm, fresquita", "¡Volveré!"][rng.randi() % 4]
	for i: int in up.flavor:
		herbs[i].stock = maxi(0, herbs[i].stock - 1)
	var extra := 0
	if special.on and special.left > 0:
		extra = special_extra(special.plant)
		c.fx = special.plant
		special.left -= 1
		stats.special = stats.get("special", 0) + 1
		_earn(extra)
		today.sales += extra
		if special.left == 0:
			special.on = false
			event.emit("special_out", {})
	var clean := cellar.launder(c.price * 3)
	_earn(clean)
	today.laundered += clean
	event.emit("served", {"id": c.id, "amount": c.price + extra, "clean": clean, "look": c.look})
	return ""


# La primera vez se compra; después se pone o se quita gratis.
func _choose_style(k: Variant) -> String:
	if not k is String or not STYLES.has(k):
		return "Ese estilo no existe"
	if not styles.has(k):
		if money < STYLES[k].cost:
			return "Te faltan %s" % euros(STYLES[k].cost - money)
		money -= STYLES[k].cost
		today.spent += STYLES[k].cost
		styles[k] = true
		style = k
	else:
		style = "" if style == k else k
	event.emit("style", {})
	return ""


func _wear(k: Variant) -> String:
	if not k is String or not CLOTHES.has(k):
		return "Eso no existe"
	var d: Dictionary = CLOTHES[k]
	if not closet.has(k):
		if money < d.cost:
			return "Te faltan %s" % euros(d.cost - money)
		money -= d.cost
		today.spent += d.cost
		closet[k] = true
		wear[d.slot] = k
	else:
		wear[d.slot] = "" if wear[d.slot] == k else k
	event.emit("wear", {})
	return ""


# Pistola de agua: [qué, cuál]. Riega de lejos y refresca (o fastidia) a la gente.
func _splash(arg: Variant) -> String:
	if wear.hand != "pistola_agua" or not (arg is Array and arg.size() == 2 and arg[1] is int):
		return "Ahora no"
	match arg[0]:
		"plot":
			if arg[1] < 0 or arg[1] >= plots.size() or not plots[arg[1]].planted:
				return "Ahora no"
			plots[arg[1]].water = 1.0
		"pot":
			if not hatch_open or arg[1] < 0 or arg[1] >= cellar.pot_count() or cellar.pots[arg[1]].plant == "":
				return "Ahora no"
			cellar.pots[arg[1]].water = 1.0
		"client":
			for c in customers:
				if c.id == arg[1] and c.say_t <= 0.0 and c.state in ["walk", "queue", "leave"]:
					# A quien espera al sol le viene bien, pero solo una vez.
					if c.state == "queue" and not c.get("wet", false):
						c.patience = minf(1.0, c.patience + 0.35)
						c.say = "¡Qué fresquito!"
					else:
						c.say = "¡Eh, que me mojas!"
					c.wet = true
					c.say_t = 2.0
		_:
			return "Ahora no"
	return ""


# Una bolsa de las que llevas da para varias limonadas especiales.
func _load_special(plant: Variant) -> String:
	if cellar.delivered < SPECIAL_AFTER:
		return "Todavía no te atreves"
	if not plant is String or hands.bags.get(plant, 0) < 1:
		return "Tienes que llevar una bolsa encima"
	if special.left > 0 and special.plant != plant:
		return "Primero acaba la jarra de %s" % Cellar.PLANTS[special.plant].name
	if special.left + SPECIAL_GLASSES > SPECIAL_MAX:
		return "La jarra está llena"
	Cellar._add(hands.bags, plant, -1)
	special = {"plant": plant, "left": special.left + SPECIAL_GLASSES, "on": true}
	event.emit("special", {"on": true})
	return ""


## Lo que paga de más cada cliente por la especial.
func special_extra(plant: String) -> int:
	return int(Cellar.PLANTS[plant].price * cellar.worth(plant) * (1.3 if style == "magico" else 1.0) / 40.0) * 10


# Si la policía pasa por delante con la jarra a la vista, adiós jarra.
func _tick_special() -> void:
	if not special.on or cellar.cop.is_empty() or cellar.cop.pos.distance_to(stall()) > BUST_AT:
		return
	var fine := mini(money / 5, BUST_FINE) / (2 if cellar.friend("alcaldesa") else 1)
	money -= fine
	today.spent += fine
	special = {"plant": "", "left": 0, "on": false}
	rep = maxf(fame_floor(), rep - 0.5)
	event.emit("busted", {"fine": fine})


## Lo que pagan hoy por una caja: cuantas más vendes el mismo día, menos vale.
func box_price() -> int:
	return maxi(BOX_LEAST, BOX_SALE - BOX_DROP * int(today.get("boxes", 0)))


func staff_max(k: String) -> int:
	return (4 if flat else 2) if k == "picker" else 0 if shop.owned else 1


# Se va el último que entró y deja lo que llevaba.
func _dismiss(k: String) -> void:
	staff[k] -= 1
	if k == "picker":
		var w := pickers[staff[k]]
		lemons += w.load
		w.merge({"load": 0, "state": "idle", "t": 0.0, "plot": -1, "herb": -1}, true)


# Lo que sale de la sala de blanqueo.
func _bank(clean: int) -> void:
	if clean > 0:
		_earn(clean)
		today.laundered += clean


# La casa de al lado: mismo negocio, el doble de huerto.
func _move_in() -> void:
	flat = true
	_add_piece("desk", [-4.64, 0.0, 1.6, PI / 2])
	for i in 2:
		plots[FIRST + i].owned = true


# Muebles: se compran las veces que quieras y luego se colocan. Lo del jardín, una vez.
func _furnish(item: Variant) -> String:
	if not item is String or not HOME.has(item) or HOME[item].place == "gift":
		return "Eso no se vende"
	var d: Dictionary = HOME[item]
	if d.place == "out" and home.has(item):
		return "Eso ya lo tienes"
	if not flat:
		return "Primero necesitas tu casa"
	if furni.size() >= MOST_FURNITURE:
		return "Ya no te caben más muebles"
	if money < d.cost:
		return "Te faltan %s" % euros(d.cost - money)
	money -= d.cost
	today.spent += d.cost
	var before := home_left()
	home[item] = true
	if d.place == "in":
		_add_piece(item)
	rep = maxf(rep, fame_floor())
	event.emit("furnish", {"name": d.name, "item": item, "all": before > 0 and home_left() == 0})
	return ""


func _add_piece(k: String, at := []) -> void:
	furni.append({"id": _next_id, "k": k, "x": at[0] if at else 0.0, "y": at[1] if at else 0.0, "z": at[2] if at else 0.0, "r": at[3] if at else 0.0, "on": not at.is_empty(), "lit": true})
	_next_id += 1


func _piece(id: Variant) -> Dictionary:
	for f: Dictionary in furni:
		if id is int and f.id == id:
			return f
	return {}


## Muebles de ese tipo guardados, sin colocar.
func stored(k: String) -> Array:
	return furni.filter(func(f: Dictionary) -> bool: return f.k == k and not f.on)


# arg = [id, x, y, z, giro]
func _place(arg: Variant) -> String:
	if not (arg is Array and arg.size() == 5) or arg.slice(1).any(func(v: Variant) -> bool: return not v is float or not is_finite(v)):
		return "Sitio incorrecto"
	var f := _piece(arg[0])
	if f.is_empty():
		return "Ese mueble ya no está"
	if not fits(f.k, Vector2(arg[1], arg[3]), arg[4], f.id):
		return "Ahí no cabe"
	f.merge({"x": arg[1], "y": clampf(arg[2], 0.0, 2.4) if HOME[f.k].has("wall") else 0.0, "z": arg[3], "r": arg[4], "on": true}, true)
	return ""


static func _corners(at: Vector2, size: Vector2, r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		out.append(at + (c * size / 2).rotated(-r))
	return out


## ¿Cabe un mueble ahí? Dentro de la casa, sin pisar otros ni tapar la puerta.
func fits(k: String, at: Vector2, r: float, but := -1) -> bool:
	var d: Dictionary = HOME[k]
	if d.has("wall"):
		return absf(at.x) <= ROOM.x / 2 and absf(at.y) <= ROOM.y / 2
	var mine := _corners(at, d.size, r)
	for p in mine:
		if absf(p.x) > ROOM.x / 2 - 0.02 or absf(p.y) > ROOM.y / 2 - 0.02:
			return false
	if d.has("flat"):
		return true
	if _touch(mine, _corners(DOOR, Vector2(1.2, 1.3), 0.0)):
		return false
	for f: Dictionary in furni:
		var o: Dictionary = HOME[f.k]
		if f.on and f.id != but and not o.has("flat") and not o.has("wall") and _touch(mine, _corners(Vector2(f.x, f.z), o.size, f.r)):
			return false
	return true


# Dos rectángulos girados se tocan si ningún eje los separa.
static func _touch(a: PackedVector2Array, b: PackedVector2Array) -> bool:
	for q: PackedVector2Array in [a, b]:
		for i in 2:
			var axis := (q[i + 1] - q[i]).normalized()
			var lo := [INF, INF]
			var hi := [-INF, -INF]
			for w in 2:
				for p: Vector2 in [a, b][w]:
					lo[w] = minf(lo[w], p.dot(axis))
					hi[w] = maxf(hi[w], p.dot(axis))
			if hi[0] <= lo[1] + 0.03 or hi[1] <= lo[0] + 0.03:
				return false
	return true


## Cosas de la casa que faltan.
func home_left() -> int:
	return HOME.keys().filter(func(k: String) -> bool: return HOME[k].place != "gift" and not home.has(k)).size()


## Una casa bonita da buena fama: nunca baja de aquí.
func fame_floor() -> float:
	return minf(3.0, HOME_FAME * home.size())


func _earn(cents: int) -> void:
	money += cents
	stats.earned += cents


# ------------------------------------------------------------- Objetivos ---

func goal() -> String:
	if not started: return "Ve a la mesa y empieza tu negocio"
	if hands.box.has(LEMON_BOX): return "Lleva la caja al trastero o al cajón de la mesa"
	if not hands.box.is_empty():
		for t: Array in [["shelf", "Deja la caja en la estantería"], ["table", "Lleva la caja a la mesa"], ["garden", "Lleva la caja al baúl del huerto"]]:
			if not box_for(t[0]).is_empty(): return t[1]
	if is_night() and stats.served > 0: return "Es de noche. Entra en casa para terminar el día" if not hatch_open else "Es de noche: buen momento para el sótano. Entra en casa para dormir"
	if stats.planted == 0 and saplings == 0:
		if in_transit("sapling") == 0: return "Abre el portátil y compra un limonero y vasos"
		return "Coge la caja de la acera" if not boxes.is_empty() else "Espera al camión de reparto"
	if stats.planted == 0: return "Planta el limonero en el huerto"
	if stats.watered == 0: return "Riega el limonero"
	if stats.harvested == 0: return "Espera a que salgan limones y recógelos"
	if stats.squeezed == 0 and lemons == 0: return "Deja los limones en el cajón de la mesa"
	if stats.squeezed == 0 and cups == 0: return "Compra vasos en el portátil"
	if stats.squeezed == 0: return "Exprime 2 limones en la mesa"
	if stats.served == 0: return "Sirve a tu primer cliente en la mesa"
	if family == 0 and stats.served < FAMILY_AFTER[0]: return "Sirve %d limonadas (%d)" % [FAMILY_AFTER[0], stats.served]
	if family == 0: return "Llama a la puerta de casa y devuelve los 15 €"
	if not jobs.is_empty() and stats.get("jobs", 0) == 0 and not jobs.any(func(j: Dictionary) -> bool: return j.accepted): return "Tienes carta: mira el buzón"
	if not shed_open: return "Abre el trastero del abuelo, a la derecha de la casa"
	if not rug_moved: return "En el trastero se oye un zumbido... ¿Qué hay bajo la alfombra?"
	if not hatch_open: return "Abre la trampilla"
	if up.juicer == 0 and cellar.delivered > 0 and cellar.stats.laundered > 0: return "Compra la exprimidora en el portátil (%s)" % euros(SHOP.juicer.cost[0])
	if family == 1 and stats.served >= FAMILY_AFTER[1]: return "Papá quiere hablar contigo en la puerta de casa"
	if cellar.delivered >= 2 and cellar.up.phone == 0: return "Compra un móvil en el mercado negro (%s)" % euros(Cellar.MARKET.phone.cost[0])
	if family == 2 and not flat and (money > DREAM / 3 or cellar.delivered >= 15): return "Ahorra %s para mudarte (portátil, Mi casa)" % euros(DREAM)
	if flat and not home.has("bed"): return "Entra en tu casa y compra una cama de verdad"
	if not rival.attack.is_empty(): return "¡Los Agrios están en %s! Ve a echarlos: %s" % [Rival.ZONES[rival.attack.place], Cellar.PLACES[rival.attack.place].name]
	if party: return "Lleva a cada invitado lo que pide"
	if home.has("pool") and stats.get("parties", 0) == 0: return "Monta una fiesta: desde las 17 h, en la gramola del jardín de atrás"
	if rival.on and rival.final_ready() and not rival.challenged(): return "Todo el barrio está contigo: reta a %s en su puesto, enfrente de tu casa" % rival.boss().name
	if rival.on and rival.won == 0 and not rival.challenged(): return "Reta a %s en su puesto, al otro lado de la calle" % rival.boss().name
	if flat and hatch_open and not shop.owned and stats.served > 60: return "Ahorra %s y compra el local de enfrente (portátil, Mi negocio)" % euros(Store.COST) if money < Store.COST else "¡Ya puedes comprar el local de enfrente! Portátil, Mi negocio"
	if shop.owned:
		if shop.placed.size() < MOVE.size(): return "Mudanza: lleva las cajas al obrador de la tienda (%d de %d)" % [shop.placed.size(), MOVE.size()]
		if shop.lemons < 20 and shop.staff.farmer == 0: return "Recoge limones en el campo, detrás del local, y déjalos en el cajón"
		if shop.sold == 0 and shop.hold.is_empty() and shop.known.all(func(k: String) -> bool: return shop.have(k, self) == 0): return "Coge la bandeja de la máquina del obrador y llévala a la tienda"
		if shop.sold == 0: return "Atiende en el mostrador: coge lo que pidan y dáselo"
		if shop.known.size() < 2: return "Compra otra receta en la caja del local"
	var next := cellar.goal(self)
	if next == "" and rival.on: return "Hazte con el barrio: las seis zonas al 70 % (móvil, Barrio)"
	if next == "" and shop.owned and shop.known.size() < Store.PRODUCTS.size(): return "Completa la carta del local: %d de %d recetas" % [shop.known.size(), Store.PRODUCTS.size()]
	if next == "" and flat and home_left() > 0: return "Termina tu casa: faltan %d cosas" % home_left()
	return next if next != "" else "Lo tienes todo. El abuelo estaría orgulloso"


static func euros(cents: int) -> String:
	return ("-" if cents < 0 else "") + "%d,%02d €" % [absi(cents) / 100, absi(cents) % 100]


# --------------------------------------------------------------- Guardado ---

const SAVED: Array[String] = ["furni", "party_day", "levels", "jobs", "style", "styles", "closet", "wear", "herbs", "home", "special", "rug_moved", "store", "flat", "shipped", "started", "time", "day", "day_t", "today", "money", "price", "lemons", "cups", "glasses", "spray",
	"saplings", "rep", "family", "has_key", "shed_open", "hatch_open", "up", "stats", "plots", "staff", "hands", "boxes", "parcels"]


func to_dict() -> Dictionary:
	var d := {"version": SAVE_VERSION}
	for k in SAVED:
		var v: Variant = get(k)
		d[k] = v.duplicate(true) if v is Dictionary or v is Array else v
	# Lo que va en el camión se guarda como pendiente.
	for b: Dictionary in truck.get("load", []):
		d.parcels.append(b.duplicate(true))
	d.cellar = cellar.to_dict()
	d.rival = rival.to_dict()
	d.shop = shop.to_dict()
	if shop.hold.get("k", "") == "clasica":
		d.glasses += shop.hold.n
	return d


# Partidas de versiones anteriores: se rellena lo que no existía.
func _migrate(old: Dictionary) -> Dictionary:
	var d := to_dict()
	d.merge(old, true)
	d.version = SAVE_VERSION
	if old.get("version") == 3:
		d.cellar = Cellar.new().to_dict()
	d.rug_moved = old.get("rug_moved", old.get("hatch_open", false))
	d.plots = old.get("plots", plots).duplicate(true)
	for i in range(d.plots.size(), PLOTS.size()):
		d.plots.append(plots[i].duplicate())
	if old.get("version") in [9, 10, 11, 12, 13, 14]:
		return _own_furniture(d, old)
	if old.get("version") == 8:
		return _from_two_places(d, old)
	if old.get("flat", false):
		for i in 2:
			d.plots[FIRST + i].owned = true
	if old.get("version") == 7:
		return d
	if old.get("version") in [5, 6]:
		d.up = up.duplicate()
		d.up.merge(old.up, true)
		d.has_key = d.has_key or d.family > 0
		return d
	if old.get("up") is Dictionary:
		d.up = up.duplicate()
		for k: String in up:
			d.up[k] = old.up.get(k, 0)
		d.has_key = old.up.get("key", 0) > 0
		d.shed_open = d.has_key
	return d


# Hasta la versión 18 los muebles tenían sitio fijo y había un taller.
func _own_furniture(d: Dictionary, old: Dictionary) -> Dictionary:
	if old.get("workshop", false):
		d.money += 80000
		var parts := {"cinta": 300, "tolva": 8000, "prensa": 10000, "mezcla": 16000, "embotella": 12000, "etiqueta": 14000, "divisor": 2500, "salida": 4000}
		var worth := -34900  # lo que traía de serie
		for c: Variant in old.get("factory", {}).get("cells", []):
			if c is Array and c.size() == 2:
				worth += parts.get(c[0], 0)
		d.money += maxi(0, worth)
	if not old.get("flat", false) or old.has("furni"):
		return d
	var had: Dictionary = old.get("home", {})
	var spots := {"bed": [["bed", -3.9, -2.85, 0.0]], "sofa": [["sofa", 0.6, -0.6, PI], ["coffee", 0.6, -1.9, 0.0]], "tv": [["tv", 0.6, -3.72, 0.0]], "rug": [["rug", 0.6, -2.1, 0.0], ["lamp", -0.75, -3.6, 0.0]],
		"plants": [["plants", 2.3, -3.6, 0.0], ["plants", -4.6, 3.6, 0.0]], "table": [["table", -2.4, 1.9, 0.0], ["chair", -2.8, 1.15, 0.0], ["chair", -2.0, 2.65, PI]], "kitchen": [["kitchen", 4.62, -1.55, -PI / 2], ["fridge", 4.6, -3.4, -PI / 2]],
		"books": [["books", -4.8, -0.4, PI / 2]], "fish": [["fish", -0.6, 3.74, PI]], "arcade": [["arcade", 1.0, 3.55, PI]], "pictures": [["pictures", -3.9, -3.95, 0.0], ["pictures", 3.2, -3.95, 0.0]]}
	d.furni = [{"id": 900001, "k": "desk", "x": -4.64, "y": 0.0, "z": 1.6, "r": PI / 2, "on": true, "lit": true}]
	d.home = had.duplicate()
	for k: String in spots:
		if had.has(k):
			for s: Array in spots[k]:
				d.home[s[0]] = true
				d.furni.append({"id": 900001 + d.furni.size(), "k": s[0], "x": s[1], "y": 1.75 if s[0] == "pictures" else 0.0, "z": s[2], "r": s[3], "on": true, "lit": true})
	return d


# En la versión 9 había un terreno aparte, zapatillas y patinete: se devuelve el dinero
# de lo que ya no existe, y quien tenía la casita queda mudado.
func _from_two_places(d: Dictionary, old: Dictionary) -> Dictionary:
	d.home = old.home.duplicate()
	for gone: Array in [["shoes", 4000], ["scooter", 25000]]:
		if d.home.erase(gone[0]):
			d.money += gone[1]
	d.lemons += old.lemons2
	if old.land and not old.flat:
		d.money += 50000
		d.up = old.up.duplicate()
		for i: int in old.up.plot2:
			d.money += SHOP.plot2.cost[i]
		d.up.plot2 = 0
		for i in range(FIRST, PLOTS.size()):
			d.plots[i] = plots[i].duplicate()
	return d


## Devuelve false, sin tocar nada, si los datos no son de una partida válida.
func from_dict(d: Dictionary) -> bool:
	if d.get("version") in [3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14]:
		d = _migrate(d)
	if d.get("version") != SAVE_VERSION or not cellar.valid(d.get("cellar")):
		return false
	for k in SAVED:
		if not d.has(k) or typeof(d[k]) != typeof(get(k)):
			return false
	if d.plots.size() != PLOTS.size():
		return false
	for k in SAVED:
		if k == "plots":
			for i in plots.size():
				plots[i].merge(d.plots[i], true)
		elif k in ["boxes", "parcels", "jobs", "furni"]:
			set(k, d[k].duplicate(true))
		elif d[k] is Dictionary:
			get(k).merge(d[k].duplicate(true), true)
		else:
			set(k, d[k])
	for k: String in staff:  # antes era sí o no
		staff[k] = clampi(int(staff[k]), 0, staff_max(k))
	for list: Array in [boxes, parcels, jobs, furni]:
		for b: Dictionary in list:
			_next_id = maxi(_next_id, int(b.id) + 1)
	rival.from_dict(d.get("rival"))
	shop.from_dict(d.get("shop"))
	cellar.from_dict(d.cellar)
	return true


## Partida de prueba: negocio en marcha y sótano abierto.
func merge_trial() -> void:
	money = 15000
	family = FAMILY.size()
	has_key = true
	shed_open = true
	hatch_open = true
	rug_moved = true
	store = 2
	family = 1
	cups = 20
	lemons = 14
	glasses = 4
	spray = 5
	stats.merge({"planted": 2, "watered": 2, "harvested": 20, "squeezed": 40, "served": 40}, true)
	up.merge({"plot": 1, "juicer": 1, "basket": 1}, true)
	for i in 3:
		plots[i].merge({"owned": true, "planted": i < 2, "growth": 1.0 if i < 2 else 0.0, "ripe": 3 if i < 2 else 0, "water": 1.0}, true)
