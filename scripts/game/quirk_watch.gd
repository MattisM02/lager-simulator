class_name QuirkWatch
extends Node
## Misst im Lager, was die Besonderheiten der Aufträge verlangen: wie ruhig gefahren wird und welche Frist läuft.

## Ein besonderer Auftrag ist von Hand verladen; met: welche Besonderheiten dabei gelangen.
signal settled(order: Order, pallet: Pallet, met: Array[StringName])

## So träge folgt die gemessene Kraft, in Sekunden: Ein kurzer Ruck zählt weniger als eine scharfe Kurve.
const SMOOTH := 0.25
## Darunter rollt das Fahrzeug nur aus oder rangiert.
const SLOW := 0.6

## Was gerade an der Ladung zerrt, in m/s².
var strain := 0.0

var _game: Game
var _vehicle: Vehicle
var _speed := 0.0
var _yaw := 0.0


func _init(game: Game) -> void:
	name = "QuirkWatch"
	_game = game


func _ready() -> void:
	# Nach den Fahrzeugen, damit deren Bewegung schon feststeht.
	process_physics_priority = 10


func _physics_process(delta: float) -> void:
	var vehicle := _game.player.vehicle
	if vehicle == null or vehicle != _vehicle:
		_vehicle = vehicle
		strain = 0.0
		if vehicle:
			_speed = vehicle.speed
			_yaw = vehicle.global_rotation.y
		return
	# Bremsen und Kurven drücken auf die Ladung. Anfahren zählt nicht: Dafür kann man mit der Taste nichts.
	var braking := maxf(absf(_speed) - absf(vehicle.speed), 0.0) / delta if absf(_speed) > SLOW else 0.0
	var turning := absf(vehicle.speed * angle_difference(_yaw, vehicle.global_rotation.y)) / delta
	_speed = vehicle.speed
	_yaw = vehicle.global_rotation.y
	strain = lerpf(strain, Vector2(braking, turning).length(), minf(delta / SMOOTH, 1.0))
	for pallet: Pallet in vehicle.loads():
		if not pallet.crates.is_empty():
			pallet.strain = maxf(pallet.strain, strain)


## Ruft Game nur, solange gearbeitet wird: Vor und nach der Schicht steht jede Frist still.
func run_clocks(delta: float) -> void:
	var staffed := _game.progress.count(&"personal") > 0
	for order in _game.orders:
		if order.quirks.is_empty():
			continue
		order.held += delta if staffed and order.gripped == 0 else 0.0
		for quirk: Quirk in order.quirks.duplicate():
			if quirk.wait > 0.0:
				quirk.wait = maxf(quirk.wait - delta, 0.0)
			elif quirk.left > 0.0:
				quirk.left = maxf(quirk.left - delta, 0.0)
				if quirk.left == 0.0:
					order.quirks.erase(quirk)
			elif quirk.id == &"paar" and not _game.orders.any(func(other: Order) -> bool: return other.number == quirk.twin):
				order.quirks.erase(quirk)
		# Hat das Personal nichts anderes zu tun, wartet der Auftrag nicht ewig auf den Chef.
		if order.held > Balance.QUIRK_HOLD:
			order.quirks.clear()
		if order.rare and not Rarities.is_whole(order):
			order.rare = &""


## Nach dem Verladen von Hand, bevor der Auftrag vergessen wird: zählt Erfülltes und startet die Frist der Doppelfuhre.
func settle(order: Order, pallet: Pallet) -> void:
	var met: Array[StringName] = []
	for quirk: Quirk in order.quirks:
		if quirk.is_met(order, pallet):
			met.append(quirk.id)
			_game.progress.variety.succeed(quirk.id, quirk.best(pallet))
		elif quirk.id == &"paar":
			for other in _game.orders:
				if other.number == quirk.twin and other.quirk(&"paar"):
					other.quirk(&"paar").left = quirk.step()
	if Rarities.is_met(order, pallet):
		_game.progress.variety.win_rare(order.rare, order.rare_tier)
	if order.quirks:
		settled.emit(order, pallet, met)


## Womit die erfüllten Besonderheiten den Lohn malnehmen.
static func factor(order: Order, pallet: Pallet) -> float:
	var result := 1.0
	for quirk: Quirk in order.quirks:
		if quirk.is_met(order, pallet):
			result *= quirk.pay(pallet)
	if Rarities.is_met(order, pallet):
		result *= Balance.RARE_PAY[order.rare_tier]
	return result


## Eine Zeile der Abrechnung je erfüllter Besonderheit.
static func lines(order: Order, pallet: Pallet) -> Array[String]:
	var result: Array[String] = []
	for quirk: Quirk in order.quirks:
		if pallet and quirk.is_met(order, pallet):
			result.append("%s  %s" % [Words.of(Variety.QUIRKS[quirk.id].name), Ui.times(quirk.pay(pallet))])
	if Rarities.is_met(order, pallet):
		result.append("%s  %s" % [Words.of(Rarities.name_of(order.rare)), Ui.times(Balance.RARE_PAY[order.rare_tier])])
	return result
