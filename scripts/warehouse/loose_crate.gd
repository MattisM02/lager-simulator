class_name LooseCrate
extends RigidBody3D
## Eine Kiste, die nicht auf einer Palette steht, sondern am Boden liegt. Sie fällt und kippt echt, lässt sich
## von Fahrzeugen zur Seite schieben und hält niemanden auf. Alles in der Gruppe „lying“ nimmt Reach auf;
## dafür braucht ein Ding nur `good`, grip_point(), frame() und take().

## Schneller fliegt sie nicht, auch nicht, wenn ein Fahrzeug sie trifft.
const FASTEST := 4.0
## Geworfen darf sie schneller sein.
const THROWN := 9.0
## So viele Takte liegt sie still, dann ist der Wurf vorbei.
const STILL := 8
## Höher oder tiefer kommt keine Hand hin: Dann liegt sie wieder, wo man sie zuletzt greifen konnte.
const HIGHEST := 1.7
const LOWEST := -0.4
## Verliert sie auf einmal so viel Tempo (m/s), ist sie aufgeprallt. Regalware kann dabei zerbrechen, siehe Game.land.
const IMPACT := 1.0

var good := &""
## Packungen darin; eine Obstkiste ist immer eine.
var count := 1
## Ihre Mitte im letzten Takt.
var _before := Vector3.INF
var size := Goods.CRATE_SIZE
## Kaputt geworfen: gehört in den Sack und dann in den Behälter.
var broken := false
## Beule oder Riss einer Packung (PackModels.Damage), nur zu sehen.
var damage := 0:
	set(value):
		damage = value
		if _look and Goods.is_pack(good):
			_look.mesh = Packs.case_damaged(good, count, damage as PackModels.Damage) if damage else Goods.unit_mesh(good, count)
## Fliegt oder rollt noch nach einem Wurf.
var flying := false
var _safe := Vector3.INF
var _was := Vector3.ZERO
var _still := 0
var _look: MeshInstance3D


## Legt eine Kiste in die Welt: at ist ihr Fuß, push ihr Schwung.
static func drop(parent: Node, kind: StringName, at: Transform3D, push := Vector3.ZERO, many := 1) -> LooseCrate:
	var crate := LooseCrate.new()
	crate.good = kind
	crate.count = many
	if Goods.is_pack(kind):
		crate.size = Goods.unit_size(kind, many)
		crate.mass = Goods.unit_kilo(kind, many)
	parent.add_child(crate)
	crate.global_transform = at.orthonormalized().translated_local(Vector3.UP * crate.size.y / 2)
	crate.linear_velocity = push
	crate.reset_physics_interpolation()
	crate._safe = Vector3(at.origin.x, crate.size.y / 2, at.origin.z)
	return crate


## Wirft sie mit diesem Tempo und Überschlag.
func launch(push: Vector3, spin: Vector3) -> void:
	flying = true
	linear_velocity += push
	angular_velocity = spin


## Geht kaputt: Obst kullert heraus.
func crush() -> void:
	broken = true
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(global_position)
	for i in 5:
		var fruit := MeshInstance3D.new()
		fruit.mesh = Goods.fruit_mesh(good)
		fruit.layers = Layers.INDOOR
		var out := Vector3(rng.randf_range(0.3, 0.55), 0, 0).rotated(Vector3.UP, rng.randf() * TAU)
		# Bleibt liegen, wo es hinfällt, auch wenn die Kiste weiterrollt.
		fruit.top_level = true
		add_child(fruit)
		var at := global_position + out
		var ray := PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 4.0, Layers.SOLID | Layers.SLOPE)
		var ground: Dictionary = get_world_3d().direct_space_state.intersect_ray(ray)
		at.y = ground.position.y if ground else 0.0
		fruit.global_transform = Transform3D(Basis(Vector3.UP, rng.randf() * TAU), at + Vector3.UP * (0.045 - Goods.FRUIT_HIGH))


func _init() -> void:
	add_to_group("lying")
	collision_layer = Layers.LOOSE
	collision_mask = Layers.SOLID | Layers.LOOSE | Layers.SLOPE
	mass = Balance.LOAD_CRATE
	linear_damp = 0.4
	angular_damp = 1.5
	continuous_cd = true
	contact_monitor = false
	var stuff := PhysicsMaterial.new()
	stuff.friction = 0.9
	physics_material_override = stuff


func _ready() -> void:
	_look = MeshInstance3D.new()
	_look.mesh = Goods.unit_mesh(good, count)
	_look.layers = Layers.INDOOR
	_look.position.y = -size.y / 2
	add_child(_look)
	Geo.collider(self, size, Vector3.ZERO)


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	state.linear_velocity = state.linear_velocity.limit_length(THROWN if flying else FASTEST)
	if _was.length() - state.linear_velocity.length() > IMPACT:
		get_tree().call_group_flags(SceneTree.GROUP_CALL_DEFERRED, "game", "land", self, _was)
	_was = state.linear_velocity
	if flying:
		_still = _still + 1 if _was.length() < 0.08 and state.angular_velocity.length() < 0.2 else 0
		if _still == STILL:
			flying = false
			_still = 0
			if _is_stuck(state):
				state.transform = Transform3D(Basis.IDENTITY, _safe)
			get_tree().call_group_flags(SceneTree.GROUP_CALL_DEFERRED, "game", "settle", self)
	var at := state.transform.origin
	if _passes_wall(state, at):
		# Zwischen anderen Kisten eingeklemmt drückt die Physik sie sonst selten einmal hindurch.
		at = _before
		state.transform.origin = at
		state.linear_velocity = Vector3.ZERO
	_before = at
	if at.y < LOWEST or at.y > HIGHEST and state.linear_velocity.length() < 0.05:
		state.transform = Transform3D(Basis.IDENTITY, _safe)
		state.linear_velocity = Vector3.ZERO
		state.angular_velocity = Vector3.ZERO
	elif at.y < 0.6 and state.linear_velocity.length() < 0.05:
		_safe = at


## Ist ihre Mitte seit dem letzten Takt in eine Wand geraten?
func _passes_wall(state: PhysicsDirectBodyState3D, at: Vector3) -> bool:
	if not _before.is_finite() or _before.distance_squared_to(at) < 0.000001 or _before.distance_to(at) > 1.0:
		return false
	var query := PhysicsRayQueryParameters3D.create(_before, at, Layers.WORLD, [get_rid()])
	return not state.get_space_state().intersect_ray(query).is_empty()


## Steckt sie in einer Wand oder im Boden?
func _is_stuck(state: PhysicsDirectBodyState3D) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = size * 0.7
	query.shape = box
	query.transform = state.transform
	query.collision_mask = Layers.WORLD
	return not state.get_space_state().intersect_shape(query, 1).is_empty()


func grip_point() -> Vector3:
	return global_position


## Fuß der Kiste, für den Rahmen und den Flug in die Hände.
func frame() -> Transform3D:
	return global_transform.translated_local(Vector3.DOWN * size.y / 2) * Transform3D(Basis.from_scale(size / Goods.CRATE_SIZE), Vector3.ZERO)


func take() -> StringName:
	remove_from_group("lying")
	queue_free()
	return good
