class_name SkidMarks
extends MultiMeshInstance3D
## Reifenspuren aller Fahrzeuge und nasse Sohlen in einem Netz. Ist der Vorrat voll, weicht die älteste.

enum Kind { RUBBER, WATER, FOOT, WIPED }

const MOST := 900
const LIFE := 45.0
## Länge eines Stücks Spur; kürzer nur beim Anfahren einer neuen.
const STEP := 0.09

## Wie viele Stücke je gelegt wurden.
var laid := 0

var _now := 0.0
var _look := ShaderMaterial.new()


func _init() -> void:
	name = "SkidMarks"
	_look.shader = load("res://assets/shaders/skid.gdshader")
	_look.set_shader_parameter("life", LIFE)
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	plane.material = _look
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.use_colors = true
	multimesh.mesh = plane
	multimesh.instance_count = MOST
	multimesh.visible_instance_count = 0
	custom_aabb = AABB(Vector3(-200, -1, -200), Vector3(400, 2, 400))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_to_group("skid_marks")
	# Ein unsichtbares Stück: So ist der Shader übersetzt, bevor jemand bremst.
	lay(Vector3.ZERO, Vector3(0, 0, 0.1), 0.1, 0.0)


func _process(delta: float) -> void:
	_now += delta
	_look.set_shader_parameter("now", _now)


## Ein Stück Spur von einem Punkt zum nächsten; strength von 0 bis 1. tint: Farbe und Deckkraft der
## Flüssigkeit, die daran klebt.
func lay(from: Vector3, to: Vector3, width: float, strength: float, kind := Kind.RUBBER, tint := Color(0, 0, 0, 0)) -> void:
	var way := Vector3(to.x - from.x, 0, to.z - from.z)
	var length := way.length()
	if length < 0.001:
		return
	var along := way / length
	var basis := Basis(along.cross(Vector3.UP) * width, Vector3.UP, along * length)
	var index := laid % MOST
	multimesh.set_instance_transform(index, Transform3D(basis, Vector3((from.x + to.x) / 2, 0.018, (from.z + to.z) / 2)))
	multimesh.set_instance_custom_data(index, Color(_now, strength, kind, 0))
	multimesh.set_instance_color(index, tint)
	laid += 1
	multimesh.visible_instance_count = mini(laid, MOST)
