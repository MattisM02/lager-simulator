class_name EnetTransport
extends Transport
## Leitung über UDP mit ENet, das in Godot steckt.

const GOODBYE := 1

## Für Proben auf einem Rechner: Sekunden, die jede Nachricht später hinausgeht, und der Anteil, der dabei verloren geht.
static var lag := 0.0
static var loss := 0.0

var _enet := ENetConnection.new()
var _late: Array[Array] = []
## Nummer -> ENetPacketPeer
var _peers := {}
## Nummer -> [still seit, höchstens so lange], in Sekunden. ENet selbst merkt es bis zu doppelt so spät.
var _silent := {}
var _polled := 0
var _next := 1
var _hosts := false
var _open := false


## Horcht. local: nur auf diesem Rechner, für Tests. Gibt den Anschluss zurück oder 0.
func host(port: int, guests: int, local := false) -> int:
	_hosts = true
	# Vorher anklopfen: Einen belegten Anschluss meldet ENet als Fehler der Engine.
	var probe := PacketPeerUDP.new()
	var where := "127.0.0.1" if local else "*"
	if port != 0 and probe.bind(port, where) != OK:
		port = 0
	probe.close()
	# Einer mehr, damit ein Gast zu viel noch hört, dass voll ist.
	_open = _enet.create_host_bound(where, port, guests + 2, 3) == OK
	return _enet.get_local_port() if _open else 0


func join(address: String, port: int) -> bool:
	if not _open:
		_open = _enet.create_host(1, 3) == OK
	if not _open:
		return false
	var peer := _enet.connect_to_host(address, port, 3)
	if peer == null:
		return false
	_peers[0] = peer
	allow_silence(0, NetRules.SILENCE)
	return true


## Schickt ein loses Paket vom selben Anschluss wie das Spiel: So lernt der Router den Weg zurück.
func knock(address: String, port: int, data: PackedByteArray) -> void:
	if not _open:
		_open = _enet.create_host(1, 3) == OK
	if _open:
		_enet.socket_send(address, port, data)


func poll() -> void:
	_take_in()
	_watch_silence()


func _take_in() -> void:
	while _late and _late[0][0] <= Time.get_ticks_usec() / 1e6:
		var letter: Array = _late.pop_front()
		_send_now(letter[1], letter[2], letter[3])
	while _open:
		var event := _enet.service(0)
		var peer: ENetPacketPeer = event[1]
		match event[0]:
			ENetConnection.EVENT_CONNECT:
				var id := 0
				if _hosts:
					id = _next
					_next += 1
					_peers[id] = peer
					allow_silence(id, NetRules.SILENCE)
				joined.emit(id)
			ENetConnection.EVENT_DISCONNECT:
				var id := _number(peer)
				if id >= 0:
					_peers.erase(id)
					_silent.erase(id)
					# Die letzten Worte gehen im Schließen leicht unter, dieses Zeichen reist mit.
					ended = event[2] == GOODBYE
					left.emit(id)
			ENetConnection.EVENT_RECEIVE:
				var data := peer.get_packet()
				got += data.size()
				var id := _number(peer)
				if id >= 0:
					if _silent.has(id):
						_silent[id][0] = 0.0
					received.emit(id, data, event[3])
			_:
				return


func _watch_silence() -> void:
	var now := Time.get_ticks_msec()
	# Hing das eigene Spiel, zählt das nicht als Stille der anderen.
	var step := minf((now - _polled) / 1000.0, 0.25)
	_polled = now
	for id: int in _silent.keys():
		if not _peers.has(id) or (_peers[id] as ENetPacketPeer).get_state() != ENetPacketPeer.STATE_CONNECTED:
			continue
		_silent[id][0] += step
		if _silent[id][0] > _silent[id][1]:
			(_peers[id] as ENetPacketPeer).reset()
			_peers.erase(id)
			_silent.erase(id)
			ended = false
			left.emit(id)


func _number(peer: ENetPacketPeer) -> int:
	var id: Variant = _peers.find_key(peer)
	return id if id != null else -1


func send(peer: int, data: PackedByteArray, lane := SURE) -> void:
	if lag > 0.0 or loss > 0.0:
		if lane == SURE or randf() >= loss:
			_late.append([Time.get_ticks_usec() / 1e6 + lag, peer, data, lane])
		return
	_send_now(peer, data, lane)


func _send_now(peer: int, data: PackedByteArray, lane: int) -> void:
	var to: ENetPacketPeer = _peers.get(peer)
	if to and to.get_state() == ENetPacketPeer.STATE_CONNECTED:
		sent += data.size()
		to.send(lane, data, [ENetPacketPeer.FLAG_RELIABLE, 0, ENetPacketPeer.FLAG_UNSEQUENCED][lane])


func drop(peer: int) -> void:
	if _peers.has(peer):
		(_peers[peer] as ENetPacketPeer).peer_disconnect_later()


func renumber(peer: int, to: int) -> void:
	_peers[to] = _peers[peer]
	_silent[to] = _silent.get(peer, [0.0, NetRules.SILENCE])
	_peers.erase(peer)
	_silent.erase(peer)
	for letter in _late:
		if letter[1] == peer:
			letter[1] = to


func close() -> void:
	if not _open:
		return
	for letter in _late:
		_send_now(letter[1], letter[2], letter[3])
	_late.clear()
	_enet.flush()
	_open = false
	for peer: ENetPacketPeer in _peers.values():
		if peer.is_active():
			peer.peer_disconnect_now(GOODBYE)
	_enet.flush()
	_enet.destroy()
	_peers.clear()


func ping(peer: int) -> float:
	var to: ENetPacketPeer = _peers.get(peer)
	return to.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME) / 1000.0 if to and to.is_active() else 0.0


func origin(peer: int) -> String:
	var to: ENetPacketPeer = _peers.get(peer)
	return to.get_remote_address() if to and to.is_active() else ""


func allow_silence(peer: int, seconds: float) -> void:
	if _peers.has(peer):
		_silent[peer] = [0.0, seconds]
		(_peers[peer] as ENetPacketPeer).set_timeout(0, int(seconds * 1000), int(seconds * 1000))
