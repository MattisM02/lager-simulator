class_name DaySounds
extends RefCounted
## Geräusche rund ums Ankommen. Die Aufnahmen stehen in Noises.SHOTS und Noises.LOOPS; solange eine dort
## fehlt, klingt der Ersatz aus der Tabelle. Schleifen ohne Aufnahme bleiben still.

## Ersatz: [Geräusch, Lautstärke in dB, Tonhöhe]
const SPARE := {
	&"door_open": [&"wood", -15.0, 1.15], &"door_close": [&"crate", -16.0, 0.6], &"glass_door": [&"wood", -16.0, 1.6],
	&"locker_open": [&"crate", -12.0, 1.5], &"locker_close": [&"crate", -10.0, 1.2], &"clothes": [], &"punch_clock": [&"crate", -8.0, 1.8],
	&"coffee": [], &"car_door": [&"wood", -8.0, 0.7], &"car_start": [&"diesel", -10.0, 1.4], &"keys": [], &"stair": [&"step", -8.0, 0.8],
}


static func _has(table: String, id: StringName) -> bool:
	return (Noises as Script).get_script_constant_map().get(table, []).has(id)


static func play(parent: Node, id: StringName, at: Vector3) -> void:
	if _has(&"SHOTS", id):
		Noises.play(parent, id, at)
	elif SPARE[id]:
		Noises.play(parent, SPARE[id][0], at, SPARE[id][1], SPARE[id][2])


## Gleichmäßiges Geräusch eines Raums, oder null.
static func room(parent: Node3D, id: StringName, at: Vector3) -> AudioStreamPlayer3D:
	if not _has(&"LOOPS", id):
		return null
	var player := Noises.loop(parent, id)
	player.position = at
	Noises.set_level(player, 1.0)
	return player
