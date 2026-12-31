class_name DoorNoises
## Türen von Hand. Jede Liste folgt SwingDoor.Kind: Stahl, Holz, Glas.

## Klinke oder Griffstange, im Moment des Drückens
const HANDLE: Array[StringName] = [&"handle_steel", &"handle_wood", &"handle_glass"]
## Das Blatt schwingt auf
const SWING: Array[StringName] = [&"swing_steel", &"swing_wood", &"swing_glass"]
## Das Blatt liegt an, das Schloss schnappt: erst wenn die Tür wirklich zu ist
const SHUT: Array[StringName] = [&"shut_steel", &"shut_wood", &"shut_glass"]


## Klinke drücken und aufziehen in einem.
static func open(door: Node3D, kind: int, at: Vector3) -> void:
	Noises.play(door, HANDLE[kind], at)
	var tween := door.create_tween()
	tween.tween_interval(0.14)
	tween.tween_callback(Noises.play.bind(door, SWING[kind], at))


## hard: 0 = vom Türschließer sanft geführt, 1 = zugeschlagen
static func shut(door: Node3D, kind: int, at: Vector3, hard := 0.3) -> void:
	Noises.play(door, SHUT[kind], at, lerpf(-7.0, 3.0, clampf(hard, 0.0, 1.0)))
