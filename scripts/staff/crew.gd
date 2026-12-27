class_name Crew
extends Node3D
## Das Personal: teilt Aufträge zu und zeigt jede Arbeitskraft bei ihrer Arbeit.

const NAMES: Array[String] = ["Ayla", "Jonas", "Mira", "Emre", "Lotte", "Piotr", "Nele", "Sami"]
## [Weste, Stoff, Helm, Haut, Haar, Größe]
const LOOKS := [
	[Color(0.72, 0.95, 0.08), Color(0.09, 0.11, 0.17), Color(0.95, 0.95, 0.92), Color(0.62, 0.47, 0.4), Color(0.4, 0.35, 0.35), 0.96],
	[Color(1.0, 0.33, 0.05), Color(0.2, 0.21, 0.23), Color(0.98, 0.75, 0.05), Color(1.0, 1.0, 1.0), Color(1.9, 1.5, 1.0), 1.03],
	[Color(0.72, 0.95, 0.08), Color(0.05, 0.2, 0.5), Color(0.1, 0.3, 0.75), Color(0.36, 0.25, 0.2), Color(0.25, 0.25, 0.25), 0.98],
	[Color(1.0, 0.33, 0.05), Color(0.16, 0.26, 0.13), Color(0.95, 0.95, 0.92), Color(0.85, 0.7, 0.6), Color(0.45, 0.4, 0.4), 1.0],
	[Color(0.72, 0.95, 0.08), Color(0.3, 0.06, 0.07), Color(0.98, 0.75, 0.05), Color(1.05, 1.0, 0.98), Color(1.6, 0.85, 0.5), 0.97],
	[Color(1.0, 0.33, 0.05), Color(0.09, 0.11, 0.17), Color(0.75, 0.06, 0.05), Color(0.5, 0.36, 0.3), Color(0.3, 0.3, 0.3), 1.04],
	[Color(0.72, 0.95, 0.08), Color(0.25, 0.2, 0.13), Color(0.1, 0.5, 0.2), Color(1.0, 0.95, 0.9), Color(0.9, 0.8, 0.7), 0.95],
	[Color(1.0, 0.33, 0.05), Color(0.05, 0.2, 0.5), Color(0.1, 0.3, 0.75), Color(0.72, 0.55, 0.46), Color(0.35, 0.33, 0.33), 1.01],
]
## Pausenplatz an der Westwand neben der Ladestation.
const BREAK := Vector3(-21.5, 0, -6.5)

var _members: Array[CrewMember] = []
var _grid := WalkGrid.new()
var _layout := []

@onready var _game: Game = get_parent()


func _ready() -> void:
	add_child(_grid)


func members() -> Array[CrewMember]:
	return _members


func _process(delta: float) -> void:
	var wanted := _game.progress.count(&"personal")
	if wanted == 0:
		return
	_watch_layout()
	while _members.size() < wanted:
		var fresh := CrewMember.new()
		fresh.nickname = NAMES[_members.size() % NAMES.size()]
		var look: Array = LOOKS[_members.size() % LOOKS.size()]
		fresh.outfit = {"vest": look[0], "cloth": look[1], "helmet": look[2],
			"skin": Vector3(look[3].r, look[3].g, look[3].b), "hair": Vector3(look[4].r, look[4].g, look[4].b)}
		fresh.scale = Vector3.ONE * look[5]
		fresh.position = _break_spot(_members.size())
		add_child(fresh)
		_members.append(fresh)
	var seconds := _game.progress.work_time()
	var height := smoothstep(Hall.HEIGHT - 1.6, Hall.HEIGHT + 2.5, _game.player.rig.global_position.y)
	for i in _members.size():
		var member := _members[i]
		var order := _order_of(i)
		if order != member.order and _grid.is_usable():
			_close(member)
			if order:
				_open(member, order, i)
				member.start(order, _stops(order, i), _grid, seconds)
			else:
				member.rest(_grid.path(member.position, _break_spot(i)))
		member.work(delta, seconds)
		member.show_tag(height)


## Stellt die leere Palette für einen Auftrag an die Rampe.
func _open(member: CrewMember, order: Order, index: int) -> void:
	member.goods.clear()
	for good: StringName in order.lines:
		for i in order.lines[good]:
			member.goods.append(good)
	member.pallet = Pallet.create()
	member.pallet.position = bay(order.lane, index)
	add_child(member.pallet)
	# Sie gehört dem Personal: nicht greifbar, nicht im Bestand.
	member.pallet.remove_from_group("pallets")
	member.pallet.set_carried(true)


## Fertig gepackt rollt sie in den Lkw. Hat sich der Auftrag erledigt, verschwindet sie.
func _close(member: CrewMember) -> void:
	var pallet := member.pallet
	member.pallet = null
	if pallet == null:
		return
	if member.order.work < 1.0:
		pallet.queue_free()
		return
	while pallet.crates.size() < member.goods.size():
		pallet.add_crate(member.goods[pallet.crates.size()])
	var middle := Hall.outbound_lane(member.order.lane).get_center().x
	var tween := pallet.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_property(pallet, "position:x", middle, 0.6).set_trans(Tween.TRANS_SINE)
	tween.tween_property(pallet, "position:z", Hall.NORTH - 6.0, 3.4).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(pallet.queue_free)


## Packplatz an der Rampe, hinten am Tor beginnend. Vorn bleibt Platz für eigene Paletten.
static func bay(lane: int, index: int) -> Vector3:
	var area := Hall.outbound_lane(lane)
	return Vector3(area.get_center().x + (index % 3 - 1) * 0.95, 0, area.position.y + 0.75 + index / 3 * 1.8)


## Neue Wege, sobald sich Halle oder Regale ändern.
func _watch_layout() -> void:
	var now := [_game.hall.south, get_tree().get_node_count_in_group("racks")]
	if now != _layout and not _game.hall.is_building:
		_layout = now
		_grid.scan(_game.hall.floor_rect())


func _order_of(index: int) -> Order:
	for order in _game.orders:
		if order.helper == index:
			return order
	return null


## Immer zwei Kisten auf einmal zur Laderampe. Bei großen Aufträgen sieht man nur einen Teil der
## Wege, sonst müssten alle rennen.
func _stops(order: Order, index: int) -> Array:
	const TRIPS := 3
	var goods := _members[index].goods
	var place := bay(order.lane, index)
	# Nebeneinander statt ineinander, wenn mehrere dasselbe Ziel haben.
	var aside := Vector3((index % 4 - 1.5) * 0.6, 0, 0)
	var ramp := place + Vector3(0, 0, 1.0)
	var result := []
	var trips := mini(ceili(goods.size() / 2.0), TRIPS)
	for trip in trips:
		var good := goods[trip * 2]
		var sources := _game.sources_of(good)
		if sources.is_empty():
			continue
		var pallet := sources[0].global_position
		pallet.y = 0.0
		result.append([_beside(sources[0], aside), pallet, mini(goods.size() - trip * 2, 2), good, trip * 2])
		result.append([ramp, place, 0, &"", goods.size() if trip == trips - 1 else trip * 2 + 2])
	if result.is_empty():
		result.append([ramp, place, 0, &"", goods.size()])
	return result


## Freier Platz vor einer Palette.
func _beside(pallet: Pallet, aside: Vector3) -> Vector3:
	var turn := pallet.global_rotation.y
	for spot: Vector3 in [Vector3(0, 0, 1.2) + aside * 0.7, Vector3(0, 0, -1.2) + aside * 0.7, Vector3(1.0, 0, 0), Vector3(-1.0, 0, 0)]:
		var at := pallet.global_position + spot.rotated(Vector3.UP, turn)
		if _grid.is_free(at):
			return Vector3(at.x, 0, at.z)
	return Vector3(pallet.global_position.x, 0, pallet.global_position.z)


func _break_spot(index: int) -> Vector3:
	return BREAK + Vector3(index / 4 * 1.1, 0, index % 4 * 1.1)
