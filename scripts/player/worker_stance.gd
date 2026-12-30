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
	&"becher": {
		"left": [Vector3(0.21, 1.17, 0.29), Vector3(-0.8, 0.0, 0.6), Vector3(-0.6, 0.0, -0.8), Vector3(0.75, -1.0, -0.3), 0.62],
		"right": [Vector3(-0.262, 1.0, 0.01), Vector3(0.35, -0.45, 0.8), Vector3(0.9, 0.1, -0.3), Vector3(-1.0, 0.05, -0.55), 0.35]},
	# Im Sitzen: links auf der Lehne, siehe WorkerRig.HANGING, rechts mit der Zigarette auf dem Oberschenkel
	&"rauchen": {
		"left": [Vector3(0.6, 1.29, -0.12), Vector3(0.8, -0.55, 0.2), Vector3(-0.3, -0.9, 0.2), Vector3(0.2, -1.0, -0.5), 0.35],
		"right": [Vector3(-0.2, 1.1, 0.34), Vector3(0.3, -0.35, 0.9), Vector3(0.8, -0.5, -0.3), Vector3(-0.8, -0.6, -0.4), 0.3]},
}
## Schulter der zeigenden Hand und wie weit sie sich streckt.
const SHOULDER := Vector3(-0.19, 1.42, 0.0)
const STRETCH := 0.5
## Die rechte Hand beim Blick auf die Uhr, wie in HANDS.
const WATCH := [Vector3(-0.06, 1.3, 0.29), Vector3(0.95, 0.12, 0.15), Vector3(0.0, -0.6, -0.8), Vector3(-1.0, -0.5, 0.1), 0.7]
## Die rechte Hand mit der Zigarette am Mund, wie in HANDS.
const MOUTH := [Vector3(0.01, 1.43, 0.205), Vector3(0.35, 0.9, -0.1), Vector3(0.0, -0.1, -1.0), Vector3(-0.6, -1.0, 0.2), -0.4]
## Fußwippen: so hoch geht die Spitze (Bogenmaß), so oft je Sekunde.
const TAP := Vector2(0.36, 2.6)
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
## Diese Hand (0 links, 1 rechts) bleibt auch im Gehen so, etwa mit einem Becher; −1 = keine.
var holds := -1
## Dorthin zeigt die rechte Hand, als Richtung im Raum des Skeletts. Unendlich heißt: Sie zeigt nicht.
var point := Vector3.INF
## Wippt ungeduldig mit dem freien Fuß.
var taps := false
## Schaut auf die Armbanduhr.
var checks := false
## Zieht an der Zigarette.
var draws := false

var _leg := 1.0 if randf() < 0.5 else -1.0
var _lean := _leg
var _swap_in := randf_range(SWAP_EVERY.x, SWAP_EVERY.y)
var _tap := 0.0
var _beat := 0.0
## Wo die rechte Hand gerade ist, solange sie zum Zeigen hinausgeht oder zurückkommt.
var _pointing := 0.0
var _aim := Vector3.BACK
var _checking := 0.0
var _drawing := 0.0


## Handgelenk, Finger, Handfläche, Ellbogen, Krümmung für die Seite (0 links, 1 rechts) oder leer.
func hand(side: int) -> Array:
	var rest := _rest(side)
	if side == 1 and _checking > 0.0 and rest:
		rest = rest.duplicate()
		for i in 5:
			rest[i] = lerp(rest[i], WATCH[i], smoothstep(0.0, 1.0, _checking))
	if side == 1 and _drawing > 0.0 and rest:
		rest = rest.duplicate()
		for i in 5:
			rest[i] = lerp(rest[i], MOUTH[i], smoothstep(0.0, 1.0, _drawing))
	if side == 0 or _pointing <= 0.0:
		return rest
	var palm := (Vector3.DOWN - _aim * Vector3.DOWN.dot(_aim)).normalized()
	var goal := [SHOULDER + _aim * STRETCH, _aim, palm, Vector3(-0.5, -1.0, -0.2), 0.06]
	if rest.is_empty():
		return goal
	var part := smoothstep(0.0, 1.0, _pointing)
	for i in 5:
		goal[i] = lerp(rest[i], goal[i], part)
	return goal


## 0 bis 1: Wie weit die rechte Hand gerade zeigt.
func pointing() -> float:
	return smoothstep(0.0, 1.0, _pointing)


## Wie weit diese Hand der Haltung folgt, 0 bis 1.
func share(side: int) -> float:
	return 1.0 if side == holds else maxf(weight, _pointing if side == 1 else 0.0)


func _rest(side: int) -> Array:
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
	weight = move_toward(weight, 1.0 if wanted else 0.0, delta * (1.3 if wanted else 2.4))
	_swap_in -= delta
	if _swap_in < 0.0:
		_swap_in = randf_range(SWAP_EVERY.x, SWAP_EVERY.y)
		_leg = -_leg
	_lean = move_toward(_lean, _leg, delta * SWAP_SPEED)
	var points := point.is_finite()
	_pointing = move_toward(_pointing, 1.0 if points else 0.0, delta * 3.2)
	if points:
		_aim = _aim.lerp(point.normalized(), 1.0 - exp(-8.0 * delta)).normalized()
	_checking = move_toward(_checking, weight if checks else 0.0, delta * 2.6)
	_drawing = move_toward(_drawing, weight if draws else 0.0, delta * 1.6)
	_tap = move_toward(_tap, weight if taps else 0.0, delta * 4.0)
	_beat = fmod(_beat + delta * TAP.y, 1.0)


## Wie weit die Fußspitze gerade oben ist (Bogenmaß): erst hoch, dann ein kurzer Schlag.
func toe() -> float:
	return TAP.x * _tap * (smoothstep(0.0, 0.55, _beat) - smoothstep(0.7, 0.85, _beat))


## Von -1 (rechtes Bein trägt) bis 1 (linkes).
func side() -> float:
	return smoothstep(-1.0, 1.0, _lean) * 2.0 - 1.0
