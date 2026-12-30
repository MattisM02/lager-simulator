class_name Bared
extends Node3D
## Zum Essen kommen Helm und Handschuhe ab: Die äußere Hand nimmt den Helm und hängt ihn über die Ecke der Stuhllehne.
## Rückwärts abgespielt setzt sie ihn wieder auf. Mütze und Kappe bleiben auf dem Kopf.

const TIME := 1.6
## Anteile an TIME: Hand am Helm, Helm hängt. Danach geht die Hand zurück, und die Handschuhe sind aus.
const GRABS := 0.3
const HANGS := 0.82
## Mitte des Helms über der Ecke der Lehne, im Raum des Stuhls, und wie er dort kippt
const HOOK := Vector3(0.19, 0.87, 0.26)
const TILT := Vector3(-0.3, 0.0, 0.16)
## So weit schwingt der Helm unterwegs nach außen und oben.
const SWING := Vector3(0.3, 0.1, 0.0)
const GRIP := Vector3(0.12, -0.03, 0.0)

## Helmnetze ohne Knochen, eins je Form
static var _bare_meshes := {}

var _avatar: Avatar
var _tray: LunchTray
var _chair: Transform3D
## 1: Der Gang neben dem Stuhl liegt rechts von der Person.
var _outer := 1.0
var _shown: MeshInstance3D
var _head: BoneAttachment3D
var _bind := Transform3D.IDENTITY
var _middle := Vector3.ZERO
var _hung := Transform3D.IDENTITY


func _init(avatar: Avatar, tray: LunchTray, chair: Transform3D, outer: float) -> void:
	_avatar = avatar
	_tray = tray
	_chair = chair
	_outer = outer
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _ready() -> void:
	var worn := _avatar.helmet()
	if worn == null:
		return
	var skeleton: Skeleton3D = worn.get_parent()
	for i in worn.skin.get_bind_count():
		if worn.skin.get_bind_name(i) == WorkerRig.HEAD:
			_bind = worn.skin.get_bind_pose(i)
	_middle = worn.mesh.get_aabb().get_center()
	_head = BoneAttachment3D.new()
	_head.bone_name = WorkerRig.HEAD
	skeleton.add_child(_head)
	_shown = MeshInstance3D.new()
	_shown.mesh = _loose(worn.mesh)
	_shown.material_override = worn.material_override
	add_child(_shown)
	hide()
	_hung = skeleton.get_bone_global_rest(skeleton.find_bone(WorkerRig.HEAD)) * _bind


## Das Netz am Kopf hängt an Knochen und wird ohne Skelett im Spiel nicht gezeichnet, deshalb eine Kopie ohne sie.
static func _loose(worn: ArrayMesh) -> ArrayMesh:
	if not _bare_meshes.has(worn):
		var mesh := ArrayMesh.new()
		for i in worn.get_surface_count():
			var arrays := worn.surface_get_arrays(i)
			arrays[Mesh.ARRAY_BONES] = null
			arrays[Mesh.ARRAY_WEIGHTS] = null
			var custom := worn.surface_get_format(i) & (Mesh.ARRAY_FORMAT_CUSTOM_MASK << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, custom)
		_bare_meshes[worn] = mesh
	return _bare_meshes[worn]


func _exit_tree() -> void:
	_avatar.bare(false, false)
	if _head:
		_head.queue_free()


## part: 0 alles an, 1 alles ab. Nur im Sitzen aufrufen.
func step(part: float) -> void:
	_avatar.bare(_shown != null and part > GRABS, part > (HANGS if _shown else 0.5))
	for i in 2:
		_tray.hands[i].position = LunchTray.RESTS[i]
	if _shown == null:
		return
	visible = part > GRABS
	var side := Vector3(_outer, 1, 1)
	var on := _head.global_transform * _bind
	var up := (_head.get_parent() as Node3D).global_transform * _hung
	var way := smoothstep(GRABS, HANGS, part)
	var from := on * _middle
	var to := _chair * (HOOK * side)
	var middle := from.lerp(to, way) + _chair.basis * (SWING * side) * sin(way * PI)
	var lean := Basis(_chair.basis.x, TILT.x) * Basis(_chair.basis.z, TILT.z * _outer)
	var at := on.interpolate_with(Transform3D(lean * up.basis, up.origin), way)
	at.origin += middle - at * _middle
	global_transform = at
	var hand := _tray.hands[1 if _outer > 0.0 else 0]
	var busy := smoothstep(0.0, GRABS, part) * (1.0 - smoothstep(HANGS, 1.0, part))
	hand.global_position = hand.global_position.lerp(middle + _chair.basis * (GRIP * side), busy)
