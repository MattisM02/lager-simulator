class_name Matchmaker
extends RefCounted
## Die Vermittlung „Code → Adresse“ fürs Internet. Läuft als eigenes Programm (tools/matchmaker.gd) und sieht nie etwas vom Spiel:
## Gastgeber melden sich und bekommen einen Code, Gäste fragen ihn ab, beide erfahren die Adresse des anderen und klopfen
## gleichzeitig an, damit ihre Router die Verbindung durchlassen. Danach reden sie direkt.
## Merkt sich nur Adressen im Arbeitsspeicher, solange sie sich melden. Kein Name, keine Datei, kein Protokoll.
##
## Pakete: MAGIC, dann NetPack-Liste. Hin: [HOST, Marke, Protokoll] [ASK, Marke, Code, Protokoll] vom Steueranschluss, [KNOCK, Marke] vom
## Anschluss des Spiels. Zurück: [CODE, Marke, Code] [AT, Marke, Adresse, Anschluss] [NOBODY, Marke] [OLD, Marke].
## Keine Antwort ist nennenswert länger als die Frage, so taugt die Vermittlung nicht zum Verstärken von Angriffen.

enum { HOST, ASK, KNOCK, CODE, AT, NOBODY, OLD }
const MAGIC := &"PNPV"

var port := 0
var _udp := PacketPeerUDP.new()
## Marke (hex) -> {code, protocol, address, port, left}
var _hosts := {}
## Code -> Marke
var _codes := {}
## Marke -> [Adresse, Anschluss, Zeit bis zum Vergessen]
var _knocks := {}
## Adresse -> [{falscher Code: true}, Zeit bis zum Vergessen]
var _wrong := {}


func open(at: int, local := false) -> bool:
	if _udp.bind(at, "127.0.0.1" if local else "0.0.0.0") != OK:
		return false
	port = _udp.get_local_port()
	return true


func close() -> void:
	_udp.close()


static func letter(message: Array) -> PackedByteArray:
	return MAGIC.to_ascii_buffer() + NetPack.pack(message)


## Die Liste aus dem Paket oder [].
static func unwrap(data: PackedByteArray) -> Array:
	if data.size() < 6 or data.size() > 200 or data.slice(0, 4) != MAGIC.to_ascii_buffer():
		return []
	var parts := NetPack.unpack(data.slice(4))
	return parts[1] if parts[0] and parts[1] is Array and not parts[1].is_empty() and parts[1][0] is int else []


func poll(delta: float) -> void:
	for mark: String in _hosts.keys():
		_hosts[mark].left -= delta
		if _hosts[mark].left <= 0.0:
			_codes.erase(_hosts[mark].code)
			_hosts.erase(mark)
	for list: Dictionary in [_knocks, _wrong]:
		for key: String in list.keys():
			list[key][-1] -= delta
			if list[key][-1] <= 0.0:
				list.erase(key)
	while _udp.get_available_packet_count() > 0:
		var message := unwrap(_udp.get_packet())
		if message:
			_hear(message, _udp.get_packet_ip(), _udp.get_packet_port())


func _hear(message: Array, address: String, from: int) -> void:
	if message.size() < 2 or not message[1] is PackedByteArray or message[1].size() != NetRules.MARK_LENGTH:
		return
	var mark: String = message[1].hex_encode()
	match message[0]:
		KNOCK:
			if _knocks.has(mark) or _knocks.size() < NetRules.MOST_ROUNDS * 2:
				_knocks[mark] = [address, from, NetRules.CODE_LIFE]
		HOST:
			if NetPack.fits(message, [TYPE_INT, TYPE_PACKED_BYTE_ARRAY, TYPE_INT]):
				_register(mark, message[2], address, from)
		ASK:
			if NetPack.fits(message, [TYPE_INT, TYPE_PACKED_BYTE_ARRAY, TYPE_STRING, TYPE_INT]):
				_ask(mark, message[2], message[3], address, from)


func _register(mark: String, protocol: int, address: String, from: int) -> void:
	if not _hosts.has(mark):
		var same := _hosts.values().filter(func(host: Dictionary) -> bool: return host.address == address).size()
		if _hosts.size() >= NetRules.MOST_ROUNDS or same >= NetRules.ROUNDS_PER_ADDRESS:
			return
		var code := NetSession.new_code()
		while _codes.has(code):
			code = NetSession.new_code()
		_codes[code] = mark
		_hosts[mark] = {"code": code, "protocol": protocol, "address": address, "port": from, "left": 0.0}
	var host: Dictionary = _hosts[mark]
	# Vergibt der Router einen neuen Anschluss, gilt der neue.
	host.address = address
	host.port = from
	host.left = NetRules.CODE_LIFE
	_reply(address, from, [CODE, mark.hex_decode(), host.code])


func _ask(mark: String, code: String, protocol: int, address: String, from: int) -> void:
	var tries: Array = _wrong.get(address, [{}, 60.0])
	if tries[0].size() >= NetRules.WRONG_CODES:
		return
	if not _codes.has(code):
		if _wrong.size() < NetRules.MOST_ROUNDS * 2 or _wrong.has(address):
			tries[0][code.left(NetRules.CODE_LENGTH)] = true
			_wrong[address] = tries
		_reply(address, from, [NOBODY, mark.hex_decode()])
		return
	var host_mark: String = _codes[code]
	var host: Dictionary = _hosts[host_mark]
	if host.protocol != protocol:
		_reply(address, from, [OLD, mark.hex_decode()])
		return
	# Erst wenn beide Spielanschlüsse bekannt sind; der Gast fragt ohnehin gleich noch einmal.
	if _knocks.has(mark) and _knocks.has(host_mark):
		_reply(host.address, host.port, [AT, host_mark.hex_decode(), _knocks[mark][0], _knocks[mark][1]])
		_reply(address, from, [AT, mark.hex_decode(), _knocks[host_mark][0], _knocks[host_mark][1]])


func _reply(address: String, to: int, message: Array) -> void:
	_udp.set_dest_address(address, to)
	_udp.put_packet(letter(message))
