class_name Factory
extends RefCounted
## Reglas del taller: una cuadrícula donde cada pieza recibe cosas, las cambia y las pasa
## a la casilla de delante. No sabe nada de gráficos. Sim la hace avanzar.

const W := 10
const H := 6
const STEP: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]  # arriba, derecha, abajo, izquierda
const LEMONS := 5  # limones por tanda
const KEEP_BOXES := 1  # cajas del trastero que no toca
# time: segundos por tanda. takes: lo que acepta.
const PIECES := {
	"cinta": {"name": "Cinta", "desc": "Lleva las cosas en la dirección de la flecha. Arrastra para poner varias.", "cost": 300, "time": 0.7},
	"tolva": {"name": "Tolva", "desc": "Saca limones de las cajas del trastero.", "cost": 8000, "time": 2.0},
	"prensa": {"name": "Exprimidora", "desc": "Limones → zumo. Es lenta: quizá necesites dos.", "cost": 10000, "time": 4.0, "takes": "limones"},
	"mezcla": {"name": "Mezcladora", "desc": "Da sabor al zumo con lo que cosechas en los bancales. La botella vale más.", "cost": 16000, "time": 3.0, "takes": "zumo"},
	"embotella": {"name": "Embotelladora", "desc": "Zumo → botella.", "cost": 12000, "time": 2.5, "takes": "zumo"},
	"etiqueta": {"name": "Etiquetadora", "desc": "Pone etiqueta a la botella, y así vale más.", "cost": 14000, "time": 2.0, "takes": "botella"},
	"divisor": {"name": "Divisor", "desc": "Reparte por turnos: delante, izquierda y derecha.", "cost": 2500, "time": 0.7},
	"salida": {"name": "Caja de venta", "desc": "Vende cada botella que le llega.", "cost": 4000, "time": 0.0, "takes": "botella"},
}
const PRICE := 120
const PRICE_FLAVOR := 60
const PRICE_LABEL := 60

var cells: Array = []  # {} o {type, dir, item, out, t, turn}
var feed := 0  # limones de la caja abierta
var sold := 0
var earned := 0
var recent: Array[float] = []  # cuándo se vendieron las últimas, para saber el ritmo
var time := 0.0
var _next := 1


func _init() -> void:
	for i in W * H:
		cells.append({})


static func cell(x: int, y: int) -> int:
	return y * W + x if x >= 0 and y >= 0 and x < W and y < H else -1


static func ahead(i: int, dir: int) -> int:
	return cell(i % W + STEP[dir].x, i / W + STEP[dir].y)


static func make(type: String, dir: int) -> Dictionary:
	return {"type": type, "dir": dir, "item": {}, "out": {}, "t": 0.0, "turn": 0}


## Cadena sencilla que ya viene montada, para ver cómo funciona.
func starter() -> void:
	var row := ["tolva", "cinta", "prensa", "cinta", "embotella", "cinta", "salida"]
	for k in row.size():
		cells[cell(1 + k, 2)] = make(row[k], 1)


# ---------------------------------------------------------------- Avance ---

func tick(dt: float, sim: Sim) -> void:
	time += dt
	while not recent.is_empty() and recent[0] < time - 60.0:
		recent.pop_front()
	for i in cells.size():
		var c: Dictionary = cells[i]
		if c.is_empty():
			continue
		match c.type:
			"cinta", "divisor": _tick_belt(i, c, dt)
			"tolva": _tick_hopper(i, c, dt, sim)
			"salida": _tick_sale(c, sim)
			_: _tick_machine(i, c, dt, sim)


func _tick_belt(i: int, c: Dictionary, dt: float) -> void:
	if c.item.is_empty():
		return
	c.t = minf(1.0, c.t + dt / PIECES[c.type].time)
	if c.t < 1.0:
		return
	if c.type == "cinta":
		if _push(i, c.dir, c.item):
			c.item = {}
		return
	# Divisor: por turnos, pero nunca de vuelta por donde vino.
	var ways := [c.dir, posmod(c.dir - 1, 4), posmod(c.dir + 1, 4)]
	for k in 3:
		var d: int = ways[(c.turn + k) % 3]
		if _push(i, d, c.item):
			c.item = {}
			c.turn = (c.turn + k + 1) % 3
			return


func _tick_hopper(i: int, c: Dictionary, dt: float, sim: Sim) -> void:
	if c.out.is_empty():
		if feed < LEMONS and sim.store > KEEP_BOXES:
			sim.store -= 1
			feed += Sim.BOX_LEMONS
		if feed < LEMONS:
			c.t = 0.0
			return
		c.t += dt
		if c.t >= PIECES.tolva.time:
			c.t = 0.0
			feed -= LEMONS
			c.out = {"id": _next, "kind": "limones", "flavor": false, "label": false, "from": c.dir}
			_next += 1
	elif _push(i, c.dir, c.out):
		c.out = {}


func _tick_machine(i: int, c: Dictionary, dt: float, sim: Sim) -> void:
	if not c.out.is_empty():
		if _push(i, c.dir, c.out):
			c.out = {}
		return
	if c.item.is_empty():
		return
	if c.type == "mezcla" and c.t == 0.0 and not c.item.flavor and not _use_flavor(sim):
		return
	c.t += dt
	if c.t < PIECES[c.type].time:
		return
	c.t = 0.0
	var it: Dictionary = c.item
	c.item = {}
	match c.type:
		"prensa": it.kind = "zumo"
		"mezcla": it.flavor = true
		"embotella": it.kind = "botella"
		"etiqueta": it.label = true
	c.out = it


func _tick_sale(c: Dictionary, sim: Sim) -> void:
	if c.item.is_empty():
		return
	var pay := value(c.item)
	c.item = {}
	sold += 1
	earned += pay
	recent.append(time)
	sim._earn(pay)
	sim.today.sales += pay


# Gasta una ración del sabor del que haya más.
func _use_flavor(sim: Sim) -> bool:
	var best := -1
	for k: int in sim.up.flavor:
		if sim.herbs[k].stock > 0 and (best < 0 or sim.herbs[k].stock > sim.herbs[best].stock):
			best = k
	if best < 0:
		return false
	sim.herbs[best].stock -= 1
	return true


static func value(it: Dictionary) -> int:
	return PRICE + (PRICE_FLAVOR if it.flavor else 0) + (PRICE_LABEL if it.label else 0)


# Intenta pasar algo a la casilla de al lado. d es hacia dónde se mueve.
func _push(i: int, d: int, it: Dictionary) -> bool:
	var to := ahead(i, d)
	if to < 0 or not accepts(to, d, it):
		return false
	var c: Dictionary = cells[to]
	it.from = d
	c.item = it
	c.t = 0.0
	return true


func accepts(to: int, d: int, it: Dictionary) -> bool:
	var c: Dictionary = cells[to]
	if c.is_empty() or c.type == "tolva" or not c.item.is_empty() or not c.out.is_empty():
		return false
	if c.type != "salida" and d == (c.dir + 2) % 4:
		return false  # no se entra por donde sale
	var takes: String = PIECES[c.type].get("takes", "")
	if takes != "" and it.kind != takes:
		return false
	return not (c.type == "etiqueta" and it.label) and not (c.type == "mezcla" and it.flavor)


func per_minute() -> int:
	return recent.size()


## Qué le pasa a una pieza, para ayudar a arreglar la cadena. "" si va bien.
func trouble(i: int, sim: Sim) -> String:
	var c: Dictionary = cells[i]
	if c.is_empty() or c.type == "salida":
		return ""
	if c.type == "tolva" and c.out.is_empty() and feed < LEMONS:
		return "No quedan cajas de limones en el trastero"
	if c.type == "mezcla" and not c.item.is_empty() and c.t == 0.0 and sim.flavors() == 0:
		return "Faltan sabores: cosecha los bancales"
	var it: Dictionary = c.out if not c.out.is_empty() else c.item if c.type in ["cinta", "divisor"] and c.t >= 1.0 else {}
	if it.is_empty():
		return ""
	var to := ahead(i, c.dir)
	if to < 0 or cells[to].is_empty():
		return "Delante no hay nada" if c.type != "divisor" else ""
	var next: Dictionary = cells[to]
	var takes: String = PIECES[next.type].get("takes", "")
	if takes != "" and takes != it.kind:
		return "%s no acepta %s, solo %s" % [PIECES[next.type].name, it.kind, takes]
	if next.type == "tolva" or (next.type != "salida" and c.dir == (next.dir + 2) % 4):
		return "Choca de frente con %s" % PIECES[next.type].name.to_lower()
	return ""


# -------------------------------------------------------------- Acciones ---

func act(action: String, arg: Variant, sim: Sim) -> String:
	match action:
		"fac_place":
			if not (arg is Array and arg.size() == 3 and _ok(arg[0]) and arg[1] is String and PIECES.has(arg[1]) and arg[2] is int and arg[2] >= 0 and arg[2] < 4):
				return "Pieza incorrecta"
			var old: Dictionary = cells[arg[0]]
			var back: int = PIECES[old.type].cost if not old.is_empty() else 0
			var cost: int = PIECES[arg[1]].cost
			if not old.is_empty() and old.type == arg[1]:
				old.dir = arg[2]
				return ""
			if sim.money + back < cost:
				return "Te faltan %s" % Sim.euros(cost - back - sim.money)
			sim.money += back - cost
			sim.today.spent += cost - back
			cells[arg[0]] = make(arg[1], arg[2])
		"fac_remove":
			if not _ok(arg) or cells[arg].is_empty():
				return "Ahí no hay nada"
			var cost: int = PIECES[cells[arg].type].cost
			sim.money += cost
			sim.today.spent -= cost
			cells[arg] = {}
	return ""


func _ok(i: Variant) -> bool:
	return i is int and i >= 0 and i < cells.size()


# --------------------------------------------------------------- Guardado ---

## Se guardan las piezas, no lo que va por las cintas.
func to_dict() -> Dictionary:
	return {"cells": cells.map(func(c: Dictionary) -> Array: return [] if c.is_empty() else [c.type, c.dir]), "feed": feed, "sold": sold, "earned": earned}


func from_dict(d: Variant) -> void:
	if not d is Dictionary or not d.get("cells") is Array or d.cells.size() != W * H:
		return
	for i in cells.size():
		var c: Variant = d.cells[i]
		cells[i] = make(c[0], c[1]) if c is Array and c.size() == 2 and PIECES.has(c[0]) else {}
	feed = int(d.get("feed", 0))
	sold = int(d.get("sold", 0))
	earned = int(d.get("earned", 0))
