class_name Person
extends Node3D
## Persona animada. Anda, corre y gesticula; cambia de cara según el ánimo.

const LOOKS: Array[String] = ["ana", "paco", "lucia", "luis", "marta", "omar", "mei", "kenji", "jordi"]
const WOMEN: Array[String] = ["ana", "lucia", "marta", "mei", "madre", "raro2"]
const PACE := {"walk": 1.35, "walk_cup": 1.35, "sneak": 1.35, "run": 3.9}  # m/s a los que se grabó cada animación

var look := ""
var anim: AnimationPlayer
var say: Label3D
var gesture := ""  # si no está vacío, manda sobre andar o esperar
var _vel := Vector3.ZERO
var _faces: Array[MeshInstance3D] = []
var _mood := {"happy": 0.0, "angry": 0.0}
var _mood_to := ""
var _cup: Node3D
var _glow: OmniLight3D
var _clothes := {}
var _worn := {}
var lift := 0.0  # altura extra (hay plantas que hacen flotar)
var calm := 1.0  # velocidad de los gestos


static func of(n: int) -> String:
	return LOOKS[n % LOOKS.size()]


static func voice(who: String) -> String:
	return "m" if WOMEN.has(who) else "h"


static func create(who: String) -> Person:
	var p := Person.new()
	p.look = who
	var body := Props.make("people/" + who, p)
	p.anim = body.find_child("AnimationPlayer")
	for a in p.anim.get_animation_list():
		p.anim.get_animation(a).loop_mode = Animation.LOOP_NONE if a in ["fall", "take"] else Animation.LOOP_LINEAR
	for m: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		if m.find_blend_shape_by_name("happy") >= 0:
			p._faces.append(m)
	p.say = Props.label(p, "", Vector3(0, 2.05, 0), 34)
	p.play("idle")
	p.anim.seek(randf() * 3.0)
	return p


func play(a: String, speed := 1.0) -> void:
	if anim.current_animation != a and anim.assigned_animation != a or (a not in ["fall", "take"] and not anim.is_playing()):
		anim.play(a, 0.2)
	anim.speed_scale = speed * calm


func set_mood(m: String) -> void:
	_mood_to = m


## Vaso (o bolsa) en la mano derecha, para quien se lleva lo suyo.
func hold_cup(what := "vaso") -> void:
	if _cup:
		return
	var sk: Skeleton3D = find_children("*", "Skeleton3D", true, false)[0]
	for bone in ["wrist.R", "wrist_R"]:
		if sk.find_bone(bone) >= 0:
			var at := BoneAttachment3D.new()
			at.bone_name = bone
			sk.add_child(at)
			_cup = Props.make("props/" + what, at, Vector3(0, 0.07, 0.03))
			_cup.rotation.x = PI / 2
			return


## Ropa puesta: lo que ya no va se quita. wear = {sitio: clave}.
func dress(wear: Dictionary) -> void:
	var sk: Skeleton3D = find_children("*", "Skeleton3D", true, false)[0]
	for slot: String in ["head", "face", "body"]:
		var k: String = wear.get(slot, "")
		if _worn.get(slot, "") == k:
			continue
		_worn[slot] = k
		if _clothes.has(slot):
			_clothes[slot].queue_free()
			_clothes.erase(slot)
		if k == "":
			continue
		var at := BoneAttachment3D.new()
		at.bone_name = "spine02" if slot == "body" else "head"
		sk.add_child(at)
		var fit: Array = {"head": [Vector3(0, 0.345, 0.0), 1.06], "face": [Vector3(0, 0.205, 0.165), 1.05], "body": [Vector3(0, -0.02, 0.0), 1.02]}[slot]
		Props.make("props/g_" + k, at, fit[0], 0.0, fit[1])
		_clothes[slot] = at


## Brilla como una bombilla (Sol de Limón).
func shine(energy: float) -> void:
	if _glow == null:
		_glow = OmniLight3D.new()
		_glow.light_color = Color(1.0, 0.72, 0.25)
		_glow.omni_range = 9.0
		_glow.position.y = 1.2
		add_child(_glow)
	_glow.light_energy = energy


# La posición de las reglas avanza a saltos de 1/60 s y la pantalla puede ir
# más rápida, así que se suaviza; si no, la persona parecería parada a ratos.
func move(to: Vector3, dt: float, still_angle := NAN, walk := "walk") -> void:
	to.y += lift
	var before := position
	if position.distance_to(to) > 12.0 or (lift == 0.0 and position.distance_to(to) > 3.0):
		position = to
		before = to
	else:
		position = position.lerp(to, 1.0 - exp(-14.0 * dt))
	_vel = _vel.lerp((position - before) / maxf(dt, 0.0001), 1.0 - exp(-10.0 * dt))
	var flat := Vector3(_vel.x, 0, _vel.z)
	if gesture != "":
		play(gesture)
		if not is_nan(still_angle):
			rotation.y = lerp_angle(rotation.y, still_angle, minf(1.0, dt * 6))
	elif flat.length() > 0.25:
		rotation.y = lerp_angle(rotation.y, atan2(flat.x, flat.z), minf(1.0, dt * 9))
		if walk == "walk" and _cup:
			walk = "walk_cup"
		play(walk, clampf(flat.length() / PACE[walk], 0.5, 2.2))
	else:
		if not is_nan(still_angle):
			rotation.y = lerp_angle(rotation.y, still_angle, minf(1.0, dt * 6))
		play("idle")
	if _cup:  # siempre derecho, mueva como mueva la mano
		_cup.global_rotation = Vector3(0, rotation.y, 0)
	for k: String in _mood:
		_mood[k] = move_toward(_mood[k], 1.0 if k == _mood_to else 0.0, dt * 6.0)
		for m in _faces:
			m.set_blend_shape_value(m.find_blend_shape_by_name(k), _mood[k])
