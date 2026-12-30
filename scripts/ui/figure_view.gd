class_name FigureView
extends SubViewportContainer
## Die Spielfigur zum Ansehen in einem Fenster. Ziehen dreht sie, sonst steht sie so, dass man das gewählte Teil gut sieht.

## Platz am Körper -> [Höhe, Abstand, Drehung in Grad].
const VIEWS := {
	&"": [0.93, 3.1, 25.0],
	&"face": [1.62, 1.0, 24.0],
	&"body": [0.93, 3.1, 25.0],
	&"kopf": [1.62, 1.25, 28.0],
	&"gesicht": [1.62, 1.05, 18.0],
	&"ohr": [1.63, 0.75, -62.0],
	&"weste": [1.25, 1.9, 22.0],
	&"ruecken": [1.25, 2.1, 150.0],
	&"guertel": [1.0, 1.5, -40.0],
	&"haende": [0.9, 1.5, 40.0],
	&"schuhe": [0.2, 1.4, 45.0],
}

var avatar := Avatar.new()
var _studio := SubViewport.new()
var _camera := Camera3D.new()
var _now := Vector3(0.93, 3.1, 25.0)
var _goal := Vector3(0.93, 3.1, 25.0)


func _init(gear: Array, shown: Dictionary) -> void:
	stretch = true
	mouse_default_cursor_shape = CURSOR_DRAG
	_studio.own_world_3d = true
	_studio.transparent_bg = true
	_studio.msaa_3d = Viewport.MSAA_4X
	_studio.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_studio)
	var air := Environment.new()
	air.background_mode = Environment.BG_COLOR
	air.background_color = Color(0, 0, 0, 0)
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.ambient_light_color = Color(0.82, 0.88, 1.0)
	air.ambient_light_energy = 0.5
	air.tonemap_mode = Environment.TONE_MAPPER_AGX
	_camera.environment = air
	_camera.fov = 34.0
	_studio.add_child(_camera)
	for light: Array in [[Vector3(-38, 155, 0), 1.7, Color(1.0, 0.96, 0.9)], [Vector3(-20, -30, 0), 0.9, Color(0.75, 0.86, 1.0)]]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = light[0]
		sun.light_energy = light[1]
		sun.light_color = light[2]
		_studio.add_child(sun)
	avatar.hair_at_once = true
	_studio.add_child(avatar)
	avatar.ready.connect(func() -> void:
		avatar.equip.callv(gear)
		avatar.wear(shown)
		avatar.keeps_hair = Avatar.thrifty)


func look_at_slot(slot: StringName, at_once := false) -> void:
	var view: Array = VIEWS[slot]
	_goal = Vector3(view[0], view[1], view[2])
	_now.z = _goal.z + wrapf(_now.z - _goal.z, -180.0, 180.0)
	if at_once:
		_now = _goal


func _gui_input(event: InputEvent) -> void:
	var drag := event as InputEventMouseMotion
	if drag and drag.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_goal.z -= drag.relative.x * 0.6


func _process(delta: float) -> void:
	_now = _now.lerp(_goal, 1.0 - exp(-7.0 * delta))
	avatar.update(null, 0.0, false, 0.0, false)
	# Die Figur schaut nach -z.
	var way := Vector3(0, 0.06, -1).rotated(Vector3.UP, deg_to_rad(_now.z)) * _now.y
	_camera.position = Vector3(0, _now.x, 0) + way
	_camera.basis = Basis.looking_at(-way)
