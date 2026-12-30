class_name Golden
extends RefCounted
## Goldener Auftrag: ungewöhnlich viele Paletten an einem Tor, nur für dich. Wer sie alle in guter Zeit hinstellt, bekommt eine
## Münze für den Automaten in der Kantine. Danach oder ohne sie ist es ein gewöhnlicher großer Auftrag.

signal came(job: Job)
## coins: 0, wenn die Zeit um ist.
signal ended(job: Job, coins: int)

## An diesem Tag kommt der nächste, 0 = sobald man genug Übung hat.
var next_day := 0

var _game: Game
var _pause := 0.0
## Ruht die Uhr über Nacht, siehe _rests, und der Tag beim letzten Blick (0 = noch keiner).
var _night := false
var _today := 0


func _init(game: Game) -> void:
	_game = game


## Der laufende goldene Auftrag oder null.
func job() -> Job:
	for each in _game.jobs.list:
		if each.golden:
			return each
	return null


static func size_at(level: int) -> int:
	return mini(int(Order.sizes_at(level).keys().max()) + Balance.GOLDEN_MORE, Balance.LANE_ROOM)


## Gute Zeit für so viele Paletten bei diesem gemerkten Tempo (Sekunden je Palette, 0 = noch keins), auf Viertelminuten gerundet.
static func goal_for(size: int, pallet_time: float) -> float:
	var pace := Balance.GOLDEN_PACE
	var each := clampf(pallet_time, pace.x, pace.y) if pallet_time > 0.0 else pace.z
	return ceilf(size * (each * Balance.GOLDEN_SPARE + Balance.GOLDEN_WAY) / 15.0) * 15.0


## So viel länger als eine gewohnte dauert eine Palette mit mehr Aufwand. Eine leichtere kürzt die Zeit nicht.
static func extra_for(effort: int, pallet_time: float, usual: float) -> float:
	if usual <= 0.0 or effort <= usual:
		return 0.0
	var pace := Balance.GOLDEN_PACE
	var each := clampf(pallet_time, pace.x, pace.y) * Balance.GOLDEN_SPARE
	return ceilf(each * ((effort + Progress.WAY_CRATES) / (usual + Progress.WAY_CRATES) - 1.0) / 5.0) * 5.0


## Was auf der Palette steht, weiß man erst, wenn sie ausgedacht ist: Eine schwere bringt ihre Zeit dann mit.
func allow_for(golden: Job, order: Order) -> void:
	var more := extra_for(order.effort(), _game.progress.pallet_time, _game.progress.pallet_effort)
	golden.goal += more
	golden.left += more


## So viele Paletten sind bei diesem Tempo zu schaffen, 0 = noch keiner. Ohne Personal, das den Rest macht, eine weniger.
static func size_for(level: int, pallet_time: float, helped: bool) -> int:
	if pallet_time > Balance.GOLDEN_PACE.y:
		return 0
	for size in range(size_at(level) - (0 if helped else 1), Balance.GOLDEN_LEAST - 1, -1):
		if goal_for(size, pallet_time) <= Balance.GOLDEN_LONGEST:
			return size
	return 0


## Lohn für den ganzen Auftrag: was dasteht und ausgedacht ist, der Rest nach dem Schnitt davon.
func pay_of(golden: Job) -> int:
	var known: Array[Order] = golden.ahead.duplicate()
	known.append_array(_game.orders.filter(func(order: Order) -> bool: return order.job == golden))
	var sum := golden.amount()
	for order in known:
		sum += _game.reward_for(order, true)
	return roundi(float(sum) * golden.size / maxi(known.size() + golden.staged.size(), 1))


## Nur während der Schicht: über Nacht steht die Uhr.
func tick(delta: float) -> void:
	var now := job()
	if now:
		_run(now, delta)
		return
	_pause -= delta
	if _pause > 0.0:
		return
	_pause = 1.0
	if is_due():
		call_in()


func is_due() -> bool:
	var day := _game.day
	return day.running and day.takes_orders() and not day.tour.is_on() and day.number >= next_day \
			and _game.progress.stat(&"own") >= Balance.GOLDEN_AFTER and day.part() >= _when(day.number)


## Jeden Tag zu einer anderen Zeit, beim Laden wieder zur selben.
func _when(number: int) -> float:
	return lerpf(Balance.GOLDEN_WHEN.x, Balance.GOLDEN_WHEN.y, (hash([number, &"golden"]) % 1000) / 1000.0)


## Bringt einen, wenn an einem Tor Platz ist und eine Mischung bereitliegt.
func call_in() -> Job:
	var size := size_for(_game.progress.level, _game.progress.pallet_time, _game.progress.count(&"personal") > 0)
	var only := _game.progress.variety.one_gate()
	var lanes: Array = range(_game.served_lanes()) if only < 0 else [only]
	lanes.sort_custom(func(one: int, other: int) -> bool: return _game.jobs.booked(one) < _game.jobs.booked(other))
	if size == 0 or _game.jobs.booked(lanes[0]) + size > Balance.LANE_ROOM or not _game._has_mix():
		return null
	var made := _game.jobs.open_golden(lanes[0], size)
	made.golden = true
	made.goal = goal_for(size, _game.progress.pallet_time)
	made.left = made.goal
	allow_for(made, _game.orders[0])
	came.emit(made)
	return made


## Die Uhr beginnt mit der ersten Kiste und hält an, sobald alles dasteht.
func _run(now: Job, delta: float) -> void:
	now.begun = now.begun or now.own or not now.staged.is_empty() \
			or _game.orders.any(func(order: Order) -> bool: return order.job == now and order.seconds >= 0.0)
	# Fehlt die Ware für die nächste Palette, kann man nichts dafür.
	var nothing := now.due and not _game.orders.any(func(order: Order) -> bool: return order.job == now)
	if not now.begun or now.is_whole() or nothing or _rests():
		return
	now.left = maxf(now.left - delta, 0.0)
	if now.left == 0.0:
		_end(now, 0)


## Er dauert länger als ein Arbeitstag. Von Feierabend bis zum ersten Handgriff am nächsten Morgen ruht die Uhr;
## wer Überstunden macht und weiterpackt, bei dem läuft sie weiter.
func _rests() -> bool:
	var player := _game.player
	if player.vehicle or not player.carried.is_empty():
		_night = false
	elif _game.day.is_over() or _today > 0 and _game.day.number != _today:
		_night = true
	_today = _game.day.number
	return _night


## Der Auftrag ist abgeschlossen: Zählt er?
func finish(done: Job, at: Vector3) -> void:
	if not done.golden:
		return
	var full := done.staged.all(func(order: Order) -> bool: return order.by_hand and not order.flaws.has("missing") and not order.flaws.has("wrong"))
	var coins := Balance.GOLDEN_COINS if full and done.left > 0.0 else 0
	if coins:
		_game.wardrobe.earn(coins)
		Confetti.rain(_game, at + Vector3.UP * 4.5, 6.0, 200)
	_end(done, coins)


func _end(done: Job, coins: int) -> void:
	done.golden = false
	next_day = _game.day.number + _game.rng.randi_range(Balance.GOLDEN_PAUSE.x, Balance.GOLDEN_PAUSE.y)
	ended.emit(done, coins)


func to_save() -> Dictionary:
	return {"next_day": next_day}


func from_save(data: Dictionary) -> void:
	_night = not data.is_empty()
	next_day = data.get("next_day", 0)
