class_name WorkerStance
extends RefCounted
## Wie jemand dasteht, der gerade nichts tut: Gewicht auf einem Bein, Hände in der Hüfte, verschränkt …
## Alles im Raum des Skeletts der Männer (x zur linken Hand, y nach oben, z nach vorn), in Metern.

## Je Hand: Handgelenk, Richtung der Finger, Richtung der Handfläche, wohin der Ellbogen zeigt, Krümmung der Finger.
## Nur die linke Hand steht hier, die rechte ist gespiegelt, wenn sie nicht unter "right" anders steht.
const HANDS := {
	&"huefte": {"left": [Vector3(0.232, 1.0, 0.0), Vector3(-0.35, -0.45, 0.8), Vector3(-0.9, 0.1, -0.3), Vector3(1.0, 0.05, -0.55), 0.35]},
	&"verschraenkt": {
		"left": [Vector3(0.015, 1.205, 0.222), Vector3(-0.96, 0.2, -0.12), Vector3(0.0, -0.3, -1.0), Vector3(0.7, -1.0, 0.0), 0.3],
		"right": [Vector3(-0.01, 1.15, 0.2), Vector3(0.95, 0.12, -0.3), Vector3(0.0, 0.25, -1.0), Vector3(-0.7, -1.0, 0.0), 0.3]},
	&"vorn": {
		"left": [Vector3(0.085, 0.95, 0.205), Vector3(-0.8, -0.55, 0.12), Vector3(-0.2, 0.0, -1.0), Vector3(1.0, -0.4, -0.35), 0.45],
		"right": [Vector3(-0.09, 0.965, 0.225), Vector3(0.8, -0.55, 0.12), Vector3(0.2, 0.0, -1.0), Vector3(-1.0, -0.4, -0.35), 0.5]},
	&"ruecken": {
		"left": [Vector3(0.085, 0.95, -0.2), Vector3(-0.85, -0.45, -0.05), Vector3(0.0, 0.1, -1.0), Vector3(1.0, -0.2, -0.6), 0.5],
		"right": [Vector3(-0.08, 0.975, -0.215), Vector3(0.85, -0.45, -0.05), Vector3(0.0, 0.1, -1.0), Vector3(-1.0, -0.2, -0.6), 0.5]},
}
## Hände, die nur links oder rechts so stehen; die andere hängt locker.
const ONE_SIDED := {&"huefte_links": [&"huefte", 0], &"huefte_rechts": [&"huefte", 1]}
## Hüfte so weit über das Standbein, Kippen des Beckens, Drehung des freien Fußes nach außen
const SHIFT := 0.042
const TILT := 0.055
const FOOT_OUT := 0.055
const FOOT_FORWARD := 0.05
## Alle paar Sekunden wechselt das Standbein.
const SWAP_EVERY := Vector2(9.0, 22.0)
const SWAP_SPEED := 0.9

## Name aus HANDS oder ONE_SIDED, &"" lässt die Arme hängen.
var name := &""
## 0 = aus der Aufnahme, 1 = ganz in dieser Haltung.
var weight := 0.0

var _leg := 1.0 if randf() < 0.5 else -1.0
var _lean := _leg
var _swap_in := randf_range(SWAP_EVERY.x, SWAP_EVERY.y)


## Handgelenk, Finger, Handfläche, Ellbogen, Krümmung für die Seite (0 links, 1 rechts) oder leer.
func hand(side: int) -> Array:
	var kind := name
	if ONE_SIDED.has(name):
		if ONE_SIDED[name][1] != side:
			return []
		kind = ONE_SIDED[name][0]
	if not HANDS.has(kind):
		return []
	if side == 0:
		return HANDS[kind].left
	if HANDS[kind].has("right"):
		return HANDS[kind].right
	var mirrored: Array = HANDS[kind].left.duplicate()
	for i in 4:
		mirrored[i] *= Vector3(-1, 1, 1)
	return mirrored


func update(delta: float, wanted: bool) -> void:
	weight = move_toward(weight, 1.0 if wanted else 0.0, delta * (1.3 if wanted else 3.5))
	_swap_in -= delta
	if _swap_in < 0.0:
		_swap_in = randf_range(SWAP_EVERY.x, SWAP_EVERY.y)
		_leg = -_leg
	_lean = move_toward(_lean, _leg, delta * SWAP_SPEED)


## Von -1 (rechtes Bein trägt) bis 1 (linkes).
func side() -> float:
	return smoothstep(-1.0, 1.0, _lean) * 2.0 - 1.0
