class_name LongJack
extends PalletJack
## Großer BT zum Nachstellen: Drei Paletten liegen hintereinander auf der langen Gabel. Aufgenommen
## und abgesetzt wird an der Spitze. Neue Paletten rutschen nach innen durch, die äußerste geht zuerst.

const PLACES := 3
const SPACING := 1.22

## Paletten hinter der äußersten, die innerste zuerst. Die äußerste ist load_pallet.
var _rest: Array[Pallet] = []
## Ein Tastendruck nimmt nur eine Palette.
var _took := false


func _build() -> void:
	reach = SPACING * (PLACES - 1)
	fork_color = Color(1.0, 0.64, 0.02)
	number = "85"
	super._build()
	title = "Großer BT"
	_set_drive(Balance.LONG_JACK)
	wheelbase = 2.5
	axle_z = 1.8
	hum_pitch = 1.05
	shades = [Rect2(-0.72, -1.5, 1.44, 2.1), Rect2(-0.55, -1.2, 1.1, 1.0), Rect2(-0.4, 0.1, 0.34, 1.3 + reach), Rect2(0.06, 0.1, 0.34, 1.3 + reach)]

	var salt := number.to_float()
	var yellow := Wear.lacquer(fork_color, 0.0, {"reach": HOOD_REACH, "salt": salt})
	var grey := Wear.lacquer(Color(0.36, 0.37, 0.39), 0.0, {"reach": 0.7, "tender": 1.25, "soil": 0.8, "rubber": 0.45, "bare": SCRAPED, "salt": salt})
	var dark := Wear.plastic(Color(0.13, 0.15, 0.18), 0.6, {"reach": 0.5, "salt": salt})
	var geo := Geo.new()
	# Rechts ist der Stand zu, links steigt man ein. Oben läuft die gelbe Haube bis zur Lehne durch.
	geo.box(grey, Vector3(0.05, 0.46, 0.56), Vector3(0.372, 0.3, -0.24), Vector3.ZERO, 0.02)
	geo.hull(yellow, [Vector2(-0.56, 0.5), Vector2(-0.56, 0.8), Vector2(-0.2, 0.86), Vector2(0.14, 0.98), Vector2(0.2, 0.96), Vector2(0.2, 0.5)],
			0.07, Vector3(0.375, 0, 0), 0.02, 0.02)
	geo.hull(yellow, [Vector2(0.02, 0.5), Vector2(0.06, 0.93), Vector2(0.14, 0.98), Vector2(0.2, 0.96), Vector2(0.2, 0.5)],
			0.07, Vector3(-0.375, 0, 0), 0.02, 0.02)
	geo.box(yellow, Vector3(0.74, 0.3, 0.03), Vector3(0, 0.76, 0.195), Vector3.ZERO, 0.012)
	# Griffmulde und Staufach in der Seitenwand
	geo.box(dark, Vector3(0.006, 0.2, 0.3), Vector3(0.398, 0.3, -0.2), Vector3.ZERO, 0.002)
	VehiclePrint.put(geo, "nordhub_dunkel", 0.085, Vector3(0.412, 0.7, -0.14), Vector3(0, 90, 0))
	geo.instance(body)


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


func release(pallet: Pallet) -> void:
	_rest.erase(pallet)
	if pallet == load_pallet:
		load_pallet = _rest.pop_back()
		pallet.reparent(get_parent())
		if load_pallet == null:
			_load_shape.set_deferred("disabled", true)
		return
	super(pallet)


## Für andere Fahrer zählt nur der Platz, nicht der Tastendruck.
func can_take_more() -> bool:
	return loads().size() < PLACES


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
