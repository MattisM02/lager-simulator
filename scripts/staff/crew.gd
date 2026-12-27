class_name Crew
extends Node3D
## Das Personal: teilt Aufträge zu und zeigt jede Arbeitskraft bei ihrer Arbeit.

const NAMES: Array[String] = ["Ayla", "Jonas", "Mira", "Emre", "Lotte", "Piotr", "Nele", "Sami"]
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
		fresh.position = _break_spot(_members.size())
		add_child(fresh)
		_members.append(fresh)
	var seconds := _game.progress.work_time()
	var height := smoothstep(Hall.HEIGHT - 1.6, Hall.HEIGHT + 2.5, _game.player.rig.global_position.y)
	for i in _members.size():
		var member := _members[i]
		var order := _order_of(i)
		if order != member.order and _grid.is_usable():
			if order:
				member.start(order, _stops(order, i), _grid, seconds)
			else:
				member.rest(_grid.path(member.position, _break_spot(i)))
		member.work(delta, seconds)
		member.show_tag(height)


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
	var goods: Array[StringName] = []
	for good: StringName in order.lines:
		for i in order.lines[good]:
			goods.append(good)
	var lane := Hall.outbound_lane(order.lane).get_center()
	# Nebeneinander statt ineinander, wenn mehrere dasselbe Ziel haben.
	var aside := Vector3((index % 4 - 1.5) * 0.6, 0, 0)
	var ramp := Vector3(lane.x, 0, lane.y + 2.0 + index / 4 * 0.8) + aside
	var result := []
	for trip in mini(ceili(goods.size() / 2.0), TRIPS):
		var good := goods[trip * 2]
		var sources := _game.sources_of(good)
		if sources.is_empty():
			continue
		var pallet := sources[0].global_position
		pallet.y = 0.0
		result.append([_beside(sources[0], aside), pallet, mini(goods.size() - trip * 2, 2), good])
		result.append([ramp, ramp + Vector3.FORWARD, 0, &""])
	if result.is_empty():
		result.append([ramp, ramp + Vector3.FORWARD, 0, &""])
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
