extends Node
## Nimmt am Ende des Gesamtbusses alle Lautsprecherkanäle auf und schreibt sie als eine WAV-Datei.
## Für mehr als zwei Kanäle muss Godot mit --write-movie und editor/movie_writer/speaker_mode laufen (siehe speaker_check.gd).
## Dessen eigene Tonspur ist dann unbrauchbar: Godot 4.8 füllt darin nur jeden n-ten Teil. Deshalb dieser Weg.

## So viele Bilder mischt AudioServer am Stück, je Kanalpaar nacheinander.
const BLOCK := 512

var _capture := AudioEffectCapture.new()
var _pairs := 1
var _data := PackedVector2Array()


func _ready() -> void:
	_pairs = AudioServer.get_bus_channels(0)
	_capture.buffer_length = 8.0
	AudioServer.add_bus_effect(0, _capture)
	_capture.clear_buffer()


func _process(_delta: float) -> void:
	var step := BLOCK * _pairs
	var count := floori(float(_capture.get_frames_available()) / step) * step
	if count > 0:
		_data.append_array(_capture.get_buffer(count))


## Sekunden seit Beginn der Aufnahme.
func seconds() -> float:
	return float(_data.size()) / _pairs / AudioServer.get_mix_rate()


func save(path: String) -> void:
	var frames := _data.size() / _pairs
	var rate := int(AudioServer.get_mix_rate())
	var bytes := PackedByteArray()
	bytes.resize(frames * _pairs * 4)
	for i in frames:
		for pair in _pairs:
			var value := _data[(i / BLOCK * _pairs + pair) * BLOCK + i % BLOCK].clampf(-1.0, 1.0) * 32767.0
			bytes.encode_s16((i * _pairs + pair) * 4, int(value.x))
			bytes.encode_s16((i * _pairs + pair) * 4 + 2, int(value.y))
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer("RIFF".to_ascii_buffer())
	file.store_32(36 + bytes.size())
	file.store_buffer("WAVEfmt ".to_ascii_buffer())
	file.store_32(16)
	file.store_16(1)
	file.store_16(_pairs * 2)
	file.store_32(rate)
	file.store_32(rate * _pairs * 4)
	file.store_16(_pairs * 4)
	file.store_16(16)
	file.store_buffer("data".to_ascii_buffer())
	file.store_32(bytes.size())
	file.store_buffer(bytes)
