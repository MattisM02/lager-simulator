class_name NetFinder
extends Finder
## Suche übers Internet mit Hilfe einer Vermittlung (Matchmaker). Ohne eingetragene Vermittlung gibt es diesen Sucher nicht.

var _server := ""
var _server_port := 0
var _lookup := -1
var _udp := PacketPeerUDP.new()
var _mark := PackedByteArray()
var _line: EnetTransport
var _code := ""
var _seeking := false
var _wait := 0.0
var _named := false
var _done := false
## Gäste, bei denen der Gastgeber noch anklopft: [Adresse, Anschluss, wie oft noch]
var _guests: Array[Array] = []


func _init(server: String, port: int) -> void:
	_server_port = port
	if server.is_valid_ip_address():
		_server = server
	else:
		_lookup = IP.resolve_hostname_queue_item(server, IP.TYPE_IPV4)
	_mark = Crypto.new().generate_random_bytes(NetRules.MARK_LENGTH)
	_udp.bind(0)


func announce(_wanted: String, transport: Transport, _port: int, _seats: Callable) -> void:
	_line = transport as EnetTransport


func seek(code: String, transport: Transport) -> void:
	_line = transport as EnetTransport
	_code = code
	_seeking = true


func poll(delta: float) -> void:
	if _done or not _udp.is_bound():
		return
	if _lookup >= 0:
		var status := IP.get_resolve_item_status(_lookup)
		if status == IP.RESOLVER_STATUS_WAITING:
			return
		_server = IP.get_resolve_item_address(_lookup) if status == IP.RESOLVER_STATUS_DONE else ""
		IP.erase_resolve_item(_lookup)
		_lookup = -1
	if _server == "":
		return
	_wait -= delta
	if _wait <= 0.0:
		_wait = NetRules.FIND_EVERY if _seeking or not _named else NetRules.CODE_LIFE / 3.0
		_line.knock(_server, _server_port, Matchmaker.letter([Matchmaker.KNOCK, _mark]))
		_udp.set_dest_address(_server, _server_port)
		_udp.put_packet(Matchmaker.letter([Matchmaker.ASK, _mark, _code, NetRules.PROTOCOL] if _seeking else [Matchmaker.HOST, _mark, NetRules.PROTOCOL]))
	while not _done and _udp.get_available_packet_count() > 0:
		var message := Matchmaker.unwrap(_udp.get_packet())
		# Die Marke kennt nur die Vermittlung: Fremde können keine Antwort unterschieben.
		if message.size() >= 2 and _udp.get_packet_ip() == _server and message[1] is PackedByteArray and message[1] == _mark:
			_hear(message)
	for guest: Array in _guests.duplicate():
		_line.knock(guest[0], guest[1], Matchmaker.MAGIC.to_ascii_buffer())
		guest[2] -= 1
		if guest[2] <= 0:
			_guests.erase(guest)


func _hear(message: Array) -> void:
	match message[0]:
		Matchmaker.CODE:
			if not _seeking and not _named and NetPack.fits(message, [TYPE_INT, TYPE_PACKED_BYTE_ARRAY, TYPE_STRING]) and NetSession.is_code(message[2]):
				_named = true
				named.emit(message[2])
		Matchmaker.OLD:
			if _seeking:
				_done = true
				refused.emit(&"version")
		Matchmaker.AT:
			if not NetPack.fits(message, [TYPE_INT, TYPE_PACKED_BYTE_ARRAY, TYPE_STRING, TYPE_INT]) \
					or not (message[2] as String).is_valid_ip_address() or message[3] <= 0 or message[3] > 65535:
				return
			if _seeking:
				_done = true
				found.emit(message[2], message[3])
			elif _guests.size() < NetRules.MAX_PLAYERS:
				_guests.append([message[2], message[3], 10])


func stop() -> void:
	if _lookup >= 0:
		IP.erase_resolve_item(_lookup)
		_lookup = -1
	_udp.close()
