class_name GaitMix
extends RefCounted
## Mischt Gehen, Joggen und Sprint stufenlos nach Tempo. Der langsamere der beiden Gänge läuft im AnimationPlayer, der
## schnellere kommt im selben Augenblick des Schritts darüber (WorkerRig ruft apply()). Weil alle Aufnahmen mit dem linken
## Aufsetzen beginnen, passen die Schritte immer zusammen.

## Tempo (m/s), bei dem reines Gehen endet, reines Joggen und reiner Sprint anfangen.
const PURE := [2.0, 3.1, 5.8]
## So schnell (Stufen je Sekunde) wechselt der Gang höchstens, auch wenn das Tempo springt.
const SHIFTS := 5.5
const SETTLES := 0.25

## Im vollen Sprint: Armzug und Auf und Ab um so viel stärker als in der Aufnahme, und so viel höher (m) der Fuß im Schwung
const ARMS := 0.45
const BOUNCE := 0.35
const KNEES := 0.13

## Beide Gänge und wie viel vom schnelleren; leer: nur der langsamere.
var over: Animation = null
var share := 0.0
var phase := 0.0
## Doppelschritt bei diesem Mix: Länge (m), und wie viele es in der Aufnahme je Sekunde sind
var stride := 1.0
var beat := 1.0
## Dauer (s) der langsameren Aufnahme
var length := 1.0
var stands: Array = [Vector2(), Vector2()]
var shift := 0.0
## 0 Gehen, 1 Joggen, 2 Sprint
var gear := 0.0
## In der Ich-Sicht bleiben Arme und Hüfte so ruhig wie in der Aufnahme.
var own_eyes := false
var _fades := 0.0
## Je Aufnahme: Knochen und Spur, einmal für alle Figuren
static var _tracks := {}
static var _facts := {}
## Je Aufnahme: mittlere Haltung der Oberarme (Spur: Drehung) und mittlere Höhe der Hüfte
static var _means := {}


## Wählt zu diesem Tempo die Gänge aus und gibt den langsameren zurück. gaits: Gehen, Joggen, Sprint.
func choose(speed: float, gaits: Array[StringName], player: AnimationPlayer, delta: float, going: float) -> StringName:
	var goal := 0.0
	if speed > PURE[1]:
		goal = 1.0 + minf((speed - PURE[1]) / (PURE[2] - PURE[1]), 1.0)
	elif speed > PURE[0]:
		goal = (speed - PURE[0]) / (PURE[1] - PURE[0])
	var walked := gear < 1.0
	gear = move_toward(gear, goal, SHIFTS * delta)
	if going < SETTLES and walked:
		# Losgelaufen wird mit Gehschritten. Solange das Stehen noch ausklingt, bleibt der langsame Gang darunter.
		gear = minf(gear, 0.99)
	var low := mini(int(gear), 1)
	share = gear - low
	_fades = 1.0
	var base := _look_up(gaits[low], player)
	over = null
	stride = base[2]
	beat = base[3]
	stands = base[4]
	shift = base[5]
	length = base[6]
	if share > 0.001:
		var other := _look_up(gaits[low + 1], player)
		over = other[1]
		stride = lerpf(stride, other[2], share)
		beat = lerpf(beat, other[3], share)
		shift = lerpf(shift, other[5], share)
		stands = [(stands[0] as Vector2).lerp(other[4][0], share), (stands[1] as Vector2).lerp(other[4][1], share)]
	return base[0]


## Was über einen Gang bekannt ist, einmal nachgeschlagen: Name, Aufnahme, Schrittlänge, Schritte je Sekunde, Standzeiten,
## Hüftweg, Dauer.
static func _look_up(gait: StringName, player: AnimationPlayer) -> Array:
	if not _facts.has(gait):
		var clip := StringName("worker/" + gait)
		var from := player.get_animation(clip)
		_facts[gait] = [clip, from, float(from.get_meta("speed")) * from.length, 1.0 / from.length, from.get_meta("stands"), from.get_meta("shift"), from.length]
	return _facts[gait]


## Nur dieser eine Gang.
func single(gait: Animation) -> void:
	gear = 0.0
	over = null
	share = 0.0
	stride = float(gait.get_meta("speed")) * gait.length
	beat = 1.0 / gait.length
	length = gait.length
	stands = gait.get_meta("stands")
	shift = gait.get_meta("shift")


## Steht wieder: Der schnellere Gang klingt so aus, wie der langsamere ins Stehen übergeht.
func fade(delta: float, ease_out: float) -> void:
	if over == null:
		return
	_fades -= delta / ease_out
	phase = fposmod(phase + beat * delta, 1.0)
	if _fades <= 0.0:
		over = null
		gear = 0.0


## Wie weit im Sprint, 0 bis 1
func sprints() -> float:
	return clampf(gear - 1.0, 0.0, 1.0) * clampf(_fades, 0.0, 1.0)


func apply(skeleton: Skeleton3D) -> void:
	if over == null:
		return
	if not _tracks.has(over):
		var list := []
		for track in over.get_track_count():
			list.append(skeleton.find_bone(over.track_get_path(track).get_concatenated_subnames()))
		_tracks[over] = PackedInt32Array(list)
	var bones: PackedInt32Array = _tracks[over]
	var weight := share * clampf(_fades, 0.0, 1.0)
	var at := phase * over.length
	for track in bones.size():
		var bone := bones[track]
		if track == 0:
			skeleton.set_bone_pose_position(bone, skeleton.get_bone_pose_position(bone).lerp(over.position_track_interpolate(track, at), weight))
		else:
			skeleton.set_bone_pose_rotation(bone, skeleton.get_bone_pose_rotation(bone).slerp(over.rotation_track_interpolate(track, at), weight))
	var more := 0.0 if own_eyes else sprints()
	if more > 0.0:
		_drive(skeleton, bones, more)


## Holt im Sprint mit den Oberarmen weiter aus und federt höher.
func _drive(skeleton: Skeleton3D, bones: PackedInt32Array, more: float) -> void:
	if not _means.has(over):
		var arms := {}
		for track in bones.size():
			if skeleton.get_bone_name(bones[track]) not in ["Bip01 L UpperArm", "Bip01 R UpperArm"]:
				continue
			var mean := over.rotation_track_interpolate(track, 0.0)
			for i in range(1, 12):
				mean = mean.slerp(over.rotation_track_interpolate(track, over.length * i / 12.0), 1.0 / (i + 1))
			arms[bones[track]] = mean
		var high := 0.0
		for i in 12:
			high += over.position_track_interpolate(0, over.length * i / 12.0).y / 12.0
		_means[over] = [arms, high]
	var arms: Dictionary = _means[over][0]
	for bone: int in arms:
		var swing: Quaternion = (arms[bone] as Quaternion).inverse() * skeleton.get_bone_pose_rotation(bone)
		if swing.w < 0.0:
			swing = -swing
		if swing.get_angle() > 0.01:
			skeleton.set_bone_pose_rotation(bone, arms[bone] * Quaternion(swing.get_axis().normalized(), swing.get_angle() * (1.0 + ARMS * more)))
	var root := skeleton.get_bone_pose_position(bones[0])
	root.y += (root.y - float(_means[over][1])) * BOUNCE * more
	skeleton.set_bone_pose_position(bones[0], root)
