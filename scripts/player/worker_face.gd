class_name WorkerFace
extends RefCounted
## Leben im Gesicht: Lidschlag, wandernder Blick, ein eigener Ausdruck je Person und Sprechen.
## Bewegt nur die Gesichtsknochen und nur, solange die Kamera nah genug ist, um es zu sehen.

## Ab hier sieht man die Augen nicht mehr.
const RANGE := 11.0
## Sekunden zwischen zwei Lidschlägen und Dauer eines Schlags
const BLINK_EVERY := Vector2(1.8, 6.0)
const BLINK_TIME := 0.17
## So weit fährt das obere Lid herunter und das untere hoch, in Metern.
const LID_TOP := -0.0105
const LID_BOTTOM := 0.0022
## Weiter als das drehen sich die Augen nicht, danach folgt der Kopf (Bogenmaß).
const EYE_LIMIT := Vector2(0.42, 0.24)
## Wen man anschaut, sieht man höchstens so weit.
const NOTICE := 4.5

## Ausdruck, je -1 bis 1: "smile" Mundwinkel, "brows" Brauen hoch oder zusammen, "squint" Augen schmal.
var mood := {"smile": 0.0, "brows": 0.0, "squint": 0.0}
## Bewegt Kiefer und Lippen, etwa beim Team-Meeting.
var talking := false

var _skeleton: Skeleton3D
## Knochen -> [Nummer, Ruheort, Umrechnung vom Raum des Skeletts in den des Elternknochens, Ruhedrehung, eigene Achsen]
var _bones := {}
var _blink_in := randf_range(0.2, BLINK_EVERY.y)
var _gaze := Vector2.ZERO
var _aim := Vector2.ZERO
var _aim_wait := 0.0
var _time := randf() * 100.0


func _init(skeleton: Skeleton3D) -> void:
	_skeleton = skeleton
	for part: String in ["REye", "LEye", "REyeBlinkTop", "LEyeBlinkTop", "REyeBlinkBottom", "LEyeBlinkBottom",
			"RMouthCorner", "LMouthCorner", "RInnerEyebrow", "LInnerEyebrow", "ROuterEyebrow", "LOuterEyebrow",
			"MMiddleEyebrow", "RCheek", "LCheek", "MJaw", "MUpperLip"]:
		var bone := skeleton.find_bone("Bip01 " + part)
		if bone < 0:
			continue
		var rest := skeleton.get_bone_rest(bone)
		var parent := skeleton.get_bone_global_rest(skeleton.get_bone_parent(bone)).basis.orthonormalized()
		_bones[part] = [bone, rest.origin, parent.inverse(), rest.basis.get_rotation_quaternion(),
				skeleton.get_bone_global_rest(bone).basis.orthonormalized().inverse()]


## watch: Ort im Raum des Skeletts, den die Person ansieht, oder INF.
func update(delta: float, watch: Vector3) -> void:
	_time += delta
	_blink_in -= delta
	if _blink_in < -BLINK_TIME:
		# Ab und zu blinzelt man doppelt.
		_blink_in = 0.12 if randf() < 0.15 else randf_range(BLINK_EVERY.x, BLINK_EVERY.y)
	var shut := sin(clampf(-_blink_in / BLINK_TIME, 0.0, 1.0) * PI) if _blink_in < 0.0 else 0.0
	_look_around(delta, watch)
	var squint := 0.16 * float(mood.squint) + 0.1 * maxf(mood.smile, 0.0)
	# Die Lider gehen mit, wenn man nach unten schaut.
	var top := maxf(shut, clampf(squint - _gaze.y * 1.1, -0.1, 0.55))
	for side: String in ["R", "L"]:
		_shift(side + "EyeBlinkTop", Vector3(0, LID_TOP * top, 0.001 * top))
		_shift(side + "EyeBlinkBottom", Vector3(0, LID_BOTTOM * maxf(shut, squint * 2.0), 0))
		_turn(side + "Eye", Vector3(-_gaze.y, _gaze.x, 0))
		var out := 1.0 if side == "L" else -1.0
		_shift(side + "MouthCorner", Vector3(out * 0.0055, 0.0075, -0.003) * float(mood.smile))
		_shift(side + "Cheek", Vector3(0, 0.0045, 0.0022) * maxf(mood.smile, 0.0))
		var lift: float = mood.brows + 0.25 * sin(_time * 0.31) * sin(_time * 0.13)
		_shift(side + "InnerEyebrow", Vector3(-out * 0.0015 * maxf(-lift, 0.0), 0.0042 * lift, 0))
		_shift(side + "OuterEyebrow", Vector3(0, 0.0024 * lift, 0))
	if talking:
		# Silben: mal schnell, mal eine kurze Pause.
		var open := maxf(0.0, sin(_time * 17.0) * 0.5 + sin(_time * 11.3) * 0.35 + 0.15) * clampf(sin(_time * 1.7) * 2.0 + 1.2, 0.0, 1.0)
		_turn("MJaw", Vector3(0.13 * open, 0, 0))
	else:
		_turn("MJaw", Vector3.ZERO)


func _look_around(delta: float, watch: Vector3) -> void:
	_aim_wait -= delta
	if _aim_wait <= 0.0:
		# Augen springen, sie gleiten nicht.
		_aim_wait = randf_range(0.5, 2.6)
		_aim = Vector2(randf_range(-0.3, 0.3), randf_range(-0.16, 0.08)) if not watch.is_finite() \
				else Vector2(randf_range(-0.035, 0.035), randf_range(-0.03, 0.03))
	var goal := _aim
	if watch.is_finite():
		var head := _skeleton.get_bone_global_pose(_skeleton.find_bone(WorkerRig.HEAD))
		var rest := _skeleton.get_bone_global_rest(_skeleton.find_bone(WorkerRig.HEAD))
		var eyes := head * (rest.affine_inverse() * _skeleton.get_bone_global_rest(_skeleton.find_bone("Bip01 LEye")).origin)
		var way := (rest.basis * head.basis.inverse()) * (watch - eyes)
		goal += Vector2(atan2(way.x, way.z), atan2(way.y, Vector2(way.x, way.z).length()))
	goal = goal.clamp(-EYE_LIMIT, EYE_LIMIT)
	_gaze = _gaze.lerp(goal, 1.0 - exp(-32.0 * delta))


func _shift(part: String, by: Vector3) -> void:
	if _bones.has(part):
		_skeleton.set_bone_pose_position(_bones[part][0], _bones[part][1] + _bones[part][2] * by)


## Dreht um die Achsen des Skeletts in der Ruhepose.
func _turn(part: String, angles: Vector3) -> void:
	if _bones.has(part):
		var own: Basis = _bones[part][4]
		var turn := own * Basis.from_euler(angles) * own.transposed()
		_skeleton.set_bone_pose_rotation(_bones[part][0], _bones[part][3] * turn.get_rotation_quaternion())
