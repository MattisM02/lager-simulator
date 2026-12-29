class_name Guide
extends RefCounted
## Der nächste sinnvolle Handgriff für den eigenen Auftrag: was zu tun ist und wo.

## So weit oben greift man eine Kiste noch von Hand.
const HAND_HEIGHT := 0.6
## Um so viele Meter muss ein anderes Fach näher sein, damit der Wegweiser umschwenkt.
const LOYALTY := 5.0
## So nah an der Ware lohnt es, vom Fahrzeug abzusteigen.
const GET_OFF := 5.0
## Wer so nah an der Palette noch etwas trägt, stapelt es erst ab.
const AT_PALLET := 2.2

## Das zuletzt gezeigte Fach. Sonst spränge das Ziel beim Fahren ständig zwischen gleich nahen hin und her.
static var _aimed := Vector3.INF
static var _rest_task := -1
static var _rest_key := []
static var _rest_fits := [true]
static var _answers := {}


## Der Auftrag, den man gerade selbst packt: {order, have, pallet} oder leer. Kisten in der Hand zählen mit.
## who: für wen, sonst für die eigene Figur.
static func own_work(game: Game, who: Player = null) -> Dictionary:
	who = who if who else game.player
	var carrier := _carrier(who, game)
	var open: Array[Order] = game.orders.filter(func(order: Order) -> bool: return order.helper < 0)
	if carrier == null or open.is_empty():
		return {}
	var pallet := carrier.load_pallet
	if pallet.crates.is_empty() and who.carried.is_empty():
		return {}
	var order := Order.best_for(open, pallet, who.carried)
	if is_stock(pallet, order):
		return {}
	var have := pallet.contents().duplicate()
	for good in who.carried:
		have[good] = have.get(good, 0) + 1
	return {"order": order, "have": have, "pallet": pallet}


## So viele von dieser Ware nimmt der Auftrag dieser Palette noch auf. Gehört sie zu keinem oder ist die Ware dort nicht
## bestellt, gibt es keine Grenze: Falsches sieht man und nimmt es wieder herunter.
static func room_on(game: Game, pallet: Pallet, good: StringName, hand: Array) -> int:
	const FREE := 1000
	if pallet.rack or not pallet.get_parent().get_parent() is Vehicle:
		return FREE
	var open: Array[Order] = game.orders.filter(func(order: Order) -> bool: return order.helper < 0)
	if open.is_empty():
		return FREE
	var order := Order.best_for(open, pallet, hand)
	if not order.lines.has(good) or is_stock(pallet, order):
		return FREE
	return maxi(order.lines[good] - pallet.contents().get(good, 0), 0)


## Ist das Ware zum Einlagern und keine angefangene Auftragspalette? Frisch geliefert oder sortenrein und
## um mehr als einen Griff voller, als der Auftrag davon will.
static func is_stock(pallet: Pallet, order: Order) -> bool:
	if pallet.fresh:
		return true
	var contents := pallet.contents()
	return contents.size() == 1 and pallet.crates.size() > order.lines.get(pallet.crates[0], 0) + Goods.grip(pallet.crates[0])


## Wie own_work, bevor die erste Kiste genommen ist: Die leere Palette steht bereit.
static func first_grip(game: Game) -> Dictionary:
	var carrier := _carrier(game.player, game)
	var open: Array[Order] = game.orders.filter(func(order: Order) -> bool: return order.helper < 0)
	if carrier == null or open.is_empty() or not carrier.load_pallet.crates.is_empty():
		return {}
	return {"order": Order.best_for(open, null), "have": {}, "pallet": carrier.load_pallet, "fresh": true}


## Leer, wenn man gerade etwas anderes macht, sonst {text, at, radius, good, sign, note, key}. Der Wegweiser zeigt
## Zeichen (sign), Bild der Ware (good), eine kurze Angabe (note) und die nötige Taste (key); den Satz nur mit F1.
static func next_step(game: Game, who: Player = null) -> Dictionary:
	var player := who if who else game.player
	if player.vehicle is Bicycle and game.parcels and game.parcels.is_running():
		return game.parcels.way()
	# Morgens und abends führt der Tag: Umziehen, Stempeln, nach Hause.
	var today := game.day.way() if player == game.player else {}
	if today or not game.day.is_working():
		return today
	# Was das Personal schon packt, muss man nicht selbst machen.
	var open: Array[Order] = game.orders.filter(func(order: Order) -> bool: return order.helper < 0)
	if open.is_empty():
		return _store(game, player)
	var carrier := _carrier(player, game)
	if carrier == null:
		# Auf dem Stapler liegt Einlagern näher als Packen.
		if player.vehicle is Forklift:
			var storing := _store(game, player)
			if storing:
				return storing
		if player.vehicle and player.vehicle.has_fork:
			return _step("Leere Palette aufnehmen", Hall.EMPTY_STACK, 1.0, &"", &"palette")
		var jack := _nearest(player, player.get_tree().get_nodes_in_group("vehicles").filter(
				func(vehicle: Vehicle) -> bool: return vehicle is PalletJack and vehicle != player.vehicle and vehicle.driver == null))
		return _step("BT holen", jack.global_position, 1.2, &"", &"bt") if jack else {}
	# Sack voll oder alles Kaputte aufgesammelt: weg damit.
	if not player.tidy.scraps.is_empty() and not player.tidy.more_scrap_near() and player.tidy.nearest_bin():
		return _step("Bruch wegwerfen", player.tidy.nearest_bin().global_position, 1.2, &"", &"tonne")
	var pallet := carrier.load_pallet
	var order := Order.best_for(open, pallet, player.carried)
	if is_stock(pallet, order):
		# Volle Ware auf der Gabel: Hier wird eingelagert, nicht kommissioniert.
		return _store(game, player)
	# Mit einer Kiste in der Hand steigt man nicht auf: Was niemand braucht, muss erst zurück.
	var spare := player.spare_crate()
	if spare != &"":
		var home := _nearest(player, game.sources_of(spare).filter(
				func(other: Pallet) -> bool: return other.global_position.y < HAND_HEIGHT and not other.is_full()))
		if home:
			var away := _step(Words.of("%s zurückstellen") % Goods.title(spare), home.global_position, 1.0, spare, &"abstellen")
			away["wrong"] = true
			return away
	if order.matches(pallet):
		if player.vehicle == carrier:
			var lane := Hall.outbound_lane(order.lane).get_center()
			var way := _step(Words.of("Auftrag #%d zu WA %d") % [order.number, order.lane + 1], Vector3(lane.x, 0, lane.y), 1.5, &"", &"verladen", "WA %d" % (order.lane + 1))
			way["ready"] = Game.lane_at(carrier.load_point()) == order.lane
			if way.ready:
				way.text = "Hier absetzen"
			return way
		return _step(Words.of("Fertig gepackt: %s fahren") % Words.inside(carrier.title), carrier.global_position, 1.2, &"", _sign_of(carrier))
	var contents := pallet.contents()
	for good: StringName in contents:
		var extra: int = contents[good] - order.lines.get(good, 0)
		# Mit vollen Händen kann man nichts herunternehmen: Dann kommt erst das Abstellen.
		if extra > 0 and player.carried.is_empty():
			var back := _step(Words.of("%d× %s zu viel") % [extra, Goods.title(good)], pallet.global_position, 1.0, good, &"", "−%d" % extra)
			back["wrong"] = true
			return _on_foot(back, player)
	if order.is_stacked() and pallet.stack and not _fits_rest(pallet, order):
		var again := _step("So passt nicht alles darauf: wieder herunternehmen", pallet.global_position, 1.0, &"", &"abstellen", "umstapeln")
		again["key"] = "turn_pack"
		if player.carried:
			again.text = "So passt nicht alles darauf: daneben abstellen"
			again["key"] = "put_down"
		return again
	# Beim Stapeln ist das Schwerste dran, das noch fehlt, auch wenn Leichteres näher liegt: Darauf passt es später nicht mehr.
	var turn := &""
	if order.is_stacked():
		for good in Stack.in_order(order.lines):
			if turn == &"" and contents.get(good, 0) + player.carried.count(good) < order.lines[good]:
				turn = good
	# Was heruntergefallen ist, liegt näher als das Regal.
	for heap: Node3D in player.get_tree().get_nodes_in_group("lying"):
		if heap is Fallen and (turn == &"" or heap.good == turn) and not heap.broken and player.room_for(heap.good) > 0 and contents.get(heap.good, 0) + player.carried.count(heap.good) < order.lines.get(heap.good, 0) \
				and heap.global_position.distance_to(pallet.global_position) < 6.0:
			return _on_foot(_step(Words.of("%s aufheben") % heap.title(), heap.global_position, 0.8, heap.good, &"", "%d×" % heap.count), player)
	var in_hand := {}
	for good in player.carried:
		in_hand[good] = in_hand.get(good, 0) + 1
	var coming := _mates_hands(player)
	var fetch := &""
	var missing := 0
	var where: Pallet = null
	var first := INF
	for good: StringName in order.lines:
		var open_amount: int = order.lines[good] - contents.get(good, 0) - in_hand.get(good, 0) - coming.get(good, 0)
		if open_amount <= 0:
			continue
		var source := _on_way(player, game.sources_of(good))
		var way := Route.way(source) if source else INF
		if order.is_stacked():
			# Beim Stapeln bestimmt das Gewicht die Reihenfolge, nicht der Weg. Fehlt das Schwere, wird es erst geholt.
			way = Stack.in_order(order.lines).find(good)
		if fetch == &"" or way < first and fetch not in order.fixed_goods():
			fetch = good
			missing = open_amount
			where = source
			first = way
	# Liegt etwas Fehlendes näher am Boden, hebt man das auf, statt neues zu holen.
	var lying := _nearest(player, player.get_tree().get_nodes_in_group("lying").filter(func(crate: Node3D) -> bool:
			return (turn == &"" or crate.good == turn) and order.lines.get(crate.good, 0) > contents.get(crate.good, 0) + in_hand.get(crate.good, 0) + coming.get(crate.good, 0)))
	if lying and player.carried.size() < player.max_carried and (where == null or _far(player, lying) < _far(player, where)):
		return _on_foot(_step(Words.of("%s aufheben") % Goods.title(lying.good), lying.global_position, 0.6, lying.good), player)
	# Hände voll oder nichts mehr zu holen: erst abstellen.
	var at_work := order.is_stacked() and not player.vehicle and sqrt(_far(player, pallet)) < AT_PALLET
	if not player.carried.is_empty() and (fetch == &"" or where == null or player.room_for(fetch) <= 0 or at_work or order.fixed_goods() and fetch not in player.carried):
		var top: StringName = player.carried.back()
		if order.is_stacked() and pallet.stack and not _asked("platz", [pallet, pallet.crates.size(), top, player.carried.count(top)], func() -> bool:
				return pallet.stack.has_room(top, (player.carried.count(top) - 1) % Goods.grip(top) + 1)):
			var aside := _step("Passt nirgends mehr: erst auf den Boden, dann umstapeln", pallet.global_position, 1.0, top, &"abstellen", "umstapeln")
			aside["key"] = "put_down"
			return aside
		return _step(Words.of("Packungen auf den %s stellen" if order.is_stacked() else "Kisten auf den %s stellen") % Words.inside(carrier.title), pallet.global_position, 1.0, &"", &"abstellen")
	if where:
		return _on_foot(_step(Words.of("%d× %s holen") % [missing, Goods.title(fetch)], where.global_position, 1.0, fetch, &"", "%d×" % missing), player)
	if fetch == &"":
		# Was fehlt, bringt schon jemand anderes.
		return {}
	var high := game.sources_of(fetch)
	if not high.is_empty():
		return _step(Words.of("%s herunterholen (Gabelstapler)") % Goods.title(fetch), high[0].global_position, 1.0, fetch, &"stapler")
	for slot: int in game.reserved_slots():
		if game.reserved_good(slot) == fetch:
			return _step(Words.of("%s unterwegs") % Goods.title(fetch), Hall.inbound_slot(slot), 1.5, fetch, &"", "kommt")
	if game.free_inbound_slots().is_empty():
		var waiting := _nearest(player, player.get_tree().get_nodes_in_group("pallets").filter(func(each: Pallet) -> bool: return each.fresh and each.rack == null))
		if waiting:
			return _step("Wareneingang voll: erst einlagern", waiting.global_position, 1.2, &"", &"fach", "voll")
	var order_more := _step(Words.of("%s fehlen: in der Planung bestellen") % Goods.title(fetch), Vector3.INF, 0.0, fetch, &"", "bestellen")
	order_more["key"] = "Tab"
	return order_more


## Merkt sich die letzte Antwort: Der Wegweiser fragt in jedem Bild, gerechnet wird nur, wenn sich etwas geändert hat.
## Passt der Rest noch darauf? Das Probieren dauert bis zu einer Zehntelsekunde und läuft darum im Hintergrund.
## Bis die Antwort da ist, gilt: ja.
static func _fits_rest(pallet: Pallet, order: Order) -> bool:
	if DisplayServer.get_name() == "headless":
		return _asked("rest", [pallet, pallet.crates.size(), order], func() -> bool: return pallet.stack.takes_rest(order.lines))
	if _rest_task >= 0 and WorkerThreadPool.is_task_completed(_rest_task):
		finish()
	var key := [pallet.get_instance_id(), pallet.crates.size(), order.get_instance_id()]
	if key == _rest_key:
		return _rest_task >= 0 or _rest_fits[0]
	if _rest_task < 0:
		_rest_key = key
		var plan := pallet.stack.copy()
		var lines := order.lines.duplicate()
		var answer := _rest_fits
		_rest_task = WorkerThreadPool.add_task(func() -> void: answer[0] = plan.takes_rest(lines))
	return true


## Wartet auf eine laufende Rechnung, etwa vor dem Beenden.
static func finish() -> void:
	if _rest_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_rest_task)
		_rest_task = -1


static func _asked(what: String, key: Array, answer: Callable) -> bool:
	key = key.map(func(each: Variant) -> Variant: return each.get_instance_id() if each is Object else each)
	if _answers.get(what, [[]])[0] != key:
		_answers[what] = [key, answer.call()]
	return _answers[what][1]


## Die Palette, an der man auf dem Weg durch die Reihen zuerst vorbeikommt und die man von Hand erreicht.
## Was lose herumsteht, kommt danach, das nächste zuerst.
static func _on_way(player: Player, sources: Array[Pallet]) -> Pallet:
	var best: Pallet = null
	var least := INF
	for pallet in sources:
		if pallet.global_position.y >= HAND_HEIGHT:
			continue
		var way := Route.way(pallet)
		if way == Route.LOOSE:
			way += player.global_position.distance_to(pallet.global_position)
		if way < least:
			least = way
			best = pallet
	return best


## Packt das Personal alles, bleibt das Einlagern: frische Palette holen und in ein freies Fach stellen.
static func _store(game: Game, player: Player) -> Dictionary:
	var carrier := _carrier(player, game)
	if carrier and not carrier.load_pallet.crates.is_empty():
		# Selbst gepackt und wenig drauf: wartet auf den nächsten Auftrag, nicht auf ein Fach.
		if not carrier.load_pallet.fresh and carrier.load_pallet.crates.size() < Goods.per_pallet(carrier.load_pallet.crates[0]) / 2:
			return {}
		if player.vehicle != carrier:
			return _step(Words.of("Palette einlagern: auf den %s") % Words.inside(carrier.title), carrier.global_position, 1.2, &"", _sign_of(carrier))
		var place := _free_place(carrier, _aimed)
		_aimed = place
		if place == Vector3.INF:
			return {}
		var ready := not carrier.slot_in_reach().is_empty()
		var pay := "+" + Ui.euro(game.storing_pay()) if carrier.load_pallet.fresh else ""
		var way := _step(Words.of("Hier einlagern" if ready else "Auf den Platz stellen") + (" · " + pay if pay else ""), place, 1.0, &"", &"fach", pay)
		way["ready"] = ready
		return way
	if carrier or player.vehicle and not player.vehicle.has_fork:
		return {}
	var pallet := _nearest(player, player.get_tree().get_nodes_in_group("pallets").filter(
			func(other: Pallet) -> bool: return other.brings_bonus())) as Pallet
	if pallet == null:
		return {}
	if player.vehicle:
		if _free_place(player.vehicle) == Vector3.INF:
			return {}
		return _step("Palette aufnehmen", pallet.global_position, 1.0, &"", &"palette")
	var truck := _nearest(player, player.get_tree().get_nodes_in_group("vehicles").filter(
			func(vehicle: Vehicle) -> bool: return vehicle.has_fork and vehicle.driver == null and _free_place(vehicle) != Vector3.INF))
	return _step(Words.of("Einlagern: %s holen") % Words.inside((truck as Vehicle).title), truck.global_position, 1.2, &"", _sign_of(truck)) if truck else {}


## Das nächste freie Fach, das dieses Fahrzeug erreicht, oder INF. Nur der Stapler hebt über den Boden.
## An kept hält es fest, solange dort frei ist und kein anderes deutlich näher liegt.
static func _free_place(vehicle: Vehicle, kept := Vector3.INF) -> Vector3:
	var best := Vector3.INF
	var least := INF
	for rack: Store in vehicle.get_tree().get_nodes_in_group("stores"):
		if vehicle.load_pallet and not rack.takes(vehicle.load_pallet):
			continue
		for index in rack.slots.size() if vehicle is Forklift else Store.PER_LEVEL:
			if rack.slots[index] == null:
				var at := rack.slot_transform(index).origin
				var away := vehicle.global_position.distance_to(at) - (LOYALTY if at == kept else 0.0)
				if away < least:
					least = away
					best = at
	return best


## Die vier Schritte des ersten Auftrags als Zeichen; der Wegweiser benutzt dieselben.
const FIRST_STEPS: Array[StringName] = [&"bt", &"palette", &"kiste", &"verladen"]


## Wo man beim ersten Auftrag steht: x ist der laufende Schritt aus FIRST_STEPS, y der Anteil, der davon geschafft ist.
static func first_order(game: Game) -> Vector2:
	var player := game.player
	var carrier := _carrier(player, game)
	if carrier == null:
		return Vector2(1, 0) if player.vehicle is PalletJack else Vector2.ZERO
	var order := Order.best_for(game.orders, carrier.load_pallet)
	if order == null:
		return Vector2(2, 0)
	if order.matches(carrier.load_pallet):
		return Vector2(3, 0)
	var contents := carrier.load_pallet.contents()
	var packed := 0
	for good: StringName in order.lines:
		packed += mini(contents.get(good, 0), order.lines[good])
	return Vector2(2, float(packed) / order.crates())


## So viele davon trägt gerade jemand.
static func in_hands(game: Game, good: StringName) -> int:
	return game.get_tree().get_nodes_in_group("player").reduce(func(sum: int, who: Player) -> int: return sum + who.carried.count(good), 0)


## Was die Mitspieler gerade herantragen, damit nicht zwei dasselbe holen. Ware -> Anzahl.
static func _mates_hands(player: Player) -> Dictionary:
	var result := {}
	for mate: Player in player.get_tree().get_nodes_in_group("player"):
		if mate != player:
			for good in mate.carried:
				result[good] = result.get(good, 0) + 1
	return result


## Das Fahrzeug mit der eigenen Palette: das, worauf man steht, sonst das nächste mit Last.
## Fährt es schon jemand anderes, zählt es nur, solange man dafür noch Ware in der Hand hat.
static func _carrier(player: Player, game: Game = null) -> Vehicle:
	if player.vehicle:
		return player.vehicle if player.vehicle.load_pallet else null
	return _nearest(player, player.get_tree().get_nodes_in_group("vehicles").filter(
			func(vehicle: Vehicle) -> bool: return vehicle.load_pallet != null and (vehicle.driver == null or game and _brings(game, player, vehicle.load_pallet)))) as Vehicle


static func _brings(game: Game, player: Player, pallet: Pallet) -> bool:
	var open: Array[Order] = game.orders.filter(func(order: Order) -> bool: return order.helper < 0)
	if player.carried.is_empty() or open.is_empty():
		return false
	var good: StringName = player.carried.back()
	return Order.best_for(open, pallet, player.carried).lines.get(good, 0) > pallet.contents().get(good, 0)


static func _nearest(player: Player, nodes: Array) -> Node3D:
	var best: Node3D = null
	for node: Node3D in nodes:
		if best == null or _far(player, node) < _far(player, best):
			best = node
	return best


static func _far(player: Player, node: Node3D) -> float:
	return player.global_position.distance_squared_to(node.global_position)


static func _sign_of(vehicle: Vehicle) -> StringName:
	return &"stapler" if vehicle is Forklift else &"bt"


## Kisten nimmt man nur zu Fuß: Wer vor der Ware noch am Steuer sitzt, bekommt die Taste zum Absteigen gezeigt.
static func _on_foot(step: Dictionary, player: Player) -> Dictionary:
	# Lädt E gerade eine Kiste vom Boden auf, heißt es dort nicht Absteigen.
	if player.vehicle and player.global_position.distance_to(step.at) < GET_OFF and player.crate_beside() == null:
		step["key"] = "E"
	return step


static func _step(text: String, at: Vector3, radius: float, good := &"", sign := &"", note := "") -> Dictionary:
	return {"text": text, "at": at, "radius": radius, "good": good, "sign": sign, "note": note}
