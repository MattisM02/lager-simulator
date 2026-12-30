class_name Guide
extends RefCounted
## Der nächste sinnvolle Handgriff für den eigenen Auftrag: was zu tun ist und wo.

## So weit oben greift man eine Kiste noch von Hand.
const HAND_HEIGHT := 0.6
## Um so viele Meter muss ein anderes Fach näher sein, damit der Wegweiser umschwenkt.
const LOYALTY := 5.0
## So nah an der Ware lohnt es, vom Fahrzeug abzusteigen.
const GET_OFF := 5.0
## So viel Platz braucht ein Stapler vor der Palette.
const IN_FRONT := 4.5
## Wer so nah an der Palette noch etwas trägt, stapelt es erst ab.
const AT_PALLET := 2.2
## Anlauf vor einem Stapel leerer Paletten (m).
const STACK_RUN := 4.0

## Das zuletzt gezeigte Fach. Sonst spränge das Ziel beim Fahren ständig zwischen gleich nahen hin und her.
static var _counted := []
static var _short := &""
static var _aimed := Vector3.INF
## Die Palette, zu der er zuletzt zum Einlagern geschickt hat.
static var _sought := 0
static var _rest_task := -1
static var _rest_key := []
static var _rest_found := {}
## Die Entscheidung für diese Fahrt: [Fahrzeug und wie oft eingelagert, erst einlagern].
static var _trip := []
## Der letzte Schritt an dieser Palette. Er bleibt stehen, solange die Antwort zum neuen Stapel noch gerechnet wird.
static var _kept := {}
## Stapel, von denen schon etwas herunter musste, und bis auf wie viele Griffe abgeräumt wird.
static var _bad := {"key": [], "marks": {}, "down_to": INF}
static var _answers := {}


## Der Auftrag, den man gerade selbst packt: {order, have, pallet} oder leer. Kisten in der Hand zählen mit.
static func own_work(game: Game) -> Dictionary:
	var carrier := _carrier(game.player)
	var open: Array[Order] = game.orders.filter(func(order: Order) -> bool: return order.helper < 0)
	if carrier == null or open.is_empty():
		return {}
	var pallet := carrier.load_pallet
	if pallet.crates.is_empty() and game.player.carried.is_empty():
		return {}
	var order := Order.best_for(open, pallet, game.player.carried)
	if is_stock(pallet, order):
		return {}
	var have := pallet.contents().duplicate()
	for good in game.player.carried:
		have[good] = have.get(good, 0) + 1
	return {"order": order, "have": have, "pallet": pallet}


## Wie own_work, auch wenn man gerade auf einem anderen Fahrzeug sitzt: Die angefangene Palette wartet auf der Ameise
## oder abgesetzt am Boden, und ihr Auftrag bleibt der eigene.
static func left_work(game: Game) -> Dictionary:
	var own := own_work(game)
	if own and not own.pallet.by_crew:
		return own
	var player := game.player
	var open: Array[Order] = game.orders.filter(func(order: Order) -> bool: return order.helper < 0)
	var begun := player.get_tree().get_nodes_in_group("vehicles").filter(func(vehicle: Vehicle) -> bool:
			return vehicle != player.vehicle and vehicle.load_pallet != null and _is_begun(vehicle.load_pallet, open))
	var waiting := _nearest(player, begun) as Vehicle
	var pallet := waiting.load_pallet if waiting else _started(player, open)
	return {"order": Order.best_for(open, pallet), "have": pallet.contents(), "pallet": pallet} if pallet else {}


## Ist das Ware zum Einlagern und keine angefangene Auftragspalette? Frisch geliefert oder sortenrein und
## um mehr als einen Griff voller, als der Auftrag davon will. Angebrochene Ware, die er gar nicht will, zählt ab vier dazu.
static func is_stock(pallet: Pallet, order: Order) -> bool:
	if pallet.fresh:
		return true
	var contents := pallet.contents()
	if contents.size() == 1 and pallet.stack == null and pallet.crates.size() >= 4 and not order.lines.has(pallet.crates[0]):
		return true
	return contents.size() == 1 and pallet.crates.size() > order.lines.get(pallet.crates[0], 0) + Goods.grip(pallet.crates[0])


## Wie own_work, bevor die erste Kiste genommen ist: Die leere Palette steht bereit.
static func first_grip(game: Game) -> Dictionary:
	var carrier := _carrier(game.player)
	var open: Array[Order] = game.orders.filter(func(order: Order) -> bool: return order.helper < 0)
	if carrier == null or open.is_empty() or not carrier.load_pallet.crates.is_empty():
		return {}
	return {"order": Order.best_for(open, null), "have": {}, "pallet": carrier.load_pallet, "fresh": true}


## Leer, wenn man gerade etwas anderes macht, sonst {text, at, radius, good, sign, note, key}. Der Wegweiser zeigt
## Zeichen (sign), Bild der Ware (good), eine kurze Angabe (note) und die nötige Taste (key); den Satz nur mit F1.
static func next_step(game: Game) -> Dictionary:
	var step := _next_step(game)
	var own := game.player.vehicle
	# Auf ein anderes Fahrzeug umsteigen: Davor heißt es absteigen.
	if own and step.get("sign", &"") in [&"bt", &"stapler"] and game.get_tree().get_nodes_in_group("vehicles").any(
			func(vehicle: Vehicle) -> bool: return vehicle != own and vehicle.global_position.distance_to(step.at) < 0.5):
		return _on_foot(step, game.player)
	return step


static func _next_step(game: Game) -> Dictionary:
	var player := game.player
	if player.vehicle is Bicycle and game.parcels and game.parcels.is_running():
		return game.parcels.way()
	# Morgens und abends führt der Tag: Umziehen, Stempeln, nach Hause.
	var today := game.day.way()
	if today or not game.day.is_working():
		return today
	# Was das Personal schon packt, muss man nicht selbst machen.
	var open: Array[Order] = game.orders.filter(func(order: Order) -> bool: return order.helper < 0)
	if open.is_empty():
		return _store(game)
	var carrier := _carrier(player)
	if carrier:
		_trip = []
	# Mit leerer Palette auf der Gabel, während die angefangene auf einem anderen Fahrzeug wartet: Erst die leere weg.
	# Sonst finge der Auftrag hier von vorn an, und wieder am Boden hieße es, den Stapler zu holen.
	if player.vehicle is Forklift and carrier and carrier.load_pallet.crates.is_empty() and player.get_tree().get_nodes_in_group("vehicles").any(
			func(vehicle: Vehicle) -> bool: return vehicle != carrier and vehicle.load_pallet != null and _is_begun(vehicle.load_pallet, open)):
		var clear := _aside(game, carrier)
		if clear != Vector3.INF:
			return _put_there("Leere Palette hier absetzen", clear, &"", carrier)
	# Was fehlt, wird zuerst bestellt: Es kommt, während man das Übrige holt.
	var ahead := _order_ahead(game, Order.best_for(open, carrier.load_pallet if carrier else null, player.carried))
	if ahead:
		return ahead
	# Fehlt etwas, das erst Platz im Wareneingang braucht, wird eingelagert: Dafür ist man gerade aufgestiegen.
	var making_room := player.vehicle != null and player.vehicle.has_fork and _waits_for_room(game, open)
	if making_room and (carrier == null or _is_single(carrier.load_pallet)):
		var clearing := _store(game)
		if clearing:
			return clearing
	var lowered := _lower(game, open)
	if lowered:
		return lowered
	if carrier == null:
		# Fertig gepackt, aber so zählt es nicht: Das geht vor, sonst wartet man vergeblich auf den Lkw.
		var stranded := _stranded(game)
		if stranded:
			return stranded
		# Auf dem Stapler liegt Einlagern näher als Packen. Nach ein paar Paletten am Stück geht der eigene Auftrag vor.
		if _stores_first(game):
			var storing := _store(game)
			if storing:
				return storing
		# Eine Ameise mit angefangener Palette wartet schon: zurück zu ihr, statt eine neue anzufangen.
		var begun := _nearest(player, player.get_tree().get_nodes_in_group("vehicles").filter(
				func(vehicle: Vehicle) -> bool: return vehicle is PalletJack and vehicle.load_pallet != null))
		if player.vehicle and player.vehicle.has_fork and begun:
			return _step("Hand-Ameise holen" if begun is HandJack else "Ameise holen", begun.global_position, 1.2, &"", &"bt")
		# Oder sie steht abgesetzt am Boden, weil man zum Einlagern die Gabel brauchte.
		var left := _started(player, open)
		if player.vehicle and player.vehicle.has_fork and left:
			return _step("Angefangene Palette aufnehmen", left.global_position, 1.0, &"", &"palette")
		if player.vehicle and player.vehicle.has_fork:
			return _step("Leere Palette aufnehmen", _handiest_stack(game.hall, player.vehicle), 1.0, &"", &"palette")
		var jacks := player.get_tree().get_nodes_in_group("vehicles").filter(
				func(vehicle: Vehicle) -> bool: return vehicle is PalletJack and vehicle != player.vehicle)
		# Wer eine Ameise hat, soll sie nehmen, auch wenn die Hand-Ameise näher steht.
		var better := jacks.filter(func(vehicle: Vehicle) -> bool: return vehicle is not HandJack)
		var jack := _nearest(player, better if better else jacks)
		return _step("Hand-Ameise holen" if jack is HandJack else "Ameise holen", jack.global_position, 1.2, &"", &"bt") if jack else {}
	# Sack voll oder alles Kaputte aufgesammelt: weg damit.
	if not player.tidy.scraps.is_empty() and not player.tidy.more_scrap_near() and player.tidy.nearest_bin():
		return _step("Bruch wegwerfen", player.tidy.nearest_bin().global_position, 1.2, &"", &"tonne")
	var pallet := carrier.load_pallet
	var order := Order.best_for(open, pallet, player.carried)
	if is_stock(pallet, order) or player.vehicle == carrier and _is_spare(player, open, pallet):
		# Volle Ware auf der Gabel: Hier wird eingelagert, nicht kommissioniert.
		return _store(game)
	# Mit einer Kiste in der Hand steigt man nicht auf: Was niemand braucht, muss erst zurück.
	var spare := player.spare_crate()
	if spare != &"":
		var home := _nearest(player, game.sources_of(spare).filter(
				func(other: Pallet) -> bool: return other.global_position.y < HAND_HEIGHT and not other.is_full()))
		if home:
			var away := _step(Words.of("%s zurückstellen") % Goods.title(spare), home.global_position, 1.0, spare, &"abstellen")
			away["wrong"] = true
			return away
		# Es waren die letzten: Es gibt keine Palette mehr, auf die sie zurückkönnten, und auf die eigene passen sie nicht.
		var over: int = pallet.contents().get(spare, 0) + player.carried.count(spare) - order.lines.get(spare, 0)
		var beside := _step(Words.of("%d× %s zu viel: daneben abstellen") % [Goods.units_in(spare, over), Goods.title(spare)] if over > 0 else Words.of("%s kommt später: daneben abstellen") % Goods.title(spare),
				pallet.global_position, 1.0, &"", &"abstellen", "umstapeln" if over > 0 else "später")
		beside["key"] = "put_down"
		return beside
	if order.matches(pallet):
		if player.vehicle == carrier:
			var lane := Hall.outbound_lane(order.lane).get_center()
			var way := _step(Words.of("Auftrag #%d zu WA %d") % [order.number, order.lane + 1], Vector3(lane.x, 0, lane.y), 1.5, &"", &"verladen", "WA %d" % (order.lane + 1))
			way["ready"] = Game.lane_at(carrier.load_point(), Balance.LANE_SLACK) == order.lane
			if way.ready:
				way.text = "Hier absetzen"
			return way
		return _step(Words.of("Fertig gepackt: %s fahren") % Words.onto(carrier.title), carrier.global_position, 1.2, &"", _sign_of(carrier))
	var contents := pallet.contents()
	for good: StringName in contents:
		var extra: int = contents[good] - order.lines.get(good, 0)
		# Gestapelte Packungen gehen nur von oben herunter: Was über der falschen steht, kommt erst daneben.
		if extra > 0 and pallet.stack and (player.carried or pallet.stack.pieces[-1].good != good):
			var under := _step(Words.of("%d× %s zu viel") % [Goods.units_in(good, extra), Goods.title(good)], pallet.global_position, 1.0, &"", &"abstellen", "umstapeln")
			under["key"] = "interact"
			if player.carried:
				under.text = Words.of("%d× %s zu viel: daneben abstellen") % [Goods.units_in(good, extra), Goods.title(good)]
				under["key"] = "put_down"
			return _on_foot(under, player)
		# Mit vollen Händen kann man nichts herunternehmen: Dann kommt erst das Abstellen.
		if extra > 0 and player.carried.is_empty():
			var back := _step(Words.of("%d× %s zu viel") % [Goods.units_in(good, extra), Goods.title(good)], pallet.global_position, 1.0, good, &"", "−%d" % Goods.units_in(good, extra))
			back["wrong"] = true
			return _on_foot(back, player)
	var plan := {"rest": true, "hand": true}
	if order.is_stacked() and (pallet.stack or player.carried):
		plan = _plan(pallet, order, player.carried)
		if plan.is_empty():
			return _kept.step if _kept.get("key") == [pallet.get_instance_id(), order.get_instance_id()] else {}
	# Nichts Schwereres fehlt mehr, und trotzdem geht der Griff nirgends hin: Dann sind angebrochene Griffe im Weg.
	var stuck: bool = plan.rest and not plan.hand and _heavier(order, contents, player.carried.back()).is_empty()
	if _must_clear(pallet, order, plan.rest, stuck):
		var again := _step("So passt nicht alles darauf: wieder herunternehmen", pallet.global_position, 1.0, &"", &"abstellen", "umstapeln")
		again["key"] = "interact"
		if player.carried:
			again.text = "So passt nicht alles darauf: daneben abstellen"
			again["key"] = "put_down"
		return _keep(again, pallet, order)
	return _keep(_pack(game, carrier, order, plan.hand), pallet, order)


## Erst einlagern oder erst packen? Entschieden wird einmal je Fahrt mit leerer Gabel: Räumt das Personal unterwegs einen
## Platz im Wareneingang frei oder kommt ein Lkw, schickte der Wegweiser sonst mitten auf dem Weg woandershin und wieder zurück.
static func _stores_first(game: Game) -> bool:
	var player := game.player
	if player.vehicle == null or not player.vehicle.has_fork:
		_trip = []
		return false
	var key := [player.vehicle.get_instance_id(), player.stored_in_row]
	if _trip.is_empty() or _trip[0] != key:
		var lifts := player.vehicle is Forklift
		_trip = [key, player.stored_in_row < (Balance.STORE_IN_ROW if lifts else Balance.STORE_ON_JACK)
				and (lifts or game.free_inbound_slots().is_empty() and game.reserved_slots().is_empty())]
	return _trip[1]


static func _keep(step: Dictionary, pallet: Pallet, order: Order) -> Dictionary:
	_kept = {"key": [pallet.get_instance_id(), order.get_instance_id()], "step": step}
	return step


## Muss etwas herunter? Kommt derselbe verbaute Stapel ein zweites Mal vor, dreht man sich im Kreis:
## Dann kommt die Hälfte herunter, beim dritten Mal alles.
## stuck: Es passt zwar noch alles, aber der Griff in der Hand geht nirgends hin.
static func _must_clear(pallet: Pallet, order: Order, fits: bool, stuck: bool) -> bool:
	if not order.is_stacked() or pallet.stack == null:
		_bad.down_to = INF
		return false
	var key := [pallet.get_instance_id(), order.get_instance_id()]
	if _bad.key != key:
		_bad = {"key": key, "marks": {}, "down_to": INF, "last": 0}
	var there := pallet.stack.pieces.size()
	var mark := pallet.stack.mark()
	if fits and not stuck:
		_bad.last = 0
		if there > _bad.down_to:
			return true
		_bad.down_to = INF
		return false
	if _bad.last != mark:
		_bad.last = mark
		_bad.marks[mark] = _bad.marks.get(mark, 0) + 1
		if stuck or _bad.marks[mark] > 1:
			_bad.down_to = [there - 1, there / 2, 0][mini(_bad.marks[mark], 3) - 1]
	return true


## Was vor dieser Ware darauf gehört und noch fehlt.
static func _heavier(order: Order, contents: Dictionary, good: StringName) -> Array[StringName]:
	var before := Stack.in_order(order.lines)
	return before.slice(0, before.find(good)).filter(func(other: StringName) -> bool: return contents.get(other, 0) < order.lines[other])


## Holen und abstellen, bis alles darauf ist. hand: ob das, was man trägt, jetzt darauf darf.
static func _pack(game: Game, carrier: Vehicle, order: Order, hand: bool) -> Dictionary:
	var player := game.player
	var pallet := carrier.load_pallet
	var contents := pallet.contents()
	# Beim Stapeln ist das Schwerste dran, das noch fehlt, auch wenn Leichteres näher liegt: Darauf passt es später nicht mehr.
	var turn := &""
	if order.is_stacked():
		for good in Stack.in_order(order.lines):
			if turn == &"" and contents.get(good, 0) + player.carried.count(good) < order.lines[good]:
				turn = good
	# Was heruntergefallen ist, liegt näher als das Regal.
	for heap: Node3D in player.get_tree().get_nodes_in_group("lying"):
		# Was schon in der Hand liegt, kommt zuerst darauf: Es ist schwerer.
		if turn != &"" and player.carried and player.carried.back() != heap.good:
			continue
		if heap is Fallen and (turn == &"" or heap.good == turn) and not heap.broken and player.has_free_hands() and contents.get(heap.good, 0) + player.carried.count(heap.good) < order.lines.get(heap.good, 0) \
				and heap.global_position.distance_to(pallet.global_position) < 6.0:
			return _on_foot(_step(Words.of("%s aufheben") % heap.title(), heap.global_position, 0.8, heap.good, &"", "%d×" % Goods.units_in(heap.good, heap.count)), player)
	var in_hand := {}
	for good in player.carried:
		in_hand[good] = in_hand.get(good, 0) + 1
	var fetch := &""
	var missing := 0
	var where: Pallet = null
	var first := INF
	for good: StringName in order.lines:
		var open_amount: int = order.lines[good] - contents.get(good, 0) - in_hand.get(good, 0)
		if open_amount <= 0:
			continue
		var source := _on_way(player, game.sources_of(good), pallet if order.is_stacked() and not pallet.crates.is_empty() else null)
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
			return (turn == &"" or crate.good == turn and (player.carried.is_empty() or player.carried.back() == turn)) and order.lines.get(crate.good, 0) > contents.get(crate.good, 0) + in_hand.get(crate.good, 0)))
	if lying and player.has_free_hands() and (where == null or _far(player, lying) < _far(player, where)):
		return _on_foot(_step(Words.of("%s aufheben") % Goods.title(lying.good), lying.global_position, 0.6, lying.good), player)
	# Hände voll oder nichts mehr zu holen: erst abstellen.
	var at_work := order.is_stacked() and not player.vehicle and sqrt(_far(player, pallet)) < AT_PALLET
	# Was in der Hand noch nicht dran ist, versperrte dem Schwereren den Platz.
	var early := false
	if not hand:
		var heavier := _heavier(order, contents, player.carried.back())
		early = not heavier.is_empty()
		if fetch not in heavier:
			where = null
	if early and (where == null or not player.has_free_hands()):
		var later := _step(Words.of("%s kommt später: daneben abstellen") % Goods.title(player.carried.back()), pallet.global_position, 1.0, &"", &"abstellen", "später")
		later["key"] = "put_down"
		return later
	if not player.carried.is_empty() and not early and (fetch == &"" or where == null or not player.has_free_hands() or at_work or order.fixed_goods() and fetch not in player.carried):
		var top: StringName = player.carried.back()
		if order.is_stacked() and pallet.stack and not _asked("platz", [pallet, pallet.stack.mark(), top, player.carried.count(top)], func() -> bool:
				return pallet.stack.has_room(top, player.carried.count(top))):
			var aside := _step("Passt nirgends mehr: erst auf den Boden, dann umstapeln", pallet.global_position, 1.0, top, &"abstellen", "umstapeln")
			aside["key"] = "put_down"
			return aside
		return _step(Words.of("Umkarton auf %s stellen" if order.is_stacked() else "Kisten auf %s stellen") % Words.onto(carrier.title), pallet.global_position, 1.0, &"", &"abstellen")
	if where:
		if order.is_stacked() and _too_far(game, carrier, where, order):
			return _step(Words.of("Weiter weg: %s mitnehmen") % Words.onto(carrier.title), carrier.global_position, 1.2, &"", _sign_of(carrier))
		return _on_foot(_step(Words.of("%d× %s holen") % [Goods.units_in(fetch, missing), Goods.title(fetch)], where.global_position, 1.0, fetch, &"", "%d×" % Goods.units_in(fetch, missing)), player)
	var high := game.sources_of(fetch)
	if not high.is_empty():
		# Liegt die angefangene Palette selbst auf dem einzigen Stapler, muss sie erst herunter. Sonst käme niemand an das Fach.
		if player.vehicle is Forklift and player.vehicle == carrier:
			var spot := _aside(game, carrier)
			if spot != Vector3.INF:
				return _put_there("Angefangene Palette hier absetzen", spot, &"", player.vehicle)
		var trucks := player.get_tree().get_nodes_in_group("vehicles").filter(func(vehicle: Vehicle) -> bool: return vehicle is Forklift)
		var idle := trucks.filter(func(vehicle: Vehicle) -> bool: return vehicle.load_pallet == null)
		var truck := _nearest(player, idle if idle else trucks)
		if truck and truck != player.vehicle:
			return _step(Words.of("%s steht oben: Gabelstapler holen") % Goods.title(fetch), truck.global_position, 1.2, fetch, &"stapler")
	for slot: int in game.reserved_slots():
		if game.reserved_good(slot) == fetch:
			return _step(Words.of("%s unterwegs") % Goods.title(fetch), Hall.inbound_slot(slot), 1.5, fetch, &"", "kommt")
	if game.free_inbound_slots().is_empty():
		# Bestellen geht erst wieder, wenn im Wareneingang Platz ist.
		var room := _make_room(game, carrier)
		if room:
			return room
	return _order_more(fetch)


static func _order_more(good: StringName) -> Dictionary:
	var step := _step(Words.of("%s fehlen: in der Planung bestellen") % Goods.title(good), Vector3.INF, 0.0, good, &"", "bestellen")
	step["key"] = "Tab"
	return step


## Fehlt dem Auftrag eine Ware ganz oder zum Teil und lässt sie sich gerade bestellen? Sonst leer.
## Nachgezählt wird viermal in der Sekunde.
static func _order_ahead(game: Game, order: Order) -> Dictionary:
	if order == null or not order.is_stacked():
		return {}
	var now := [order, Engine.get_physics_frames() / 15]
	if now != _counted:
		_counted = now
		_short = _missing(game, order)
	return _order_more(_short) if _short != &"" and not game.is_on_the_way(_short) else {}


static func _missing(game: Game, order: Order) -> StringName:
	if game.free_inbound_slots().is_empty():
		return &""
	var there := game.stock()
	for heap: Node3D in game.get_tree().get_nodes_in_group("lying"):
		if heap is Fallen and not heap.broken:
			there[heap.good] = there.get(heap.good, 0) + heap.count
	for good in Stack.in_order(order.lines):
		if there.get(good, 0) + game.player.carried.count(good) + game.crates_coming(good) < order.lines[good] and game.money >= game.delivery_price(good):
			return good
	return &""


## Lohnt es sich, das Fahrzeug erst nachzuholen? Nur mit leeren Händen und wenn es bei allem, was noch fehlt, genug Weg spart.
static func _too_far(game: Game, carrier: Vehicle, where: Pallet, order: Order) -> bool:
	var player := game.player
	var pallet := carrier.load_pallet
	if player.vehicle or player.carried or pallet.global_position.distance_to(where.global_position) < Balance.RIDE_FROM:
		return false
	var saved := 0.0
	var there := pallet.contents()
	for good: StringName in order.lines:
		var source := _on_way(player, game.sources_of(good), where)
		if source and order.lines[good] > there.get(good, 0):
			var trips := ceili(float(order.lines[good] - there.get(good, 0)) / player.unit_of(good))
			saved += trips * (pallet.global_position.distance_to(source.global_position) - where.global_position.distance_to(source.global_position))
	return saved > Balance.RIDE_WORTH


## Geht der Auftrag auf diesem Stapel noch auf (rest), und darf der Griff in der Hand jetzt darauf (hand)?
## Das Probieren dauert bis zu einer Zehntelsekunde und läuft darum im Hintergrund. Leer, solange es keine Antwort gibt.
static func _plan(pallet: Pallet, order: Order, carried: Array) -> Dictionary:
	var held: StringName = carried.back() if carried else &""
	var count := carried.count(held)
	var stack := pallet.stack if pallet.stack else Stack.new()
	var key := [stack.mark(), order.lines.hash(), held, count, Stack.mode]
	if _rest_task >= 0 and WorkerThreadPool.is_task_completed(_rest_task):
		finish()
	if key == _rest_key and _rest_task < 0:
		return _rest_found
	if _rest_task < 0:
		_rest_key = key
		_rest_found = {}
		var answer := _rest_found
		stack = stack.copy()
		var lines := order.lines.duplicate()
		var work := func() -> void:
			var rest := stack.takes_rest(lines)
			answer["hand"] = held == &"" or not lines.has(held) or not rest or stack.takes_next(held, count, lines)
			answer["rest"] = rest
		if DisplayServer.get_name() == "headless":
			work.call()
			return _rest_found
		_rest_task = WorkerThreadPool.add_task(work)
	return {}


## Wartet auf eine laufende Rechnung, etwa vor dem Beenden.
static func finish() -> void:
	if _rest_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_rest_task)
		_rest_task = -1


## Merkt sich die letzte Antwort: Der Wegweiser fragt in jedem Bild, gerechnet wird nur, wenn sich etwas geändert hat.
static func _asked(what: String, key: Array, answer: Callable) -> Variant:
	key = key.map(func(each: Variant) -> Variant: return each.get_instance_id() if each is Object else each)
	if _answers.get(what, [[]])[0] != key:
		_answers[what] = [key, answer.call()]
	return _answers[what][1]


## Die Palette, an der man auf dem Weg durch die Reihen zuerst vorbeikommt und die man von Hand erreicht.
## Was lose herumsteht, kommt danach, das nächste zuerst.
## Mit from zählt nur der Abstand dazu: Beim Stapeln bestimmt das Gewicht die Reihenfolge, da hilft kein Rundweg.
static func _on_way(player: Player, sources: Array[Pallet], from: Pallet = null) -> Pallet:
	var best: Pallet = null
	var least := INF
	for pallet in sources:
		if pallet.global_position.y >= HAND_HEIGHT:
			continue
		var way := Route.way(pallet) if from == null else from.global_position.distance_to(pallet.global_position)
		if way == Route.LOOSE:
			way += player.global_position.distance_to(pallet.global_position)
		if way < least:
			least = way
			best = pallet
	return best


## Die nächste Palette zum Einlagern, an die man auch herankommt: Im vollen Wareneingang versperrt die vordere Reihe die hintere.
static func _to_store(player: Player, full := true, vehicle: Vehicle = null) -> Pallet:
	var all := player.get_tree().get_nodes_in_group("pallets")
	# Mit diesem Fahrzeug muss es dafür auch ein Fach geben, sonst hebt man sie auf und stellt sie gleich wieder ab.
	var fresh := all.filter(func(other: Pallet) -> bool: return other.brings_bonus() and (vehicle == null or _free_place(vehicle, Vector3.INF, other) != Vector3.INF))
	if fresh.is_empty() and full:
		# Angebrochene Ware belegt den Wareneingang genauso.
		fresh = all.filter(func(other: Pallet) -> bool:
				return other.rack == null and other.collision_layer != 0 and _blocks_inbound(other))
	var open := fresh.filter(func(pallet: Pallet) -> bool:
			return not all.any(func(other: Pallet) -> bool:
				var off := other.global_position - pallet.global_position
				return other != pallet and absf(off.z) < 1.0 and off.x > 0.5 and off.x < IN_FRONT and absf(off.y) < 1.0))
	var choice := open if open else fresh
	var best := _nearest(player, choice) as Pallet
	# Beim Rangieren ist ständig eine andere die nächste: Es bleibt bei der gezeigten, bis eine deutlich näher liegt.
	for pallet: Pallet in choice:
		if pallet.get_instance_id() == _sought and sqrt(_far(player, pallet)) < sqrt(_far(player, best)) + LOYALTY:
			best = pallet
	_sought = best.get_instance_id() if best else 0
	return best


static func _blocks_inbound(pallet: Pallet) -> bool:
	return Hall.INBOUND_AREA.has_point(Vector2(pallet.global_position.x, pallet.global_position.z))


## Wareneingang voll: mit einem leeren Gabelfahrzeug einlagern, die angefangene Auftragspalette bleibt, wo sie ist.
## Gibt es nur das Fahrzeug, das sie trägt, setzt man sie so lange ab.
static func _make_room(game: Game, carrier: Vehicle) -> Dictionary:
	var player := game.player
	var pallet := _to_store(player)
	if pallet == null:
		return {}
	if player.carried:
		return _step(Words.of("Umkarton auf %s stellen" if Goods.is_pack(player.carried.back()) else "Kisten auf %s stellen") % Words.onto(carrier.title),
				carrier.load_pallet.global_position, 1.0, &"", &"abstellen")
	var forks := player.get_tree().get_nodes_in_group("vehicles").filter(func(vehicle: Vehicle) -> bool:
			return vehicle.has_fork and (vehicle.load_pallet == null or vehicle == carrier))
	var fits := forks.filter(func(vehicle: Vehicle) -> bool: return _free_place(vehicle, Vector3.INF, pallet) != Vector3.INF)
	if fits.is_empty():
		var shelf := Goods.store(pallet.crates[0]) if pallet.crates else &"boden"
		if game.money >= Planner.ITEMS[shelf].price:
			var build := _step(Words.of("Kein Platz mehr: %s bauen") % Words.of(Planner.ITEMS[shelf].name), Vector3.INF, 0.0, &"", &"fach", "bauen")
			build["key"] = "Tab"
			return build
		fits = forks
	var empty := fits.filter(func(vehicle: Vehicle) -> bool: return vehicle != carrier)
	if empty.is_empty() and carrier in fits:
		if player.vehicle != carrier:
			return _step(Words.of("Wareneingang voll: %s holen und einlagern") % Words.onto(carrier.title), carrier.global_position, 1.2, &"", _sign_of(carrier))
		var down := _step("Angefangene Palette hier absetzen, dann einlagern", carrier.global_position, 3.0, &"", &"abstellen", "absetzen")
		down["key"] = "put_down"
		return down
	var free := _nearest(player, empty) as Vehicle
	if free == null:
		return {}
	return _step(Words.of("Wareneingang voll: %s holen und einlagern") % Words.inside(free.title), free.global_position, 1.2, &"", _sign_of(free))


## Auf dem Stapler, während die Auftragspalette woanders wartet: Ware, die nur oben steht, holen und am Boden abstellen.
static func _lower(game: Game, open: Array[Order]) -> Dictionary:
	var player := game.player
	if not player.vehicle is Forklift:
		return {}
	var load := player.vehicle.load_pallet
	if load and not _is_single(load):
		return {}
	var pallet := _waiting(player, open)
	if pallet == null:
		return {}
	var there := pallet.contents()
	var order := Order.best_for(open, pallet)
	# Steht alles unten, geht es zu dem weiter, was eben heruntergeholt wurde.
	var brought := {}
	for good: StringName in order.lines:
		if there.get(good, 0) >= order.lines[good] or load and load.crates[0] != good:
			continue
		var sources := game.sources_of(good)
		if sources and sources[0].global_position.y < HAND_HEIGHT:
			if load == null and sources[0].rack == null and not _blocks_inbound(sources[0]):
				var missing: int = order.lines[good] - there.get(good, 0)
				brought = _on_foot(_step(Words.of("%d× %s holen") % [Goods.units_in(good, missing), Goods.title(good)], sources[0].global_position, 1.0, good, &"", "%d×" % Goods.units_in(good, missing)), player)
			continue
		if load:
			var spot := _aside(game, player.vehicle)
			if spot == Vector3.INF:
				return {}
			return _put_there(Words.of("%s hier abstellen") % Goods.title(good), spot, good, player.vehicle)
		if sources:
			return _step(Words.of("%s herunterholen") % Goods.title(good), sources[0].global_position, 1.0, good, &"palette")
	return brought


## Angebrochene Ware einer Sorte, also nichts Gepacktes und nichts Frisches.
static func _is_single(pallet: Pallet) -> bool:
	return not (pallet.fresh or pallet.stack or pallet.contents().size() != 1)


## Die angefangene Auftragspalette, während man auf einem anderen Fahrzeug sitzt.
static func _waiting(player: Player, open: Array[Order]) -> Pallet:
	var begun := _nearest(player, player.get_tree().get_nodes_in_group("vehicles").filter(
			func(vehicle: Vehicle) -> bool: return vehicle != player.vehicle and vehicle.load_pallet != null and not vehicle.load_pallet.fresh and not vehicle.load_pallet.by_crew)) as Vehicle
	return begun.load_pallet if begun else _started(player, open)


## Was als Nächstes auf die angefangene Palette gehört, ist nirgends da und lässt sich nicht bestellen, weil der
## Wareneingang voll ist. Dieselbe Reihenfolge wie zu Fuß in _pack(), sonst schicken sich beide im Kreis.
static func _waits_for_room(game: Game, open: Array[Order]) -> bool:
	if not game.free_inbound_slots().is_empty():
		return false
	var pallet := _waiting(game.player, open)
	if pallet == null:
		return false
	var order := Order.best_for(open, pallet)
	var there := pallet.contents()
	var missing := false
	for good: StringName in Stack.in_order(order.lines) if order.is_stacked() else order.lines.keys():
		if there.get(good, 0) >= order.lines[good]:
			continue
		if not game.sources_of(good).is_empty() or game.reserved_slots().any(func(slot: int) -> bool: return game.reserved_good(slot) == good):
			return false
		if order.is_stacked():
			return true
		missing = true
	return missing


## Was auf der Gabel ist, an diesen Platz stellen.
static func _put_there(text: String, spot: Vector3, good: StringName, vehicle: Vehicle) -> Dictionary:
	var down := _step(text, spot, 1.5, good, &"abstellen", "absetzen")
	# Die Taste erst am Platz, und nie am Fach: Dort käme die Palette gleich wieder hinein.
	var under := vehicle.load_point() * Vector3(1, 0, 1)
	if under.distance_to(spot) < 2.5 and vehicle.slot_in_reach().is_empty():
		down["key"] = "put_down"
	return down


## Eine angefangene Auftragspalette, die jemand abgesetzt hat.
static func _started(player: Player, open: Array[Order]) -> Pallet:
	return _nearest(player, player.get_tree().get_nodes_in_group("pallets").filter(func(pallet: Pallet) -> bool:
			return pallet.rack == null and pallet.collision_layer != 0 and pallet.staged == null and not _blocks_inbound(pallet) and _is_packed(pallet) and _is_begun(pallet, open))) as Pallet


## Eine fertige eigene Palette, die so nicht zählt: knapp neben ihrer Ladebahn abgestellt, oder am Versandstellplatz,
## solange dort niemand abholt.
static func _stranded(game: Game) -> Dictionary:
	var field: Rect2 = Flow.areas.get(Flow.VERSAND, Rect2())
	var collected := Flow.dispatch and game.flow.hands(Flow.VERLADEN) > 0
	for pallet: Pallet in game.get_tree().get_nodes_in_group("pallets"):
		if pallet.rack or pallet.collision_layer == 0 or pallet.staged or pallet.crates.is_empty() or pallet.fresh or pallet.by_crew:
			continue
		var at := Vector2(pallet.global_position.x, pallet.global_position.z)
		var waits := not collected and field.has_area() and field.grow(0.4).has_point(at)
		if not waits and not range(Hall.outbound_gates().size()).any(func(lane: int) -> bool:
				return Hall.outbound_lane(lane).grow(Balance.LANE_NEAR).has_point(at)):
			continue
		var order := game.finished_order(pallet)
		if order == null:
			continue
		if waits:
			return _step(Words.of("Hier holt niemand ab: selbst zu WA %d bringen") % (order.lane + 1), pallet.global_position, 1.0, &"", &"verladen",
					"WA %d" % (order.lane + 1))
		var lane := Hall.outbound_lane(clampi(order.lane, 0, Hall.outbound_gates().size() - 1))
		if lane.grow(Balance.LANE_NEAR).has_point(at) and Game.lane_at(pallet.global_position, Balance.LANE_SLACK) != order.lane:
			return _step(Words.of("Knapp neben WA %d: auf die Bahn stellen") % (order.lane + 1), pallet.global_position, 1.0, &"", &"verladen", "daneben")
	return {}


## Keine Lagerware? Sortenreine Ware, die nur geschoben oder vom Stapler abgestellt wurde, hat niemand angefangen.
static func _is_packed(pallet: Pallet) -> bool:
	return pallet.begun >= 0.0 or pallet.stack != null or pallet.contents().size() > 1


## Liegt nur darauf, was einer der Aufträge will, und hat es nicht das Personal gepackt?
static func _is_begun(pallet: Pallet, open: Array[Order]) -> bool:
	if pallet.fresh or pallet.by_crew or pallet.crates.is_empty():
		return false
	var there := pallet.contents()
	return open.any(func(order: Order) -> bool:
			return not is_stock(pallet, order) and there.keys().all(func(good: StringName) -> bool: return there[good] <= order.lines.get(good, 0)))


## Angebrochene Ware auf der Gabel, während der Auftrag schon auf einem anderen Fahrzeug weiter ist: Die wird eingelagert.
static func _is_spare(player: Player, open: Array[Order], pallet: Pallet) -> bool:
	return pallet.stack == null and pallet.contents().size() == 1 and player.get_tree().get_nodes_in_group("vehicles").any(func(vehicle: Vehicle) -> bool:
			return vehicle != player.vehicle and vehicle.load_pallet != null and vehicle.load_pallet.crates.size() > pallet.crates.size() and _is_begun(vehicle.load_pallet, open))


## Ein freies Stück Hallenboden, auf dem eine Palette niemandem im Weg steht. Gesucht wird selten, der Ort hält bis dahin.
static func _aside(game: Game, vehicle: Vehicle) -> Vector3:
	return _asked("abseits", [vehicle, vehicle.load_pallet], func() -> Vector3:
		var planner: Planner = game.get_node("Planner")
		var area := Hall.room_rect().grow(-2.5)
		var best := Vector3.INF
		for x in range(int(area.position.x), int(area.end.x), 2):
			for z in range(int(area.position.y), int(area.end.y), 2):
				var at := Vector3(x, 0, z)
				if at.distance_squared_to(vehicle.global_position) < best.distance_squared_to(vehicle.global_position) and planner.problem(&"boden", at, 0.0) == "":
					best = at
		return best)


## Packt das Personal alles, bleibt das Einlagern: frische Palette holen und in ein freies Fach stellen.
static func _store(game: Game) -> Dictionary:
	var player := game.player
	var carrier := _carrier(player)
	if carrier and not carrier.load_pallet.crates.is_empty():
		# Selbst gepackt und wenig drauf: wartet auf den nächsten Auftrag, nicht auf ein Fach.
		# Packt das Personal alles, drängt nichts.
		var idle := game.orders.all(func(order: Order) -> bool: return order.helper >= 0)
		if idle and not carrier.load_pallet.fresh and carrier.load_pallet.crates.size() < Goods.per_pallet(carrier.load_pallet.crates[0]) / 2:
			return {}
		if player.vehicle != carrier:
			return _step(Words.of("Palette einlagern: auf %s") % Words.onto(carrier.title), carrier.global_position, 1.2, &"", _sign_of(carrier))
		var place := _free_place(carrier, _aimed)
		_aimed = place
		if place == Vector3.INF:
			var spot := _aside(game, carrier)
			if spot == Vector3.INF:
				return {}
			var aside := _step("Kein Fach frei: hier zur Seite stellen", spot, 1.5, &"", &"abstellen", "absetzen")
			aside["key"] = "put_down"
			return aside
		var ready := not carrier.slot_in_reach().is_empty()
		var pay := "+" + Ui.euro(game.storing_pay()) if carrier.load_pallet.fresh else ""
		var way := _step(Words.of("Hier einlagern" if ready else "Auf den Platz stellen") + (" · " + pay if pay else ""), place, 1.0, &"", &"fach", pay)
		way["ready"] = ready
		return way
	if carrier or player.vehicle and not player.vehicle.has_fork:
		return {}
	var full := game.free_inbound_slots().is_empty()
	var pallet := _to_store(player, full, player.vehicle)
	if pallet == null and full:
		pallet = _to_store(player)
	if pallet == null:
		return {}
	if player.vehicle:
		# Ohne freies Fach nimmt man nur etwas auf, wenn der Wareneingang sonst voll bliebe.
		if _free_place(player.vehicle, Vector3.INF, pallet) == Vector3.INF and not full:
			return {}
		return _step("Palette aufnehmen", pallet.global_position, 1.0, &"", &"palette")
	var truck := _nearest(player, player.get_tree().get_nodes_in_group("vehicles").filter(
			func(vehicle: Vehicle) -> bool: return vehicle.has_fork and _free_place(vehicle, Vector3.INF, pallet) != Vector3.INF))
	return _step(Words.of("Einlagern: %s holen") % Words.inside((truck as Vehicle).title), truck.global_position, 1.2, &"", _sign_of(truck)) if truck else {}


## Das nächste freie Fach, das dieses Fahrzeug erreicht, oder INF. Nur der Stapler hebt über den Boden.
## An kept hält es fest, solange dort frei ist und kein anderes deutlich näher liegt.
static func _free_place(vehicle: Vehicle, kept := Vector3.INF, what: Pallet = null) -> Vector3:
	what = what if what else vehicle.load_pallet
	var best := Vector3.INF
	var least := INF
	for rack: Store in vehicle.get_tree().get_nodes_in_group("stores"):
		if what and not rack.takes(what):
			continue
		for index in rack.slots.size() if vehicle is Forklift else Store.PER_LEVEL:
			if rack.slots[index] == null:
				var at := rack.slot_transform(index).origin
				if at.y > vehicle.fork_max:
					break
				var away := vehicle.global_position.distance_to(at) - (LOYALTY if at == kept else 0.0)
				if away < least and not Shoving.is_covered(vehicle.get_tree(), rack.slot_transform(index)):
					least = away
					best = at
	return best


## Die vier Schritte des ersten Auftrags als Zeichen; der Wegweiser benutzt dieselben.
const FIRST_STEPS: Array[StringName] = [&"bt", &"palette", &"kiste", &"verladen"]


## Wo man beim ersten Auftrag steht: x ist der laufende Schritt aus FIRST_STEPS, y der Anteil, der davon geschafft ist.
static func first_order(game: Game) -> Vector2:
	var player := game.player
	var carrier := _carrier(player)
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


## Das Fahrzeug mit der eigenen Palette: das, worauf man steht, sonst das nächste mit Last.
## Der Stapel, vor dem man schneller mit der Gabel steht: gemessen wird bis ein Stück davor, nicht bis zur Palette.
static func _handiest_stack(hall: Hall, vehicle: Vehicle) -> Vector3:
	var best := Hall.EMPTY_STACK
	var least := INF
	for stack in hall.empty_stacks():
		# An beide kommt man von Osten.
		var away := vehicle.global_position.distance_to(stack.origin + stack.basis.z * STACK_RUN)
		if away < least:
			least = away
			best = stack.origin
	return best


static func _carrier(player: Player) -> Vehicle:
	if player.vehicle:
		return player.vehicle if player.vehicle.load_pallet else null
	var loaded := player.get_tree().get_nodes_in_group("vehicles").filter(func(vehicle: Vehicle) -> bool: return vehicle.load_pallet != null)
	if loaded.size() > 1:
		# Zwischen zwei Fahrzeugen gilt das mit der angefangenen Palette, nicht das mit der leeren, an dem man vorbeigeht.
		var game: Game = player.get_tree().get_first_node_in_group("game")
		var open: Array[Order] = game.orders.filter(func(order: Order) -> bool: return order.helper < 0)
		var begun := loaded.filter(func(vehicle: Vehicle) -> bool: return _is_begun(vehicle.load_pallet, open))
		if begun:
			loaded = loaded.filter(func(vehicle: Vehicle) -> bool: return vehicle in begun or not vehicle.load_pallet.crates.is_empty())
	return _nearest(player, loaded) as Vehicle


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
