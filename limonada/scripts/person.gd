class_name Person
extends Node3D
## Persona animada. Anda sola cuando cambia de sitio.

const LOOKS: Array[String] = ["ana", "paco", "lucia", "luis", "marta", "omar", "mei", "kenji", "jordi"]
const STRIDE := 1.35  # m/s a los que se grabó la animación de andar

var anim: AnimationPlayer
var say: Label3D


static func create(look: String) -> Person:
	var p := Person.new()
	var body := Props.make("people/" + look, p)
	p.anim = body.find_child("AnimationPlayer")
	for a in p.anim.get_animation_list():
		p.anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	p.say = Props.label(p, "", Vector3(0, 2.05, 0), 34)
	p.play("idle")
	p.anim.seek(randf() * 3.0)
	return p


func play(a: String, speed := 1.0) -> void:
	if anim.current_animation != a:
		anim.play(a, 0.25)
	anim.speed_scale = speed


func move(to: Vector3, dt: float, still_angle := NAN, walk := "walk") -> void:
	var step := to - position
	step.y = 0.0
	var speed := step.length() / maxf(dt, 0.001)
	position = to
	if speed > 0.25:
		rotation.y = lerp_angle(rotation.y, atan2(step.x, step.z), minf(1.0, dt * 8))
		play(walk, clampf(speed / STRIDE, 0.5, 2.6))
	else:
		if not is_nan(still_angle):
			rotation.y = lerp_angle(rotation.y, still_angle, minf(1.0, dt * 6))
		play("idle")
