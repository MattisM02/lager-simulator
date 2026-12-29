class_name ToneSource
extends VoiceSource
## Erzeugte „Stimme“ für Tests und Messungen: ein brummender Vokal in Silben, dazwischen leises Rauschen wie im Zimmer.

const PITCH := 140.0
var loud := 0.5
var noise := 0.0006
## Silben zu 0,18 s, nach je fünf gut eine Sekunde Pause. false: durchgehend ein Ton.
var talks := true
var closed := false

var _rate := 48000.0
var _time := 0.0
var _left := 0.0
var _dice := RandomNumberGenerator.new()


func _init(at := 48000.0) -> void:
	_rate = at


func open(_device: String) -> bool:
	return true


func close() -> void:
	closed = true


func rate() -> float:
	return _rate


func take(delta: float) -> PackedVector2Array:
	_left += delta * _rate
	var frames := PackedVector2Array()
	frames.resize(int(_left))
	_left -= frames.size()
	for i in frames.size():
		var value := sample(_time) + _dice.randf_range(-noise, noise)
		frames[i] = Vector2(value, value)
		_time += 1.0 / _rate
	return frames


func sample(at: float) -> float:
	var on := 1.0
	if talks:
		var beat := fmod(at, 2.0)
		on = pow(sin(PI * fmod(beat, 0.18) / 0.18), 0.5) if beat < 0.9 else 0.0
	var value := 0.0
	for part: Array in [[1, 0.45], [2, 0.25], [4, 0.2], [7, 0.12], [17, 0.06]]:
		value += part[1] * sin(TAU * PITCH * part[0] * at)
	return value * on * loud
