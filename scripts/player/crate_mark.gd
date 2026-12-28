class_name CrateMark
extends MeshInstance3D
## Leuchtender Rahmen um die Kiste, die man als Nächstes greift, oder um den Platz, auf den sie kommt.
## Grün: Der Auftrag braucht sie. Rot: Sie gehört nicht dazu.

const COLORS := {1: Color(0.35, 1.0, 0.5), 0: Color(1.0, 0.8, 0.3), -1: Color(1.0, 0.32, 0.22)}
const BAR := 0.012

var _look := StandardMaterial3D.new()
var _strength := 0.0
var _wanted := false
var _time := 0.0
var _goal := Transform3D.IDENTITY


func _init() -> void:
	name = "CrateMark"
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layers = Layers.FLOATING
	_look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var size := Goods.CRATE_SIZE + Vector3.ONE * 0.02
	var geo := Geo.new()
	for a: float in [-0.5, 0.5]:
		for b: float in [-0.5, 0.5]:
			geo.box(_look, Vector3(size.x + BAR, BAR, BAR), Vector3(0, a * size.y, b * size.z))
			geo.box(_look, Vector3(BAR, size.y + BAR, BAR), Vector3(a * size.x, 0, b * size.z))
			geo.box(_look, Vector3(BAR, BAR, size.z + BAR), Vector3(a * size.x, b * size.y, 0))
	var frame := geo.instance(self, "Frame")
	mesh = frame.mesh
	frame.free()
	visible = false


## at: Fuß der Kiste in der Welt. tone: 1 gebraucht, 0 egal, -1 falsch.
func show_at(at: Transform3D, tone: int) -> void:
	_goal = at.translated_local(Vector3.UP * Goods.CRATE_SIZE.y / 2)
	if _strength <= 0.0:
		global_transform = _goal
	_strength = maxf(_strength, 0.01)
	_look.albedo_color = Color(COLORS[tone], _look.albedo_color.a)
	visible = true
	_wanted = true


func fade() -> void:
	_wanted = false


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	_strength = move_toward(_strength, 1.0 if _wanted else 0.0, delta * 7.0)
	# Der Rahmen gleitet von Kiste zu Kiste, statt zu springen.
	global_transform = global_transform.interpolate_with(_goal, 1.0 - exp(-22.0 * delta))
	_look.albedo_color.a = _strength * (0.8 + 0.2 * sin(_time * 5.0))
	visible = _strength > 0.0
