class_name Effects
## Lo que le pasa a quien prueba cada planta. Solo es dibujo: las reglas no cambian.

const SONG: Array[String] = ["♪ La, la, laaa ♪", "♪ Limoncito de mi amor ♪", "♪ Ooooh ♪"]


## l es un comprador que ya tiene su bolsa: l.t va de SHOW_TIME a 0 (allí mismo) y luego se va.
static func show(who: Person, l: Dictionary, dt: float, faces: float) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	var on: float = l.get("on", clampf(Cellar.SHOW_TIME - l.t, 0.0, 99.0))  # segundos desde que la probó
	var here: bool = l.t > 0.0
	var rise := smoothstep(0.3, 3.0, on)
	var gait := "walk"
	who.set_mood("happy")
	who.calm = 1.0
	who.lift = 0.0
	match l.plant:
		"azul":  # flota a un palmo del suelo, y se va flotando
			who.lift = rise * (0.38 + 0.10 * sin(now * 2.0))
			who.gesture = "happy" if here else "idle"
			who.say.text = "¡Estoy flotando!" if here else ""
		"verde":  # se ríe a carcajadas
			who.gesture = "happy"
			who.lift = 0.07 * absf(sin(now * 11.0))
			who.say.text = ["¡Ja!", "¡Ja, ja!", "¡JA, JA, JA!"][int(now * 2.5) % 3]
		"roja":  # solo sabe cantar
			who.gesture = "talk"
			who.say.text = SONG[int(now * 0.6) % SONG.size()]
		"oro":  # a cámara lenta
			who.calm = 0.22
			who.gesture = "happy" if here else ""
			who.say.text = "Quééé... tranquiiilo... todoooo..." if here else ""
		"globo":  # sale volando y desaparece en el cielo
			who.gesture = "happy"
			who.lift = pow(maxf(0.0, on - 1.0), 2.0) * 0.22
			who.say.text = "¡Ja, ja! ¡Que me voooooy!" if on > 1.0 else ""
			who.rotation.y += dt * 1.6
			faces = NAN
		"opera":  # canta a tres metros del suelo
			who.gesture = "talk"
			who.lift = rise * (3.0 + 0.2 * sin(now * 1.4))
			who.say.text = "♪ ¡O SOLE LIMÓOOON! ♪"
		"karaoke":  # concierto con saltos
			who.gesture = "happy" if int(now * 1.2) % 2 else "talk"
			who.lift = 0.30 * absf(sin(now * 5.0))
			who.say.text = "♪ ¡Y AHORA TODOS! ♪"
		"pluma":  # sube de un salto y tarda una eternidad en bajar
			who.gesture = "talk"
			who.calm = 0.5
			who.lift = 5.0 * smoothstep(0.4, 1.6, on) * (1.0 - clampf((on - 1.6) / 16.0, 0.0, 1.0))
			who.say.text = "¡Uoooo!" if on < 3.0 else "Bajo... enseguida..."
		"siesta":  # se queda dormido de golpe
			who.gesture = "fall" if on < 1.2 else who.gesture
			if here:
				who.gesture = "fall"
				who.calm = 0.0 if on > 0.95 and on < Cellar.SHOW_TIME - 1.4 else 1.0
				who.say.text = "Zzz..." if on > 1.0 else ""
			else:
				who.gesture = ""
		"sol":  # sube despacio, gira y alumbra la calle entera
			who.gesture = "happy"
			who.lift = rise * (1.6 + 0.25 * sin(now * 1.7))
			who.rotation.y += dt * 1.2
			faces = NAN
			who.say.text = "¡Soy el sol!" if int(now * 0.5) % 2 else "Qué calorcito..."
			who.shine(rise * (2.6 + 0.5 * sin(now * 5.0)))
		"eco":  # repite todo lo que dice
			who.gesture = "talk"
			who.say.text = ["¡Qué bueno!", "¡Qué bueno...!", "qué bueno...", "...bueno..."][int(now * 1.4) % 4]
	if not here:
		# Al irse, quien no flota ni duerme vuelve a andar.
		if l.plant not in ["azul", "globo", "opera", "pluma", "sol"]:
			who.gesture = ""
	who.move(l.pos, dt, faces, gait)
