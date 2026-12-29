class_name LoopTransport
extends Transport
## Leitung im selben Programm, für Tests: mit Laufzeit, Schwankung und Verlust nach Wunsch, bei gleichem Startwert immer gleich.
## Verloren geht nur, was verloren gehen darf; Sicheres kommt dann später, wie auf einer echten Leitung.

## Sekunden je Richtung, dazu bis zu so viel Schwankung, und der Anteil verlorener Pakete.
var delay := 0.0
var jitter := 0.0
var loss := 0.0
## Uhr der Leitung; ohne eigene läuft sie mit jedem poll() ein Sechzigstel weiter.
var time := 0.0

var _peers := {}
var _mail: Array[Array] = []
var _dice := RandomNumberGenerator.new()
var _next := 1
var _sure_until := {}


static func pair(host: LoopTransport) -> LoopTransport:
	var guest := LoopTransport.new()
	var id := host._next
	host._next += 1
	guest._dice.seed = id
	for each in [[host, id, guest, 0], [guest, 0, host, id]]:
		(each[0] as LoopTransport)._peers[each[1]] = [weakref(each[2]), each[3]]
	guest.delay = host.delay
	guest.jitter = host.jitter
	guest.loss = host.loss
	host._mail.append([0.0, &"joined", id, PackedByteArray(), SURE])
	guest._mail.append([0.0, &"joined", 0, PackedByteArray(), SURE])
	return guest


func poll() -> void:
	time += 1.0 / 60.0
	var due := _mail.filter(func(letter: Array) -> bool: return letter[0] <= time)
	_mail = _mail.filter(func(letter: Array) -> bool: return letter[0] > time)
	due.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for letter: Array in due:
		match letter[1]:
			&"joined":
				joined.emit(letter[2])
			&"left", &"bye":
				if _peers.erase(letter[2]):
					ended = letter[1] == &"bye"
					left.emit(letter[2])
			_:
				got += letter[3].size()
				received.emit(letter[2], letter[3], letter[4])


func send(peer: int, data: PackedByteArray, lane := SURE) -> void:
	_post(peer, &"data", data, lane)


func _post(peer: int, what: StringName, data: PackedByteArray, lane: int) -> void:
	if not _peers.has(peer):
		return
	var other := (_peers[peer][0] as WeakRef).get_ref() as LoopTransport
	if other == null:
		return
	sent += data.size()
	var away := delay + _dice.randf() * jitter
	if _dice.randf() < loss:
		if lane != SURE:
			return
		# Noch einmal schicken kostet einmal hin und her.
		away += 2.0 * delay + 0.05
	var at := other.time + away
	if lane == SURE:
		at = maxf(at, _sure_until.get(peer, 0.0) + 0.00001)
		_sure_until[peer] = at
	other._mail.append([at, what, _peers[peer][1], data, lane])


func drop(peer: int) -> void:
	_post(peer, &"left", PackedByteArray(), SURE)
	_mail.append([time + delay, &"left", peer, PackedByteArray(), SURE])


func renumber(peer: int, to: int) -> void:
	_peers[to] = _peers[peer]
	_peers.erase(peer)
	((_peers[to][0] as WeakRef).get_ref() as LoopTransport)._peers[_peers[to][1]][1] = to
	# Was unter der alten Nummer noch unterwegs war, kommt nicht mehr an.
	_mail = _mail.filter(func(letter: Array) -> bool: return letter[2] != to)
	for letter in _mail:
		if letter[2] == peer:
			letter[2] = to


func close() -> void:
	for peer: int in _peers:
		_post(peer, &"bye", PackedByteArray(), SURE)
	_peers.clear()


## Wie ein Absturz: Die Gegenseite merkt nur, dass nichts mehr kommt.
func cut() -> void:
	for peer: int in _peers:
		_post(peer, &"left", PackedByteArray(), SURE)
	_peers.clear()


func ping(_peer: int) -> float:
	return 2.0 * delay + jitter


func origin(peer: int) -> String:
	return "loop%d" % peer
