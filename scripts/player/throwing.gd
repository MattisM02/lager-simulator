class_name Throwing
extends Node
## Kisten werfen: kurz drücken legt sie vor die Füße, länger halten wirft weiter, bis zu einer Obergrenze. Wohin, sagt
## der Blick. Unten steht, was der Aufprall anrichtet. Alle Werte in Assist (Gefühl) und Balance (Folgen).

var _player: Player
var _held := -1.0


func _init(player: Player) -> void:
	_player = player


## Tempo (m/s) nach Schwung (0 bis 1) und Gewicht (kg).
static func speed(power: float, kilo: float) -> float:
	var weight := clampf(pow(Assist.THROW_KILO / kilo, Assist.THROW_HEAVY), Assist.THROW_LEAST, 1.0)
	return lerpf(Assist.THROW_SPEED.x, Assist.THROW_SPEED.y * weight, power)


func begin() -> void:
	if not _player.carried.is_empty() and not _player.vehicle:
		_held = 0.0


## So weit ist ausgeholt, 0 bis 1.
func power() -> float:
	return clampf(_held / Assist.THROW_HOLD, 0.0, 1.0)


func _physics_process(delta: float) -> void:
	if _held < 0.0:
		return
	if _player.vehicle or _player.carried.is_empty() or not _player.has_control():
		_held = -1.0
	elif Input.is_action_pressed("throw"):
		_held += delta
	else:
		var swing := power()
		_held = -1.0
		_player.throw_crate(swing)


## Poltern nach Tempo und Gewicht.
static func thud(game: Game, crate: LooseCrate, velocity: Vector3) -> void:
	if Goods.is_pack(crate.good):
		PackNoises.hit(game, crate.good, crate.global_position, velocity.length())
		return
	var loud := lerpf(-16.0, 0.0, clampf(velocity.length() / Assist.THROW_SPEED.y, 0.0, 1.0))
	Noises.play(game, &"crate", crate.global_position, loud, lerpf(1.15, 0.75, clampf(crate.mass / 20.0, 0.0, 1.0)))


## Eine Obstkiste prallt mit diesem Schwung auf: Hart geworfen geht sie kaputt. Regalware behandelt Game.land.
static func land(game: Game, crate: LooseCrate, velocity: Vector3) -> void:
	if not crate.broken and game.rng.randf() < chance(velocity.length()):
		crate.crush()
		_replace(game, crate)


## Wie wahrscheinlich geht eine Obstkiste bei diesem Aufprall (m/s) kaputt?
static func chance(hit: float) -> float:
	return clampf(inverse_lerp(Balance.CRATE_BREAK.x, Balance.CRATE_BREAK.y, hit), 0.0, 1.0)


## Geworfen und zur Ruhe gekommen: Steht sie aufrecht genau dort, wo die nächste Kiste hinkommt, ist sie gepackt.
static func settle(game: Game, crate: LooseCrate) -> void:
	if not is_instance_valid(crate) or crate.is_queued_for_deletion() or crate.broken or Goods.is_pack(crate.good):
		return
	var foot := crate.frame()
	if foot.basis.y.angle_to(Vector3.UP) > Balance.LAND_TILT:
		return
	for pallet in Pallet.near(game.get_tree(), foot.origin, 1.5):
		if pallet.rack or pallet.stack or pallet.is_full() or NetSession.is_enough(game, pallet, crate.good):
			continue
		var gap := pallet.next_place().origin - foot.origin
		if absf(gap.y) < 0.1 and Vector2(gap.x, gap.z).length() < Balance.LAND_SIDE:
			var good := crate.take()
			pallet.add_crates(good, 1)
			pallet.fly_in([foot] as Array[Transform3D])
			game.player.packed.emit(pallet)
			return


## Nie eine Sackgasse: Fehlt die Ware für die offenen Aufträge und das Geld für Nachschub, kommt eine Kiste auf Kulanz.
static func _replace(game: Game, crate: LooseCrate) -> void:
	var good := crate.good
	var there: int = game.stock().get(good, 0) + game.crates_coming(good) + Guide.in_hands(game, good)
	for thing: Node3D in game.get_tree().get_nodes_in_group("lying"):
		if thing.good == good and not Tidy.is_broken(thing):
			there += 1
	var wanted := 0
	for order: Order in game.orders:
		wanted += order.lines.get(good, 0)
	if there < wanted and game.money < game.delivery_price(good):
		LooseCrate.drop(game, good, Transform3D(Basis.IDENTITY, game.player.global_position + Vector3.UP * 0.1))
