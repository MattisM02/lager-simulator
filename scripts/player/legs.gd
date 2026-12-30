class_name Legs
extends RefCounted
## Die Füße unter der Aufnahme. Im Gehen bleibt jeder Fuß in seiner Standphase wirklich stehen, auch beim Anlaufen, in Kurven
## und beim Ausweichen zur Seite; im Schwung holt er den Rest wieder auf. Im Stehen hält er seinen Platz, bis er zu weit vom
## Körper weg ist, und setzt dann mit einem kleinen Schritt nach, nie beide zugleich.
## Avatar sagt je Bild, was gerade läuft; WorkerRig ruft apply().

## Ein kleiner Schritt auf der Stelle: so lange (s), so hoch (m); so weit (m, rad) darf ein Fuß vorher zurückbleiben.
const STEP := 0.24
const STEP_HIGH := 0.05
const STEP_OFF := 0.1
const STEP_TURN := 0.35
## Im Gehen: so weit darf ein Fuß im Stand vom Schritt der Aufnahme abweichen (m, rad). Im Schwung holt er das auf.
const OFF_MOST := 0.14
const TURN_MOST := 0.6
## An der Deichsel dreht man sich im Gehen um: Da bleibt der Fuß stehen, bis der andere trägt.
const LED_OFF := 0.24
const LED_TURN := 1.0
## So viel schneller geht der Schritt höchstens, wenn der tragende Fuß an seine Grenze kommt.
const HURRY := 2.0
## Damit ein Fuß stehen bleiben kann, sinkt die Hüfte höchstens so weit (m), im Gehen und im Stehen.
const DROP_WALK := 0.04
const DROP_STAND := 0.03
## Anteil der Richtung zur Seite, den die Hüften übernehmen, und wie weit sie sich höchstens drehen (rad).
const HIPS_SHARE := 0.6
const HIPS_MOST := 0.95
const PUSH_OFF := 0.25
## So weit (rad) rollt ein Fuß dafür zusätzlich über den Ballen ab.
const ROLL_MOST := 0.6
const BONES := [["Bip01 L Thigh", "Bip01 L Calf", "Bip01 L Foot", "Bip01 L Toe0"], ["Bip01 R Thigh", "Bip01 R Calf", "Bip01 R Foot", "Bip01 R Toe0"]]

## Geht oder rennt gerade.
var walks := false
## Geht an der Deichsel der Hand-Ameise
var led := false
## Die Schritte laufen rückwärts.
var backs := false
var _swung_back: Array[bool] = [false, false]
## Ab welcher Stelle des Schwungs aufgeholt wird
var _begun: Array[float] = [0.0, 0.0]
## Steht mit festen Füßen. Weder noch: Es gilt die Aufnahme allein.
var plants := false
## Wo im Doppelschritt, 0 bis 1, und je Fuß, von wann bis wann er dabei steht.
var phase := 0.0
var stands: Array = []
## So viel länger als in der Aufnahme sind die Schritte.
var stretch := 1.0
## Wohin es geht, vom Körper aus: x zur linken Hand, y nach vorn. Länge 1.
var way := Vector2(0, 1)
## So weit (m) geht die Hüfte über den Fuß, der trägt, zusätzlich zur Aufnahme.
var shift := 0.0
## So weit ist die Hüfte gegenüber den Füßen versetzt, siehe Momentum.
var carry := Vector3.ZERO
## So viel höher (m) kommt der Fuß im Schwung, damit das Knie steigt.
var lift := 0.0
## Im Sprung und im Rutschen hält der Boden die Füße nicht.
var flies := false
## So lange (s) dauert es, bis die Füße losgelassen haben.
const LETS_GO := 0.22
var _held := 0.0
## Die letzten Drehungen von Oberschenkel, Unterschenkel und Fuß, erst links, dann rechts
var _last: Array[Quaternion] = [Quaternion(), Quaternion(), Quaternion(), Quaternion(), Quaternion(), Quaternion()]
## Die Beine dieses Bildes im Raum des Skeletts, wie Aufnahme und Haltung sie wollen, und die Länge jedes Beins
var _thigh: Array[Transform3D] = [Transform3D(), Transform3D()]
var _calf: Array[Transform3D] = [Transform3D(), Transform3D()]
var _foot: Array[Transform3D] = [Transform3D(), Transform3D()]
var _long: Array[float] = []
var _above := 0

var _fresh := true
var _walked := false
## Je Fuß, in der Halle: zuletzt gezeigt, Ballen dazu, Abweichung von der Aufnahme.
var _shown: Array[Transform3D] = [Transform3D(), Transform3D()]
var _balls: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _off: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _turn: Array[float] = [0.0, 0.0]
## Wie weit der Schwung ist (unter 0: steht) und welche Abweichung er mitgenommen hat.
var _swing: Array[float] = [-1.0, -1.0]
var _off_from: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _turn_from: Array[float] = [0.0, 0.0]
## Kleine Schritte im Stehen: woher, und wie weit (1 = steht)
var _lifts: Array[Transform3D] = [Transform3D(), Transform3D()]
var _steps: Array[float] = [1.0, 1.0]
var _was := Transform3D()
var _drop := 0.0
var _rolled: Array[float] = [0.0, 0.0]
var _side := 0.0
var _hips := 0.0
var _bones: Array[PackedInt32Array] = []
## Je Fuß die Querachse, um die er abrollt, im Raum seines Knochens.
var _across: Array[Vector3] = []


func rests() -> void:
	_fresh = true
	_drop = 0.0
	_hips = 0.0


## Steht dieser Fuß jetzt laut Aufnahme?
func is_down(foot: int) -> bool:
	return _still_down(foot) > 0.0


## Anteil des Doppelschritts, den er noch steht. Wer nicht geht, steht.
func _still_down(foot: int) -> float:
	if not walks:
		return 1.0
	var span: Vector2 = stands[foot]
	return span.y - phase if phase >= span.x else span.y - 1.0 - phase


## Dreht oder schiebt sich der Körper an der Deichsel schneller über den tragenden Fuß, als der Schritt lang ist, kommt der
## nächste Schritt früher. Sonst schleift der Fuß an seiner Grenze mit.
func hurry() -> float:
	var strain := 0.0
	for i in 2:
		if walks and led and is_down(i):
			strain = maxf(strain, maxf(_off[i].length() / LED_OFF, absf(_turn[i]) / LED_TURN))
	return 1.0 + HURRY * smoothstep(0.8, 1.2, strain)


func apply(skeleton: Skeleton3D, delta: float) -> void:
	if flies or not walks and not plants:
		_let_go(skeleton, delta)
		return
	_held = 1.0
	if _bones.is_empty():
		for side: Array in BONES:
			_bones.append(PackedInt32Array(side.map(func(bone: String) -> int: return skeleton.find_bone(bone))))
			_across.append(skeleton.get_bone_global_rest(_bones[-1][2]).basis.inverse() * Vector3.RIGHT)
			_long.append(skeleton.get_bone_rest(_bones[-1][1]).origin.length() + skeleton.get_bone_rest(_bones[-1][2]).origin.length())
		_above = skeleton.get_bone_parent(_bones[0][0])
	var world := skeleton.get_global_transform_interpolated()
	var inside := world.affine_inverse()
	if not _fresh and world.origin.distance_squared_to(_was.origin) > 1.0:
		# Versetzt, nicht gegangen
		_fresh = true
	var moved := world.origin - _was.origin
	var spun := _between(_was.basis, world.basis)
	_was = world
	_turn_hips(skeleton, delta)
	var goals: Array[Transform3D] = []
	var balls: Array[Vector3] = []
	# Das Skelett wird nur hier gelesen und am Ende einmal geschrieben: Nach jedem Schreiben rechnet es alle Knochen neu.
	var above := skeleton.get_bone_global_pose(_above)
	for i in 2:
		var bones := _bones[i]
		_thigh[i] = above * skeleton.get_bone_pose(bones[0])
		_calf[i] = _thigh[i] * skeleton.get_bone_pose(bones[1])
		_foot[i] = _calf[i] * skeleton.get_bone_pose(bones[2])
		var pose := _foot[i]
		var ball := skeleton.get_bone_pose_position(bones[3])
		if walks:
			# Zerlegt entlang und quer zu den gedrehten Hüften, damit die Beine nicht kreuzen.
			var ahead := Vector3(sin(_hips), 0.0, cos(_hips))
			var along := _flat(pose.origin).dot(ahead)
			var side := Vector3(ahead.z, 0.0, -ahead.x)
			var across := _flat(pose.origin).dot(side)
			pose.origin = side * across + Vector3(way.x, 0.0, way.y) * along * stretch + Vector3.UP * pose.origin.y
		var home := world * pose
		if _fresh:
			_shown[i] = home
			_balls[i] = home * ball
			_off[i] = Vector3.ZERO
			_turn[i] = 0.0
			_steps[i] = 1.0
		elif walks:
			_shown[i] = _walk(i, home, ball, delta)
		else:
			_shown[i] = _stand(i, home, moved, spun, delta)
		_balls[i] = _shown[i] * ball
		balls.append(ball)
		goals.append(inside * _shown[i])
	_fresh = false
	_walked = walks
	var moves := _sink(goals, delta)
	if moves != Vector3.ZERO:
		skeleton.set_bone_pose_position(0, skeleton.get_bone_pose_position(0) + moves)
		for i in 2:
			_thigh[i].origin += moves
			_calf[i].origin += moves
			_foot[i].origin += moves
	var turned := above.basis.get_rotation_quaternion()
	for i in 2:
		var tread := goals[i] * balls[i]
		var lever := goals[i].origin - tread
		var axis := _flat(goals[i].basis * _across[i]).normalized()
		var wants := _roll(i, tread, lever, axis) if walks and is_down(i) else 0.0
		_rolled[i] = lerpf(_rolled[i], wants, 1.0 - exp(-(14.0 if wants > _rolled[i] else 10.0) * delta))
		if _rolled[i] > 0.002:
			goals[i] = Transform3D(Basis(axis, _rolled[i]) * goals[i].basis, tread + lever.rotated(axis, _rolled[i]))
		_reach(skeleton, i, turned, goals[i])


## Sprung, Rutschen, Hinsetzen: Die Füße gehen weich von der letzten Stelle in die neue Haltung über.
func _let_go(skeleton: Skeleton3D, delta: float) -> void:
	_held = move_toward(_held, 0.0, delta / LETS_GO)
	rests()
	if _held <= 0.0 or _bones.is_empty():
		return
	# Gelenk für Gelenk: Auf dem Weg nach vorn käme der Fuß der Hüfte so nah, dass das Knie umschlüge.
	var left := smoothstep(0.0, 1.0, _held)
	var root := skeleton.get_bone_global_pose(0)
	root.origin += carry * left
	skeleton.set_bone_global_pose(0, root)
	for i in 6:
		var bone := _bones[i / 3][i % 3]
		skeleton.set_bone_pose_rotation(bone, skeleton.get_bone_pose_rotation(bone).slerp(_last[i], left))


## Ist das Bein zu kurz, rollt der Fuß über den Ballen ab, statt vom Boden abzuheben. Gibt zurück, wie weit (rad).
func _roll(i: int, tread: Vector3, lever: Vector3, axis: Vector3) -> float:
	var hip := _thigh[i].origin
	var long := _long[i] - 0.006
	var rolled := 0.0
	for round in 3:
		var arm := lever.rotated(axis, rolled)
		var path := tread + arm - hip
		var short := path.length() - long
		var gain := -axis.cross(arm).dot(path.normalized())
		if absf(short) < 0.001 or short < 0.0 and rolled == 0.0 or gain < 0.02:
			break
		rolled = clampf(rolled + clampf(short / gain, -0.25, 0.25), 0.0, ROLL_MOST)
	return rolled


## Wer zur Seite geht, dreht die Hüften ein Stück dorthin; Brust und Blick bleiben, wo sie waren.
func _turn_hips(skeleton: Skeleton3D, delta: float) -> void:
	var goal := clampf(atan2(way.x, way.y) * HIPS_SHARE, -HIPS_MOST, HIPS_MOST) if walks else 0.0
	_hips = lerpf(_hips, goal, 1.0 - exp(-8.0 * delta))
	if absf(_hips) < 0.01:
		return
	var by := Basis(Vector3.UP, _hips)
	var root := skeleton.get_bone_global_pose(0)
	skeleton.set_bone_global_pose(0, Transform3D(by * root.basis, by * root.origin))
	# Die Oberschenkel hängen am untersten Wirbel, zurück dreht sich deshalb erst der Rücken darüber.
	for bone: String in ["Bip01 Spine1", "Bip01 Spine2"]:
		var index := skeleton.find_bone(bone)
		var pose := skeleton.get_bone_global_pose(index)
		skeleton.set_bone_global_pose(index, Transform3D(Basis(Vector3.UP, -_hips * 0.5) * pose.basis, pose.origin))


func _walk(i: int, home: Transform3D, ball: Vector3, delta: float) -> Transform3D:
	if not _walked:
		# Losgegangen: Was der Fuß vom ersten Schritt noch entfernt ist, holt er im Schwung auf.
		_off[i] = _flat(_shown[i].origin - home.origin)
		_turn[i] = angle_difference(home.basis.get_euler().y, _shown[i].basis.get_euler().y)
		_swing[i] = -1.0
	if is_down(i):
		_swing[i] = -1.0
		_turn[i] -= angle_difference(_shown[i].basis.get_euler().y, _turned(home, i).basis.get_euler().y)
		var now := _turned(home, i)
		# Der ruhigere Punkt trägt: erst die Ferse, zum Abstoßen der Ballen. Um ihn rollt der Fuß ab.
		var heel := _flat(now.origin - _shown[i].origin)
		var toes := _flat(now * ball - _balls[i])
		_off[i] -= heel if heel.length_squared() < toes.length_squared() else toes
		var soft := exp(-8.0 * delta)
		var far := _off[i].length()
		var off_most := LED_OFF if led else OFF_MOST
		var turn_most := LED_TURN if led else TURN_MOST
		if far > off_most:
			_off[i] *= lerpf(off_most, far, soft) / far
		if absf(_turn[i]) > turn_most:
			_turn[i] = lerpf(signf(_turn[i]) * turn_most, _turn[i], soft)
	else:
		# Sanft los und sanft wieder an, bis zum Aufsetzen ist alles aufgeholt.
		var span: Vector2 = stands[i]
		var gone := fposmod(span.x - phase if backs else phase - span.y, 1.0) / maxf(1.0 - (span.y - span.x), 0.05)
		if _swing[i] < 0.0 or _swung_back[i] != backs:
			# Kehrt sich mitten im Schwung der Schritt um, liegt sein Ziel auf der anderen Seite: Ab hier zählt neu, was noch
			# aufzuholen ist.
			if _swing[i] >= 0.0:
				_off[i] = _flat(_shown[i].origin - home.origin)
			_begun[i] = 0.0 if _swing[i] < 0.0 else minf(gone, 0.7)
			_swing[i] = _begun[i]
			_swung_back[i] = backs
			_off_from[i] = _off[i]
			_turn_from[i] = _turn[i]
		_swing[i] = maxf(_swing[i], gone)
		var left := 1.0 - smoothstep(_begun[i], 0.9, _swing[i])
		_off[i] = _off_from[i] * left
		home.origin.y += lift * sin(PI * _swing[i]) * _swing[i] * 1.6
		_turn[i] = _turn_from[i] * left
	return _turned(home, i)


func _turned(home: Transform3D, i: int) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, _turn[i]) * home.basis, home.origin + _off[i])


func _stand(i: int, home: Transform3D, moved: Vector3, spun: float, delta: float) -> Transform3D:
	if _walked:
		# Angehalten: Der Fuß in der Luft kommt mit dem letzten Schritt neben den anderen.
		_lifts[i] = _shown[i]
		_steps[i] = 1.0 if home.origin.y > _shown[i].origin.y - 0.03 else 0.0
	var shown := _shown[i]
	if _steps[i] < 1.0:
		_steps[i] = minf(_steps[i] + delta / STEP, 1.0)
		# Er setzt schon dorthin, wohin der Körper sich gerade dreht und bewegt.
		var ahead := home
		if delta > 0.0:
			ahead.basis = Basis(Vector3.UP, clampf(spun / delta, -5.0, 5.0) * STEP * 0.5) * home.basis
			ahead.origin += _flat(moved / delta).limit_length(1.0) * STEP * 0.5
		shown = _lifts[i].interpolate_with(ahead, smoothstep(0.0, 1.0, _steps[i]))
		shown.origin.y += sin(_steps[i] * PI) * STEP_HIGH
		return shown
	# Ferse und Ballen legen sich hin, der Platz bleibt.
	var yaw := angle_difference(home.basis.get_euler().y, shown.basis.get_euler().y)
	var soft := 1.0 - exp(-14.0 * delta)
	shown.basis = shown.basis.orthonormalized().slerp((Basis(Vector3.UP, yaw) * home.basis).orthonormalized(), soft)
	shown.origin.y = lerpf(shown.origin.y, home.origin.y, soft)
	if _steps[1 - i] >= 1.0 and (_flat(home.origin - shown.origin).length() > STEP_OFF or absf(yaw) > STEP_TURN):
		_lifts[i] = shown
		_steps[i] = 0.0
	return shown


## Reicht ein stehender Fuß nicht bis zum Boden, geht der Körper ein wenig tiefer, statt den Fuß zu heben.
func _sink(goals: Array[Transform3D], delta: float) -> Vector3:
	var needs := 0.0
	for i in 2:
		if not is_down(i) or not walks and _steps[i] < 1.0:
			continue
		var hip := _thigh[i].origin + carry
		var long := _long[i] - 0.008
		var flat := _flat(goals[i].origin - hip).length()
		var high := sqrt(maxf(long * long - flat * flat, 0.0))
		# Kurz vor dem Abstoßen hebt sich ohnehin die Ferse, dafür geht niemand in die Knie.
		needs = maxf(needs, (hip.y - goals[i].origin.y - high) * smoothstep(0.0, PUSH_OFF, _still_down(i)))
	_drop = lerpf(_drop, minf(needs, DROP_WALK if walks else DROP_STAND), 1.0 - exp(-16.0 * delta))
	# Der linke Fuß trägt in der ersten Hälfte des Doppelschritts, der rechte in der zweiten.
	_side = lerpf(_side, shift * sin(phase * TAU) if walks else 0.0, 1.0 - exp(-18.0 * delta))
	return carry + Vector3(_side * cos(_hips), -_drop, -_side * sin(_hips))


## Oberschenkel und Unterschenkel so, dass der Knöchel ans Ziel kommt; das Knie bleibt auf der Seite, auf der es war.
func _reach(skeleton: Skeleton3D, i: int, above: Quaternion, goal: Transform3D) -> void:
	var a := _thigh[i].origin
	var b := _calf[i].origin
	var c := _foot[i].origin
	var long := a.distance_to(b)
	var short := b.distance_to(c)
	var path := goal.origin - a
	var distance := clampf(path.length(), absf(long - short) + 0.02, long + short - 0.004)
	var forward := path.normalized()
	var bend := b - (a + c) * 0.5 + Vector3(0.012 if i == 0 else -0.012, 0.0, 0.1)
	var side := (bend - forward * bend.dot(forward)).normalized()
	var along := (long * long - short * short + distance * distance) / (2.0 * distance)
	var knee := a + forward * along + side * sqrt(maxf(long * long - along * along, 0.0))
	var end := a + forward * distance
	var swings := Quaternion((b - a).normalized(), (knee - a).normalized())
	var thigh := swings * _thigh[i].basis.get_rotation_quaternion()
	var calf := Quaternion((swings * (c - b)).normalized(), (end - knee).normalized()) * swings * _calf[i].basis.get_rotation_quaternion()
	var foot := goal.basis.get_rotation_quaternion()
	_last[i * 3] = above.inverse() * thigh
	_last[i * 3 + 1] = thigh.inverse() * calf
	_last[i * 3 + 2] = calf.inverse() * foot
	for part in 3:
		skeleton.set_bone_pose_rotation(_bones[i][part], _last[i * 3 + part])


## Drehung um die Hochachse von a nach b.
func _between(a: Basis, b: Basis) -> float:
	return Vector2(b.x.x, b.x.z).angle_to(Vector2(a.x.x, a.x.z))


func _flat(way_there: Vector3) -> Vector3:
	return Vector3(way_there.x, 0.0, way_there.z)
