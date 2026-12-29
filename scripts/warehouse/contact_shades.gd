class_name ContactShades
extends MultiMeshInstance3D
## Kontaktschatten unter allen Paletten, die am Boden stehen, in einem einzigen Zeichenaufruf.
## Liest nur, wo Paletten stehen; an den Paletten selbst ändert sich nichts.

## So oft pro Sekunde wird nachgesehen, ob sich eine Palette bewegt hat.
const CHECKS := 12.0
const HALF_SIZE := Vector2(0.4, 0.6)
const REACH := 0.4
## Über dem Boden, damit nichts flimmert.
const LIFT := 0.013

var _rest := 0.0
var _spots: Array[Transform3D] = []


func _init() -> void:
	name = "ContactShades"
	var look := ShaderMaterial.new()
	look.shader = load("res://assets/shaders/contact_shade.gdshader")
	look.set_shader_parameter("half_size", HALF_SIZE)
	look.set_shader_parameter("reach", REACH)
	look.render_priority = 1
	var plane := PlaneMesh.new()
	plane.size = (HALF_SIZE + Vector2.ONE * REACH) * 2.0
	plane.material = look
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = plane
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _process(delta: float) -> void:
	_rest -= delta
	if _rest > 0.0:
		return
	_rest = 1.0 / CHECKS
	var spots: Array[Transform3D] = []
	for pallet: Pallet in get_tree().get_nodes_in_group("pallets"):
		if stands_on_floor(pallet):
			spots.append(Transform3D(pallet.global_basis.orthonormalized(), pallet.global_position + Vector3(0, LIFT, 0)))
	if spots == _spots:
		return
	_spots = spots
	if multimesh.instance_count < spots.size():
		multimesh.instance_count = spots.size() + 16
	multimesh.visible_instance_count = spots.size()
	for i in spots.size():
		multimesh.set_instance_transform(i, spots[i])


func count() -> int:
	return _spots.size()


## Auf der Gabel, im Regal und im Lkw gibt es keinen Boden, auf den der Schatten fällt.
static func stands_on_floor(pallet: Pallet) -> bool:
	return pallet.rack == null and pallet.global_position.y < 0.02 and pallet.global_position.y > -0.1 \
			and not pallet.get_parent() is Truck and pallet.collision_layer != 0
