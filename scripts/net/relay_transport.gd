class_name RelayTransport
extends Transport
## Leitung übers Internet: Alles geht über den eigenen Dienst (dienst/) bei Cloudflare, der es nur weiterreicht. So braucht
## niemand eine Portfreigabe, und Mitspieler erfahren ihre Adressen nicht. Weil jede Nachricht vom Tageskontingent abgeht,
## wird gesammelt und höchstens RELAY_RATE mal je Sekunde geschickt. Von LATEST geht dabei nur das Neueste mit.
##
## Brief: [Art u8][Länge u32][Inhalt] … Beim Host steht je Gast [Nummer u8][Länge u32] davor.

## Beim Host: Die Runde ist unter diesem Code offen.
signal opened(code: String)
signal closed(reason: StringName)

## Neben den drei Arten aus Transport: Lebenszeichen, Frage nach der Laufzeit und die Antwort darauf.
enum { ALIVE = 9, PING, PONG }

## Warum die Leitung zu ist, wie im Dienst: code, version, voll, ausgelastet, besetzt, oft, weg, ende, leer, raus, viel; offline = nie verbunden.
var why := &""
## So viele Briefe gingen seit dem Start hinaus, zum Messen: Die zählt der Dienst.
static var letters := 0

var _ws: WebSocketPeer
var _server := ""
var _version := ""
var _code := ""
var _key := ""
var _hosts := false
var _over := false
var _was_open := false
var _ready := false
## Nummer -> [[Art, Inhalt], …], was als Nächstes hinausgeht.
var _out := {}
## Nummer -> [still seit, höchstens so lange]
var _silent := {}
## Nummer -> Laufzeit hin und zurück (s)
var _pings := {}
var _asked := 0
var _polled := 0
var _last := 0
## Beim Host nach einem Abriss: wann der nächste Versuch kommt, und bis wann es sich lohnt.
var _again := 0
var _give_up := 0


func host(server: String, version: String, wanted: String) -> void:
	_hosts = true
	_server = server
	_version = version
	_code = wanted
	_dial()


func join(server: String, version: String, code: String) -> void:
	_server = server
	_version = version
	_code = code
	_dial()


func _dial() -> void:
	_ws = WebSocketPeer.new()
	_ws.inbound_buffer_size = 1 << 22
	_ws.outbound_buffer_size = 1 << 22
	_ws.max_queued_packets = 4096
	# Der Dienst antwortet darauf von selbst und wacht dafür nicht auf.
	_ws.heartbeat_interval = 5.0
	_was_open = false
	_ready = false
	var way := "/hosten?v=%s&code=%s&key=%s" % [_version.uri_encode(), _code, _key] if _hosts else "/runde/%s?v=%s" % [_code, _version.uri_encode()]
	if _ws.connect_to_url(_server + way) != OK:
		_end(&"offline")


func is_ready() -> bool:
	return _ready


func poll() -> void:
	if _over or _ws == null:
		return
	var now := Time.get_ticks_msec()
	if _again:
		if now >= _again:
			_again = 0
			_dial()
		return
	_ws.poll()
	var state := _ws.get_ready_state()
	if state == WebSocketPeer.STATE_OPEN:
		_was_open = true
	while not _over and _ws.get_available_packet_count() > 0:
		var data := _ws.get_packet()
		got += data.size()
		if _ws.was_string_packet():
			_hear(data.get_string_from_utf8())
		else:
			_open_letter(data)
	if _over:
		return
	if state == WebSocketPeer.STATE_CLOSED:
		# Kommt der Grund zusammen mit dem Ende an, steht er nur noch hier.
		if _ws.get_close_code() == 4000 and _ws.get_close_reason():
			_shut(StringName(_ws.get_close_reason()))
		else:
			_torn()
		return
	_watch(now)
	if _ready and not _over and now - _last >= 1000.0 / NetRules.RELAY_RATE:
		if now - _last > NetRules.RELAY_ALIVE * 1000.0:
			for peer: int in _silent:
				_out.get_or_add(peer, []).append([ALIVE, PackedByteArray()])
		if _out:
			# Reist mit, was ohnehin hinausgeht: Das kostet keine Nachricht.
			if now - _asked > 2000:
				_asked = now
				var stamp := PackedByteArray([0, 0, 0, 0])
				stamp.encode_u32(0, now & 0x7fffffff)
				for peer: int in _silent:
					_out.get_or_add(peer, []).append([PING, stamp])
			_flush()


func _hear(text: String) -> void:
	# Als Objekt gelesen, meldet Unsinn keinen Fehler der Engine.
	var reader := JSON.new()
	if reader.parse(text) != OK or not reader.data is Dictionary:
		return
	var message: Dictionary = reader.data
	match message.get("t"):
		"offen":
			_code = str(message.get("code", ""))
			_key = str(message.get("key", ""))
			_give_up = 0
			_ready = true
			opened.emit(_code)
		"da":
			_ready = true
			_meet(0)
		"kommt":
			_meet(int(message.get("n", 0)))
		"geht":
			_lose(int(message.get("n", 0)), message.get("ende") == true)
		"zu":
			_shut(StringName(str(message.get("grund", ""))))


func _shut(reason: StringName) -> void:
	if _hosts and reason in [&"weg", &"viel", &"ersetzt"]:
		_torn()
	else:
		_end(reason)


func _meet(peer: int) -> void:
	_silent[peer] = [0.0, NetRules.SILENCE]
	joined.emit(peer)


func _lose(peer: int, politely: bool) -> void:
	_out.erase(peer)
	if _silent.erase(peer):
		ended = politely
		left.emit(peer)


func _open_letter(data: PackedByteArray) -> void:
	var from := 0
	var i := 0
	if _hosts:
		if data.is_empty():
			return
		from = data[0]
		i = 1
	if not _silent.has(from):
		return
	_silent[from][0] = 0.0
	while i + 5 <= data.size():
		var lane := data[i]
		var size := data.decode_u32(i + 1)
		i += 5
		if size > data.size() - i:
			return
		if lane <= VOICE:
			received.emit(from, data.slice(i, i + size), lane)
		elif lane == PING and size == 4:
			_out.get_or_add(from, []).append([PONG, data.slice(i, i + 4)])
		elif lane == PONG and size == 4:
			_pings[from] = ((Time.get_ticks_msec() & 0x7fffffff) - data.decode_u32(i)) / 1000.0
		i += size
		# Beim Zuhören kann die Leitung zugehen.
		if _over or not _silent.has(from):
			return


## Merkt, wenn jemand verstummt, bevor es der Dienst merkt.
func _watch(now: int) -> void:
	var step := minf((now - _polled) / 1000.0, 0.25)
	_polled = now
	for peer: int in _silent.keys():
		_silent[peer][0] += step
		if _silent[peer][0] > _silent[peer][1]:
			if _hosts:
				drop(peer)
				_lose(peer, false)
			else:
				_torn()
				return


## Die Leitung riss. Ein Gast ist draußen und versucht es neu, der Host holt sich seinen Code zurück.
func _torn() -> void:
	if not _hosts or _key == "":
		_end(&"weg" if _was_open else &"offline")
		return
	var now := Time.get_ticks_msec()
	if _give_up == 0:
		_give_up = now + int(NetRules.KEEP_SEAT * 1000)
	_ready = false
	_ws.close()
	for peer: int in _silent.keys():
		_lose(peer, false)
	if now > _give_up:
		_end(&"offline")
	else:
		# Immer seltener, sonst hält der Dienst es für Durchprobieren.
		var down := NetRules.KEEP_SEAT - (_give_up - now) / 1000.0
		_again = now + int(clampf(down, NetRules.RELAY_AGAIN, NetRules.RELAY_AGAIN_MOST) * 1000)


func _end(reason: StringName) -> void:
	if _over:
		return
	_over = true
	_ready = false
	why = reason
	_ws.close()
	_ws.poll()
	var peers := _silent.keys()
	if peers.is_empty() and not _hosts:
		# Kam nie jemand zustande, heißt das trotzdem: weg.
		_silent[0] = []
		peers = [0]
	for peer: int in peers:
		_lose(peer, reason == &"ende")
	closed.emit(reason)


func send(peer: int, data: PackedByteArray, lane := SURE) -> void:
	if not _silent.has(peer) or _over:
		return
	var post: Array = _out.get_or_add(peer, [])
	if lane == LATEST:
		post.assign(post.filter(func(letter: Array) -> bool: return letter[0] != LATEST))
	post.append([lane, data])


func _flush() -> void:
	# Stockt die Leitung, bleibt liegen, was ohnehin gleich überholt ist.
	var stuck := _ws.get_current_outbound_buffered_amount() > NetRules.RELAY_STUCK
	var letter := StreamPeerBuffer.new()
	for peer: int in _out:
		var part := StreamPeerBuffer.new()
		for entry: Array in _out[peer]:
			if stuck and entry[0] in [LATEST, VOICE]:
				continue
			part.put_u8(entry[0])
			part.put_u32(entry[1].size())
			part.put_data(entry[1])
		if part.get_size() == 0:
			continue
		if _hosts:
			letter.put_u8(peer)
			letter.put_u32(part.get_size())
		letter.put_data(part.data_array)
	_out.clear()
	if letter.get_size() == 0 or _ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	_last = Time.get_ticks_msec()
	_ws.put_packet(letter.data_array)
	sent += letter.get_size()
	letters += 1


func drop(peer: int) -> void:
	if _hosts and _ready:
		# Erst die letzten Worte, dann die Tür.
		_flush()
		if _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
			_ws.send_text(JSON.stringify({"t": "raus", "n": peer}))


func close() -> void:
	if _over:
		return
	_over = true
	if _ready:
		_flush()
	_ws.close(1000, "ende")
	# Kurz warten, bis der Abschied angekommen ist: Reißt die Leitung vorher ab, hielten die anderen es für einen Fehler.
	for i in 60:
		_ws.poll()
		if _ws.get_ready_state() == WebSocketPeer.STATE_CLOSED:
			break
		OS.delay_msec(5)


func ping(peer: int) -> float:
	return _pings.get(peer, 0.0)


func origin(peer: int) -> String:
	return "online %d" % peer


func allow_silence(peer: int, seconds: float) -> void:
	if _silent.has(peer):
		_silent[peer] = [0.0, seconds]
