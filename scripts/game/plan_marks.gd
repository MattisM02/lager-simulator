class_name PlanMarks
extends Node3D
## Was die Planung im Lager selbst zeigt: über jedem Ausgang, was dort wartet oder verdient wird, und einen Ring dort, wo es klemmt.

const EARNED := Color(0.55, 1.0, 0.65)
const WAITING := Color(1.0, 0.8, 0.25)
const URGENT := Color(1.0, 0.42, 0.2)

var _game: Game
var _signs: Array[Label3D] = []
var _hall_sign: Label3D
## Prämien, die im Wareneingang noch auf dem Boden stehen.
var _bonus_sign: Label3D
var _ring := MeshInstance3D.new()
var _look := ShaderMaterial.new()
var _wait := 0.0
## Ob gerade eine Stelle gezeigt wird und wie stark der Ring schon zu sehen ist.
var _pointing := false
var _strength := 0.0


func _init(game: Game) -> void:
	_game = game
	for lane in Hall.OUTBOUND_GATES.size() + 1:
		var spot := Hall.outbound_lane(lane).get_center()
		_signs.append(_sign(Vector3(spot.x, 3.4, spot.y)))
	_hall_sign = _sign(Vector3(Wing.EAST - Wing.WIDTH / 2, Wing.HEIGHT + 2.0, Wing.SOUTH - 9.0))
	_bonus_sign = _sign((Hall.inbound_slot(0) + Hall.inbound_slot(Report.INBOUND_SLOTS - 1)) / 2.0 + Vector3.UP * 3.4)
	_bonus_sign.modulate = WAITING
	_look.shader = load("res://assets/shaders/beacon.gdshader")
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	_ring.mesh = plane
	_ring.material_override = _look
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_ring)


func _sign(at: Vector3) -> Label3D:
	var result := Geo.sign_text(self, "", at, 0.62, EARNED)
	result.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	result.no_depth_test = true
	result.outline_size = 30
	result.outline_modulate = Color(0.02, 0.1, 0.05)
	result.render_priority = 3
	result.outline_render_priority = 2
	result.visible = false
	return result


## Zeigt auf die Stelle aus Report.advice; ohne Ort verschwindet der Ring.
func point(advice: Dictionary) -> void:
	_pointing = advice.has("at")
	if not _pointing:
		return
	_ring.position = advice.at + Vector3(0, 0.05, 0)
	_ring.scale = Vector3(advice.wide, 1, advice.wide)
	_look.set_shader_parameter("tint", URGENT if advice.urgent else Ui.ACCENT)


## amount: wie weit die Planung eingeblendet ist, wie bei den Schildern der Regale.
func show_marks(amount: float, delta: float) -> void:
	visible = amount > 0.01
	if not visible:
		return
	_strength = move_toward(_strength, 1.0 if _pointing or _game.warm_up else 0.0, delta * 4.0)
	_ring.visible = _strength > 0.0
	_look.set_shader_parameter("strength", _strength * amount)
	for sign in _signs + [_hall_sign, _bonus_sign]:
		sign.transparency = 1.0 - amount
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.25
	for lane in _signs.size():
		_signs[lane].visible = lane < Hall.outbound_gates().size()
		var open := 0
		var worth := 0
		for order in _game.orders:
			if order.lane == lane and order.helper < 0:
				open += 1
				worth += _game.reward_for(order, true)
		_signs[lane].modulate = WAITING if open else EARNED
		_signs[lane].text = ("WA %d: %d offen\n+%s" % [lane + 1, open, Ui.euro(worth)] if open
				else "WA %d\n%s/min" % [lane + 1, Ui.euro(_game.report.per_minute(lane))])
	var waiting := get_tree().get_nodes_in_group("pallets").filter(func(pallet: Pallet) -> bool: return pallet.brings_bonus()).size()
	_bonus_sign.visible = waiting > 0
	_bonus_sign.text = "%d× einlagern\n+%s" % [waiting, Ui.euro(waiting * _game.storing_pay())]
	var wing := _game.progress.wing_income()
	_hall_sign.visible = wing > 0.0
	_hall_sign.text = "Halle 2\n%s/min" % Ui.euro(roundi(wing * 60.0))
