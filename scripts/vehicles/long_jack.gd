class_name LongJack
extends PalletJack
## BT: hoher Niederhubwagen mit Quersitz (Aussehen: BtModel). Drei Paletten liegen hintereinander auf der langen Gabel. Aufgenommen
## und abgesetzt wird an der Spitze. Neue Paletten rutschen nach innen durch, die äußerste geht zuerst.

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
## Ein Tastendruck nimmt nur eine Palette.
var _took := false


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
	for at in BtModel.HANDS:
		hands.append(_grip(body, at))
		hands.back().rotation.y = seat_turn
	for at in BtModel.FEET:
		feet.append(_grip(body, at))
		feet.back().rotation.y = seat_turn
	# Rumpf, darüber Lehne und Fahrer: Zusammen sind sie gut 2,7 m hoch.
	const LOW := 0.06
	var top := BtModel.EYE.y + HELMET
	Geo.collider(self, Vector3(BtModel.HALF * 2.0, HULL_TOP - LOW, BtModel.BACK - BtModel.FRONT),
			Vector3(0, (HULL_TOP + LOW) / 2.0, (BtModel.BACK + BtModel.FRONT) / 2.0))
	Geo.collider(self, Vector3(BACKREST, top - HULL_TOP, BACKREST), Vector3(BtModel.EYE.x, (top + HULL_TOP) / 2.0, BtModel.EYE.z))


func _animate(delta: float) -> void:
	_parts.drive.rotation.y = steer
	_parts.knob.rotation.y = steer * 2.0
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


## Unter der freien Gabel darf die Palette irgendwo liegen: Sie rutscht an ihren Platz.
func _reaches(at: Vector3, yaw: float) -> bool:
	var offset := to_local(at)
	return absf(offset.x) < PICK_SIDE and offset.z > _load_z(loads().size()) - PICK_ALONG and offset.z < load_z + reach + PICK_ALONG \
			and absf(offset.y - fork_height) < 0.3 and _aligned(yaw)


func grab(pallet: Pallet) -> void:
	if load_pallet:
		_rest.append(load_pallet)
	_took = true
	super.grab(pallet)


## Ins Regal geht die äußerste Palette, auf den Boden alle.
func _drop(at: Transform3D, slot: Dictionary) -> void:
	if slot.is_empty():
		while load_pallet:
			var spot := to_global(Vector3(0, 0, _load_z(_rest.size())))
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


## Abgesetzt wird an der Gabelspitze.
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
	size.z = 1.1 + SPACING * maxi(on.size() - 1, 0)
	(_load_shape.shape as BoxShape3D).size = size
	_load_shape.position = Vector3(0, fork_height + size.y / 2.0 + 0.04, load_z + (size.z - 1.1) / 2.0)
