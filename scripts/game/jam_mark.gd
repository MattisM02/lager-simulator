class_name JamMark
extends Node3D
## „Weg versperrt“: Zeichen, zwei Worte und ein Ring am Boden, wo ein BT-Fahrer nicht durchkommt. Zu sehen beim Gehen und von oben,
## aber nur, solange genau das den Betrieb bremst (Flow.report).

const HIGH := 0.62
const WIDE := 3.6

var _game: Game
var _sign: Label3D
var _icon := GlyphSprite.new(HIGH)
var _ring := MeshInstance3D.new()
var _wait := 0.0


func _init(game: Game) -> void:
	_game = game
	visible = false
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_sign = Geo.sign_text(self, "Weg versperrt", Vector3(0, 3.0, 0), HIGH, PlanMarks.URGENT)
	_sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sign.no_depth_test = true
	_sign.outline_size = 14
	_sign.outline_modulate = Color(0.01, 0.015, 0.02)
	_sign.render_priority = PlanMarks.ON_TOP + 2
	_sign.outline_render_priority = PlanMarks.ON_TOP + 1
	# Auch vom anderen Ende der Halle.
	_sign.visibility_range_end = 0.0
	_icon.id = &"versperrt"
	_icon.modulate = PlanMarks.URGENT
	_icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_icon.no_depth_test = true
	_icon.render_priority = PlanMarks.ON_TOP + 2
	_icon.position = Vector3(0, 3.0 + HIGH * 1.25, 0)
	add_child(_icon)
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
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.25
	refresh()


func refresh() -> void:
	var report := _game.flow.report()
	visible = report.get("why", &"") == &"versperrt"
	if visible:
		position = report.at
