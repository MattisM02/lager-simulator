class_name Sounds
extends Node
## Kurze Töne der Oberfläche, beim ersten Start ausgerechnet.
## Jede Stimme ist [Beginn in s, Tonhöhe in Hz, Stärke, Abklingen je s, Obertöne].

const RATE := 32000
## Klangfarben: [Vielfaches der Tonhöhe, Anteil, zusätzliches Abklingen]
const WOOD := [[1.0, 1.0, 0.0], [3.9, 0.25, 22.0], [9.2, 0.08, 45.0]]
const METAL := [[1.0, 1.0, 0.0], [2.76, 0.45, 5.0], [5.4, 0.25, 11.0], [8.9, 0.1, 18.0]]
const SOFT := [[1.0, 1.0, 0.0], [2.0, 0.22, 3.0], [3.0, 0.07, 6.0]]
const VOICES := {
	&"open": {"length": 0.16, "volume": -17.0, "notes": [[0.0, 520.0, 0.7, 30.0, WOOD], [0.035, 780.0, 0.7, 30.0, WOOD]]},
	&"close": {"length": 0.16, "volume": -18.0, "notes": [[0.0, 780.0, 0.6, 32.0, WOOD], [0.035, 520.0, 0.6, 32.0, WOOD]]},
	&"buy": {"length": 0.6, "volume": -11.0, "notes": [[0.0, 130.0, 0.9, 16.0, SOFT], [0.0, 659.3, 0.6, 11.0, WOOD],
		[0.07, 987.8, 0.6, 9.0, WOOD], [0.07, 1975.5, 0.18, 8.0, METAL]]},
	&"denied": {"length": 0.22, "volume": -15.0, "notes": [[0.0, 196.0, 0.8, 22.0, SOFT], [0.08, 164.8, 0.8, 20.0, SOFT]]},
	&"coin": {"length": 0.5, "volume": -13.0, "notes": [[0.0, 1318.5, 0.5, 13.0, METAL], [0.055, 1760.0, 0.6, 9.0, METAL]]},
	&"grip": {"length": 0.3, "volume": -17.0, "notes": [[0.0, 698.5, 0.6, 18.0, WOOD], [0.0, 1396.9, 0.2, 14.0, METAL]]},
	&"precise": {"length": 0.9, "volume": -13.0, "notes": [[0.0, 784.0, 0.5, 8.0, METAL], [0.08, 1174.7, 0.5, 6.0, METAL], [0.16, 1568.0, 0.4, 5.0, METAL]]},
	&"goal": {"length": 1.1, "volume": -11.0, "notes": [[0.0, 523.3, 0.5, 6.0, SOFT], [0.11, 784.0, 0.6, 4.5, SOFT], [0.11, 1568.0, 0.2, 6.0, METAL]]},
	&"rush": {"length": 0.9, "volume": -12.0, "notes": [[0.0, 880.0, 0.5, 12.0, METAL], [0.12, 880.0, 0.5, 12.0, METAL], [0.24, 1318.5, 0.6, 6.0, METAL]]},
	# Prüfplatz: Anstrich, Stempel, Urteil, Durchleuchter
	&"flag": {"length": 0.14, "volume": -15.0, "notes": [[0.0, 1100.0, 0.5, 60.0, WOOD], [0.03, 900.0, 0.4, 60.0, WOOD]]},
	&"stamp": {"length": 0.4, "volume": -7.0, "notes": [[0.0, 82.0, 1.0, 14.0, SOFT], [0.0, 240.0, 0.6, 40.0, WOOD], [0.012, 1900.0, 0.12, 70.0, METAL]]},
	&"right": {"length": 0.7, "volume": -12.0, "notes": [[0.1, 659.3, 0.5, 9.0, SOFT], [0.2, 987.8, 0.55, 7.0, SOFT], [0.2, 1975.5, 0.12, 9.0, METAL]]},
	&"wrong": {"length": 0.55, "volume": -10.0, "notes": [[0.1, 155.6, 0.9, 9.0, SOFT], [0.1, 146.8, 0.9, 9.0, SOFT], [0.26, 116.5, 0.9, 8.0, SOFT]]},
	&"scan": {"length": 0.18, "volume": -18.0, "notes": [[0.0, 1760.0, 0.5, 40.0, SOFT]]},
	&"alarm": {"length": 0.8, "volume": -9.0, "notes": [[0.0, 1046.5, 0.6, 14.0, METAL], [0.1, 1396.9, 0.6, 14.0, METAL], [0.2, 1046.5, 0.6, 14.0, METAL],
		[0.3, 1396.9, 0.7, 8.0, METAL]]},
	&"level": {"length": 1.7, "volume": -10.0, "notes": [[0.0, 392.0, 0.5, 5.0, SOFT], [0.09, 493.9, 0.5, 5.0, SOFT], [0.18, 587.3, 0.5, 4.5, SOFT],
		[0.27, 784.0, 0.6, 3.0, SOFT], [0.27, 196.0, 0.45, 3.0, SOFT], [0.27, 1568.0, 0.16, 3.5, METAL]]},
}
## Halbtöne, um die eine längere Serie den Münzton hebt. Alle passen zueinander.
const STEPS: Array[int] = [0, 2, 4, 7, 9, 12, 14, 16, 19, 21, 24]

static var _streams := {}

var _players := {}


func _ready() -> void:
	for id: StringName in VOICES:
		var player := AudioStreamPlayer.new()
		player.stream = stream(id)
		player.volume_db = VOICES[id].volume
		player.max_polyphony = 4
		add_child(player)
		_players[id] = player


func play(id: StringName) -> void:
	var player: AudioStreamPlayer = _players[id]
	player.volume_db = VOICES[id].volume
	player.pitch_scale = 1.0
	player.play()


## Ein Griff saß: mit jedem weiteren in Folge höher.
func grip(chain: int) -> void:
	play(&"grip")
	(_players[&"grip"] as AudioStreamPlayer).pitch_scale = pow(2.0, STEPS[clampi(chain - 1, 0, STEPS.size() - 1)] / 12.0)


## Bezahlt: mit jeder Verladung der Serie etwas höher, vom Personal nur leise.
func coin(streak: int, by_hand: bool) -> void:
	var player: AudioStreamPlayer = _players[&"coin"]
	player.volume_db = VOICES[&"coin"].volume - (0.0 if by_hand else 11.0)
	player.pitch_scale = pow(2.0, STEPS[clampi(streak - 1, 0, STEPS.size() - 1)] / 12.0) if by_hand else 1.0
	player.play()


static func stream(id: StringName) -> AudioStreamWAV:
	if not _streams.has(id):
		var voice: Dictionary = VOICES[id]
		var count := int(voice.length * RATE)
		var mix := PackedFloat32Array()
		mix.resize(count)
		for note: Array in voice.notes:
			for overtone: Array in note[4]:
				_add(mix, int(note[0] * RATE), note[1] * overtone[0], note[2] * overtone[1], note[3] + overtone[2])
		var data := PackedByteArray()
		data.resize(count * 2)
		for i in count:
			# Am Ende sanft auf null, sonst knackt es.
			var fade := minf(1.0, (count - i) / 800.0)
			data.encode_s16(i * 2, int(clampf(mix[i] * fade * 0.5, -1.0, 1.0) * 32000.0))
		var result := AudioStreamWAV.new()
		result.format = AudioStreamWAV.FORMAT_16_BITS
		result.mix_rate = RATE
		result.data = data
		_streams[id] = result
	return _streams[id]


static func _add(mix: PackedFloat32Array, from: int, pitch: float, strength: float, decay: float) -> void:
	var step := TAU * pitch / RATE
	var fall := exp(-decay / RATE)
	var level := strength
	for i in range(from, mix.size()):
		var age := i - from
		mix[i] += sin(age * step) * level * minf(1.0, age / 60.0)
		level *= fall
		if level < 0.0008:
			break
