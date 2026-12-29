class_name CrateMark
extends MeshInstance3D
## Leuchtender Rahmen um die Kisten, die man als Nächstes greift, oder um den Platz, auf den sie kommen.
## Grün: Der Auftrag braucht sie. Rot: Sie gehört nicht dazu.

const COLORS := {1: Color(0.35, 1.0, 0.5), 0: Color(1.0, 0.8, 0.3), -1: Color(1.0, 0.32, 0.22), BROKEN: Color(0.95, 0.62, 0.48)}
const BAR := 0.009
## Kaputtes am Boden: derselbe Rahmen, nur leiser.
const BROKEN := -2

## Der Rahmen wird auf die Größe des Griffs gestreckt, die Leisten bleiben dabei gleich dünn.
const THIN := """
shader_type spatial;
render_mode unshaded, blend_mix, shadows_disabled;
uniform vec4 tint : source_color;
uniform vec3 size;
void vertex() {
	vec3 corner = sign(VERTEX) * size * 0.5;
	vec3 grown = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	VERTEX = corner + (VERTEX - corner) / max(grown, vec3(0.001));
}
void fragment() {
	ALBEDO = tint.rgb;
	ALPHA = tint.a;
}
"""

var _look := ShaderMaterial.new()
var _tint := Color.WHITE
var _most := 1.0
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
	_look.shader = Shader.new()
	_look.shader.code = THIN
	var size := Goods.CRATE_SIZE + Vector3.ONE * 0.02
	_look.set_shader_parameter("size", size)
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


## at: Mitte der Kisten in der Welt, gestreckt auf so viele, wie der Griff umfasst. tone: 1 gebraucht, 0 egal, -1 falsch, BROKEN kaputt.
func show_at(at: Transform3D, tone: int) -> void:
	_goal = at
	if _strength <= 0.0:
		global_transform = _goal
	_strength = maxf(_strength, 0.01)
	_tint = COLORS[tone]
	_most = 0.6 if tone == BROKEN else 1.0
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
	_look.set_shader_parameter("tint", Color(_tint, _most * _strength * (0.8 + 0.2 * sin(_time * 5.0))))
	visible = _strength > 0.0
