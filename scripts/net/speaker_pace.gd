class_name SpeakerPace
extends RefCounted
## Wie viel Ton am Lautsprecher bereitliegen muss. Manche Geräte holen alle 10 ms ein wenig, andere, etwa Funkkopfhörer, selten und
## dann viel auf einmal. Gemessen wird das größte Stück; bereit liegt es ganz, dazu VOICE_RESERVE. Nachgelegt wird gleichmäßig nach
## der Uhr: Holte man für ein großes Stück alles auf einmal, wäre der Puffer gegen Schwankungen der Leitung jedes Mal leer.

## Größtes Stück (Sekunden) in diesem und im vorigen Abschnitt; so vergisst es ein Gerät, das nicht mehr da ist.
var _now := 0.0
var _before := 0.0
var _since := 0.0
var _last := 0.0
var _seen := -1.0
## Seit das Gerät zuletzt etwas nahm.
var _grabbed := 0.0


## Das größte Stück, begrenzt.
func piece() -> float:
	return minf(maxf(_now, _before), NetRules.VOICE_PIECE_MOST)


## Jedes Bild, in dem es etwas zu sagen gibt: legt nach, was fehlt. filled: was jetzt noch bereitliegt, clock: wie spät es ist
## (Sekunden). push nimmt einen Block und sagt, ob er passte; hush nimmt eine Dauer Stille.
func feed(voice: VoiceStream, filled: float, clock: float, push: Callable, hush: Callable) -> void:
	const LENGTH := float(VoiceCodec.BLOCK) / VoiceCodec.RATE
	var begins := not voice.speaking
	if begins:
		# Zwischen zwei Sätzen läuft der Lautsprecher leer, das sagt nichts über das Gerät. Der Vorrat beginnt mit Stille:
		# Sonst holte er alles Bereitliegende auf einmal ab, und schon die erste Schwankung hinterließe ein Loch.
		_seen = -1.0
		var still := maxf(piece() + NetRules.VOICE_RESERVE - LENGTH - filled, 0.0)
		hush.call(still)
		filled += still
	see(filled, clock)
	# Der erste Block kommt immer, erst mit ihm beginnt der Satz.
	while begins or wants(filled, clock):
		begins = false
		var block := voice.pull()
		if block.is_empty() or not push.call(block):
			return
		filled += LENGTH
		_last = filled


## Vor dem Nachlegen: was jetzt noch bereitliegt (Sekunden) und wie spät es ist.
func see(filled: float, clock: float) -> void:
	if _seen < 0.0:
		_seen = clock
		_grabbed = clock
		_last = filled
		return
	var passed := clock - _seen
	_seen = clock
	var taken := _last - filled
	_last = filled
	if taken > 0.0005:
		_grabbed = clock
		# Hing das Spiel, kamen mehrere Stücke zusammen.
		_now = maxf(_now, taken - maxf(passed - NetRules.VOICE_FRAME, 0.0))
	_since += passed
	if _since > NetRules.VOICE_PIECE_KEEP:
		_since = 0.0
		_before = _now
		_now = 0.0


## Fehlt noch ein Block? Zwischen zwei Stücken wächst der Vorrat mit der Uhr mit.
func wants(filled: float, clock: float) -> bool:
	return filled < NetRules.VOICE_RESERVE + minf(clock - _grabbed, piece())
