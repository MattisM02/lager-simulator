class_name Sounds
extends Node
## Kurze Töne der Oberfläche aus der Lagerwelt: Klemmbrett, Stempel, Handscanner, Hallengong.
## Dateien assets/sounds/ui_*.wav, gebaut mit tools/make_sounds.py und dort gleich laut; hier steht die Lautstärke in dB.

const VOLUMES := {
	&"open": -13.0,
	&"close": -16.0,
	&"buy": -6.0,
	&"denied": -13.0,
	&"coin": -7.0,
	&"grip": -14.0,
	&"precise": -8.0,
	&"goal": -6.0,
	&"rush": -11.0,
	&"level": -5.0,
	# Fundkiste: eine Karte läuft unter dem Strich durch, dann je Stufe ein Ton.
	&"tick": -19.0,
	&"won_1": -13.0,
	&"won_2": -12.0,
	&"won_3": -10.0,
	&"won_4": -8.0,
	&"won_5": -3.0,
	# Aufträge: Palette steht bereit, Auszahlung voll oder wegen Mängeln kleiner.
	&"ready": -17.0,
	&"payout": -3.0,
	&"payout_less": -9.0,
	# Skilltree: auswählen, kaufen, ein Zweig wird frei. Die Suche bleibt still.
	&"pick": -15.0,
	&"learn": -11.0,
	&"branch": -9.0,
}
## Halbtöne, um die eine längere Serie den Münzton hebt. Alle passen zueinander.
const STEPS: Array[int] = [0, 2, 4, 7, 9, 12, 14, 16, 19, 21, 24]
## Nachrichten drängen Umgebung und Fahrgeräusche kurz zurück, siehe SoundMix.duck.
const NEWS := {&"denied": 0.4, &"rush": 0.7, &"goal": 0.6, &"payout": 0.6, &"level": 0.8, &"won_4": 0.6, &"won_5": 1.0}

var _players := {}


func _ready() -> void:
	# Der Ton zum Öffnen der Pause klingt noch zu Ende.
	process_mode = PROCESS_MODE_ALWAYS
	for id: StringName in VOLUMES:
		var player := AudioStreamPlayer.new()
		player.bus = &"Oberflaeche"
		player.stream = stream(id)
		player.volume_db = VOLUMES[id]
		player.max_polyphony = 4
		add_child(player)
		_players[id] = player


func play(id: StringName) -> void:
	SoundMix.duck(NEWS.get(id, 0.0))
	var player: AudioStreamPlayer = _players[id]
	player.volume_db = VOLUMES[id]
	player.pitch_scale = 1.0
	player.play()


## Ein Griff saß: mit jedem weiteren in Folge höher.
func grip(chain: int) -> void:
	play(&"grip")
	(_players[&"grip"] as AudioStreamPlayer).pitch_scale = pow(2.0, STEPS[clampi(chain - 1, 0, STEPS.size() - 1)] / 12.0)


## Bezahlt: mit jeder Verladung der Serie etwas höher, vom Personal nur leise.
func coin(streak: int, by_hand: bool) -> void:
	var player: AudioStreamPlayer = _players[&"coin"]
	player.volume_db = VOLUMES[&"coin"] - (0.0 if by_hand else 11.0)
	player.pitch_scale = pow(2.0, STEPS[clampi(streak - 1, 0, STEPS.size() - 1)] / 12.0) if by_hand else 1.0
	player.play()


## Palette Nummer 1, 2, 3 … eines Auftrags steht bereit: jede einen Ton höher.
func pallet_ready(number: int) -> void:
	play(&"ready")
	(_players[&"ready"] as AudioStreamPlayer).pitch_scale = pow(2.0, STEPS[clampi(number - 1, 0, STEPS.size() - 1)] / 12.0)


## Der ganze Auftrag ist abgegeben; mit Mängeln gibt es weniger, aber keinen Tadel.
func order_done(clean: bool) -> void:
	play(&"payout" if clean else &"payout_less")


static func stream(id: StringName) -> AudioStreamWAV:
	return load("%sui_%s_1.wav" % [Noises.FOLDER, id])
