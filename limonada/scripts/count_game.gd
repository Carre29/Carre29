class_name CountGame
extends PackGame
## Minijuego de la lavandería: cada billete limpio, a su montón.

signal counted(slips: int)

const VALUES: Array[String] = ["5", "10", "20", "50"]
const TINT := {"5": Color(0.42, 0.62, 0.52), "10": Color(0.80, 0.38, 0.30), "20": Color(0.28, 0.48, 0.82), "50": Color(0.92, 0.62, 0.25)}
const BILLS := 9

var _trays := {}


# Billetes mezclados abajo y cuatro montones arriba.
func _choose() -> void:
	_clear()
	phase = "fill"
	_misses = 0
	_panel.hide()
	_title.text = "Cada billete, a su montón"
	for i in VALUES.size():
		var v := VALUES[i]
		var n := Node3D.new()
		add_child(n)
		n.position = Vector3((i - 1.5) * 0.36, 0.0, -0.16)
		Props.box(n, Vector3(0.27, 0.006, 0.19), Vector3(0, 0.003, 0), Props.color(TINT[v] * 0.55))
		Props.box(n, Vector3(0.25, 0.007, 0.17), Vector3(0, 0.0035, 0), Props.color(TINT[v]))
		var l := Props.label(n, v + " €", Vector3(0, 0.012, 0.125), 34, Color.WHITE, false)
		l.rotation.x = -PI / 2
		l.pixel_size = 0.0014
		l.shaded = false
		l.outline_size = 8
		l.outline_modulate = Color(0.05, 0.05, 0.08)
		_piles[v] = {"node": n, "at": n.position}
		_trays[v] = 0
	for i in BILLS:
		var v := VALUES[randi() % 4] if i > 3 else VALUES[i]
		var f := Props.make("props/billete" + v, self, Vector3(randf_range(-0.6, 0.6), 0.02 + i * 0.004, 0.5), randf_range(-0.7, 0.7), 1.15)
		_flowers.append({"node": f, "home": Vector3((i - (BILLS - 1) / 2.0) * 0.15, 0.006 + i * 0.004, 0.15 + randf_range(-0.05, 0.08)), "bag": -1, "value": v, "turn": randf_range(-0.7, 0.7)})


func _grab() -> void:
	var best := 0.10
	for i in _flowers.size():
		var gap := _flat(_flowers[i].node.position, _mouse)
		if phase == "fill" and _flowers[i].bag < 0 and gap < best:
			best = gap
			_held = i
	if _held >= 0:
		sounds.play("recoger")


func _drop() -> void:
	if _held < 0:
		return
	var f := _flowers[_held]
	_held = -1
	for v: String in _piles:
		if absf(_piles[v].at.x - _mouse.x) < 0.17 and absf(_piles[v].at.z - _mouse.z) < 0.14:
			if v != f.value:
				_misses += 1
				sounds.play("no")
				return
			_trays[v] += 1
			f.bag = 1
			f.home = _piles[v].at + Vector3(0, 0.006 + _trays[v] * 0.005, 0)
			f.turn = randf_range(-0.12, 0.12)
			sounds.play("soltar")
			if _flowers.all(func(o: Dictionary) -> bool: return o.bag >= 0):
				_all_sorted()
			return


func _all_sorted() -> void:
	phase = "out"
	_title.text = "¡Cuadra al céntimo!" if _misses == 0 else "Contado"
	var t := create_tween()
	t.tween_interval(0.9)
	t.tween_callback(func() -> void:
		counted.emit(_misses)
		close())


func _move_things(dt: float) -> void:
	var k := 1.0 - exp(-16.0 * dt)
	for i in _flowers.size():
		var f := _flowers[i]
		var to: Vector3 = Vector3(_mouse.x, 0.09, _mouse.z) if i == _held else f.home
		f.node.position = f.node.position.lerp(to, 1.0 - exp(-30.0 * dt) if i == _held else k)
		f.node.rotation.y = lerp_angle(f.node.rotation.y, 0.0 if i == _held else f.turn, k)
