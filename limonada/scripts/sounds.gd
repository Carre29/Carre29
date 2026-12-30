class_name Sounds
extends Node
## Efectos generados por código, para no depender de archivos de nadie.

const RATE := 22050
var volume := 0.7
var _bank := {}
var _players: Array[AudioStreamPlayer] = []


func _ready() -> void:
	# nombre: [[frecuencia inicial, final, duración, ruido 0..1], ...]
	var defs := {
		"served": [[880, 880, 0.07, 0.0], [1320, 1320, 0.16, 0.0]],
		"harvest": [[420, 760, 0.1, 0.0]],
		"squeezed": [[260, 140, 0.16, 0.5]],
		"water": [[900, 500, 0.35, 0.85]],
		"spray": [[3000, 2500, 0.3, 1.0]],
		"squash": [[200, 90, 0.1, 0.4]],
		"plant": [[160, 220, 0.14, 0.3]],
		"bought": [[660, 660, 0.06, 0.0], [880, 880, 0.06, 0.0], [1100, 1100, 0.12, 0.0]],
		"error": [[220, 180, 0.16, 0.0]],
		"lost": [[400, 220, 0.3, 0.0]],
		"thief": [[520, 520, 0.12, 0.0], [390, 390, 0.12, 0.0], [520, 520, 0.12, 0.0], [390, 390, 0.2, 0.0]],
		"order": [[990, 990, 0.09, 0.0], [0, 0, 0.05, 0.0], [990, 990, 0.09, 0.0]],
		"accepted": [[520, 780, 0.12, 0.0]],
		"delivered": [[660, 660, 0.07, 0.0], [990, 990, 0.18, 0.0]],
		"market": [[660, 660, 0.06, 0.0], [880, 880, 0.12, 0.0]],
		"packed": [[1500, 900, 0.12, 0.8]],
		"crossed": [[300, 900, 0.5, 0.2]],
		"discovered": [[523, 523, 0.10, 0.0], [659, 659, 0.10, 0.0], [784, 784, 0.10, 0.0], [1047, 1047, 0.30, 0.0]],
		"caught": [[700, 900, 0.18, 0.0], [900, 700, 0.18, 0.0], [700, 900, 0.18, 0.0], [900, 700, 0.25, 0.0]],
		"cop": [[1800, 2100, 0.12, 0.1], [2100, 1800, 0.18, 0.1]],
		"order_failed": [[400, 220, 0.3, 0.0]],
		"hatch": [[80, 60, 0.7, 0.4], [330, 660, 0.9, 0.0]],
	}
	for k in defs:
		_bank[k] = _make(defs[k])
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)


func play(sound: String) -> void:
	if not _bank.has(sound) or volume <= 0.0:
		return
	for p in _players:
		if not p.playing:
			p.stream = _bank[sound]
			p.volume_db = linear_to_db(volume) - 8.0
			p.pitch_scale = randf_range(0.95, 1.05)
			p.play()
			return


func _make(parts: Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	var phase := 0.0
	for part in parts:
		var n := int(part[2] * RATE)
		for i in n:
			var t := float(i) / n
			phase += lerpf(part[0], part[1], t) / RATE
			var v: float = lerpf(sin(phase * TAU), randf_range(-1, 1), part[3])
			v *= minf(1.0, t * 20.0) * pow(1.0 - t, 1.5)
			var at := data.size()
			data.resize(at + 2)
			data.encode_s16(at, int(v * 20000))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.data = data
	return s
