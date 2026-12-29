class_name HostRoads
extends Transport
## Beim Host: mehrere Leitungen auf einmal, eine im eigenen Netz und eine übers Internet. Jeder Gast behält eine Nummer,
## gleich über welche er kommt.

var _roads: Array[Transport] = []
## Nummer -> [Leitung, Nummer dort]
var _peers := {}
var _next := 1


func add(road: Transport) -> void:
	_roads.append(road)
	road.joined.connect(func(there: int) -> void:
		var id := _next
		_next += 1
		_peers[id] = [road, there]
		joined.emit(id))
	road.left.connect(func(there: int) -> void:
		var id := _number(road, there)
		if id >= 0:
			_peers.erase(id)
			ended = road.ended
			left.emit(id))
	road.received.connect(func(there: int, data: PackedByteArray, lane: int) -> void:
		var id := _number(road, there)
		if id >= 0:
			received.emit(id, data, lane))


func remove(road: Transport) -> void:
	road.close()
	_roads.erase(road)
	for id: int in _peers.keys():
		if _peers.has(id) and _peers[id][0] == road:
			_peers.erase(id)
			ended = false
			left.emit(id)


func _number(road: Transport, there: int) -> int:
	for id: int in _peers:
		if _peers[id][0] == road and _peers[id][1] == there:
			return id
	return -1


func poll() -> void:
	sent = 0
	got = 0
	for road in _roads.duplicate():
		road.poll()
		sent += road.sent
		got += road.got


func send(peer: int, data: PackedByteArray, lane := SURE) -> void:
	if _peers.has(peer):
		_peers[peer][0].send(_peers[peer][1], data, lane)


func drop(peer: int) -> void:
	if _peers.has(peer):
		_peers[peer][0].drop(_peers[peer][1])


func renumber(peer: int, to: int) -> void:
	_peers[to] = _peers[peer]
	_peers.erase(peer)


func close() -> void:
	for road in _roads:
		road.close()
	_roads.clear()
	_peers.clear()


func ping(peer: int) -> float:
	return _peers[peer][0].ping(_peers[peer][1]) if _peers.has(peer) else 0.0


func origin(peer: int) -> String:
	return _peers[peer][0].origin(_peers[peer][1]) if _peers.has(peer) else ""


func allow_silence(peer: int, seconds: float) -> void:
	if _peers.has(peer):
		_peers[peer][0].allow_silence(_peers[peer][1], seconds)
