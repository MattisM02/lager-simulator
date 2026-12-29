class_name LooseCrate
extends RigidBody3D
## Eine Kiste, die nicht auf einer Palette steht, sondern am Boden liegt. Sie fällt und kippt echt, lässt sich
## von Fahrzeugen zur Seite schieben und hält niemanden auf. Alles in der Gruppe „lying“ nimmt Reach auf;
## dafür braucht ein Ding nur `good`, grip_point(), frame() und take().

## Schneller fliegt sie nicht, auch nicht, wenn ein Fahrzeug sie trifft.
const FASTEST := 4.0
## Höher oder tiefer kommt keine Hand hin: Dann liegt sie wieder, wo man sie zuletzt greifen konnte.
const HIGHEST := 1.7
const LOWEST := -0.4
## Verliert sie auf einmal so viel Tempo (m/s), ist sie aufgeprallt. Regalware kann dabei zerbrechen, siehe Game.land.
const IMPACT := 1.0

var good := &""
var _safe := Vector3.INF
var _was := Vector3.ZERO


## Legt eine Kiste in die Welt: at ist ihr Fuß, push ihr Schwung.
static func drop(parent: Node, kind: StringName, at: Transform3D, push := Vector3.ZERO) -> LooseCrate:
	var crate := LooseCrate.new()
	crate.good = kind
	parent.add_child(crate)
	crate.global_transform = at.translated_local(Vector3.UP * Goods.CRATE_SIZE.y / 2)
	crate.linear_velocity = push
	crate.reset_physics_interpolation()
	crate._safe = Vector3(at.origin.x, Goods.CRATE_SIZE.y / 2, at.origin.z)
	return crate


func _init() -> void:
	add_to_group("lying")
	collision_layer = Layers.LOOSE
	collision_mask = Layers.SOLID | Layers.LOOSE
	mass = 12.0
	linear_damp = 0.4
	angular_damp = 1.5
	continuous_cd = true
	contact_monitor = false
	var stuff := PhysicsMaterial.new()
	stuff.friction = 0.9
	physics_material_override = stuff


func _ready() -> void:
	var look := MeshInstance3D.new()
	look.mesh = Goods.crate_mesh(good)
	look.layers = Layers.INDOOR
	look.position.y = -Goods.CRATE_SIZE.y / 2
	add_child(look)
	Geo.collider(self, Goods.CRATE_SIZE, Vector3.ZERO)


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	state.linear_velocity = state.linear_velocity.limit_length(FASTEST)
	if Goods.is_pack(good) and _was.length() - state.linear_velocity.length() > IMPACT:
		get_tree().call_group_flags(SceneTree.GROUP_CALL_DEFERRED, "game", "land", self, _was)
	_was = state.linear_velocity
	var at := state.transform.origin
	if at.y < LOWEST or at.y > HIGHEST and state.linear_velocity.length() < 0.05:
		state.transform = Transform3D(Basis.IDENTITY, _safe)
		state.linear_velocity = Vector3.ZERO
		state.angular_velocity = Vector3.ZERO
	elif at.y < 0.6 and state.linear_velocity.length() < 0.05:
		_safe = at


func grip_point() -> Vector3:
	return global_position


## Fuß der Kiste, für den Rahmen und den Flug in die Hände.
func frame() -> Transform3D:
	return global_transform.translated_local(Vector3.DOWN * Goods.CRATE_SIZE.y / 2)


func take() -> StringName:
	remove_from_group("lying")
	queue_free()
	return good
