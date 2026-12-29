class_name VoiceSource
extends RefCounted
## Woher die eigene Stimme kommt: im Spiel das Mikrofon, in Tests und Proben ein erzeugter Ton.


func open(_device: String) -> bool:
	return false


func close() -> void:
	pass


## Werte je Sekunde.
func rate() -> float:
	return VoiceCodec.RATE


## Was seit dem letzten Mal dazukam.
func take(_delta: float) -> PackedVector2Array:
	return PackedVector2Array()


class Mic extends VoiceSource:
	## So heißt bei Godot das Gerät, das in Windows eingestellt ist.
	const SYSTEM := &"Default"
	const SWITCH := "audio/driver/enable_input"

	## Im Projekt ist die Aufnahme abgeschaltet und wird erst hier erlaubt: Ohne das Einschalten im Spiel kommt nichts ans Mikrofon.
	## Tests und Werkzeuge (NetSession.local) bekommen es nie.
	func open(device: String) -> bool:
		if NetSession.local or DisplayServer.get_name() == "headless":
			return false
		ProjectSettings.set_setting(SWITCH, true)
		AudioServer.input_device = device if device in AudioServer.get_input_device_list() else String(SYSTEM)
		return AudioServer.set_input_device_active(true) == OK

	func close() -> void:
		if ProjectSettings.get_setting(SWITCH):
			AudioServer.set_input_device_active(false)
			ProjectSettings.set_setting(SWITCH, false)

	func rate() -> float:
		return AudioServer.get_input_mix_rate()

	func take(_delta: float) -> PackedVector2Array:
		return AudioServer.get_input_frames(AudioServer.get_input_frames_available())
