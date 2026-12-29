class_name VoiceStream
extends RefCounted
## Was ein Mitspieler sagt, von der Leitung bis kurz vor den Lautsprecher: hält ein paar Pakete zurück, damit Schwankungen
## der Laufzeit nicht knacken, überbrückt Verlorenes und legt die Dämpfung darüber. Merkt sich nichts darüber hinaus.

## Er spricht gerade.
var speaking := false
## Lautstärke des letzten Blocks, 0 bis 1.
var loud := 0.0
## Ab hier (Hz) nimmt der Weg durch Halle und Wand die Höhen weg.
var cutoff := 8000.0

## Zum Messen: Blöcke gespielt, überbrückt.
var played := 0
var bridged := 0

var _waiting := {}
var _next := -1
var _end := -1
var _missing := 0
var _last := PackedFloat32Array()
## Der nächste echte Block wird vom überbrückten weich übernommen.
var _bridge := false
var _soft := 0.0
var _spare := 1000
var _since := 0


func take(number: int, last: bool, data: PackedByteArray) -> void:
	if number < _next or _waiting.has(number):
		return
	if speaking and number > _next + NetRules.VOICE_MOST_WAITING * 2:
		_stop()
		_next = number
	_waiting[number] = data
	if last:
		_end = number
	if _waiting.size() > NetRules.VOICE_MOST_WAITING:
		var order := _waiting.keys()
		order.sort()
		_waiting.erase(order[0])
		_next = order[1]


## Der nächste Block, leer, wenn gerade niemand spricht.
func pull() -> PackedFloat32Array:
	if not speaking and not _start():
		return PackedFloat32Array()
	var block := PackedFloat32Array()
	if _waiting.has(_next):
		block = VoiceCodec.unpack(_waiting[_next])
		_waiting.erase(_next)
		_next += 1
		_missing = 0
	elif _next - 1 == _end:
		_stop()
		return block
	else:
		_missing += 1
		if _missing > NetRules.VOICE_BRIDGE:
			_stop()
			return block
		# Kommt Späteres schon an, ist dieses verloren; sonst ist es nur spät, und alles rückt nach hinten.
		if not _waiting.is_empty():
			_next += 1
	if block.is_empty():
		block = _patch()
	elif _bridge:
		_join(block)
	_last = block.duplicate()
	played += 1
	_trim()
	loud = _dampen(block)
	return block


## Genug beisammen, um anzufangen.
func is_ready() -> bool:
	return _waiting.size() >= NetRules.VOICE_WAIT or _waiting.has(_end)


func _start() -> bool:
	if not is_ready():
		return false
	_next = _waiting.keys().min()
	speaking = true
	_missing = 0
	_spare = 1000
	_since = 0
	return true


func _stop() -> void:
	speaking = false
	loud = 0.0
	_missing = 0
	_bridge = false
	_last = PackedFloat32Array()
	_soft = 0.0
	# Was schon zum nächsten Satz gehört, bleibt.
	for number: int in _waiting.keys():
		if number < _next:
			_waiting.erase(number)


## Liegt über zwei Sekunden immer mehr bereit als nötig, fällt ein Block weg: Sonst wüchse die Verzögerung nur.
func _trim() -> void:
	_spare = mini(_spare, _waiting.size())
	_since += 1
	if _since < NetRules.VOICE_TRIM_EVERY:
		return
	if _spare > NetRules.VOICE_WAIT and _waiting.has(_next):
		_waiting.erase(_next)
		_next += 1
		_last.reverse()
		_bridge = true
	_since = 0
	_spare = 1000


## Rückwärts weitergespielt schließt das Letzte ohne Sprung an, und es wird leiser.
func _patch() -> PackedFloat32Array:
	bridged += 1
	_bridge = true
	var block := PackedFloat32Array()
	block.resize(VoiceCodec.BLOCK)
	if _last.is_empty():
		return block
	for i in VoiceCodec.BLOCK:
		block[i] = _last[VoiceCodec.BLOCK - 1 - i] * (1.0 - 0.6 * i / VoiceCodec.BLOCK)
	return block


func _join(block: PackedFloat32Array) -> void:
	_bridge = false
	if _last.is_empty():
		return
	const SOFT := 48
	for i in SOFT:
		block[i] = lerpf(_last[VoiceCodec.BLOCK - 1 - i], block[i], (i + 1.0) / SOFT)


func _dampen(block: PackedFloat32Array) -> float:
	var way := 1.0 - exp(-TAU * cutoff / VoiceCodec.RATE)
	var value := _soft
	var sum := 0.0
	for i in VoiceCodec.BLOCK:
		value += (block[i] - value) * way
		block[i] = value
		sum += value * value
	_soft = value
	return sqrt(sum / VoiceCodec.BLOCK)
