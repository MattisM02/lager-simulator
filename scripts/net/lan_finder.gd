class_name LanFinder
extends Finder
## Suche im lokalen Netz: Der Gast ruft den Code in die Runde, nur der passende Gastgeber antwortet.
## Frage: MAGIC, Protokoll (u16), Code. Antwort: MAGIC, 1, Protokoll (u16), freie Plätze (u8), Anschluss (u16), Code.

const MAGIC := &"PNP?"

var _udp := PacketPeerUDP.new()
## Beim Suchen je Netzwerkkarte eine Leitung und wohin sie ruft: [Leitung, Adressen]. Windows schickt einen Rundruf sonst nur
## über eine Karte, und das ist mit VPN oft die falsche.
var _cards: Array[Array] = []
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
	_cards = [[_udp, ["127.0.0.1"] if local else ["127.0.0.1", "255.255.255.255"]]]
	if local:
		return
	for address in own_addresses(false):
		var card := PacketPeerUDP.new()
		if card.bind(0, address) == OK:
			card.set_broadcast_enabled(true)
			_cards.append([card, calls_for(address)])


## Wohin man von dieser Adresse aus ruft. Wie groß das Netz ist, verrät Godot nicht: Darum für die drei üblichen Größen.
static func calls_for(address: String) -> Array[String]:
	var part := address.split(".")
	return ["255.255.255.255", "%s.%s.%s.255" % [part[0], part[1], part[2]], "%s.%s.255.255" % [part[0], part[1]], "%s.255.255.255" % part[0]]


## Eigene Adressen, unter denen andere einen erreichen könnten: virtuelle Netze zuerst, dann das eigene Netz. far: auch eine
## öffentliche IPv6. Ohne Karten, die gerade nirgends angeschlossen sind.
static func own_addresses(far := true) -> Array[String]:
	var virtual: Array[String] = []
	var home: Array[String] = []
	var public: Array[String] = []
	for address: String in IP.get_local_addresses():
		if ":" in address:
			# 2000::/3 ist das öffentliche Internet.
			if far and public.is_empty() and address.length() > 4 and address[0] in ["2", "3"]:
				public.append(address)
			continue
		var part := address.split(".")
		var second := int(part[1])
		if part[0] in ["25", "26"] or part[0] == "100" and second >= 64 and second < 128:
			# Hamachi, Radmin, Tailscale
			virtual.append(address)
		elif part[0] == "10" or part[0] == "192" and second == 168 or part[0] == "172" and second >= 16 and second < 32:
			home.append(address)
	return virtual + home + public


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
	for card: Array in _cards if _seeking else [[_udp]]:
		var line: PacketPeerUDP = card[0]
		while line.is_bound() and line.get_available_packet_count() > 0:
			var data := line.get_packet()
			if data.size() < 4 or data.slice(0, 4) != MAGIC.to_ascii_buffer():
				continue
			if _seeking:
				_hear_answer(data, line.get_packet_ip())
			else:
				_answer(data, line.get_packet_ip(), line.get_packet_port())


func _call_out() -> void:
	var question := StreamPeerBuffer.new()
	question.put_data(MAGIC.to_ascii_buffer())
	question.put_u16(NetRules.PROTOCOL)
	question.put_data(_code.to_ascii_buffer())
	for card: Array in _cards:
		for address: String in card[1]:
			for port in NetRules.FIND_PORTS:
				card[0].set_dest_address(address, port)
				card[0].put_packet(question.data_array)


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
	for card in _cards:
		card[0].close()
