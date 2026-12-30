class_name Jobs
extends RefCounted
## Führt die Aufträge über mehrere Paletten: gibt die nächste Palette aus, merkt sich, was bereitsteht, lässt
## Zurückgeholtes wieder offen und schließt ab, wenn alles da ist.

## So oft wird nachgesehen, ob eine bereitgestellte Palette noch unverändert dasteht.
const LOOK := 0.2

## So viele packen von Hand mit: So viele Paletten eines Auftrags liegen zugleich offen aus.
var packers := 1
var list: Array[Job] = []

var _game: Game
var _pause := 0.0


func _init(game: Game) -> void:
	_game = game


## Was noch nicht abgeschlossen ist: Aufträge über eine Palette und solche über mehrere, jeder einmal.
func count_open() -> int:
	return _game.orders.filter(func(order: Order) -> bool: return order.job == null).size() + _begun(-1).size()


## So viele Paletten sind an diesem Tor noch zu erwarten oder stehen schon da.
func booked(lane: int) -> int:
	var single := _game.orders.filter(func(order: Order) -> bool: return order.lane == lane and order.job == null).size()
	return _begun(lane).reduce(func(sum: int, job: Job) -> int: return sum + job.size, single)


## Aufträge, von denen etwas ausliegt oder bereitsteht. lane: nur an diesem Tor, −1 = überall.
func _begun(lane: int) -> Array[Job]:
	var result: Array[Job] = []
	for order in _game.orders:
		if order.job and order.job not in result and (lane < 0 or order.job.lane == lane):
			result.append(order.job)
	for job in list:
		if (job.staged or job.due) and job not in result and (lane < 0 or job.lane == lane):
			result.append(job)
	return result


## Wie viele Paletten der nächste Auftrag haben soll. Einen kleineren gibt es immer zur Auswahl.
func next_size() -> int:
	if _game.progress.stat(&"shipped") == 0 and _game.orders.is_empty():
		return 1
	var smallest := Order.smallest_job(_game.progress.level)
	var has_small := _game.orders.any(func(order: Order) -> bool: return order.job == null or order.job.size < smallest)
	return Order.job_size(_game.progress.level, _game.rng) if has_small else Order.small_job(_game.progress.level, _game.progress.pallet_time)


## Macht aus einer Palette den Anfang eines größeren Auftrags. Passt er an kein Tor mehr, wird er kleiner.
func begin(order: Order, size: int) -> void:
	if size > 1 and booked(order.lane) - 1 + size > Balance.LANE_ROOM and order.quirks.is_empty() and _game.progress.variety.one_gate() < 0:
		var lanes := range(Hall.outbound_gates().size())
		lanes.sort_custom(func(one: int, other: int) -> bool: return booked(one) < booked(other))
		order.move_to(lanes[0])
	size = mini(size, Balance.LANE_ROOM - booked(order.lane) + 1)
	if size > 1:
		_open(order, size)


func _open(order: Order, size: int) -> void:
	var job := Job.new()
	job.number = order.number
	job.size = size
	job.lane = order.lane
	job.drawn = 1
	order.job = job
	list.append(job)


## Gibt die nächste Palette aus, wenn keine mehr offen ausliegt.
func refill(job: Job) -> void:
	while true:
		var open := _game.orders.filter(func(order: Order) -> bool: return order.job == job and order.helper < 0).size()
		job.due = open < packers and (job.drawn < job.size or not job.ahead.is_empty())
		if not job.due or job.ahead.is_empty() and not think_ahead(job):
			return
		_game.lay_out(job.ahead.pop_front())


## Denkt sich eine weitere Palette aus, wenn eine fehlt und eine Mischung bereitliegt.
func think_ahead(job: Job) -> bool:
	if job.drawn >= job.size or not _game._has_mix():
		return false
	job.drawn += 1
	job.ahead.append(_game.draw_part(job))
	return true


## Eine Palette steht in der Bahn. Ein Auftrag über eine einzige, einwandfreie geht sofort weg.
## quiet: ohne Meldung, etwa wenn nur neu gezählt wird, was schon dastand.
func stage(order: Order, pallet: Pallet, quiet := false) -> void:
	_game.appraise(order, pallet)
	if order.flaws.is_empty() and (order.job == null or order.job.size == 1):
		list.erase(order.job)
		order.job = null
		_game._ship(order, pallet)
		return
	if order.job == null:
		_open(order, 1)
	order.place = pallet
	order.contents = pallet.contents().duplicate()
	order.helper = -1
	order.by_hand = true
	order.job.own = true
	pallet.staged = order
	pallet.slipped = null
	_game.count_by_hand(order, pallet)
	order.earned = _game.reward_for(order, true)
	_add(order)
	pallet.show_waiting()
	# Sie bleibt stehen, bis die übrigen da sind: Das soll man wissen, statt auf ihr Verschwinden zu warten.
	var job := order.job
	if not quiet and job.size > 1 and not job.is_whole():
		_game.message.emit(tr("Palette %d von %d steht bereit") % [job.staged.size(), job.size])


## Das Personal ist mit einer Palette fertig. Sie rollt gleich in den Lkw, bezahlt wird sie mit den anderen.
## by_hand: für Bots, die packen, ohne dass eine Palette dasteht.
func stage_by_staff(order: Order, by_hand := false) -> void:
	order.earned = _game.reward_for(order, by_hand)
	order.by_hand = by_hand
	order.job.own = order.job.own or by_hand
	_add(order)


func _add(order: Order) -> void:
	var job := order.job
	_game.orders.erase(order)
	job.staged.append(order)
	refill(job)
	_game.staged.emit(order)
	if not job.is_whole():
		return
	if job.is_clean():
		_close(job)
	else:
		job.closing = Balance.JOB_GRACE


## Die Palette wurde zurückgeholt: Ihr Auftrag liegt wieder offen aus, ganz oben.
func unstage(order: Order) -> void:
	order.job.staged.erase(order)
	order.job.closing = 0.0
	if is_instance_valid(order.place):
		order.place.staged = null
	order.place = null
	order.by_hand = false
	order.earned = 0
	order.share = 1.0
	order.flaws = {}
	_game.orders.push_front(order)
	_game.unstaged.emit(order)


func watch(delta: float) -> void:
	_pause -= delta
	var look := _pause <= 0.0
	if look:
		_pause = LOOK
		_settle()
	for job: Job in list.duplicate():
		if look or job.closing > 0.0:
			_look(job)
		if job.due and look:
			refill(job)
		if look and not job.due:
			think_ahead(job)
		if job.closing > 0.0:
			job.closing = maxf(job.closing - delta, 0.0)
			if job.closing == 0.0:
				_close(job)


## Steht alles noch da, wie es abgestellt wurde?
func _look(job: Job) -> void:
	for order: Order in job.staged.duplicate():
		if order.contents.is_empty():
			continue
		var pallet: Pallet = order.place if is_instance_valid(order.place) else null
		if pallet == null or pallet.is_queued_for_deletion() or pallet.collision_layer == 0 or pallet.crates.is_empty() \
				or Game.lane_at(pallet.global_position, Game.STAGED_SLACK) != job.lane:
			if pallet and not pallet.is_queued_for_deletion() and pallet.collision_layer != 0 and pallet.crates:
				# Weggeschoben, nicht aufgenommen: Das hat er vielleicht gar nicht gemerkt. Zurückgeschoben zählt sie wieder.
				_game.message.emit("Palette verrutscht: zurück auf die Ladebahn stellen")
				pallet.slipped = order
			unstage(order)
		elif pallet.contents() != order.contents:
			unstage(order)
			stage(order, pallet, true)


## Was geschoben oder bepackt wurde und jetzt in einer Ladebahn ruht, zählt wie abgesetzt, egal wer es geschoben hat.
## Aber nur, was genau passt, siehe _fits_here(), und in der Bahn gepackt nur, wenn es eindeutig ist, siehe _is_unclear():
## Was man nur abgestellt hat, bleibt stehen. Auf der Gabel, im Rollen und beim Vorbeischieben zählt nichts, und beim
## Packen erst, wenn man die Hände frei hat.
func _settle() -> void:
	var now := Engine.get_physics_frames()
	var ticks := Engine.physics_ticks_per_second
	for pallet: Pallet in _game.get_tree().get_nodes_in_group(Pallet.RESTLESS):
		var lifted := pallet.collision_layer == 0
		var was_packed := pallet.packed >= 0
		if not lifted and pallet.pushed >= 0 and now - pallet.pushed < int(Balance.LANE_REST * ticks):
			continue
		if not lifted and was_packed and (now - pallet.packed < int(Balance.LANE_PACKED_REST * ticks) or not _game.player.carried.is_empty()):
			continue
		var moved := pallet.pushed >= 0 or was_packed
		pallet.pushed = -1
		pallet.packed = -1
		pallet.remove_from_group(Pallet.RESTLESS)
		# Frisch angelieferte Ware und Angefangenes vom Personal schiebt man höchstens aus dem Weg.
		if lifted or not moved or pallet.staged or pallet.rack or pallet.crates.is_empty() or not pallet.is_in_group("pallets") \
				or not Shoving.can_move(pallet) or pallet.fresh:
			continue
		var lane := Game.lane_at(pallet.global_position, Balance.LANE_SLACK)
		if lane < 0:
			continue
		var packed := _game.flow.packed_order(pallet)
		if packed:
			# Vom Personal fertig gepackt: Am eigenen Tor geht sie an den Lkw wie beim Absetzen.
			if packed.lane == lane:
				_game.hand_over(packed, pallet, lane)
			continue
		var order: Order = null if pallet.by_crew else _fits_here(pallet, lane)
		if order and was_packed and order != pallet.slipped and _is_unclear(pallet, order):
			# Vielleicht packt man noch weiter. Das gilt, bis sich an ihr etwas ändert oder man sie anhebt, auch wenn man
			# sie inzwischen anstößt.
			pallet.packed = 0
		elif order:
			stage(order, pallet)


## Der Auftrag an diesem Tor, für den die ruhende Palette zählt, sonst null: nur einer, den sie genau erfüllt.
func _fits_here(pallet: Pallet, lane: int) -> Order:
	var here := _game._orders_at(lane)
	# Stand sie für ihn schon bereit, gilt dasselbe wie beim Absetzen, auch mit Mängeln.
	if pallet.slipped in here:
		var before: Array[Order] = [pallet.slipped]
		if _game.order_for(before, pallet) == pallet.slipped:
			return pallet.slipped
	for order in here:
		if order.matches(pallet):
			return order
	return null


## Wurde in der Bahn an ihr gepackt, muss es eindeutig sein: Kommt an diesem Tor noch ein zweiter Auftrag in Frage,
## oder kann sie der Zwischenstand eines größeren offenen Auftrags sein? Dann entscheidet erst das Absetzen.
func _is_unclear(pallet: Pallet, fit: Order) -> bool:
	var on_it := pallet.contents()
	for other in _game.orders:
		if other == fit or (other.lane != fit.lane and other.lines == fit.lines):
			continue
		if on_it.keys().all(func(good: StringName) -> bool: return on_it[good] <= other.lines.get(good, 0)):
			return true
	return false


func _close(job: Job) -> void:
	list.erase(job)
	job.closing = 0.0
	_game.close_job(job)


## place_of: Palette -> ihre Stelle im Spielstand.
func to_save(place_of: Callable) -> Array:
	var result := []
	for job in list:
		var ready := []
		for order in job.staged:
			ready.append([order.to_save(), order.earned, order.by_hand, order.share, order.flaws.duplicate(), order.counted,
					place_of.call(order.place) if order.by_hand else -1])
		result.append([job.number, job.size, job.lane, job.drawn, job.own, ready,
				job.ahead.map(func(order: Order) -> Array: return order.to_save())])
	return result


## pallets: in der Reihenfolge des Spielstands.
func from_save(data: Array, pallets: Array[Pallet]) -> void:
	for entry: Array in data:
		var job := Job.new()
		job.number = entry[0]
		job.size = entry[1]
		job.lane = entry[2]
		job.drawn = entry[3]
		job.own = entry[4]
		for part: Array in entry[5]:
			var order := Order.from_save(part[0])
			order.job = job
			order.earned = part[1]
			order.by_hand = part[2]
			order.share = part[3]
			order.flaws = part[4]
			order.counted = part[5]
			if part[6] >= 0 and part[6] < pallets.size():
				order.place = pallets[part[6]]
				order.place.staged = order
				order.contents = order.place.contents().duplicate()
			job.staged.append(order)
		for part: Array in entry[6]:
			job.ahead.append(Order.from_save(part))
			job.ahead[-1].job = job
		var open := _game.orders.filter(func(order: Order) -> bool: return order.job_number == job.number)
		for order: Order in open:
			order.job = job
		job.due = open.is_empty() and not job.is_whole()
		if job.is_whole():
			job.closing = Balance.JOB_GRACE
		list.append(job)
