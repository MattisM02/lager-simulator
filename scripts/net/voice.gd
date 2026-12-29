class_name Voice
extends Node
## Sprechen in der Runde. Eigene Seite: Mikrofon, Pegel, Pausen weglassen, packen, abschicken. Andere Seite: jeder Mitspieler
## bekommt einen Mund (VoiceMouth). Der Gastgeber gibt nur an die weiter, die nah genug stehen.
## Das Mikrofon ist bei jedem Start des Spiels aus und geht nur in der Pause unter „Stimme“ an. Nichts wird aufgezeichnet.

enum Mode { OFF, KEY, OPEN }
const TALK := &"talk"

static var mode := Mode.OFF
## Welches Mikrofon, leer: das von Windows.
static var device := ""
## Wer liefert die eigene Stimme. Tests setzen hier einen Ton ein.
static var make_source := func() -> VoiceSource: return VoiceSource.Mic.new()

## Bei „Automatisch“ mit der Taste stumm geschaltet.
var muted := false
## Gerade geht die eigene Stimme hinaus.
var sending := false
## Eigener Pegel in dB, für die Anzeige.
var level := -80.0
## Nummer -> 0 bis 200 Prozent. Wer leise gestellt ist, steht in quiet.
var volumes := {}
var quiet := {}
## Zum Messen: Pakete hinaus und angekommen.
var spoken := 0
var heard := 0

var _net: NetSession
var _source: VoiceSource
var _codec := VoiceCodec.new()
var _number := 0
var _deaf := 0.0
var _told := false
## Umrechnen auf VoiceCodec.RATE.
var _phase := 0.0
var _sum := 0.0
var _raw := PackedFloat32Array()
var _rumble := 0.0
var _hold := 0.0
var _before: Array[PackedFloat32Array] = []
## Nummer -> übrige Sprachpakete.
var _budget := {}


func _init(net: NetSession) -> void:
	_net = net
	name = "Voice"
	process_physics_priority = -9


func _exit_tree() -> void:
	_close()


static func threshold() -> float:
	return Settings.value(&"schwelle")


func set_mode(to: Mode) -> void:
	mode = to
	muted = false
	_told = false
	_close()


func set_device(to: String) -> void:
	device = to
	_told = false
	_close()


func volume(peer: int) -> int:
	return 0 if quiet.has(peer) else volumes.get(peer, 100)


func set_volume(peer: int, percent: int) -> void:
	if percent <= 0:
		quiet[peer] = true
	else:
		quiet.erase(peer)
		volumes[peer] = percent


func toggle_quiet(peer: int) -> void:
	if not quiet.erase(peer):
		quiet[peer] = true


func forget(peer: int) -> void:
	# Lautstärke und Stummschaltung bleiben: Wer zurückkommt, hat dieselbe Nummer, sonst bekommt sie niemand mehr.
	_budget.erase(peer)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(TALK) or event.is_echo():
		return
	if mode == Mode.OPEN:
		muted = not muted
	elif mode == Mode.OFF:
		_say("Mikrofon aus · Pause, Einstellungen, Stimme")


func _physics_process(delta: float) -> void:
	for peer: int in _budget:
		_budget[peer] = minf(_budget[peer] + NetRules.VOICE_RATE * delta, NetRules.VOICE_RATE)
	if mode == Mode.OFF or _net.stage != NetSession.Stage.PLAY:
		_close()
		return
	if _source == null and not _open():
		return
	var frames := _source.take(delta)
	_deaf = 0.0 if frames else _deaf + delta
	if _deaf > NetRules.VOICE_DEAF and not _told:
		_told = true
		_say("Das Mikrofon liefert nichts")
	_thin(frames, _source.rate())
	while _raw.size() >= VoiceCodec.BLOCK:
		var block := _raw.slice(0, VoiceCodec.BLOCK)
		_raw = _raw.slice(VoiceCodec.BLOCK)
		_weigh(block)


func _open() -> bool:
	if _told:
		return false
	_source = make_source.call()
	if _source.open(device):
		return true
	_source = null
	_told = true
	_say("Kein Mikrofon gefunden")
	return false


func _close() -> void:
	if sending and NetSession.current == _net:
		_send(_silence(), true)
	sending = false
	level = -80.0
	_deaf = 0.0
	_hold = 0.0
	_raw.clear()
	_before.clear()
	if _source:
		_source.close()
		_source = null


static func _silence() -> PackedFloat32Array:
	var block := PackedFloat32Array()
	block.resize(VoiceCodec.BLOCK)
	return block


func _say(text: String) -> void:
	if is_instance_valid(_net.world):
		_net.world._game.message.emit(text)


## Auf einen Kanal und 16 kHz: Jeder neue Wert ist das Mittel der alten, die in seine Zeit fallen.
func _thin(frames: PackedVector2Array, rate: float) -> void:
	var step := VoiceCodec.RATE / rate
	for frame in frames:
		var value := (frame.x + frame.y) * 0.5
		var next := _phase + step
		while next >= 1.0:
			_raw.append(_sum + value * (1.0 - _phase))
			_sum = 0.0
			_phase = 0.0
			next -= 1.0
		_sum += value * (next - _phase)
		_phase = next


## Pegel messen und entscheiden, ob dieser Block hinausgeht.
func _weigh(block: PackedFloat32Array) -> void:
	var sum := 0.0
	for i in block.size():
		# Brummen und Gleichanteil weg, sonst gälte es als Stimme.
		_rumble += (block[i] - _rumble) * 0.03
		block[i] -= _rumble
		sum += block[i] * block[i]
	var now := linear_to_db(maxf(sqrt(sum / block.size()), 0.0001))
	level = maxf(now, level - 1.5)
	var wants := Input.is_action_pressed(TALK) if mode == Mode.KEY else not muted
	_hold = NetRules.VOICE_HOLD if now > (NetRules.VOICE_GATE if mode == Mode.KEY else threshold()) else _hold - float(VoiceCodec.BLOCK) / VoiceCodec.RATE
	if wants and _hold > 0.0:
		if not sending:
			sending = true
			for old in _before:
				_send(old, false)
			_before.clear()
		_send(block, false)
	elif sending:
		sending = false
		_send(block if wants else _silence(), true)
	elif wants:
		_before.append(block)
		if _before.size() > NetRules.VOICE_BEFORE:
			_before.pop_front()
	else:
		# Was vor dem Drücken der Taste gesagt wurde, geht niemanden etwas an.
		_before.clear()


func _send(block: PackedFloat32Array, last: bool) -> void:
	_number += 1
	spoken += 1
	var data := _codec.pack(block)
	if _net.hosts:
		_relay(0, _number, last, data)
	elif last or _is_heard():
		_net.tell(0, [NetSession.VOICE, _number, last, data], Transport.VOICE)


## Beim Gast: Ist jemand in Hörweite? Sonst bleibt die Stimme gleich hier. Reichlich bemessen, genau rechnet der Gastgeber.
func _is_heard() -> bool:
	var world := _net.world as GuestWorld
	if world == null:
		return true
	for peer: int in _net.people:
		var other := world.person(peer) if peer != _net.me else null
		if other and other.global_position.distance_to(world._game.player.global_position) < NetRules.VOICE_RANGE + NetRules.VOICE_EXTRA * 3.0:
			return true
	return false


# --- Ankommen -------------------------------------------------------------------------------------


## Beim Gastgeber: Ein Gast spricht. Falsch, wenn die Nachricht unbrauchbar ist.
func hear_guest(peer: int, message: Array) -> bool:
	if not NetPack.fits(message, [TYPE_INT, TYPE_INT, TYPE_BOOL, TYPE_PACKED_BYTE_ARRAY]) or message[1] < 0 or message[3].size() != VoiceCodec.BYTES:
		return false
	var left: float = _budget.get(peer, NetRules.VOICE_RATE)
	if left >= 1.0:
		_budget[peer] = left - 1.0
		_relay(peer, message[1], message[2], message[3])
	return true


## Beim Gast: Der Gastgeber reicht weiter, was jemand in der Nähe sagt.
func hear_host(message: Array) -> void:
	if NetPack.fits(message, [TYPE_INT, TYPE_INT, TYPE_INT, TYPE_BOOL, TYPE_PACKED_BYTE_ARRAY]) and message[4].size() == VoiceCodec.BYTES:
		_play((_net.world as GuestWorld).person(message[1]), message[1], message[2], message[3], message[4])


func _relay(from: int, number: int, last: bool, data: PackedByteArray) -> void:
	var world := _net.world as HostWorld
	if world == null:
		return
	var at: Variant = world.place_of(from)
	if at == null:
		return
	for peer: int in _net.people:
		var ear: Variant = world.place_of(peer)
		if peer == from or ear == null or ear.distance_to(at) > NetRules.VOICE_RANGE + NetRules.VOICE_EXTRA:
			continue
		if peer == 0:
			_play(world.people[from], from, number, last, data)
		else:
			_net.tell(peer, [NetSession.VOICE, from, number, last, data], Transport.VOICE)


func _play(person: RemotePlayer, peer: int, number: int, last: bool, data: PackedByteArray) -> void:
	if person == null or quiet.has(peer):
		return
	heard += 1
	var mouth := person.mouth()
	mouth.share = volume(peer) / 100.0
	mouth.voice.take(number, last, data)
