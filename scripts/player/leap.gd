class_name Leap
extends RefCounted
## Bewegung beim Springen und Fallen: in die Knie und abstoßen, Flug mit angezogenen Beinen, Landung mit Abfedern.
## Der Sprung selbst beginnt sofort; der Körper holt die Kniebeuge in den ersten Hundertsteln nach.
## Wer eine Figur bewegt, ruft update() je Bild mit einfachen Werten; WorkerRig ruft apply(). Werte: Balance.LEAP.

enum {GROUND, AIR, LANDING}

const Values := Balance.LEAP
var state := GROUND
## So tief sinkt das Becken gerade (m).
var sink := 0.0
## 1: Die Beine folgen dem Flug, 0: dem Schritt.
var weight := 0.0
## Füße gegen die Standhöhe (m) und Vorsprung des vorderen vor dem hinteren.
var feet := 0.0
var split := 0.0
## Schwung der Arme nach vorn (rad), abgespreizt (rad) und wie weit sie gegengleich laufen.
var swing := 0.0
var spread := 0.0
var contrary := 0.0
## Fußspitzen nach unten (rad)
var point := 0.0
var _time := 0.0
var _height := 0.0
var _jumped := false
## 0 aus dem Stand, 1 aus dem Sprint
var _run := 0.0
var _fall := 0.0
var _depth := 0.0
var _load := 0.0


## gap: Luft unter den Füßen (m), load: 0 leere Hände, 1 voll beladen.
func update(delta: float, grounded: bool, velocity: Vector3, gap := 0.0, load := 0.0) -> void:
	_load = load
	if not grounded:
		if state != AIR:
			state = AIR
			_time = 0.0
			_height = 0.0
			_jumped = velocity.y > 1.0
			_run = clampf(Vector2(velocity.x, velocity.z).length() / Values.sprint, 0.0, 1.0)
		_time += delta
		_height += velocity.y * delta
		_fall = maxf(-velocity.y, 0.0)
		_fly(delta, velocity.y, gap)
		return
	if state == AIR:
		_depth = clampf((_fall - Values.soft_from) * Values.depth, 0.0, Values.deepest) * lerpf(1.0, 0.7, _run) * lerpf(1.0, 0.7, load)
		state = LANDING if weight > 0.0 or _depth > 0.0 else GROUND
		_time = 0.0
	if state == LANDING:
		_time += delta
		_catch(delta)


func _fly(delta: float, up: float, gap: float) -> void:
	var soft := 1.0 - exp(-Values.follow * delta)
	var push := 1.0 - smoothstep(0.03, Values.push, _time) if _jumped else 0.0
	sink = lerpf(sink, (maxf(_height, 0.0) + Values.dip) * push * lerpf(1.0, 0.35, _load), 1.0 - exp(-60.0 * delta))
	# Eine Stufe hinunter ist noch kein Fall.
	weight = 1.0 if _jumped else smoothstep(0.1, 0.3, _time)
	# Kurz vor dem Boden strecken sich die Beine ihm entgegen.
	var left := (up + sqrt(maxf(up * up + 19.6 * gap, 0.0))) / 9.8
	var reach := 1.0 - smoothstep(0.06, Values.reach, left) if up < 0.0 else 0.0
	var tucked := lerpf(Values.tuck, Values.tuck_run, _run) * lerpf(1.0, 0.5, _load) * (1.0 if _jumped else 0.4)
	var flight := smoothstep(0.05, Values.push + 0.12, _time) * (1.0 - reach)
	# Beim Abstoßen bleiben die Füße am Boden, so weit die Beine reichen.
	feet = maxf(-_height, -0.13) * push if push > 0.0 else 0.0
	feet = lerpf(feet, tucked, flight)
	split = lerpf(split, Values.split * _run * (1.0 - 0.6 * reach) + 0.1, soft)
	point = lerpf(point, Values.toes * (1.0 - reach), soft)
	var arms: float = -Values.arms_back if push > 0.75 else lerpf(Values.arms_up, 0.5, smoothstep(0.15, 0.6, _time)) if _jumped else 0.5
	swing = lerpf(swing, arms * lerpf(1.0, 0.35, _run), soft)
	spread = lerpf(spread, lerpf(0.5, 0.28, _run) * (1.0 - push), soft)
	contrary = lerpf(contrary, 0.75 * _run, soft)


func _catch(delta: float) -> void:
	var down := smoothstep(0.0, Values.give, _time)
	var up := smoothstep(Values.give, Values.give + Values.rise + _depth, _time)
	sink = lerpf(sink, _depth * down * (1.0 - up), 1.0 - exp(-40.0 * delta))
	weight = move_toward(weight, 0.0, delta / lerpf(0.12, 0.2, _run))
	feet = 0.0
	split = lerpf(split, 0.1, 1.0 - exp(-6.0 * delta))
	point = 0.0
	var soft := 1.0 - exp(-Values.follow * 0.6 * delta)
	swing = lerpf(swing, 0.9 * sink / 0.3, soft)
	spread = lerpf(spread, sink, soft)
	contrary = lerpf(contrary, 0.0, soft)
	if up >= 1.0 and weight == 0.0:
		state = GROUND
		sink = 0.0
		swing = 0.0
		spread = 0.0


## held: wie fest die Hände schon etwas halten, [links, rechts]; low: wie tief man ohnehin hockt.
func apply(rig: WorkerRig, skeleton: Skeleton3D, held: Array[float], low: float) -> void:
	if state == GROUND:
		return
	var soles: Array[Transform3D] = []
	for name: String in ["L", "R"]:
		soles.append(skeleton.get_bone_global_pose(skeleton.find_bone("Bip01 %s Foot" % name)))
	var down := sink * (1.0 - low)
	var root := skeleton.get_bone_global_pose(0)
	root.origin += Vector3(0, -down, -0.35 * down)
	skeleton.set_bone_global_pose(0, root)
	# In der Ich-Ansicht bleibt der Rücken hinter den Augen.
	var over := (0.4 if rig.hide_head else 1.9) * down + (0.0 if rig.hide_head else 0.12 * weight)
	rig._turn(skeleton, "Bip01 Spine", Basis(Vector3.RIGHT, over * 0.6))
	rig._turn(skeleton, "Bip01 Spine1", Basis(Vector3.RIGHT, over * 0.4))
	rig._turn(skeleton, "Bip01 Neck", Basis(Vector3.RIGHT, -over * 0.7))
	for i in 2:
		var side := "L" if i == 0 else "R"
		var out := 1.0 if i == 0 else -1.0
		var foot := skeleton.find_bone("Bip01 %s Foot" % side)
		var ahead := split * (0.55 if i == 0 else -0.45)
		var height := 0.09 + feet + (0.12 * _run * weight * float(i) if feet > 0.0 else 0.0)
		var sole := soles[i]
		var target := Vector3(out * 0.1, height, root.origin.z + 0.02 + ahead - 0.25 * maxf(feet, 0.0))
		sole.origin = sole.origin.lerp(target, weight * (1.0 - low))
		rig._reach(skeleton, "Bip01 %s Thigh" % side, "Bip01 %s Calf" % side, foot, sole.origin, Vector3(out * (0.12 + down), 0.3, 1.0))
		sole.basis = Basis(Vector3.RIGHT, point * weight) * sole.basis
		skeleton.set_bone_global_pose(foot, Transform3D(sole.basis, skeleton.get_bone_global_pose(foot).origin))
		var free := 1.0 - held[i]
		# Beim Laufen schwingt der Arm mit, dem das andere Bein vorausgeht.
		var turn := (swing + contrary * -out) * free
		rig._turn(skeleton, "Bip01 %s UpperArm" % side, Basis(Vector3.BACK, out * spread * free) * Basis(Vector3.RIGHT, -turn))
		rig._turn(skeleton, "Bip01 %s Forearm" % side, Basis(Vector3.RIGHT, -0.45 * maxf(turn, 0.0)))
