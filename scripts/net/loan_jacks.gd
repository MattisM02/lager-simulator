class_name LoanJacks
extends Node
## Zusammen braucht jeder einen eigenen BT, sonst sehen alle bis auf einen nur zu. Fehlen welche, stellt der Host
## Leih-BT hin. Sie kosten Balance.HANDS_JACK_RENT, stehen nie im Spielstand und verschwinden, sobald sie leer und überzählig sind.

const LOOK := 1.0

var _game: Game
var _wait := 0.0
var rent := Balance.HANDS_JACK_RENT


func _init(game: Game) -> void:
	_game = game


func _ready() -> void:
	_game.day.began.connect(_charge)


## Reicht das Geld nicht, bleibt er trotzdem: Ohne BT könnte niemand welches verdienen.
func _charge(_number: int) -> void:
	for jack: Vehicle in get_tree().get_nodes_in_group("vehicles"):
		if jack.loan and rent > 0:
			_game.pay(mini(rent, _game.money))


## Bleibt nach der Runde in der Halle, bis der letzte Leih-BT weg ist.
func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = LOOK
	var jacks := get_tree().get_nodes_in_group("vehicles").filter(func(vehicle: Vehicle) -> bool: return vehicle is PalletJack)
	var wanted := NetSession.hands() if Balance.HANDS_JACKS else 1
	if jacks.size() < wanted:
		_bring()
	elif jacks.size() > wanted:
		for jack: PalletJack in jacks:
			if jack.loan and jack.driver == null and jack.pilot == null and jack.loads().is_empty() and _is_alone(jack):
				jack.remove_from_group("vehicles")
				jack.queue_free()
				return


## Neben den ersten BT. Ist dort alles voll, versucht es der nächste Blick wieder.
func _bring() -> void:
	var planner: Planner = _game.get_node("Planner")
	for row in 3:
		for column: int in [1, -1, 2, -2, 3, -3]:
			var at := Game.JACK_SPOT + Vector3(column * 1.6, 0, row * 3.2)
			if planner.problem(&"bt", at, 0.0) == "":
				var jack := PalletJack.new()
				jack.loan = true
				_game.add_vehicle(jack, at, 0.0)
				if rent > 0:
					_game.pay(mini(rent, _game.money))
				return


## Niemand greift gerade danach.
func _is_alone(jack: PalletJack) -> bool:
	return get_tree().get_nodes_in_group("player").all(func(person: Player) -> bool:
		return person.global_position.distance_to(jack.global_position) > 3.0)
