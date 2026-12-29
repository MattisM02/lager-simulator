class_name LongJack
extends PalletJack
## BT: hoher Niederhubwagen mit Quersitz (Aussehen: BtModel). Drei Paletten liegen hintereinander auf der langen Gabel. Ein Hub nimmt
## alle, unter denen sie steckt. Ins Regal geht zuerst die äußerste.

const PLACES := BtModel.PLACES
const SPACING := BtModel.SPACING
## Von hier aus misst die Figur ihre Höhe: So weit liegt es unter der Hüfte.
const SEAT_FLOOR: float = BtModel.HIP.y - 0.57
## So weit ragt der Helm über die Augen, und so breit ist der Fahrer mit Lehne.
const HULL_TOP: float = maxf(BtModel.HOOD, BtModel.RIM)
const HELMET := 0.18
const BACKREST := 0.6

## Paletten hinter der äußersten, die innerste zuerst. Die äußerste ist load_pallet.
var _rest: Array[Pallet] = []
## Bewegliche Teile des Modells.
var _parts := {}
## Ein Tastendruck hebt nur einmal.
var _took := false
var _foot_light: OmniLight3D


func _build() -> void:
	title = "BT"
	key = "Großer BT"
	number = "85"
	_set_drive(Balance.LONG_JACK)
	reach = SPACING * (PLACES - 1)
	wheelbase = 2.5
	axle_z = 1.8
	hum_pitch = 0.95
	tracks = [Vector3(0, BtModel.DRIVE.z, 0.1)]
	shades = [Rect2(-0.72, -1.5, 1.44, 2.1), Rect2(-0.55, -1.25, 1.1, 1.5), Rect2(-0.4, 0.1, 0.34, 1.3 + reach), Rect2(0.06, 0.1, 0.34, 1.3 + reach)]
	seat = Vector3(BtModel.EYE.x, SEAT_FLOOR, BtModel.EYE.z)
	seat_turn = BtModel.SEAT_TURN
	eye_height = BtModel.EYE.y - SEAT_FLOOR
	hip = BtModel.HIP
	steps = BtModel.STEPS
	lean = 0.06
	has_fork = true
	fork_max = 0.2
	load_z = BtModel.LOADS[0]
	fork_tip = BtModel.FORK_TIP
	_add_beam(self, BtModel.BEAM, -5.0)
	_add_tail(BtModel.TAIL)

	_parts = BtModel.build(body, fork, number)
	_tail_look = _parts.tail_lens
	_display.free()
	_display = VehicleScreen.create(BtModel.SCREEN_SIZE)
	_list.transform = BtModel.BOARD.translated_local(Vector3(0, 0, 0.0015))
	_display.transform = BtModel.SCREEN.translated_local(Vector3(0, 0, 0.002))
	body.add_child(_list)
	body.add_child(_display)
	panels = {_list: PickList.PAPER, _display: _display.size}
	screen = _display
	board = _list
	# Der Fahrer schaut nach +X. Beide Hände liegen von oben auf ihrem Knauf.
	hands = [HandGrip.create(body, BtModel.HANDS[0], Vector3.BACK, Vector3(-0.25, 1, -0.3), 0.024),
			HandGrip.create(_parts.lever, BtModel.LEVER_BALL, Vector3.FORWARD, Vector3(-0.25, 1, 0.3), 0.023)]
	for pedal: Node3D in _parts.pedals:
		feet.append(_grip(pedal, Vector3(BtModel.PEDAL_BACK, 0.012, 0)))
		feet.back().rotation.y = seat_turn
		feet.back().set_meta(WorkerRig.TILTS, true)
	# Kleine Leuchte im Fußraum, an nur für den eigenen Blick aus der Kabine.
	_foot_light = OmniLight3D.new()
	_foot_light.position = Vector3(BtModel.FEET[0].x - 0.1, BtModel.FLOOR + 0.42, BtModel.SEAT.z)
	_foot_light.omni_range = 0.85
	_foot_light.light_energy = Balance.FOOT_LIGHT
	_foot_light.light_color = Color(1.0, 0.95, 0.86)
	_foot_light.visible = false
	body.add_child(_foot_light)
	# Rumpf, darüber Lehne und Fahrer: Zusammen sind sie gut 2,7 m hoch.
	const LOW := 0.06
	var top := BtModel.EYE.y + HELMET
	Geo.collider(self, Vector3(BtModel.HALF * 2.0, HULL_TOP - LOW, BtModel.BACK - BtModel.FRONT),
			Vector3(0, (HULL_TOP + LOW) / 2.0, (BtModel.BACK + BtModel.FRONT) / 2.0))
	Geo.collider(self, Vector3(BACKREST, top - HULL_TOP, BACKREST), Vector3(BtModel.EYE.x, (top + HULL_TOP) / 2.0, BtModel.EYE.z))


func _animate(delta: float) -> void:
	_foot_light.visible = driver != null and driver.rig.is_first_person()
	_parts.drive.rotation.y = steer
	_parts.knob.rotation.y = _crank()
	hands[0].position = _parts.knob.transform * BtModel.CRANK
	# Hebel zu sich heran hebt. Das linke Pedal fährt zur Stirnseite, das rechte zur Gabel.
	_parts.lever.rotation.z = lerpf(_parts.lever.rotation.z, lifting * Balance.LEVER_TILT, 1.0 - exp(-16.0 * delta))
	for i in 2:
		_parts.pedals[i].rotation.z = Balance.PEDAL_DOWN * (1.0 - maxf(wish * (1.0 if i == 0 else -1.0), 0.0))
	for roller: Node3D in _parts.rollers:
		roller.rotate_object_local(Vector3.RIGHT, -speed * delta / 0.1)


func loads() -> Array[Pallet]:
	var result := _rest.duplicate()
	if load_pallet:
		result.append(load_pallet)
	return result


func show_orders(orders: Array[Order], pay := Callable()) -> void:
	super.show_orders(orders, pay)
	var on := loads()
	var rows := on.map(func(pallet: Pallet) -> Array:
		var goods := pallet.contents()
		if goods.size() == 1:
			return ["%d× %s" % [goods.values()[0], Goods.title(goods.keys()[0])], goods.keys()[0]]
		return ["leer" if goods.is_empty() else "gemischt", &""])
	page = {"head": "LADUNG", "big": "%d/%d" % [on.size(), PLACES], "bar": float(on.size()) / PLACES, "parts": PLACES,
			"rows": rows}


## Mit Ware auf der Gabel geht es ums Einlagern: Was schon im Regal steht, bleibt dort.
func pallet_in_reach() -> Pallet:
	var pallet := super.pallet_in_reach()
	return null if load_pallet and pallet and pallet.rack else pallet


func _has_room() -> bool:
	return not _took and loads().size() < PLACES


func _move_fork(lift: float, delta: float) -> void:
	if lift <= 0.0:
		_took = false
	super._move_fork(lift, delta)


func grab(pallet: Pallet) -> void:
	# Was mit auf der Gabel steckt, kommt mit hoch, von innen nach außen.
	var all: Array[Pallet] = [pallet]
	if pallet.is_inside_tree() and holds_up(pallet.global_transform):
		for other in contact.inside:
			if other != pallet and other.collision_layer != 0 and holds_up(other.global_transform) and not (load_pallet and other.rack):
				all.append(other)
		all.sort_custom(func(a: Pallet, b: Pallet) -> bool: return to_local(a.global_position).z < to_local(b.global_position).z)
	_took = true
	for each in all.slice(0, PLACES - loads().size()):
		if load_pallet:
			_rest.append(load_pallet)
			load_pallet = null
		super.grab(each)


## Ins Regal geht die äußerste Palette, auf den Boden alle.
func _drop(at: Transform3D, slot: Dictionary) -> void:
	if slot.is_empty():
		while load_pallet:
			var spot := Vector3(load_pallet.global_position.x, 0, load_pallet.global_position.z)
			super._drop(Transform3D(Basis(Vector3.UP, load_pallet.global_rotation.y), spot), {})
			load_pallet = _rest.pop_back()
		return
	var pallet := load_pallet
	var start := pallet.global_position
	pallet.position = Vector3(0, 0, load_z + reach)
	super._drop(at, slot)
	var goal := pallet.global_position
	pallet.global_position = start
	pallet.reset_physics_interpolation()
	pallet.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS) \
			.tween_property(pallet, "global_position", goal, 0.3).set_trans(Tween.TRANS_SINE)
	load_pallet = _rest.pop_back()
	if load_pallet:
		_place_load_shape()
		_load_shape.disabled = false


## Eingelagert und angezeigt wird an der Gabelspitze.
func load_point() -> Vector3:
	return to_global(Vector3(0, fork_height, load_z + reach))


func _load_z(place := _rest.size()) -> float:
	return load_z + SPACING * place


func _place_load_shape() -> void:
	super._place_load_shape()
	var on := loads()
	var size := (_load_shape.shape as BoxShape3D).size
	for pallet in on:
		size.y = maxf(size.y, pallet.height() - 0.04)
	var inner: float = on[0].position.z if on else load_z
	var outer: float = on.back().position.z if on else load_z
	size.z = 1.1 + outer - inner
	(_load_shape.shape as BoxShape3D).size = size
	_load_shape.position = Vector3(0, fork_height + size.y / 2.0 + 0.04, (inner + outer) / 2.0)
