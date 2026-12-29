extends Node
## Nimmt am Ende des Gesamtbusses alle Lautsprecherkanäle auf und schreibt sie als eine WAV-Datei.
## Für mehr als zwei Kanäle muss Godot mit --write-movie und editor/movie_writer/speaker_mode laufen (siehe speaker_check.gd).
## Dessen eigene Tonspur ist dann unbrauchbar: Godot 4.8 füllt darin nur jeden n-ten Teil. Deshalb dieser Weg.

## So viele Bilder mischt AudioServer am Stück, je Kanalpaar nacheinander.
const BLOCK := 512

var _capture := AudioEffectCapture.new()
var _pairs := 1
var _frames := 0
## Geht gleich auf die Platte, eine Minute 7.1 im Speicher wäre zu viel.
var _file: FileAccess
var _path := ""


func _init(path: String) -> void:
	_path = path


func _ready() -> void:
	_file = FileAccess.open(_path, FileAccess.WRITE)
	_pairs = AudioServer.get_bus_channels(0)
	_write_head()
	_capture.buffer_length = 8.0
	AudioServer.add_bus_effect(0, _capture)
	_capture.clear_buffer()


func _process(_delta: float) -> void:
	var step := BLOCK * _pairs
	var count := floori(float(_capture.get_frames_available()) / step) * step
	if count == 0:
		return
	var data := _capture.get_buffer(count)
	var bytes := PackedByteArray()
	bytes.resize(count * 4)
	for i in count / _pairs:
		for pair in _pairs:
			var value := data[(i / BLOCK * _pairs + pair) * BLOCK + i % BLOCK].clampf(-1.0, 1.0) * 32767.0
			bytes.encode_s16((i * _pairs + pair) * 4, int(value.x))
			bytes.encode_s16((i * _pairs + pair) * 4 + 2, int(value.y))
	_file.store_buffer(bytes)
	_frames += count / _pairs


## Sekunden seit Beginn der Aufnahme.
func seconds() -> float:
	return _frames / AudioServer.get_mix_rate()


func finish() -> void:
	_write_head()
	_file.close()


func _write_head() -> void:
	var rate := int(AudioServer.get_mix_rate())
	var size := _frames * _pairs * 4
	_file.seek(0)
	_file.store_buffer("RIFF".to_ascii_buffer())
	_file.store_32(36 + size)
	_file.store_buffer("WAVEfmt ".to_ascii_buffer())
	_file.store_32(16)
	_file.store_16(1)
	_file.store_16(_pairs * 2)
	_file.store_32(rate)
	_file.store_32(rate * _pairs * 4)
	_file.store_16(_pairs * 4)
	_file.store_16(16)
	_file.store_buffer("data".to_ascii_buffer())
	_file.store_32(size)
