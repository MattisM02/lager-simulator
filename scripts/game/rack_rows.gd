class_name RackRows
extends Node3D
## Regale oder Bodenreihen, die Seite an Seite stehen, bilden eine Reihe. Je vier davon bringen mehr Erlös.
## In der Planung trägt jede volle Vierergruppe ein Schild am Boden.

const GROUP := Balance.ROW_GROUP
const BONUS := Balance.ROW_BONUS
## So genau müssen die Regale aneinander stehen.
const SLACK := 0.2
const GOLD := Color(1.0, 0.76, 0.3)

var _game: Game
var _state := []
var _counted := false
var _wait := 0.0


func _init(game: Game) -> void:
	name = "RackRows"
	_game = game


func _process(delta: float) -> void:
	visible = _game.player.rig.is_plan() and _game.player.rig.aerial() < 0.5
	_wait -= delta
	if _wait <= 0.0:
		_wait = 0.25
		count()


## Zählt neu, wenn sich an den Regalen etwas geändert hat.
func count() -> void:
	var places := _places()
	if _counted and places == _state:
		return
	_state = places
	var groups: Array[Array] = []
	for row in rows(places):
		for i in row.size() / GROUP:
			groups.append(row.slice(i * GROUP, (i + 1) * GROUP))
	var before := _game.progress.rows
	_game.progress.rows = groups.size()
	_draw(groups)
	if _counted and groups.size() != before:
		_game.progress.changed.emit()
		_game.row_done.emit(groups.size() > before)
		_game.message.emit((tr("Reihe voll: jetzt +%s Erlös durch volle Reihen.") if groups.size() > before
				else tr("Reihe unterbrochen: noch +%s Erlös durch volle Reihen.")) % percent(groups.size()))
	_counted = true


static func percent(groups: int) -> String:
	return Words.of("%d %%") % roundi(groups * BONUS * 100.0)


## Wie lang die Reihe mit einem Regal an dieser Stelle wäre. without zählt nicht mit.
func length_with(at: Vector3, yaw: float, without: Store = null) -> int:
	var spot := Transform3D(Basis(Vector3.UP, yaw), Vector3(at.x, 0, at.z))
	var places := _places(without)
	places.append(spot)
	for row in rows(places):
		if spot in row:
			return row.size()
	return 1


func _places(without: Store = null) -> Array[Transform3D]:
	var result: Array[Transform3D] = []
	for rack: Store in get_tree().get_nodes_in_group("stores"):
		if rack != without and not rack.is_queued_for_deletion() and _game.is_ancestor_of(rack):
			result.append(Transform3D(Basis(Vector3.UP, rack.rotation.y), Vector3(rack.position.x, 0, rack.position.z)))
	return result


## Teilt die Regale in Reihen auf, jede von einem Ende zum anderen sortiert.
static func rows(places: Array[Transform3D]) -> Array[Array]:
	var result: Array[Array] = []
	var left := places.duplicate()
	while not left.is_empty():
		var row: Array[Transform3D] = [left.pop_back()]
		for side: float in [-1.0, 1.0]:
			var next := _beside(row[0] if side < 0.0 else row[-1], side, left)
			while next >= 0:
				# Ein um 180 Grad gedrehter Nachbar zählt mit, die Richtung gibt das erste Regal vor.
				var found := Transform3D(row[0].basis, (left.pop_at(next) as Transform3D).origin)
				if side < 0.0:
					row.push_front(found)
				else:
					row.push_back(found)
				next = _beside(found, side, left)
		result.append(row)
	return result


static func _beside(from: Transform3D, side: float, others: Array[Transform3D]) -> int:
	var spot := from * Vector3(side * Planner.ROW_STEP, 0, 0)
	# In den Gängen läuft die Reihe über den Mittelweg weiter.
	var across := from * Vector3(side * Areas.ACROSS, 0, 0)
	if absf((from.origin.x + across.x) / 2 - Areas.AISLE_WAY) > SLACK or from.origin.z > Areas.AISLE_1.end.y:
		across = spot
	for i in others.size():
		if minf(others[i].origin.distance_to(spot), others[i].origin.distance_to(across)) < SLACK and absf(others[i].basis.x.dot(from.basis.x)) > 0.99:
			return i
	return -1


func _draw(groups: Array[Array]) -> void:
	for old in get_children():
		old.queue_free()
	if groups.is_empty():
		return
	var gold := Geo.material(GOLD, 0.6, 0.0, 0.7)
	var geo := Geo.new()
	for group: Array in groups:
		var first: Transform3D = group[0]
		var turn := first.basis.get_euler().y
		# Das Schild liegt immer auf der Seite, von der die Planung schaut.
		if first.basis.z.z < -0.1 or (absf(first.basis.z.z) <= 0.1 and first.basis.z.x < 0.0):
			turn += PI
		var middle: Vector3 = (first.origin + (group[-1] as Transform3D).origin) / 2
		var out := Vector3(0, 0, Rack.DEPTH / 2 + 0.8).rotated(Vector3.UP, turn)
		var length := first.origin.distance_to((group[-1] as Transform3D).origin) + Store.LENGTH - 0.2
		var along := Vector3(length / 2 + 1.6, 0, 0).rotated(Vector3.UP, turn)
		for side: float in [-1.0, 1.0]:
			geo.box(gold, Vector3(length / 2 - 1.6, 0.012, 0.14), middle + out + side * along / 2 + Vector3.UP * 0.02, Vector3(0, rad_to_deg(turn), 0))
		var label := Geo.sign_text(self, "+%s" % percent(1), middle + out + Vector3.UP * 0.03, Lettering.GROUND, GOLD)
		label.name = "RowBonus"
		label.rotation = Vector3(-PI / 2, turn, 0)
		label.outline_size = 22
		# Regalnummern liegen davor
		label.render_priority = -1
		label.outline_render_priority = -2
		label.outline_modulate = Color(0.04, 0.05, 0.08)
	var strips := geo.instance(self, "Strips")
	strips.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
