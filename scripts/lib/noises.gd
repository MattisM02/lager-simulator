class_name Noises
extends RefCounted
## Geräusche aus der Halle, beim ersten Gebrauch ausgerechnet und im Raum abgespielt.

const RATE := 22050
const LOOPS: Array[StringName] = [&"diesel", &"beep", &"fork", &"freewheel", &"squeal", &"road", &"fan", &"whirr",
		&"train", &"jet", &"rain", &"roof"]
const ALL: Array[StringName] = [&"crate", &"wood", &"step", &"hiss", &"diesel", &"beep", &"fork", &"freewheel",
		&"squeal", &"road", &"shutter", &"fan", &"whirr", &"train", &"jet", &"horn", &"rain", &"roof"]

static var _streams := {}


## Spielt ein Geräusch einmal an einem Ort. parent bestimmt nur, mit wem es verschwindet.
static func play(parent: Node, id: StringName, at: Vector3, volume := 0.0, pitch := 1.0) -> void:
	var player := AudioStreamPlayer3D.new()
	player.bus = &"Welt"
	player.stream = stream(id)
	player.volume_db = volume
	# Kein Griff klingt genau wie der vorige.
	player.pitch_scale = pitch * randf_range(0.93, 1.07)
	player.unit_size = 4.0
	player.max_distance = 35.0
	parent.add_child(player)
	player.global_position = at
	player.finished.connect(player.queue_free)
	player.play()


## Dauergeräusch an einem Gegenstand, stumm bis set_level.
static func loop(parent: Node3D, id: StringName, reach := 30.0) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.bus = &"Welt"
	player.stream = stream(id)
	player.volume_db = -80.0
	player.max_distance = reach
	player.unit_size = reach / 6.0
	parent.add_child(player)
	return player


## Stärke von 0 bis 1. Was stumm ist, läuft nicht mit.
static func set_level(player: AudioStreamPlayer3D, level: float) -> void:
	if level < 0.003:
		if player.playing:
			player.stop()
		return
	player.volume_db = linear_to_db(level)
	if not player.playing:
		player.play()


static func stream(id: StringName) -> AudioStreamWAV:
	if not _streams.has(id):
		var mix := _mix(id)
		var data := PackedByteArray()
		data.resize(mix.size() * 2)
		for i in mix.size():
			data.encode_s16(i * 2, int(clampf(mix[i], -0.98, 0.98) * 32000.0))
		var result := AudioStreamWAV.new()
		result.format = AudioStreamWAV.FORMAT_16_BITS
		result.mix_rate = RATE
		result.data = data
		if id in LOOPS:
			result.loop_mode = AudioStreamWAV.LOOP_FORWARD
			result.loop_end = mix.size()
		_streams[id] = result
	return _streams[id]


static func _mix(id: StringName) -> PackedFloat32Array:
	match id:
		&"crate":
			# Kunststoff auf Kunststoff: zwei kurze Schläge
			var mix := _burst(0.2, 0.9, 55.0, 0.45)
			_ring(mix, 0.0, 240.0, 0.5, 40.0)
			_ring(mix, 0.045, 310.0, 0.35, 45.0)
			return _faded(mix)
		&"wood":
			var mix := _burst(0.4, 0.65, 30.0, 0.22)
			_ring(mix, 0.0, 88.0, 0.45, 14.0)
			_ring(mix, 0.0, 205.0, 0.25, 24.0)
			_ring(mix, 0.06, 150.0, 0.2, 26.0)
			return _faded(mix)
		&"step":
			var mix := _burst(0.12, 0.9, 48.0, 0.14)
			_ring(mix, 0.0, 95.0, 0.3, 45.0)
			return _faded(mix)
		&"hiss":
			return _faded(_burst(0.7, 0.55, 6.0, 0.8))
		&"diesel":
			# Eine Sekunde, nur ganze Schwingungen: Dann schließt die Schleife ohne Knacks.
			var mix := _looped_noise(RATE, 0.12, 0.35)
			for tone: Array in [[32, 0.34], [64, 0.24], [96, 0.16], [128, 0.1], [16, 0.12], [224, 0.04]]:
				_tone(mix, tone[0], tone[1])
			for i in mix.size():
				mix[i] *= 0.8 + 0.2 * sin(TAU * 16.0 * i / RATE)
			return mix
		&"beep":
			var mix := PackedFloat32Array()
			mix.resize(RATE)
			var on := RATE / 2
			for i in on:
				var edge := minf(1.0, minf(i, on - i) / 220.0)
				mix[i] = (0.42 * sin(TAU * 1180.0 * i / RATE) + 0.1 * sin(TAU * 3540.0 * i / RATE)) * edge
			return mix
		&"fork":
			var mix := _looped_noise(RATE / 2, 0.06, 0.5)
			for tone: Array in [[62, 0.3], [124, 0.2], [186, 0.1], [310, 0.07]]:
				_tone(mix, tone[0], tone[1])
			return mix
		&"squeal":
			# Gummi auf glattem Boden: ein rauer Ton, der leicht schwankt.
			var mix := _looped_noise(RATE / 2, 0.1, 0.6)
			for i in mix.size():
				var turn := TAU * i / mix.size()
				var sway := 1.6 * sin(turn * 4.0) + 0.9 * sin(turn * 11.0 + 1.0)
				var tone := 0.3 * sin(turn * 430.0 + sway) + 0.14 * sin(turn * 645.0 + sway * 1.5) + 0.08 * sin(turn * 860.0 + sway * 2.0)
				mix[i] += tone * (0.75 + 0.25 * sin(turn * 23.0))
			return mix
		&"road":
			# Vorbeifahrendes Auto: Reifen rauschen, der Motor brummt leise darunter.
			var mix := _looped_noise(RATE, 1.5, 0.12)
			for tone: Array in [[74, 0.09], [111, 0.05], [148, 0.04]]:
				_tone(mix, tone[0], tone[1])
			return mix
		&"rain":
			# Gleichmäßiges Rauschen, darüber einzelne helle Tropfen
			return _drops(_looped_noise(RATE * 3, 0.55, 0.4), 420, 1900.0, 0.1)
		&"roof":
			# Blech von innen: dumpf, mit vielen kleinen Schlägen
			return _drops(_looped_noise(RATE * 3, 1.3, 0.07), 300, 620.0, 0.2)
		&"fan":
			# Zwei Flügel je Schleife schieben Luft vorbei, dazu brummt leise der Motor.
			var count := roundi(RATE * 2.0 * Fittings.blade_time())
			var mix := _looped_noise(count, 1.6, 0.09)
			for i in count:
				mix[i] *= 0.35 + 0.65 * pow(0.5 - 0.5 * cos(TAU * 2.0 * i / count), 1.5)
			_tone(mix, roundi(count * 50.0 / RATE), 0.05)
			_tone(mix, roundi(count * 100.0 / RATE), 0.03)
			return mix
		&"whirr":
			# Elektromotor mit Getriebe: ein heller Ton mit Obertönen, leicht schwebend.
			var mix := _looped_noise(RATE, 0.12, 0.3)
			for tone: Array in [[320, 0.2], [326, 0.09], [640, 0.12], [960, 0.05], [1920, 0.03]]:
				_tone(mix, tone[0], tone[1])
			return mix
		&"train":
			# Güterzug von Weitem: dumpfes Rollen, dazu je Wagen zweimal zwei Schläge am Schienenstoß.
			var mix := _looped_noise(RATE, 1.7, 0.07)
			_tone(mix, 41, 0.08)
			_tone(mix, 58, 0.06)
			for beat: float in [0.1, 0.22, 0.52, 0.64]:
				_ring(mix, beat, 96.0, 0.3, 22.0)
				_ring(mix, beat, 410.0, 0.08, 40.0)
			return mix
		&"jet":
			# Strahltriebwerk: breites Tosen, darüber ein dünnes Pfeifen.
			var mix := _looped_noise(RATE * 2, 1.0, 0.16)
			for i in mix.size():
				mix[i] *= 0.88 + 0.12 * sin(TAU * 3.0 * i / mix.size())
			for tone: Array in [[178, 0.07], [4300, 0.018], [4306, 0.014]]:
				_tone(mix, tone[0], tone[1])
			return mix
		&"horn":
			# Schiffshorn: tiefer Ton mit vielen Obertönen, schwillt an und klingt aus.
			var mix := PackedFloat32Array()
			mix.resize(int(RATE * 3.2))
			for i in mix.size():
				var age := i / float(RATE)
				var sound := 0.0
				for over in range(1, 7):
					sound += sin(TAU * 82.0 * over * age) * 0.34 / over + sin(TAU * 82.7 * over * age) * 0.16 / over
				mix[i] = sound * smoothstep(0.0, 0.35, age) * (1.0 - smoothstep(2.3, 3.2, age))
			return _faded(mix)
		&"shutter":
			# Lamellen rattern über die Führung, zum Schluss schlägt das Tor an.
			var mix := _burst(1.95, 0.12, 0.6, 0.4)
			for slat in 24:
				_ring(mix, 0.02 + slat * 0.065, 520.0 + 60.0 * (slat % 3), 0.2, 60.0)
				_ring(mix, 0.02 + slat * 0.065, 1730.0 + 140.0 * (slat % 4), 0.1, 110.0)
			_ring(mix, 1.6, 72.0, 0.5, 14.0)
			_ring(mix, 1.6, 340.0, 0.2, 22.0)
			return _faded(mix)
		_:
			# Freilauf: zwölf Klicks je halbe Sekunde
			var mix := PackedFloat32Array()
			mix.resize(RATE / 2)
			for click in 12:
				_ring(mix, click / 24.0, 2600.0, 0.4, 420.0)
				_ring(mix, click / 24.0, 1150.0, 0.25, 260.0)
			return mix


## Rauschen, das abklingt. bright: 1 = hell, 0 = dumpf.
static func _burst(length: float, strength: float, decay: float, bright: float) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var mix := PackedFloat32Array()
	mix.resize(int(length * RATE))
	var last := 0.0
	for i in mix.size():
		last = lerpf(last, rng.randf_range(-1.0, 1.0), bright)
		mix[i] = last * strength * exp(-decay * i / RATE) * minf(1.0, i / 40.0)
	return mix


## Streut Tropfen über eine Schleife. Wer am Ende beginnt, klingt am Anfang aus.
static func _drops(mix: PackedFloat32Array, count: int, pitch: float, strength: float) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	for i in count:
		var from := rng.randi_range(0, mix.size() - 1)
		var step := TAU * pitch * rng.randf_range(0.6, 1.5) / RATE
		var loud := strength * pow(rng.randf(), 2.0)
		for age in 260:
			mix[(from + age) % mix.size()] += sin(age * step) * loud * exp(-age / 55.0)
	return mix


## Rauschen ohne Naht: Das Ende geht in den Anfang über.
static func _looped_noise(count: int, strength: float, bright: float) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var blend := 2000
	var raw := PackedFloat32Array()
	var last := 0.0
	for i in count + blend:
		last = lerpf(last, rng.randf_range(-1.0, 1.0), bright)
		raw.append(last * strength)
	for i in blend:
		raw[i] = lerpf(raw[count + i], raw[i], float(i) / blend)
	raw.resize(count)
	return raw


## Ganze Schwingungen über die Länge der Schleife.
static func _tone(mix: PackedFloat32Array, cycles: int, strength: float) -> void:
	for i in mix.size():
		mix[i] += sin(TAU * cycles * i / mix.size()) * strength


static func _ring(mix: PackedFloat32Array, from: float, pitch: float, strength: float, decay: float) -> void:
	for i in range(int(from * RATE), mix.size()):
		var age := i / float(RATE) - from
		if age * decay > 7.0:
			break
		mix[i] += sin(TAU * pitch * age) * strength * exp(-decay * age)


static func _faded(mix: PackedFloat32Array) -> PackedFloat32Array:
	for i in mini(600, mix.size()):
		mix[mix.size() - 1 - i] *= i / 600.0
	return mix
