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
## Halbe Breite und Tiefe des Oberkörpers mit Weste
const TORSO := Vector2(0.19, 0.14)
## So markierte Pedale kippen den Fuß mit.
const TILTS := &"tilts"
## Hand am Rohr: vom Knöchel zur Handfläche, wie weit die Knöchel über das Rohr hinausliegen, halbe Dicke eines Fingers
## (mit Handschuh) und das letzte Daumenglied.
const PALM_THICK := 0.014
const KNUCKLE_AHEAD := -0.004
const FINGER_THICK := 0.0075
## So stark laufen die Finger am Rohr zusammen, statt sich zu spreizen.
const GATHER := 7.0
const THUMB_TIP := 0.03

## Aufgestützter linker Arm: Der Unterarm hängt 30 Grad unter der Waagerechten nach vorn außen, die Hand locker daran. Richtungen von Unterarm, Fingern
## und Handfläche, Krümmung der Finger.
const HANGING := [Vector3(0.43, -0.5, 0.75), Vector3(0.37, -0.75, 0.55), Vector3(-0.85, -0.48, -0.21), 0.3]
## Die rechte Hand beim Gruß, siehe WorkerStance.HANDS.
const GREETING := [Vector3(-0.17, 1.4, 0.42), Vector3(-0.08, 1.0, 0.05), Vector3(0.1, 0.0, 1.0), Vector3(-0.6, -1.0, -0.1), -0.3]

## Hüfte im Raum der Figur oder INF, wenn die Aufnahme gilt.
## Ein kleiner Schritt auf der Stelle dauert so lange (s); so weit (m, rad) darf ein Fuß vorher zurückbleiben.
const STRIDE := 0.2
const STEP_OFF := 0.1
const STEP_TURN := 0.35

var hip := Vector3.INF
var lean := 0.0
var _to_grips := 0.0
## Was jede Hand [links, rechts] zuletzt vom Gelenk verlangt hat, vor den Grenzen (rad): Beugen, zur Kleinfingerseite (negativ =
## Daumenseite), Drehung des Unterarms.
var strain: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
## [links, rechts]; leer = Aufnahme, null = nur diese Hand ist frei. PalmRest: Hand liegt flach an.
var hands: Array[Node3D] = []
var feet: Array[Node3D] = []
## Handflächen zueinander (Kiste) statt nach unten (Lenker).
var palms_inward := false
## Zu Fuß unterwegs, nicht auf einem Fahrzeug.
var on_floor := true
## Beim Drehen und Rücken auf der Stelle bleiben die Füße stehen und setzen abwechselnd um.
var plants := false
## Weiter weg (m) sieht niemand die Füße. Das Prüfwerkzeug schaut trotzdem hin.
const FEET_SEEN := 25.0
static var steps_afar := false
var _planted := 0.0
## Je Fuß: wo er in der Halle steht, woher er kommt und wie weit der Schritt ist (1 = steht).
var _soles: Array[Transform3D] = [Transform3D(), Transform3D()]
var _lifts: Array[Transform3D] = [Transform3D(), Transform3D()]
var _strides: Array[float] = [1.0, 1.0]
var _facing := 0.0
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
## Der Hals im Raum des Skeletts. Von außen ist die angepasste Haltung nicht zu lesen.
var neck := Vector3.ZERO

## Haltung im Stehen und Leben im Gesicht; null bei der Spielfigur.
var stance: WorkerStance
## Springen, Fallen und Abfedern
var leap: Leap
var face: WorkerFace
## Ruhig stehen: Dann gilt die Haltung.
var at_ease := false
## So viel kleiner ist das Skelett (Frauen).
var smaller := 0.0

const ARM: Array[StringName] = [&"UpperArm", &"Forearm", &"Hand"]

## Wie fest jede Hand zufasst, [links, rechts].
var _weights: Array[float] = [0.0, 0.0]
## Wie Ellbogen, Unterarm und Handgelenk im vorigen und in diesem Bild standen: Von dort drehen sie sich höchstens mit
## Balance.ARM_TURNS weiter. Fehlt ein Eintrag, war die Hand frei.
var _arms_before := {}
var _arms_now := {}
var _arm_step := 0.0
## Lage von Ober-, Unterarm und Hand im vorigen Bild, [links, rechts].
var _arm_was: Array[Array] = [[], []]
## [Handflächenrichtung, Fingerrichtung, Krümmung] je Hand im Raum des Skeletts; leer = wie es der Arm vorgibt.
var _rests: Array[Array] = [[], []]
var _look := 0.0
var _sway := Vector2.ZERO
## Geduckt (0 bis 1), und davon rutschend.
var low := 0.0
var flat := 0.0
var _twist := 0.0
var _nod := 0.0
var _calm_time := randf() * 100.0
## Je Hand die Fingerknochen und die Achse, um die sie sich krümmen.
var _curls := {}
## Kontaktschatten (m): Kantenlänge, Abstand zur Fläche, Suche nach ihr von so weit über bis so weit unter den Füßen,
## und je Meter Höhe um diesen Anteil größer.
const SHADE_SIZE := 3.2
const SHADE_ABOVE := 0.012
const SHADE_FROM := 0.3
const SHADE_REACH := 6.0
const SHADE_GROWS := 0.6
var _shade: ShaderMaterial
var _shade_plane: MeshInstance3D
var _hand_points: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
## Letzter Griff je Hand im Raum des Skeletts, {} = kein Rohr. Beim Loslassen löst sich die Hand von dort.
var _tubes: Array[Dictionary] = [{}, {}]


func _ready() -> void:
	_shade = ShaderMaterial.new()
	_shade.shader = load("res://assets/shaders/foot_shade.gdshader")
	_shade_plane = MeshInstance3D.new()
	_shade_plane.name = "FootShade"
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * SHADE_SIZE
	_shade_plane.mesh = plane
	_shade_plane.material_override = _shade
	# Ihre Lage kommt je Bild neu, passend zur gezeigten Figur.
	_shade_plane.top_level = true
	_shade_plane.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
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


## Je Bild und nicht im Takt der Haltung: Die Spielfigur rechnet ihre im Takt der Physik, gezeigt wird sie dazwischen.
func _process(_delta: float) -> void:
	if on_floor and is_visible_in_tree():
		_ground_shade(get_skeleton())


## Der Kontaktschatten liegt immer auf der Fläche unter der Figur, auch wenn sie springt oder auf einer Rampe steht.
## Je höher sie ist, desto größer und blasser wird er; ganz ohne Boden darunter gibt es keinen.
func _ground_shade(skeleton: Skeleton3D) -> void:
	var here := skeleton.get_global_transform_interpolated()
	var from := here.origin + Vector3.UP * SHADE_FROM
	var query := PhysicsRayQueryParameters3D.create(from, here.origin + Vector3.DOWN * SHADE_REACH, Layers.SOLID | Layers.SLOPE)
	var hit := skeleton.get_world_3d().direct_space_state.intersect_ray(query)
	# In einer eigenen kleinen Bühne (Vorschau) gibt es keine Körper: Dort bleibt er unter den Füßen.
	_shade_plane.visible = not hit.is_empty() or skeleton.get_world_3d() != get_tree().root.world_3d
	if not _shade_plane.visible:
		return
	var up: Vector3 = hit.normal if hit and hit.normal.y > 0.7 else Vector3.UP
	var ground: Vector3 = hit.position if hit else here.origin
	var height := maxf(here.origin.y - ground.y, 0.0)
	var turned := Basis(Quaternion(Vector3.UP, up)) * here.basis
	_shade_plane.global_transform = Transform3D(turned.scaled_local(Vector3.ONE * (1.0 + height * SHADE_GROWS)), ground + up * SHADE_ABOVE)
	var hips := skeleton.get_bone_global_pose(0).origin
	_shade.set_shader_parameter("hips", Vector2(hips.x, hips.z))
	_shade.set_shader_parameter("height", height)


func _process_modification_with_delta(delta: float) -> void:
	var skeleton := get_skeleton()
	var to_skeleton := skeleton.get_global_transform_interpolated().affine_inverse()
	if hip.is_finite():
		skeleton.set_bone_pose_position(0, Vector3(-hip.x, hip.y, -hip.z))
	if lean != 0.0:
		_turn(skeleton, "Bip01 Spine", Basis(Vector3.RIGHT, lean * 0.6))
		_turn(skeleton, "Bip01 Spine1", Basis(Vector3.RIGHT, lean * 0.4))
		_turn(skeleton, "Bip01 Neck", Basis(Vector3.RIGHT, -lean * 0.8))
	var collar := skeleton.find_bone("Bip01 Neck")
	var upright := skeleton.get_bone_global_pose(collar).origin
	_turn_to_grips(skeleton, to_skeleton, delta)
	if stance:
		stance.update(delta, at_ease and hands.is_empty())
		_shift_weight(skeleton, smoothstep(0.0, 1.0, stance.weight))
	if leap:
		leap.apply(self, skeleton, _weights, smoothstep(0.0, 1.0, low))
	if low > 0.0:
		_squat(skeleton, smoothstep(0.0, 1.0, low))
	if (plants or _planted > 0.0) and (steps_afar or _is_near(skeleton)):
		_plant(skeleton, delta)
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
	if hide_head and hands.size() == 2 and hands[0] is HandGrip and hands[1] is HandGrip:
		# Am Steuer dreht und neigt er sich innen um den Hals: Rückte der vor das Auge, sähe man durch den eigenen Kragen.
		var off := skeleton.get_bone_global_pose(collar).origin - upright
		skeleton.set_bone_pose_position(0, skeleton.get_bone_pose_position(0) - Vector3(off.x, 0.0, off.z))
	neck = skeleton.get_bone_global_pose(collar).origin

	_arms_before = _arms_now
	_arms_now = {}
	_arm_step = delta
	for i in 2:
		var side := "L" if i == 0 else "R"
		var busy := hands.size() == 2 and hands[i] != null
		_weights[i] = move_toward(_weights[i], 1.0 if busy else 0.0, delta * Balance.HAND_REACHES)
		var weight := _weights[i]
		if busy:
			var there := to_skeleton * hands[i].get_global_transform_interpolated()
			_hand_points[i] = there.origin
			var rest := hands[i] as PalmRest
			_rests[i] = [-there.basis.y.normalized(), -there.basis.z.normalized(), rest.bend] if rest else []
			var grip := hands[i] as HandGrip
			_tubes[i] = {"frame": there, "radius": grip.radius, "slant": grip.slant,
					"thumb": to_skeleton * grip.thumb.get_global_transform_interpolated().origin if grip.thumb else Vector3.INF} if grip else {}
		if weight > 0.0 and _tubes[i]:
			_grasp(skeleton, side, _tubes[i], smoothstep(0.0, 1.0, weight))
		elif weight > 0.0:
			_grab(skeleton, side, _hand_points[i], smoothstep(0.0, 1.0, weight), _rests[i])
		elif absf(_arms_before.get(side + "spin", 0.0)) > 0.01:
			# Losgelassen, aber der Unterarm ist noch verdreht: Er dreht sich in Ruhe zurück.
			_place_hand(skeleton, side, Basis.IDENTITY, 0.0)
		if weight < 1.0:
			_loosen(skeleton, side, 0.45 * (1.0 - weight))
		if stance and stance.share(i) > 0.0 and weight < 1.0:
			_rest_hand(skeleton, side, stance.hand(i), smoothstep(0.0, 1.0, stance.share(i)) * (1.0 - weight))
			if i == 1 and stance.pointing() > 0.0:
				_straighten(skeleton, side, stance.pointing() * (1.0 - weight))
		if i == 0 and elbow.is_finite():
			_prop(skeleton, side)
		if i == 1 and raise > 0.0 and hands.is_empty():
			_rest_hand(skeleton, side, GREETING, smoothstep(0.0, 1.0, raise))
		if weight > 0.0 or side + "spin" in _arms_now:
			_calm_arm(skeleton, side)
		else:
			_arm_was[i] = []
		if feet.size() == 2:
			var foot := skeleton.find_bone("Bip01 %s Foot" % side)
			var at := to_skeleton * feet[i].get_global_transform_interpolated().origin
			_reach(skeleton, "Bip01 %s Thigh" % side, "Bip01 %s Calf" % side, foot, at + Vector3(0, 0.09, -0.08),
					Vector3(0.12 if i == 0 else -0.12, 0.3, 1.0))
			var flat := skeleton.get_bone_global_rest(foot).basis
			if feet[i].has_meta(TILTS):
				# Das Skelett schaut nach +Z, die Fahrzeuge nach −Z.
				flat = to_skeleton.basis * feet[i].get_global_transform_interpolated().basis.orthonormalized() * Basis(Vector3.UP, PI) * flat
			skeleton.set_bone_global_pose(foot, Transform3D(flat, skeleton.get_bone_global_pose(foot).origin))
	_shade_feet(skeleton)
	if face and not hide_head:
		_animate_face(skeleton, to_skeleton, delta)
	skeleton.set_bone_pose_scale(skeleton.find_bone(HEAD), Vector3.ONE * (0.001 if hide_head else 1.0))


## In die Hocke: Das Becken sinkt, die Füße bleiben, wo der Schritt sie hinsetzt. Beim Rutschen liegt man fast, ein Bein
## voraus, das andere angewinkelt.
func _squat(skeleton: Skeleton3D, amount: float) -> void:
	var soles: Array[Transform3D] = []
	for name: String in ["L", "R"]:
		soles.append(skeleton.get_bone_global_pose(skeleton.find_bone("Bip01 %s Foot" % name)))
	var root := skeleton.get_bone_global_pose(0)
	root.origin += Vector3(0, -lerpf(0.52, 0.74, flat), lerpf(-0.16, -0.1, flat)) * amount
	skeleton.set_bone_global_pose(0, root)
	# In der Ich-Ansicht bleibt der Rücken hinter den Augen.
	var over := lerpf(0.1 if hide_head else 0.6, -0.5, flat) * amount
	_turn(skeleton, "Bip01 Spine", Basis(Vector3.RIGHT, over * 0.6))
	_turn(skeleton, "Bip01 Spine1", Basis(Vector3.RIGHT, over * 0.4))
	_turn(skeleton, "Bip01 Neck", Basis(Vector3.RIGHT, -over * 0.7))
	for i in 2:
		var name := "L" if i == 0 else "R"
		var out := 1.0 if i == 0 else -1.0
		var foot := skeleton.find_bone("Bip01 %s Foot" % name)
		var sole := soles[i]
		var ahead := Vector3(out * 0.13, 0.11, root.origin.z + (0.84 if i == 0 else 0.5))
		var to := sole.origin.lerp(ahead, flat * amount)
		_reach(skeleton, "Bip01 %s Thigh" % name, "Bip01 %s Calf" % name, foot, to, Vector3(out * 0.35, 0.4, 1.0))
		sole.basis = Basis(Vector3.RIGHT, -0.7 * flat * amount) * sole.basis
		skeleton.set_bone_global_pose(foot, Transform3D(sole.basis, skeleton.get_bone_global_pose(foot).origin))


func _is_near(skeleton: Skeleton3D) -> bool:
	var camera := get_viewport().get_camera_3d()
	return camera != null and camera.global_position.distance_squared_to(skeleton.global_position) < FEET_SEEN * FEET_SEEN


## Hält jeden Fuß in der Halle fest, bis er zu weit vom Körper weg ist; dann macht er einen kleinen Schritt, nie beide zugleich.
func _plant(skeleton: Skeleton3D, delta: float) -> void:
	var world := skeleton.get_global_transform_interpolated()
	var yaw := world.basis.get_euler().y
	if _planted == 0.0:
		_facing = yaw
	var spin := clampf(angle_difference(_facing, yaw) / maxf(delta, 0.001), -5.0, 5.0)
	_facing = yaw
	var fresh := _planted == 0.0
	_planted = move_toward(_planted, 1.0 if plants else 0.0, delta * 6.0)
	for i in 2:
		var name := "L" if i == 0 else "R"
		var foot := skeleton.find_bone("Bip01 %s Foot" % name)
		var rest := skeleton.get_bone_global_pose(foot)
		var home := world * rest
		if fresh:
			_soles[i] = home
			_strides[i] = 1.0
		if _strides[i] < 1.0:
			_strides[i] = minf(_strides[i] + delta / STRIDE, 1.0)
			# Er setzt den Fuß schon dorthin, wohin er sich gerade dreht.
			var ahead := world * Transform3D(Basis(Vector3.UP, spin * STRIDE * 0.6), Vector3.ZERO) * rest
			_soles[i] = _lifts[i].interpolate_with(ahead, smoothstep(0.0, 1.0, _strides[i]))
			_soles[i].origin.y += sin(_strides[i] * PI) * 0.05
		elif _strides[1 - i] >= 1.0:
			var off := Vector2(home.origin.x - _soles[i].origin.x, home.origin.z - _soles[i].origin.z).length()
			if off > STEP_OFF or absf(angle_difference(_soles[i].basis.get_euler().y, home.basis.get_euler().y)) > STEP_TURN:
				_lifts[i] = _soles[i]
				_strides[i] = 0.0
		var pose := rest.interpolate_with(world.affine_inverse() * _soles[i], smoothstep(0.0, 1.0, _planted))
		var out := 1.0 if i == 0 else -1.0
		_reach(skeleton, "Bip01 %s Thigh" % name, "Bip01 %s Calf" % name, foot, pose.origin, Vector3(out * 0.12, 0.0, 1.0))
		skeleton.set_bone_global_pose(foot, Transform3D(pose.basis.orthonormalized(), skeleton.get_bone_global_pose(foot).origin))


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
func _grab(skeleton: Skeleton3D, side: String, point: Vector3, weight: float, rest := []) -> void:
	var outward := 1.0 if side == "L" else -1.0
	var hand := skeleton.find_bone("Bip01 %s Hand" % side)
	var palm := Vector3(-outward, 0, 0) if palms_inward else Vector3.DOWN
	var shoulder := skeleton.get_bone_global_pose(skeleton.find_bone("Bip01 %s UpperArm" % side)).origin
	var fingers := point - shoulder
	fingers = (fingers - palm * fingers.dot(palm)).normalized()
	var bend := 0.8
	if rest:
		palm = rest[0]
		fingers = rest[1]
		bend = rest[2]
	var wrist := point - fingers * WRIST_BACK - palm * WRIST_UP
	var pose := skeleton.get_bone_global_pose(hand)
	_stretch(skeleton, side, wrist, weight)
	pose = skeleton.get_bone_global_pose(hand)
	var target := _on_the_way(skeleton, side, pose.origin, wrist, weight)
	_reach(skeleton, "Bip01 %s UpperArm" % side, "Bip01 %s Forearm" % side, hand, target,
			_elbow_way(skeleton, side, target, fingers, weight))

	_aim_hand(skeleton, side, fingers, palm, weight)
	var curl := Basis(fingers.cross(palm).normalized(), bend * weight)
	for finger: String in FINGERS:
		var bone_name := "Bip01 %s Finger%s" % [side, finger]
		var bone := skeleton.find_bone(bone_name)
		if bone >= 0:
			var open := skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()
			skeleton.set_bone_pose_rotation(bone, skeleton.get_bone_pose_rotation(bone).slerp(open, weight))
			_turn(skeleton, bone_name, curl)


## Die Schultern drehen sich zu den Griffen: Beim Lenken geht der Oberkörper mit, der Kopf bleibt geradeaus.
func _turn_to_grips(skeleton: Skeleton3D, to_skeleton: Transform3D, delta: float) -> void:
	var weight := minf(_weights[0], _weights[1])
	if weight <= 0.0 or hands.size() < 2 or hands[0] is not HandGrip or hands[1] is not HandGrip:
		return
	var across := to_skeleton.basis * (hands[0].get_global_transform_interpolated().origin - hands[1].get_global_transform_interpolated().origin)
	var twist := clampf(atan2(-across.z, across.x) * Balance.BODY_TURNS, -Balance.BODY_TURN_MOST, Balance.BODY_TURN_MOST) * weight
	_to_grips = lerpf(_to_grips, twist, 1.0 - exp(-10.0 * delta))
	twist = _to_grips
	var bow := absf(twist) * Balance.BODY_BOWS
	for bone: String in ["Bip01 Spine", "Bip01 Spine1"]:
		_turn(skeleton, bone, Basis(Vector3.RIGHT, bow * 0.5) * Basis(Vector3.UP, twist * 0.5))
	_turn(skeleton, "Bip01 Neck", Basis(Vector3.UP, -twist) * Basis(Vector3.RIGHT, -bow))


## Reicht der Arm nicht, geht die Schulter mit, wie bei jedem, der sich nach etwas streckt.
func _stretch(skeleton: Skeleton3D, side: String, wrist: Vector3, weight: float) -> void:
	var upper := skeleton.find_bone("Bip01 %s UpperArm" % side)
	var arm := skeleton.get_bone_global_pose(upper)
	var elbow := skeleton.get_bone_global_pose(skeleton.find_bone("Bip01 %s Forearm" % side)).origin
	var hand := skeleton.get_bone_global_pose(skeleton.find_bone("Bip01 %s Hand" % side)).origin
	# Ganz gestreckt wird der Arm nie, und sie rückt sanft nach: Fast gestreckt klappte der Ellbogen sonst bei jedem Schritt auf und zu.
	var spare := arm.origin.distance_to(elbow) + elbow.distance_to(hand) - Balance.ARM_SLACK - arm.origin.distance_to(wrist)
	var soft := Balance.SHOULDER_SOFT
	var short_by := -spare if spare < -soft else pow(minf(spare - soft, 0.0), 2.0) / (4.0 * soft)
	if short_by > 0.0:
		arm.origin += arm.origin.direction_to(wrist) * minf(short_by, SHOULDER_GIVES) * weight
		skeleton.set_bone_global_pose(upper, arm)


## Schließt eine Hand um ein Rohr: Die Handfläche liegt an, jedes Fingerglied legt sich an den Mantel, keines geht hinein,
## und die Daumenkuppe liegt auf ihrem Ziel.
func _grasp(skeleton: Skeleton3D, side: String, tube: Dictionary, weight: float) -> void:
	var frame: Transform3D = tube.frame
	var axis := frame.basis.x.normalized()
	var palm := -frame.basis.y.normalized()
	var around := (palm.cross(axis) if side == "R" else axis.cross(palm)).normalized()
	var fingers := around * cos(tube.slant) + axis * sin(tube.slant)
	var hand := skeleton.find_bone("Bip01 %s Hand" % side)
	# Wo die Knöchel liegen, wenn die Hand so ausgerichtet ist, sagt wo das Handgelenk hin muss.
	var rest := skeleton.get_bone_global_rest(hand)
	var knuckles := (skeleton.get_bone_global_rest(skeleton.find_bone("Bip01 %s Finger2" % side)).origin
			+ skeleton.get_bone_global_rest(skeleton.find_bone("Bip01 %s Finger3" % side)).origin) / 2.0
	var turned := _hand_basis(skeleton, side, fingers, palm)
	var thick: float = tube.radius
	var knuckle := frame.origin - palm * (thick + PALM_THICK) + around * KNUCKLE_AHEAD
	var wrist := knuckle - turned * (rest.basis.inverse() * (knuckles - rest.origin))
	_stretch(skeleton, side, wrist, weight)
	var arm := ARM.map(func(part: StringName) -> int: return skeleton.find_bone("Bip01 %s %s" % [side, part]))
	var hung := arm.map(func(bone: int) -> Quaternion: return skeleton.get_bone_pose_rotation(bone))
	var pose := skeleton.get_bone_global_pose(hand)
	var target := _on_the_way(skeleton, side, pose.origin, wrist, weight)
	_reach(skeleton, "Bip01 %s UpperArm" % side, "Bip01 %s Forearm" % side, hand, target,
			_elbow_way(skeleton, side, target, fingers, weight))
	pose = skeleton.get_bone_global_pose(hand)
	if not tube.has("eased"):
		# Knickt das Handgelenk zu weit, rollt die Hand am Rohr nach und liegt schräger darauf. Dann noch einmal von vorn.
		var fore := (pose.origin - skeleton.get_bone_global_pose(skeleton.find_bone("Bip01 %s Forearm" % side)).origin).normalized()
		var bent := around.signed_angle_to(fore.slide(axis), axis)
		var aside := asin(clampf(fore.dot(axis), -1.0, 1.0)) - float(tube.slant)
		var roll := _ease_angle(side + "roll", signf(bent) * clampf(absf(bent) - Balance.WRIST_FREE.x, 0.0, Balance.WRIST_ROLL.x))
		var skew := _ease_angle(side + "skew", signf(aside) * clampf(absf(aside) - Balance.WRIST_FREE.y, 0.0, Balance.WRIST_ROLL.y))
		if roll != 0.0 or skew != 0.0:
			var again := tube.duplicate()
			again.eased = true
			again.frame = Transform3D(Basis(axis, roll) * frame.basis, frame.origin)
			again.slant = tube.slant + skew
			for part in 3:
				skeleton.set_bone_pose_rotation(arm[part], hung[part])
			_grasp(skeleton, side, again, weight)
			return
	_place_hand(skeleton, side, turned, weight)
	for finger: String in ["1", "2", "3", "4"]:
		_wrap(skeleton, side, finger, frame.origin, axis, palm, around, thick + FINGER_THICK * (0.85 if finger == "4" else 1.0), weight)
	var goal: Vector3 = tube.thumb
	if not goal.is_finite():
		# Faust: Der Daumen kommt von der anderen Seite herum.
		goal = frame.origin + axis * 0.024 + (palm * 0.8 - around * 0.6) * (thick + FINGER_THICK * 2.2)
	_lay_thumb(skeleton, side, goal, -palm, weight)


## Legt die Glieder eines Fingers nacheinander als Tangenten um den Mantel.
func _wrap(skeleton: Skeleton3D, side: String, finger: String, middle: Vector3, axis: Vector3, palm: Vector3, around: Vector3,
		away: float, weight: float) -> void:
	var before := Vector2.RIGHT
	# Auf das Rohr zu laufen die Finger zusammen: Außen liegende neigen sich zur Mitte.
	var knuckle := skeleton.get_bone_global_pose(skeleton.find_bone("Bip01 %s Finger%s" % [side, finger])).origin
	var centre := (skeleton.get_bone_global_pose(skeleton.find_bone("Bip01 %s Finger2" % side)).origin
			+ skeleton.get_bone_global_pose(skeleton.find_bone("Bip01 %s Finger3" % side)).origin) / 2.0
	var lean := clampf((centre - knuckle).dot(axis) * GATHER, -0.3, 0.3)
	for joint: String in ["", "1", "2"]:
		var bone := skeleton.find_bone("Bip01 %s Finger%s%s" % [side, finger, joint])
		_open(skeleton, bone, weight)
		var pose := skeleton.get_bone_global_pose(bone)
		var from := pose.origin - middle
		var at := Vector2(from.dot(around), from.dot(palm))
		var way := (-at).rotated(-asin(minf(away / maxf(at.length(), 0.001), 1.0))).normalized()
		# Kein Gelenk biegt sich nach hinten oder weiter, als es kann.
		way = before.rotated(clampf(before.angle_to(way), -0.15, 1.75))
		before = way
		_point(skeleton, bone, _bone_way(skeleton, bone, "Bip01 %s Finger%s%s" % [side, finger, "1" if joint == "" else "2"], pose),
				around * way.x + palm * way.y + axis * lean, weight)


## Führt die Daumenkuppe Glied für Glied ans Ziel. up: Seite, zu der sich der Daumen wölbt.
func _lay_thumb(skeleton: Skeleton3D, side: String, goal: Vector3, up: Vector3, weight: float) -> void:
	var bones: Array[int] = []
	for joint: String in ["", "1", "2"]:
		bones.append(skeleton.find_bone("Bip01 %s Finger0%s" % [side, joint]))
		_open(skeleton, bones[-1], weight)
	var root := skeleton.get_bone_global_pose(bones[0]).origin
	# Erst der Ballen, halb zum Ziel und etwas gewölbt, dann die beiden Glieder.
	var pose := skeleton.get_bone_global_pose(bones[0])
	_point(skeleton, bones[0], _bone_way(skeleton, bones[0], skeleton.get_bone_name(bones[1]), pose), root.direction_to(goal) + up * 0.2, weight)
	var a := skeleton.get_bone_global_pose(bones[1])
	var long := a.origin.distance_to(skeleton.get_bone_global_pose(bones[2]).origin)
	var way := goal - a.origin
	var distance := clampf(way.length(), 0.02, long + THUMB_TIP - 0.002)
	var forward := way.normalized()
	var along := (long * long - THUMB_TIP * THUMB_TIP + distance * distance) / (2.0 * distance)
	var bulge := (up - forward * up.dot(forward)).normalized()
	var knuckle := a.origin + forward * along + bulge * sqrt(maxf(long * long - along * along, 0.0))
	_point(skeleton, bones[1], _bone_way(skeleton, bones[1], skeleton.get_bone_name(bones[2]), a), knuckle - a.origin, weight)
	var b := skeleton.get_bone_global_pose(bones[2])
	_point(skeleton, bones[2], _bone_way(skeleton, bones[2], skeleton.get_bone_name(bones[2]), b), a.origin + forward * distance - b.origin, weight)


## Wohin ein Fingerglied gerade zeigt; das letzte Glied folgt der Richtung seines Vorgängers in der Ruhepose.
func _bone_way(skeleton: Skeleton3D, bone: int, next: String, pose: Transform3D) -> Vector3:
	var end := skeleton.find_bone(next)
	var rest := skeleton.get_bone_global_rest(bone)
	var way := skeleton.get_bone_global_rest(end).origin - rest.origin if end != bone \
			else rest.origin - skeleton.get_bone_global_rest(skeleton.get_bone_parent(bone)).origin
	return pose.basis * (rest.basis.inverse() * way)


func _open(skeleton: Skeleton3D, bone: int, weight: float) -> void:
	skeleton.set_bone_pose_rotation(bone, skeleton.get_bone_pose_rotation(bone).slerp(skeleton.get_bone_rest(bone).basis.get_rotation_quaternion(), weight))


func _point(skeleton: Skeleton3D, bone: int, now: Vector3, wanted: Vector3, weight: float) -> void:
	var pose := skeleton.get_bone_global_pose(bone)
	var by := Quaternion.IDENTITY.slerp(Quaternion(now.normalized(), wanted.normalized()), weight)
	skeleton.set_bone_global_pose(bone, Transform3D(Basis(by) * pose.basis, pose.origin))


## Dreht die Hand so, dass die Finger und die Handfläche in die gewünschte Richtung zeigen.
func _aim_hand(skeleton: Skeleton3D, side: String, fingers: Vector3, palm: Vector3, weight: float) -> void:
	_place_hand(skeleton, side, _hand_basis(skeleton, side, fingers, palm), weight)


## Der Ellbogen geht dorthin, wo der Unterarm am ehesten in Verlängerung der Hand liegt, sonst nach unten außen.
func _elbow_way(skeleton: Skeleton3D, side: String, wrist: Vector3, fingers: Vector3, weight: float) -> Vector3:
	var shoulder := skeleton.get_bone_global_pose(skeleton.find_bone("Bip01 %s UpperArm" % side)).origin
	var fore := skeleton.get_bone_global_rest(skeleton.find_bone("Bip01 %s Forearm" % side)).origin.distance_to(
			skeleton.get_bone_global_rest(skeleton.find_bone("Bip01 %s Hand" % side)).origin)
	var forward := shoulder.direction_to(wrist)
	var straight := (wrist - fingers * fore - shoulder).slide(forward)
	straight.y = minf(straight.y, 0.0)
	var outward := Vector3.RIGHT if side == "L" else Vector3.LEFT
	var pole := straight + (outward * 0.55 + Vector3(0, -1.0, -0.35)).slide(forward).normalized() * Balance.ELBOW_OUT
	# Hinter dem Körper ist „nach unten" fast die Richtung des Arms selbst. Der Ellbogen kippte dort bei jedem Schritt um.
	var behind := smoothstep(Balance.ELBOW_BACK.x, Balance.ELBOW_BACK.y, -forward.z)
	if behind > 0.0:
		var back := (Balance.ELBOW_BEHIND * Vector3(outward.x, 1, 1)).slide(forward).normalized() * maxf(pole.length(), Balance.ELBOW_OUT)
		pole = pole.lerp(back, behind)
	# Läge er im eigenen Oberkörper, geht er nach außen, so weit es braucht.
	var long := shoulder.distance_to(skeleton.get_bone_global_pose(skeleton.find_bone("Bip01 %s Forearm" % side)).origin)
	var distance := clampf(shoulder.distance_to(wrist), absf(long - fore) + 0.02, long + fore - 0.005)
	var along := (long * long - fore * fore + distance * distance) / (2.0 * distance)
	var high := sqrt(maxf(long * long - along * along, 0.0))
	for i in 4:
		var elbow := shoulder + forward * along + pole.slide(forward).normalized() * high
		var room := clear_of_body(skeleton, elbow)
		if room >= Balance.ELBOW_ROOM:
			break
		pole = pole.normalized() + outward * (Balance.ELBOW_ROOM - room) * 1.5
	# Greift die Hand erst zu, wandert der Ellbogen aus der Haltung heraus, in der er gerade hing.
	var hung := (skeleton.get_bone_global_pose(skeleton.find_bone("Bip01 %s Forearm" % side)).origin - shoulder).slide(forward).normalized()
	pole = pole.slide(forward).normalized()
	if hung and weight < 1.0:
		pole = hung.rotated(forward, hung.signed_angle_to(pole, forward) * weight)
	return _ease_way(side + "elbow", pole, forward)


## Wo die Hand auf dem Weg von from nach to ist: im Bogen um die Schulter, nicht mitten durch den Körper.
func _on_the_way(skeleton: Skeleton3D, side: String, from: Vector3, to: Vector3, share: float) -> Vector3:
	var shoulder := skeleton.get_bone_global_pose(skeleton.find_bone("Bip01 %s UpperArm" % side)).origin
	var first := from - shoulder
	var last := to - shoulder
	# Liegen sich beide gegenüber, geht es außen herum.
	var out := (Vector3.RIGHT if side == "L" else Vector3.LEFT) * first.length() * sin(PI * share) * maxf(0.0, -first.normalized().dot(last.normalized()))
	var way := first.normalized().slerp(last.normalized(), share) if absf(first.normalized().dot(last.normalized())) < 0.999 else first.lerp(last, share).normalized()
	return shoulder + (way * lerpf(first.length(), last.length(), share) + out).limit_length(maxf(first.length(), last.length()))


## Solange eine Hand greift oder loslässt, dreht sich kein Glied des Arms schneller als Balance.ARM_SWEEPS.
func _calm_arm(skeleton: Skeleton3D, side: String) -> void:
	var i := 0 if side == "L" else 1
	var before := _arm_was[i]
	var now: Array[Quaternion] = []
	for part in ARM:
		var bone := skeleton.find_bone("Bip01 %s %s" % [side, part])
		now.append(skeleton.get_bone_global_pose(bone).basis.get_rotation_quaternion())
	for k in now.size():
		if before:
			var left: float = before[k].angle_to(now[k])
			if left > Balance.ARM_SWEEPS * _arm_step:
				now[k] = before[k].slerp(now[k], Balance.ARM_SWEEPS * _arm_step / left)
		var bone := skeleton.find_bone("Bip01 %s %s" % [side, ARM[k]])
		var pose := skeleton.get_bone_global_pose(bone)
		skeleton.set_bone_global_pose(bone, Transform3D(Basis(now[k]).scaled(pose.basis.get_scale()), pose.origin))
	_arm_was[i] = now


## Führt einen Winkel vom vorigen Bild her nach, statt ihn springen zu lassen. around: Er läuft im Kreis und nimmt den kurzen Weg.
func _ease_angle(what: String, to: float, around := false) -> float:
	if what in _arms_before:
		var was: float = _arms_before[what]
		if around:
			var near := was + wrapf(to - was, -PI, PI)
			# Weiter als einmal herum verdreht sich kein Arm.
			to = near if absf(near) < Balance.ARM_TWISTS else to
		to = move_toward(was, to, Balance.ARM_TURNS * _arm_step)
	_arms_now[what] = to
	return to


## Dasselbe für eine Richtung quer zu axis.
func _ease_way(what: String, to: Vector3, axis: Vector3) -> Vector3:
	if what in _arms_before and to:
		var was := (_arms_before[what] as Vector3).slide(axis).normalized()
		if was:
			var left := was.signed_angle_to(to, axis)
			to = was.rotated(axis, clampf(left, -Balance.ARM_TURNS * _arm_step, Balance.ARM_TURNS * _arm_step))
	_arms_now[what] = to
	return to


## Wie weit ein Punkt (Raum des Skeletts) vom Oberkörper weg ist: unter 1 liegt er darin.
static func clear_of_body(skeleton: Skeleton3D, at: Vector3) -> float:
	var spine := skeleton.find_bone("Bip01 Spine1")
	var chest := skeleton.get_bone_global_pose(spine)
	var off := skeleton.get_bone_global_rest(spine).basis * (chest.basis.inverse() * (at - chest.origin))
	return Vector2(off.x / TORSO.x, (off.z - 0.02) / TORSO.y).length()


## Die Regel fürs Handgelenk, für jede Hand jeder Figur: Der Unterarm dreht sich mit, das Gelenk beugt und neigt sich nur, und
## das nie über die Grenzen in Balance.WRIST_*.
func _place_hand(skeleton: Skeleton3D, side: String, goal: Basis, weight: float) -> void:
	var outward := 1.0 if side == "L" else -1.0
	var hand := skeleton.find_bone("Bip01 %s Hand" % side)
	var lower := skeleton.find_bone("Bip01 %s Forearm" % side)
	var upper := skeleton.find_bone("Bip01 %s UpperArm" % side)
	var at := skeleton.get_bone_global_pose(hand)
	var fore := skeleton.get_bone_global_pose(lower)
	var arm := skeleton.get_bone_global_pose(upper)
	var way := fore.origin.direction_to(at.origin)
	var rest := skeleton.get_bone_global_rest(hand)
	var straight := fore.basis.orthonormalized() * skeleton.get_bone_rest(hand).basis.orthonormalized()
	# Drehung längs des Unterarms und Knick trennen
	var turn := Quaternion(at.basis.orthonormalized().slerp(goal, weight) * straight.inverse()).normalized()
	var spin := wrapf(2.0 * atan2(Vector3(turn.x, turn.y, turn.z).dot(way), turn.w), -PI, PI)
	straight = Basis(way, spin) * straight
	var knick := (turn * Quaternion(way, spin).inverse()).normalized()
	if knick.w < 0.0:
		knick = -knick
	var swing := knick.get_axis() * knick.get_angle() if knick.get_angle() > 0.0001 else Vector3.ZERO
	var index := skeleton.get_bone_global_rest(skeleton.find_bone("Bip01 %s Finger1" % side)).origin
	var little := skeleton.get_bone_global_rest(skeleton.find_bone("Bip01 %s Finger4" % side)).origin
	var along := ((index + little) / 2.0 - rest.origin).normalized()
	var spread := (little - index).slide(along).normalized()
	var to_now := straight * rest.basis.orthonormalized().inverse()
	var palm := to_now * (along.cross(spread) * -outward)
	spread = to_now * spread
	var toward := signf(palm.cross(way).dot(spread))
	var bend := swing.dot(spread)
	var aside := swing.dot(palm) * toward
	var i := 0 if side == "L" else 1
	strain[i] = Vector3(bend, aside, spin)
	bend = _ease_angle(side + "bend", clampf(bend, -Balance.WRIST_BEND, Balance.WRIST_BEND))
	aside = _ease_angle(side + "aside", clampf(aside, -Balance.WRIST_THUMB, Balance.WRIST_LITTLE))
	# Der Knick gilt quer zum Unterarm, wie er gleich liegt.
	var spun := _ease_angle(side + "spin", spin, true)
	var late := Basis(way, spun - spin)
	straight = late * straight
	spread = late * spread
	palm = late * palm
	spin = spun
	swing = spread * bend + palm * aside * toward
	var turned := Basis(swing.normalized(), swing.length()) * straight if swing.length() > 0.0001 else straight
	arm.basis = Basis(arm.origin.direction_to(fore.origin), spin * Balance.ARM_SHARE) * arm.basis
	skeleton.set_bone_global_pose(upper, arm)
	skeleton.set_bone_global_pose(lower, Transform3D(Basis(way, spin) * fore.basis, fore.origin))
	skeleton.set_bone_global_pose(hand, Transform3D(turned, at.origin))


func _hand_basis(skeleton: Skeleton3D, side: String, fingers: Vector3, palm: Vector3) -> Basis:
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
	return (to * from.transposed() * rest.basis).orthonormalized()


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
func _straighten(skeleton: Skeleton3D, side: String, weight: float) -> void:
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
