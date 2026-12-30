class_name WorkerFace
extends RefCounted
## Leben im Gesicht: Lidschlag, wandernder Blick, ein eigener Ausdruck je Person und Sprechen.
## Bewegt nur die Gesichtsknochen und nur, solange die Kamera nah genug ist, um es zu sehen.

## Ab hier sieht man die Augen nicht mehr.
const RANGE := 11.0
## Sekunden zwischen zwei Lidschlägen und Dauer eines Schlags
const BLINK_EVERY := Vector2(1.8, 6.0)
const BLINK_TIME := 0.2
## So weit fährt das obere Lid herunter und das untere hoch, in Metern.
const LID_TOP := -0.0132
const LID_BOTTOM := 0.003
## Weiter als das drehen sich die Augen nicht, danach folgt der Kopf (Bogenmaß).
const EYE_LIMIT := Vector2(0.42, 0.24)
## Wen man anschaut, sieht man höchstens so weit.
const NOTICE := 4.5
## Wie oft der Blick zum Betrachter springt: bei der Arbeit und sonst. Danach, wie oft bei der Arbeit auf die Hände.
const TO_WATCHER := Vector2(0.18, 0.6)
const TO_HANDS := 0.75
## Bei so großen Blicksprüngen (Bogenmaß) blinzelt man oft mit.
const BIG_JUMP := 0.25

enum Target {AROUND, WATCHER, HANDS}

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
## Worauf der Blick gerade liegt, und das kleine Zittern um diesen Punkt.
var _target := Target.AROUND
var _twitch := Vector2.ZERO
var _twitch_wait := 0.0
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
	_look_around(delta, watch)
	# Zu geht das Lid schneller als auf.
	var closing := clampf(-_blink_in / BLINK_TIME, 0.0, 1.0)
	var shut := smoothstep(0.0, 0.35, closing) * (1.0 - smoothstep(0.45, 1.0, closing))
	var squint := 0.16 * float(mood.squint) + 0.1 * maxf(mood.smile, 0.0)
	# Die Lider gehen mit, wenn man nach unten schaut.
	var top := maxf(shut, clampf((squint - _gaze.y * 1.1) * 0.8, -0.08, 0.44))
	for side: String in ["R", "L"]:
		_shift(side + "EyeBlinkTop", Vector3(0, LID_TOP * top, 0.0016 * top))
		_shift(side + "EyeBlinkBottom", Vector3(0, LID_BOTTOM * maxf(shut, squint * 1.5), 0))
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


## Augen springen von Punkt zu Punkt, sie gleiten nicht: meist zu dem, was die Hände tun, ab und zu zum Betrachter.
func _look_around(delta: float, watch: Vector3) -> void:
	var hands := _hands_at_work()
	_aim_wait -= delta
	if _aim_wait <= 0.0 or _target == Target.WATCHER and not watch.is_finite() or _target == Target.HANDS and not hands.is_finite():
		_aim = Vector2(randf_range(-0.3, 0.3), randf_range(-0.16, 0.08))
		_aim_wait = randf_range(0.4, 1.8)
		_target = Target.AROUND
		if watch.is_finite() and randf() < (TO_WATCHER.x if hands.is_finite() else TO_WATCHER.y):
			_target = Target.WATCHER
			_aim_wait = randf_range(0.8, 2.4)
		elif hands.is_finite() and randf() < TO_HANDS:
			_target = Target.HANDS
			_aim_wait = randf_range(0.7, 2.2)
	_twitch_wait -= delta
	if _twitch_wait <= 0.0:
		_twitch_wait = randf_range(0.25, 0.9)
		_twitch = Vector2(randf_range(-0.03, 0.03), randf_range(-0.02, 0.02))
	var goal := _aim
	if _target != Target.AROUND:
		goal = _way_to(watch if _target == Target.WATCHER else hands)
	goal = (goal + _twitch).clamp(-EYE_LIMIT, EYE_LIMIT)
	if goal.distance_to(_gaze) > BIG_JUMP and _blink_in > 0.4 and randf() < 0.4:
		_blink_in = 0.0
	_gaze = _gaze.lerp(goal, 1.0 - exp(-32.0 * delta))


## Mitte der Hände, wenn beide vor dem Körper etwas tun, sonst INF.
func _hands_at_work() -> Vector3:
	var middle := (_skeleton.get_bone_global_pose(_skeleton.find_bone("Bip01 L Hand")).origin
			+ _skeleton.get_bone_global_pose(_skeleton.find_bone("Bip01 R Hand")).origin) / 2.0
	return middle if middle.z > 0.2 and middle.y > 0.6 else Vector3.INF


## Augenwinkel zu einem Ort im Raum des Skeletts.
func _way_to(place: Vector3) -> Vector2:
	var bone := _skeleton.find_bone(WorkerRig.HEAD)
	var head := _skeleton.get_bone_global_pose(bone)
	var rest := _skeleton.get_bone_global_rest(bone)
	var eyes := head * (rest.affine_inverse() * _skeleton.get_bone_global_rest(_skeleton.find_bone("Bip01 LEye")).origin)
	var way := (rest.basis * head.basis.inverse()) * (place - eyes)
	return Vector2(atan2(way.x, way.z), atan2(way.y, Vector2(way.x, way.z).length()))


func _shift(part: String, by: Vector3) -> void:
	if _bones.has(part):
		_skeleton.set_bone_pose_position(_bones[part][0], _bones[part][1] + _bones[part][2] * by)


## Dreht um die Achsen des Skeletts in der Ruhepose.
func _turn(part: String, angles: Vector3) -> void:
	if _bones.has(part):
		var own: Basis = _bones[part][4]
		var turn := own * Basis.from_euler(angles) * own.transposed()
		_skeleton.set_bone_pose_rotation(_bones[part][0], _bones[part][3] * turn.get_rotation_quaternion())
