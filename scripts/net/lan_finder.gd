class_name LanFinder
extends Finder
## Suche im lokalen Netz: Der Gast ruft den Code in die Runde, nur der passende Gastgeber antwortet.
## Frage: MAGIC, Protokoll (u16), Code. Antwort: MAGIC, 1, Protokoll (u16), freie Plätze (u8), Anschluss (u16), Code.

const MAGIC := &"PNP?"

var _udp := PacketPeerUDP.new()
var _code := ""
var _port := 0
var _seats: Callable
var _seeking := false
var _wait := 0.0
## Nur dieser Rechner, für Tests: So fragt auch keine Firewall nach.
var local := false
## Adresse -> [falsche Codes, Zeit, bis sie verfallen]
var _wrong := {}
var _answered := false


func announce(code: String, _transport: Transport, port: int, seats: Callable) -> void:
	_code = code
	_port = port
	_seats = seats
	for each in NetRules.FIND_PORTS:
		if _udp.bind(each, "127.0.0.1" if local else "0.0.0.0") == OK:
			return
	push_warning("Kein Anschluss für die Suche frei: Im lokalen Netz ist die Runde nicht zu finden")


func seek(code: String, _transport: Transport) -> void:
	_code = code
	_seeking = true
	_wait = 0.0
	_udp.bind(0, "127.0.0.1" if local else "0.0.0.0")
	_udp.set_broadcast_enabled(not local)


func poll(delta: float) -> void:
	if not _udp.is_bound():
		return
	if _seeking and not _answered:
		_wait -= delta
		if _wait <= 0.0:
			_wait = NetRules.FIND_EVERY
			_call_out()
	for address: String in _wrong.keys():
		_wrong[address][1] -= delta
		if _wrong[address][1] <= 0.0:
			_wrong.erase(address)
	while _udp.is_bound() and _udp.get_available_packet_count() > 0:
		var data := _udp.get_packet()
		if data.size() < 4 or data.slice(0, 4) != MAGIC.to_ascii_buffer():
			continue
		if _seeking:
			_hear_answer(data, _udp.get_packet_ip())
		else:
			_answer(data, _udp.get_packet_ip(), _udp.get_packet_port())


func _call_out() -> void:
	var question := StreamPeerBuffer.new()
	question.put_data(MAGIC.to_ascii_buffer())
	question.put_u16(NetRules.PROTOCOL)
	question.put_data(_code.to_ascii_buffer())
	for address: String in ["127.0.0.1"] if local else ["127.0.0.1", "255.255.255.255"]:
		for port in NetRules.FIND_PORTS:
			_udp.set_dest_address(address, port)
			_udp.put_packet(question.data_array)


func _answer(data: PackedByteArray, address: String, port: int) -> void:
	if data.size() != 6 + NetRules.CODE_LENGTH or _wrong.get(address, [0])[0] >= NetRules.WRONG_CODES:
		return
	if data.slice(6) != _code.to_ascii_buffer():
		# Wer im selben Netz einen anderen Gastgeber sucht, fragt öfter mit demselben Code: Der zählt einmal.
		var tries: Array = _wrong.get_or_add(address, [0, 60.0, {}])
		var guess := data.slice(6).hex_encode()
		if not tries[2].has(guess):
			tries[2][guess] = true
			tries[0] += 1
		return
	var reply := StreamPeerBuffer.new()
	reply.put_data(MAGIC.to_ascii_buffer())
	reply.put_u8(1)
	reply.put_u16(NetRules.PROTOCOL)
	reply.put_u8(_seats.call())
	reply.put_u16(_port)
	reply.put_data(_code.to_ascii_buffer())
	_udp.set_dest_address(address, port)
	_udp.put_packet(reply.data_array)


func _hear_answer(data: PackedByteArray, address: String) -> void:
	if _answered or data.size() != 10 + NetRules.CODE_LENGTH or data[4] != 1 or data.slice(10) != _code.to_ascii_buffer():
		return
	_answered = true
	if data.decode_u16(5) != NetRules.PROTOCOL:
		refused.emit(&"version")
	elif data[7] == 0:
		refused.emit(&"voll")
	else:
		found.emit(address, data.decode_u16(8))


func stop() -> void:
	_udp.close()
