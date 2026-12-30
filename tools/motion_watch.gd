class_name MotionWatch
extends RefCounted
## Misst eine Figur am fertigen Skelett, Bild für Bild: rutschende Füße, springende Gelenke, Schwung von Becken und Armen.
## Benutzt von tools/motion_show.gd und tests/motion_test.gd.

## So nah über der Ruhehöhe kann ein Fuß tragen: Beim Abstoßen steht man auf den Zehenspitzen, der Ballen ist dann oben.
const TOUCHES := 0.08
const FEET := ["Bip01 L Foot", "Bip01 R Foot", "Bip01 L Toe0", "Bip01 R Toe0"]
const UPPER := ["Bip01 Spine", "Bip01 Spine1", "Bip01 Head", "Bip01 L UpperArm", "Bip01 R UpperArm", "Bip01 L Forearm", "Bip01 R Forearm"]
const LEGS := ["Bip01 L Thigh", "Bip01 R Thigh", "Bip01 L Calf", "Bip01 R Calf", "Bip01 L Foot", "Bip01 R Foot"]

## Tempo des ruhigsten Punkts am Boden (Ferse oder Ballen eines Fußes), je Bild, in cm/s
var slips: Array[float] = []
## Größte Drehung in einem Bild, in Grad, und welcher Knochen
var jerk := {"upper": 0.0, "legs": 0.0}
var jerk_at := {"upper": "", "legs": ""}
## [kleinster, größter] Wert: Becken gegen Schultern (Grad), linker Oberarm vor und zurück (Grad), Hüfte (cm)
var ranges := {}
## Freiwillig: die Füße der Figur, siehe measure().
var legs: Legs
var _skeleton: Skeleton3D
var _last := {}


func _init(skeleton: Skeleton3D) -> void:
	_skeleton = skeleton


## Vergisst alles bis auf die letzte Haltung, etwa nach dem Einschwingen.
func clear() -> void:
	slips.clear()
	jerk = {"upper": 0.0, "legs": 0.0}
	ranges.clear()


## Anteil 0.5: die Mitte, 0.95: fast das Schlimmste.
func slip(share: float) -> float:
	var sorted := slips.duplicate()
	sorted.sort()
	return sorted[int(sorted.size() * share)] if sorted else 0.0


func width(what: String) -> float:
	return ranges[what][1] - ranges[what][0]


## Im Signal skeleton_updated aufrufen, dort steht die fertige Haltung.
func measure(delta: float) -> void:
	# So wird die Figur gezeichnet, und danach setzen die Beine ihre Füße. Die Lage im Rechentakt eilt voraus.
	var world := _skeleton.get_global_transform_interpolated()
	var calmest := INF
	for i in FEET.size():
		var bone: String = FEET[i]
		var index := _skeleton.find_bone(bone)
		var at := world * _skeleton.get_bone_global_pose(index).origin
		# Weiß man, welcher Fuß tragen soll, zählt der. Sonst jeder, der nah genug am Boden ist.
		var carries := legs.is_down(i % 2) if legs else at.y - world.origin.y < _skeleton.get_bone_global_rest(index).origin.y + TOUCHES
		if _last.has(bone) and carries:
			calmest = minf(calmest, Vector2(at.x - _last[bone].x, at.z - _last[bone].z).length() / delta)
		_last[bone] = at
	if calmest < INF:
		slips.append(calmest * 100.0)
	_turns("upper", UPPER)
	_turns("legs", LEGS)
	var hips := _between("Bip01 L Thigh", "Bip01 R Thigh")
	var shoulders := _between("Bip01 L UpperArm", "Bip01 R UpperArm")
	_widen("against", rad_to_deg(Vector2(hips.x, hips.z).angle_to(Vector2(shoulders.x, shoulders.z))))
	var arm := _between("Bip01 L Forearm", "Bip01 L UpperArm")
	_widen("arm", rad_to_deg(atan2(arm.z, -arm.y)))
	var hip := _skeleton.get_bone_global_pose(0).origin
	_widen("up", hip.y * 100.0)
	_widen("side", hip.x * 100.0)


func _turns(group: String, bones: Array) -> void:
	for bone: String in bones:
		var pose := _skeleton.get_bone_global_pose(_skeleton.find_bone(bone)).basis.get_rotation_quaternion()
		var key := "turn " + bone
		if _last.has(key):
			var turned := rad_to_deg(pose.angle_to(_last[key]))
			if turned > jerk[group]:
				jerk[group] = turned
				jerk_at[group] = bone.trim_prefix("Bip01 ")
		_last[key] = pose


func _between(to: String, from: String) -> Vector3:
	return _skeleton.get_bone_global_pose(_skeleton.find_bone(to)).origin - _skeleton.get_bone_global_pose(_skeleton.find_bone(from)).origin


func _widen(what: String, value: float) -> void:
	var before: Array = ranges.get(what, [INF, -INF])
	ranges[what] = [minf(before[0], value), maxf(before[1], value)]
