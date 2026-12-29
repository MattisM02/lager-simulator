class_name GateBoards
extends Node3D
## Tafel über jedem Ausgangstor: was der Lkw bringt, wenn er voll ist, und ob gerade einer da ist.

const SIZE := Vector2(5.4, 0.8)
const HEIGHT := 4.42
const FULL := Color(0.3, 1.0, 0.5)
const OPEN := Color(1.0, 0.78, 0.25)
const AWAY := Color(0.62, 0.68, 0.76)

var _game: Game
var _boards: Array[Node3D] = []
var _labels: Array[Label3D] = []
var _wait := 0.0


func _init(game: Game) -> void:
	_game = game
	name = "GateBoards"


func _process(delta: float) -> void:
	# Sie hängen an der Wand und blenden mit ihr aus.
	visible = _game.hall.openness() < 0.5
	_wait -= delta
	if not visible or _wait > 0.0:
		return
	_wait = 0.2
	while _boards.size() < _game.served_lanes():
		_create(_boards.size())
	for lane in _boards.size():
		var now := describe(lane)
		var label := _labels[lane]
		if label.text == now[0]:
			continue
		# Wächst die Prämie, springt die Zahl kurz an.
		var grew: bool = label.text != "" and now[1] != AWAY
		label.text = now[0]
		label.modulate = now[1]
		if grew:
			label.scale = Vector3.ONE * 1.12
			label.create_tween().tween_property(label, "scale", Vector3.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## [Text, Farbe]
func describe(lane: int) -> Array:
	var truck := _game.truck_at(lane)
	if not truck.is_docked():
		return ["Lkw kommt" if truck.state != Truck.State.LEAVING else "Lkw unterwegs", AWAY]
	if truck.loads >= Truck.CAPACITY:
		return ["Lkw ist voll", FULL]
	var bonus := _game.full_truck_bonus(lane)
	if bonus <= 0:
		return ["Lkw füllen: Prämie", OPEN]
	return [tr("noch %d bis +%s") % [Truck.CAPACITY - truck.loads, Ui.euro(bonus)], OPEN]


func _create(lane: int) -> void:
	var board := Node3D.new()
	board.position = Vector3(Hall.outbound_gates()[lane], HEIGHT, Hall.NORTH + 0.06)
	add_child(board)
	var geo := Geo.new()
	geo.box(Geo.material(Color(0.16, 0.17, 0.19), 0.5, 0.4), Vector3(SIZE.x, SIZE.y, 0.08), Vector3.ZERO, Vector3.ZERO, 0.015)
	geo.box(Geo.material(Color(0.012, 0.014, 0.02), 0.25), Vector3(SIZE.x - 0.1, SIZE.y - 0.1, 0.02), Vector3(0, 0, 0.04), Vector3.ZERO, 0.005)
	geo.instance(board, "Panel").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var label := Geo.sign_text(board, "", Vector3(0, 0, 0.06), Lettering.HALL, OPEN)
	label.uppercase = true
	_boards.append(board)
	_labels.append(label)
