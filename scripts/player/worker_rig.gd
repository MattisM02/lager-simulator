class_name WorkerRig
extends SkeletonModifier3D
## Passt die Bewegungsaufnahme an die Lage an: Hüfte auf den Sitz, Hände ans Lenkrad oder an
## die Kiste, Füße auf die Pedale, Kopf in Blickrichtung. Alles im Raum des Skeletts (+Z vorn).

const HEAD := "Bip01 Head"
const FINGERS := ["1", "11", "12", "2", "21", "22", "3", "31", "32", "4", "41", "42"]
## Vom Griff zum Handgelenk: entlang der Finger und auf der Handrückenseite.
const WRIST_BACK := 0.085
const WRIST_UP := 0.035
## So weit (m) geht die Schulter höchstens mit, wenn der Arm nicht reicht.
const SHOULDER_GIVES := 0.1

## Aufgestützter linker Arm: Der Unterarm hängt 30 Grad unter der Waagerechten nach vorn außen, die Hand locker daran. Richtungen von Unterarm, Fingern
## und Handfläche, Krümmung der Finger.
const HANGING := [Vector3(0.43, -0.5, 0.75), Vector3(0.37, -0.75, 0.55), Vector3(-0.85, -0.48, -0.21), 0.3]
## Die rechte Hand beim Gruß, siehe WorkerStance.HANDS.
const GREETING := [Vector3(-0.17, 1.4, 0.42), Vector3(-0.08, 1.0, 0.05), Vector3(0.1, 0.0, 1.0), Vector3(-0.6, -1.0, -0.1), -0.3]

## Hüfte im Raum der Figur oder INF, wenn die Aufnahme gilt.
var hip := Vector3.INF
var lean := 0.0
## [links, rechts]; leer = Aufnahme.
var hands: Array[Node3D] = []
var feet: Array[Node3D] = []
## Handflächen zueinander (Kiste) statt nach unten (Lenker).
var palms_inward := false
## Zu Fuß unterwegs, nicht auf einem Fahrzeug.
var on_floor := true
var look := 0.0
## Neigung des Oberkörpers: x nach vorn, y zur Seite. Der Kopf gleicht sie halb aus.
var sway := Vector2.ZERO
## Drehung des Oberkörpers, etwa beim Blick nach hinten.
var twist := 0.0
## Kopf auf und ab.
var nod := 0.0
## Rechte Hand zum Gruß gehoben, 0 bis 1.
var raise := 0.0
## Hier liegt der linke Ellbogen auf, im Raum der Figur, etwa auf einer Lehne. INF = nirgends.
var elbow := Vector3.INF
# Von Anfang an, sonst blickt die Ich-Ansicht im ersten Bild in den eigenen Kopf.
var hide_head := true

## Haltung im Stehen und Leben im Gesicht; null bei der Spielfigur.
var stance: WorkerStance
var face: WorkerFace
## Ruhig stehen: Dann gilt die Haltung.
var at_ease := false
## So viel kleiner ist das Skelett (Frauen).
var smaller := 0.0

var _weight := 0.0
var _look := 0.0
var _sway := Vector2.ZERO
var _twist := 0.0
var _nod := 0.0
var _calm_time := randf() * 100.0
## Je Hand die Fingerknochen und die Achse, um die sie sich krümmen.
var _curls := {}
var _shade: ShaderMaterial
var _shade_plane: MeshInstance3D
var _hand_points: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]


func _ready() -> void:
	_shade = ShaderMaterial.new()
	_shade.shader = load("res://assets/shaders/foot_shade.gdshader")
	_shade_plane = MeshInstance3D.new()
	_shade_plane.name = "FootShade"
	var plane := PlaneMesh.new()
	plane.size = Vector2(2.4, 2.4)
	_shade_plane.mesh = plane
	_shade_plane.material_override = _shade
	_shade_plane.position.y = 0.012
	_shade_plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child.call_deferred(_shade_plane)


## Legt den Kontaktschatten unter die Füße; ein angehobener Fuß wirft keinen.
func _shade_feet(skeleton: Skeleton3D) -> void:
	_shade_plane.visible = on_floor
	if not on_floor:
		return
	for side: String in ["L", "R"]:
		var bone := skeleton.find_bone("Bip01 %s Foot" % side)
		var ankle := skeleton.get_bone_global_pose(bone).origin
		var toe := skeleton.get_bone_global_pose(skeleton.find_bone("Bip01 %s Toe0" % side)).origin
		var lift := ankle.y - skeleton.get_bone_global_rest(bone).origin.y
		var middle := ankle.lerp(toe, 0.55)
		_shade.set_shader_parameter("left" if side == "L" else "right",
				Vector4(middle.x, middle.z, atan2(toe.x - ankle.x, toe.z - ankle.z), 1.0 - smoothstep(0.02, 0.2, lift)))


func _process_modification_with_delta(delta: float) -> void:
	var skeleton := get_skeleton()
	var to_skeleton := skeleton.get_global_transform_interpolated().affine_inverse()
	if hip.is_finite():
		skeleton.set_bone_pose_position(0, Vector3(-hip.x, hip.y, -hip.z))
	if lean != 0.0:
		_turn(skeleton, "Bip01 Spine", Basis(Vector3.RIGHT, lean * 0.6))
		_turn(skeleton, "Bip01 Spine1", Basis(Vector3.RIGHT, lean * 0.4))
		_turn(skeleton, "Bip01 Neck", Basis(Vector3.RIGHT, -lean * 0.8))
	if stance:
		stance.update(delta, at_ease and hands.is_empty())
		_shift_weight(skeleton, smoothstep(0.0, 1.0, stance.weight))
	var soft := 1.0 - exp(-9.0 * delta)
	_look = lerpf(_look, look if absf(look) > 0.05 else _toward_watcher(to_skeleton), soft if absf(look) > 0.05 else soft * 0.35)
	_sway = _sway.lerp(sway, soft)
	_twist = lerpf(_twist, twist, soft * 0.7)
	_nod = lerpf(_nod, nod, soft)
	var bend := Basis.from_euler(Vector3(_sway.x, _twist, _sway.y) * 0.5)
	_turn(skeleton, "Bip01 Spine", bend)
	_turn(skeleton, "Bip01 Spine1", bend)
	_turn(skeleton, "Bip01 Neck", Basis.from_euler(Vector3(-_sway.x * 0.5, _look * 0.4, -_sway.y * 0.5)))
	var calm := Vector3.ZERO
	if face and at_ease:
		# Niemand hält den Kopf ganz still. Jede Person hat ihren eigenen Takt.
		_calm_time += delta
		calm = Vector3(0.022 * sin(_calm_time * 0.43) + 0.012 * sin(_calm_time * 1.07), 0.05 * sin(_calm_time * 0.29) * sin(_calm_time * 0.17 + 1.0), 0.026 * sin(_calm_time * 0.23 + 2.0))
	_turn(skeleton, HEAD, Basis(Vector3.UP, _look * 0.6 + calm.y) * Basis.from_euler(Vector3(_nod + calm.x, 0, calm.z)))

	_weight = move_toward(_weight, 1.0 if hands.size() == 2 else 0.0, delta * 9.0)
	for i in 2:
		var side := "L" if i == 0 else "R"
		if hands.size() == 2:
			_hand_points[i] = to_skeleton * hands[i].get_global_transform_interpolated().origin
		if _weight > 0.0:
			_grab(skeleton, side, _hand_points[i], smoothstep(0.0, 1.0, _weight))
		if _weight < 1.0:
			_loosen(skeleton, side, 0.45 * (1.0 - _weight))
		if stance and stance.share(i) > 0.0 and _weight < 1.0:
			_rest_hand(skeleton, side, stance.hand(i), smoothstep(0.0, 1.0, stance.share(i)) * (1.0 - _weight))
			if i == 1 and stance.pointing() > 0.0:
				_stretch(skeleton, side, stance.pointing() * (1.0 - _weight))
		if i == 0 and elbow.is_finite():
			_prop(skeleton, side)
		if i == 1 and raise > 0.0 and hands.is_empty():
			_rest_hand(skeleton, side, GREETING, smoothstep(0.0, 1.0, raise))
		if feet.size() == 2:
			var foot := skeleton.find_bone("Bip01 %s Foot" % side)
			var at := to_skeleton * feet[i].get_global_transform_interpolated().origin
			_reach(skeleton, "Bip01 %s Thigh" % side, "Bip01 %s Calf" % side, foot, at + Vector3(0, 0.09, -0.08),
					Vector3(0.12 if i == 0 else -0.12, 0.3, 1.0))
			var flat := skeleton.get_bone_global_rest(foot).basis
			skeleton.set_bone_global_pose(foot, Transform3D(flat, skeleton.get_bone_global_pose(foot).origin))
	_shade_feet(skeleton)
	if face and not hide_head:
		_animate_face(skeleton, to_skeleton, delta)
	skeleton.set_bone_pose_scale(skeleton.find_bone(HEAD), Vector3.ONE * (0.001 if hide_head else 1.0))


## Gewicht auf ein Bein: Die Hüfte wandert darüber und kippt, die Füße bleiben stehen, der freie etwas vor und außen.
func _shift_weight(skeleton: Skeleton3D, weight: float) -> void:
	if weight <= 0.0 or not on_floor:
		return
	var side := stance.side()
	var soles: Array[Transform3D] = []
	for name: String in ["L", "R"]:
		soles.append(skeleton.get_bone_global_pose(skeleton.find_bone("Bip01 %s Foot" % name)))
	var root := skeleton.get_bone_global_pose(0)
	root.origin += Vector3(WorkerStance.SHIFT * side, -0.012, 0) * weight
	root.basis = Basis(Vector3.BACK, WorkerStance.TILT * side * weight) * root.basis
	skeleton.set_bone_global_pose(0, root)
	# Der Oberkörper richtet sich wieder auf.
	_turn(skeleton, "Bip01 Spine", Basis(Vector3.BACK, -WorkerStance.TILT * 1.5 * side * weight))
	for i in 2:
		var name := "L" if i == 0 else "R"
		var out := 1.0 if i == 0 else -1.0
		var free := maxf(-side * out, 0.0) * weight
		var foot := skeleton.find_bone("Bip01 %s Foot" % name)
		var sole := soles[i]
		sole.origin += Vector3(out * WorkerStance.FOOT_OUT, 0, WorkerStance.FOOT_FORWARD) * free
		_reach(skeleton, "Bip01 %s Thigh" % name, "Bip01 %s Calf" % name, foot, sole.origin, Vector3(out * (0.12 + 0.35 * free), 0.0, 1.0))
		sole.basis = Basis(Vector3.UP, out * 0.28 * free) * Basis(Vector3.RIGHT, -stance.toe() * free) * sole.basis
		skeleton.set_bone_global_pose(foot, Transform3D(sole.basis, skeleton.get_bone_global_pose(foot).origin))


## Legt eine Hand dorthin, wo die Haltung sie haben will, siehe WorkerStance.HANDS.
func _rest_hand(skeleton: Skeleton3D, side: String, goal: Array, weight: float) -> void:
	if goal.is_empty():
		return
	var hand := skeleton.find_bone("Bip01 %s Hand" % side)
	# Die Hand liegt am Körper, also macht sie dessen Bewegung mit.
	var chest := skeleton.find_bone("Bip01 Spine1")
	var carried := skeleton.get_bone_global_pose(chest) * skeleton.get_bone_global_rest(chest).affine_inverse()
	var small := Vector3(0, -smaller, 0)
	var at := carried * ((goal[0] as Vector3) + small)
	var pose := skeleton.get_bone_global_pose(hand)
	_reach(skeleton, "Bip01 %s UpperArm" % side, "Bip01 %s Forearm" % side, hand, pose.origin.lerp(at, weight), carried.basis * (goal[3] as Vector3))
	var fingers := (carried.basis * (goal[1] as Vector3)).normalized()
	var palm := carried.basis * (goal[2] as Vector3)
	palm = (palm - fingers * palm.dot(fingers)).normalized()
	_aim_hand(skeleton, side, fingers, palm, weight)
	_loosen(skeleton, side, float(goal[4]) * weight)


## Legt den Ellbogen genau auf seine Stelle. Was der Oberkörper beim Atmen wandert, gleicht die Schulter aus.
func _prop(skeleton: Skeleton3D, side: String) -> void:
	var upper := skeleton.find_bone("Bip01 %s UpperArm" % side)
	var fore := skeleton.find_bone("Bip01 %s Forearm" % side)
	var hand := skeleton.find_bone("Bip01 %s Hand" % side)
	var at := Vector3(-elbow.x, elbow.y, -elbow.z)
	var arm := skeleton.get_bone_global_pose(upper)
	var long := arm.origin.distance_to(skeleton.get_bone_global_pose(fore).origin)
	arm.origin = at - arm.origin.direction_to(at) * long
	skeleton.set_bone_global_pose(upper, arm)
	_point_bone(skeleton, upper, fore, at)
	_point_bone(skeleton, fore, hand, at + HANGING[0])
	var fingers := (HANGING[1] as Vector3).normalized()
	var palm: Vector3 = HANGING[2]
	_aim_hand(skeleton, side, fingers, (palm - fingers * palm.dot(fingers)).normalized(), 1.0)
	_loosen(skeleton, side, HANGING[3])


## Dreht einen Knochen auf kürzestem Weg, bis sein Ende zu at zeigt.
func _point_bone(skeleton: Skeleton3D, bone: int, end: int, at: Vector3) -> void:
	var pose := skeleton.get_bone_global_pose(bone)
	var way := pose.origin.direction_to(skeleton.get_bone_global_pose(end).origin)
	skeleton.set_bone_global_pose(bone, Transform3D(Basis(Quaternion(way, pose.origin.direction_to(at))) * pose.basis, pose.origin))


## Wer ruhig dasteht, wendet den Kopf ein Stück zu dem, der vor ihm steht.
func _toward_watcher(to_skeleton: Transform3D) -> float:
	var camera := get_viewport().get_camera_3d()
	if face == null or not at_ease or camera == null:
		return 0.0
	var eye := to_skeleton * camera.global_position
	var away := Vector2(eye.x, eye.z).length()
	return clampf(atan2(eye.x, eye.z), -0.6, 0.6) * 0.8 if away < WorkerFace.NOTICE and eye.z > 0.25 * away else 0.0


func _animate_face(skeleton: Skeleton3D, to_skeleton: Transform3D, delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var eye := to_skeleton * camera.global_position
	var away := eye.distance_to(Vector3(0, 1.6, 0))
	if away > WorkerFace.RANGE:
		return
	# Wer nah vor einem steht, wird angesehen.
	var notice := away < WorkerFace.NOTICE and eye.z > 0.25 * away
	face.update(delta, eye if notice else Vector3.INF)


## Führt eine Hand an den Griff, richtet sie aus und schließt die Finger.
func _grab(skeleton: Skeleton3D, side: String, point: Vector3, weight: float) -> void:
	var outward := 1.0 if side == "L" else -1.0
	var hand := skeleton.find_bone("Bip01 %s Hand" % side)
	var palm := Vector3(-outward, 0, 0) if palms_inward else Vector3.DOWN
	var shoulder := skeleton.get_bone_global_pose(skeleton.find_bone("Bip01 %s UpperArm" % side)).origin
	var fingers := point - shoulder
	fingers = (fingers - palm * fingers.dot(palm)).normalized()
	var wrist := point - fingers * WRIST_BACK - palm * WRIST_UP
	var pose := skeleton.get_bone_global_pose(hand)
	# Reicht der Arm nicht, geht die Schulter mit, wie bei jedem, der sich nach etwas streckt.
	var upper := skeleton.find_bone("Bip01 %s UpperArm" % side)
	var elbow := skeleton.get_bone_global_pose(skeleton.find_bone("Bip01 %s Forearm" % side)).origin
	var short_by := shoulder.distance_to(wrist) - shoulder.distance_to(elbow) - elbow.distance_to(pose.origin) + 0.01
	if short_by > 0.0:
		var arm := skeleton.get_bone_global_pose(upper)
		arm.origin += shoulder.direction_to(wrist) * minf(short_by, SHOULDER_GIVES) * weight
		skeleton.set_bone_global_pose(upper, arm)
		pose = skeleton.get_bone_global_pose(hand)
	_reach(skeleton, "Bip01 %s UpperArm" % side, "Bip01 %s Forearm" % side, hand, pose.origin.lerp(wrist, weight),
			Vector3(0.55 * outward, -1.0, -0.35))

	_aim_hand(skeleton, side, fingers, palm, weight)
	var curl := Basis(fingers.cross(palm).normalized(), 0.8 * weight)
	for finger: String in FINGERS:
		var bone_name := "Bip01 %s Finger%s" % [side, finger]
		var bone := skeleton.find_bone(bone_name)
		if bone >= 0:
			var open := skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()
			skeleton.set_bone_pose_rotation(bone, skeleton.get_bone_pose_rotation(bone).slerp(open, weight))
			_turn(skeleton, bone_name, curl)


## Dreht die Hand so, dass die Finger und die Handfläche in die gewünschte Richtung zeigen.
func _aim_hand(skeleton: Skeleton3D, side: String, fingers: Vector3, palm: Vector3, weight: float) -> void:
	var outward := 1.0 if side == "L" else -1.0
	var hand := skeleton.find_bone("Bip01 %s Hand" % side)
	# Handrahmen in der Ruhepose: Fingerrichtung, Zeige- zu Kleinfinger
	var rest := skeleton.get_bone_global_rest(hand)
	var index := skeleton.get_bone_global_rest(skeleton.find_bone("Bip01 %s Finger1" % side)).origin
	var little := skeleton.get_bone_global_rest(skeleton.find_bone("Bip01 %s Finger4" % side)).origin
	var along := ((index + little) / 2 - rest.origin).normalized()
	var spread := little - index
	spread = (spread - along * spread.dot(along)).normalized()
	var across := fingers.cross(palm) * outward
	var from := Basis(along, spread, along.cross(spread))
	var to := Basis(fingers, across, fingers.cross(across))
	var pose := skeleton.get_bone_global_pose(hand)
	var basis := (to * from.transposed() * rest.basis).orthonormalized()
	skeleton.set_bone_global_pose(hand, Transform3D(pose.basis.orthonormalized().slerp(basis, weight), pose.origin))


## Freie Hände sind locker gekrümmt, nicht flach wie in der Aufnahme. Die Achsen gelten im Raum
## des Knochens und werden nur einmal bestimmt, das spart viel Rechenzeit.
func _loosen(skeleton: Skeleton3D, side: String, amount: float) -> void:
	if not _curls.has(side):
		var index := skeleton.get_bone_global_rest(skeleton.find_bone("Bip01 %s Finger1" % side)).origin
		var little := skeleton.get_bone_global_rest(skeleton.find_bone("Bip01 %s Finger4" % side)).origin
		var across := (little - index).normalized() * (1.0 if side == "L" else -1.0)
		var found := []
		for finger: String in FINGERS:
			var bone := skeleton.find_bone("Bip01 %s Finger%s" % [side, finger])
			if bone >= 0:
				found.append([bone, (skeleton.get_bone_global_rest(bone).basis.inverse() * across).normalized(), finger.begins_with("1")])
		_curls[side] = found
	for entry: Array in _curls[side]:
		skeleton.set_bone_pose_rotation(entry[0], skeleton.get_bone_pose_rotation(entry[0]) * Quaternion(entry[1], amount))


## Zeigehand: der Zeigefinger gestreckt, die anderen eingeklappt.
func _stretch(skeleton: Skeleton3D, side: String, weight: float) -> void:
	for entry: Array in _curls.get(side, []):
		var straight := skeleton.get_bone_rest(entry[0]).basis.get_rotation_quaternion()
		if not entry[2]:
			straight = straight * Quaternion(entry[1], 1.05)
		skeleton.set_bone_pose_rotation(entry[0], skeleton.get_bone_pose_rotation(entry[0]).slerp(straight, weight))


## Dreht einen Knochen um Achsen des Skeletts.
func _turn(skeleton: Skeleton3D, bone_name: String, by: Basis) -> void:
	var bone := skeleton.find_bone(bone_name)
	var pose := skeleton.get_bone_global_pose(bone)
	skeleton.set_bone_global_pose(bone, Transform3D(by * pose.basis, pose.origin))


## Zwei-Knochen-IK. pole zeigt, wohin Knie oder Ellbogen ausweichen.
func _reach(skeleton: Skeleton3D, upper_name: String, lower_name: String, end: int, target: Vector3,
		pole: Vector3) -> void:
	var upper := skeleton.find_bone(upper_name)
	var lower := skeleton.find_bone(lower_name)
	var a := skeleton.get_bone_global_pose(upper)
	var b := skeleton.get_bone_global_pose(lower)
	var c := skeleton.get_bone_global_pose(end)
	var long := a.origin.distance_to(b.origin)
	var short := b.origin.distance_to(c.origin)
	var way := target - a.origin
	var distance := clampf(way.length(), absf(long - short) + 0.02, long + short - 0.005)
	var forward := way.normalized()
	var side := (pole - forward * pole.dot(forward)).normalized()
	var along := (long * long - short * short + distance * distance) / (2.0 * distance)
	var knee := a.origin + forward * along + side * sqrt(maxf(long * long - along * along, 0.0))
	var goal := a.origin + forward * distance
	var first := Basis(Quaternion((b.origin - a.origin).normalized(), (knee - a.origin).normalized()))
	skeleton.set_bone_global_pose(upper, Transform3D(first * a.basis, a.origin))
	b = skeleton.get_bone_global_pose(lower)
	c = skeleton.get_bone_global_pose(end)
	var second := Basis(Quaternion((c.origin - b.origin).normalized(), (goal - b.origin).normalized()))
	skeleton.set_bone_global_pose(lower, Transform3D(second * b.basis, b.origin))
