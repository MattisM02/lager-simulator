class_name JamMark
extends Node3D
## „Weg versperrt“: Zeichen, zwei Worte und ein Ring am Boden, wo ein BT-Fahrer nicht durchkommt. Zu sehen beim Gehen und von oben,
## aber nur, solange genau das den Betrieb bremst (Flow.report).

const HIGH := Lettering.HALL
const WIDE := 3.6
## Bis zu dieser Entfernung (m) bleibt die Schrift, wie sie ist. Weiter weg wächst sie mit, damit man sie auch von oben liest.
const NEAR := 14.0
## So weit steht sie über dem Kopf und dem Namensschild des Fahrers.
const OVER := 3.0

var _game: Game
var _sign: Label3D
var _words := Node3D.new()
var _icon := GlyphSprite.new(HIGH)
var _ring := MeshInstance3D.new()
var _wait := 0.0


func _init(game: Game) -> void:
	_game = game
	visible = false
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_words)
	_sign = Geo.sign_text(_words, "Weg versperrt", Vector3.ZERO, HIGH, PlanMarks.URGENT)
	_sign.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	_sign.no_depth_test = true
	_sign.outline_size = 14
	_sign.outline_modulate = Color(0.01, 0.015, 0.02)
	_sign.render_priority = PlanMarks.ON_TOP + 2
	_sign.outline_render_priority = PlanMarks.ON_TOP + 1
	# Auch vom anderen Ende der Halle.
	_sign.visibility_range_end = 0.0
	_icon.id = &"versperrt"
	_icon.modulate = PlanMarks.URGENT
	_icon.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	_icon.no_depth_test = true
	_icon.render_priority = PlanMarks.ON_TOP + 2
	_icon.position = Vector3(0, HIGH * 1.25, 0)
	_words.add_child(_icon)
	var look := ShaderMaterial.new()
	look.shader = load("res://assets/shaders/beacon.gdshader")
	look.set_shader_parameter("tint", PlanMarks.URGENT)
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * WIDE
	_ring.mesh = plane
	_ring.material_override = look
	_ring.position.y = 0.05
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)


func _process(delta: float) -> void:
	if visible:
		_seat()
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.25
	refresh()


## Schrift und Zeichen stehen im Bild immer über der Stelle, auch wenn die Kamera von oben schaut.
func _seat() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var grown := maxf(camera.global_position.distance_to(global_position) / NEAR, 1.0)
	var facing := camera.global_basis.orthonormalized()
	_words.global_transform = Transform3D(facing.scaled(Vector3.ONE * grown), global_position + Vector3.UP * OVER + facing.y * (grown - 1.0) * 1.6)


func refresh() -> void:
	var report := _game.flow.report()
	visible = report.get("why", &"") == &"versperrt"
	if visible:
		position = report.at
