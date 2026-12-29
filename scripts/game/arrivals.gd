class_name Arrivals
extends Node3D
## Zeigt am Boden, wohin bestellte Ware kommt und wie lange noch, in jeder Ansicht.

const SIZE := Vector2(1.1, 1.5)

var _game: Game
## Stellplatz -> {floor, look, label}
var _marks := {}


func _init(game: Game) -> void:
	_game = game
	name = "Arrivals"


func _process(_delta: float) -> void:
	for slot: int in _marks.keys():
		if not _game.is_reserved(slot):
			_marks[slot].floor.queue_free()
			_marks[slot].label.queue_free()
			_marks.erase(slot)
	var planning := _game.player.rig.is_plan()
	for slot: int in _game.reserved_slots():
		if not _marks.has(slot):
			_marks[slot] = _create(slot)
		var mark: Dictionary = _marks[slot]
		var left := _game.seconds_until(slot)
		mark.look.set_shader_parameter("progress", 1.0 - left / Game.DELIVERY_TIME)
		var label: Label3D = mark.label
		label.visible = left > 0.0
		label.text = "%d s" % ceili(left)
		label.scale = Vector3.ONE * (3.0 if planning else 1.0)
		label.position.y = 0.4 if planning else 0.9


func shown(slot: int) -> String:
	return _marks[slot].label.text if _marks.has(slot) else ""


func _create(slot: int) -> Dictionary:
	var color := Goods.mark(_game.reserved_good(slot))
	var look := ShaderMaterial.new()
	look.shader = load("res://assets/shaders/arrival.gdshader")
	look.set_shader_parameter("size", SIZE)
	look.set_shader_parameter("tint", color)
	var plane := PlaneMesh.new()
	plane.size = SIZE
	var on_floor := MeshInstance3D.new()
	on_floor.mesh = plane
	on_floor.material_override = look
	on_floor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	on_floor.position = Hall.inbound_slot(slot) + Vector3.UP * 0.03
	add_child(on_floor)
	var label := Geo.sign_text(self, "", Hall.inbound_slot(slot), Lettering.GATE, color.lerp(Color.WHITE, 0.55))
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.outline_size = 30
	label.outline_modulate = Color(0.04, 0.05, 0.08)
	label.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	return {"floor": on_floor, "look": look, "label": label}
