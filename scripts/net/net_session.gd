class_name NetSession
extends Node
## Eine gemeinsame Runde, beim Gastgeber wie beim Gast. Hängt an der Wurzel und überlebt, dass die Szene neu lädt.
## Der Gastgeber führt die Welt (HostWorld), Gäste spiegeln sie und schicken Wünsche (GuestWorld).
## Ohne Runde ist current null, und nichts hiervon läuft.

## Leute kamen oder gingen, oder der Gast ist einen Schritt weiter.
signal changed
## Der Beitritt ging nicht, mit dem Grund zum Anzeigen.
signal failed(text: String)

enum Stage { SEARCH, CONNECT, LOAD, PLAY }
## Nachrichten. Vom Gast: HELLO, READY, POSE, WISH. Vom Gastgeber: NO, WELCOME, WORLD, MOVES, EVENT, PLACE, WAIT. Beide: VOICE.
enum { HELLO, READY, POSE, WISH, NO, WELCOME, WORLD, MOVES, EVENT, PLACE, WAIT, VOICE }

const REASONS := {
	&"code": "Code nicht gefunden · Hat der Host online geöffnet?", &"netz": "Keine Runde in deinem Netz gefunden",
	&"offline": "Online gerade nicht erreichbar", &"ausgelastet": "Online heute ausgelastet", &"besetzt": "Online ist gerade alles voll",
	&"oft": "Zu viele Versuche, warte eine Minute", &"leer": "Online geschlossen, weil lange niemand kam",
	&"voll": "Die Runde ist voll", &"version": "Verschiedene Versionen · Ihr braucht beide dieselbe",
	&"weg": "Der Host ist nicht zu erreichen", &"ende": "Der Host hat die Runde beendet", &"abbruch": "Verbindung zum Host verloren",
	&"raus": "Der Host hat dich entfernt",
}
const MAIN := "res://scenes/main.tscn"
const NAMES_PATH := "user://mehrspieler.cfg"

static var current: NetSession
## Warum die letzte Runde endete, einmal auf dem Titelbild zu lesen.
static var notice := ""
## Nur dieser Rechner, für Tests und Werkzeuge.
static var local := false
## Hier steht der eigene Name; Tests und Werkzeuge nehmen "" und speichern nichts.
static var name_path := NAMES_PATH
## Adresse des Online-Diensts; leer: nur eigenes Netz.
static var relay := NetRules.RELAY
## Für Proben auf einem Rechner: nicht im eigenen Netz suchen, sonst fände man sich dort zuerst.
static var only_online := false

## Die Leitung riss mitten im Spiel: Das Titelbild versucht es von selbst noch einmal.
static var lost := false
## Der eigene Platz in der letzten Runde: [Code, Schlüssel, Uhrzeit]. Damit findet der Gastgeber jemanden wieder, der herausflog.
static var _seat := ["", "", 0.0]

const ENOUGH := "Davon ist genug auf der Palette"

var hosts := false
var code := ""
var my_name := ""
## Nummer -> Name. 0 ist der Gastgeber.
var people := {}
var me := 0
var stage := Stage.SEARCH
var transport: Transport
## Läuft mit der Physik und geht mit jeder Bewegung über die Leitung.
var clock := 0.0
## Womit der Gast seine Welt lädt.
var snapshot := {}
var world: Node
var voice: Voice
var port := 0
## Worauf jemand zeigt: Nummer -> {at, node, since}. Zu sehen macht es PointSigns.
var marks := {}
var _greeted := -INF
var together := DayTogether.new(self)
var plans := PlansTogether.new(self)

## Beim Host: &"" = nur im eigenen Netz, &"sucht", &"an", sonst der Grund aus REASONS, warum online nicht (mehr) geht.
var online := &""
var _road: RelayTransport
## Adressen, die der Gast der Reihe nach versucht: [Adresse, Anschluss]
var _ways: Array = []
## Über diese Adressen kam man in die letzte Runde: [Code, Adressen]. Nur im Arbeitsspeicher.
static var _last_ways := ["", []]
var _finders: Array[Finder] = []
var _left := 0.0
var _version := "%d %s" % [NetRules.PROTOCOL, ProjectSettings.get_setting("application/config/version", "")]
## Nummer -> {hello: Zeit bis zum Gruß, rate: übrige Nachrichten, bad: unbrauchbare}
var _lines := {}
var _wrong := {}
## Beim Gast der Schlüssel zum eigenen Platz, beim Gastgeber je Nummer einer.
var _token := ""
var _tokens := {}
## Freigehaltene Plätze: Schlüssel -> {number, name, until, left}; left siehe HostWorld.release.
var _kept := {}
## Wer gerade zurückkommt: Nummer -> was er zurückließ.
var _back := {}
var _closing := false
## Hängt erst im nächsten Bild am Baum, kann aber vorher schon enden.
var _tree: SceneTree


static func is_guest() -> bool:
	return current != null and not current.hosts


## Darf hier nur der Gastgeber ran? Sagt es dem Gast gleich. Vor allem, was in dieser Ausbaustufe noch gesperrt ist.
## So viele Leute arbeiten gerade zusammen, allein 1.
static func hands() -> int:
	return clampi(current.people.size(), 1, Balance.HANDS_INTERVAL.size()) if current else 1


static func refuses() -> bool:
	if not is_guest():
		return false
	if current.world:
		(current.world as GuestWorld).refuse()
	return true


## Öffnet eine Runde für das laufende Lager.
static func open(tree: SceneTree, who: String, line: Transport = null) -> NetSession:
	var session := NetSession.new()
	session.hosts = true
	session.stage = Stage.PLAY
	session.my_name = clean_name(who)
	session.people = {0: session.my_name}
	session.code = new_code()
	session._start(tree)
	if line:
		session._use(line)
		return session
	var enet := EnetTransport.new()
	session.port = enet.host(NetRules.GAME_PORT, NetRules.MAX_PLAYERS - 1, local)
	var roads := HostRoads.new()
	roads.add(enet)
	session._use(roads)
	session._announce()
	return session


## Macht die eigene Runde auch übers Internet auf. Das tut nur der Host selbst, nie das Spiel von allein.
func go_online() -> void:
	if not hosts or relay == "" or online in [&"sucht", &"an"] or not transport is HostRoads:
		return
	online = &"sucht"
	_road = RelayTransport.new()
	_road.opened.connect(func(given: String) -> void:
		online = &"an"
		if code != given:
			code = given
			_announce()
		changed.emit())
	_road.closed.connect(func(reason: StringName) -> void:
		online = reason if REASONS.has(reason) else &"offline"
		say("Online: %s", tr(REASONS[online]))
		changed.emit())
	(transport as HostRoads).add(_road)
	_road.host(relay, _version, code)
	changed.emit()


## Sagt im eigenen Netz an, unter welchem Code die Runde zu finden ist.
func _announce() -> void:
	for finder in _finders:
		finder.stop()
	_finders.clear()
	if only_online:
		return
	_add_finders()
	for finder in _finders:
		finder.announce(code, transport, port, _seats)


## Sucht den Gastgeber zu diesem Code und tritt bei: erst im eigenen Netz, dann online. Mit ways direkt an diese Adressen.
## Klappt es, lädt die Szene als Gast neu.
static func join(tree: SceneTree, to_code: String, who: String, line: Transport = null, ways: Array = []) -> NetSession:
	var session := NetSession.new()
	session.my_name = clean_name(who)
	session.code = to_code
	session._token = saved_seat()[1] if saved_seat()[0] == to_code else ""
	session._left = NetRules.FIND_TIME
	session._start(tree)
	if line:
		session.stage = Stage.CONNECT
		session._left = NetRules.JOIN_TIME
		session._use(line)
		return session
	if ways.is_empty() and _last_ways[0] == to_code:
		ways = _last_ways[1]
	_last_ways = [to_code, ways]
	var enet := EnetTransport.new()
	session._use(enet)
	session._ways = ways.duplicate()
	if session._ways:
		session._try_next_way()
		return session
	if only_online:
		session._join_online()
		return session
	session._add_finders()
	for finder in session._finders:
		finder.found.connect(func(address: String, at: int) -> void:
			if session.stage == Stage.SEARCH:
				session._ways = [[address, at]]
				session._try_next_way())
		finder.refused.connect(session.fail)
		finder.seek(to_code, enet)
	return session


func _try_next_way() -> void:
	var way: Array = _ways.pop_front()
	stage = Stage.CONNECT
	_left = NetRules.ADDRESS_TIME if _ways else NetRules.JOIN_TIME
	(transport as EnetTransport).join(way[0], way[1])


func _join_online() -> void:
	for finder in _finders:
		finder.stop()
	_finders.clear()
	var old := transport
	old.joined.disconnect(_on_joined)
	old.left.disconnect(_on_left)
	old.received.disconnect(_on_received)
	old.close()
	stage = Stage.CONNECT
	_left = NetRules.JOIN_TIME
	_road = RelayTransport.new()
	_use(_road)
	_road.join(relay, _version, code)


## Liest Adressen und Code aus einem eingefügten Text: „192.0.2.7:47810 123456“, auch IPv6 und mehrere hintereinander.
static func read_way(text: String) -> Dictionary:
	var ways := []
	var found := ""
	for word: String in text.strip_edges().replace("\n", " ").replace(",", " ").left(400).split(" ", false):
		var address := word
		var at := NetRules.GAME_PORT
		if word.begins_with("["):
			address = word.get_slice("]", 0).trim_prefix("[")
			if "]:" in word:
				at = word.get_slice("]:", 1).to_int()
		elif word.count(":") == 1:
			address = word.get_slice(":", 0)
			at = word.get_slice(":", 1).to_int()
		if is_code(word):
			found = word
		elif address.is_valid_ip_address() and at > 0 and at < 65536 and ways.size() < NetRules.MOST_ADDRESSES:
			ways.append([address, at])
	return {"ways": ways, "code": found}


## Adressen dieses Rechners mit Code, zum Einfügen beim Gast. Sie sind persönlich: nur auf Klick kopieren, nie zeigen.
func way_text() -> String:
	var words := []
	for address in LanFinder.own_addresses():
		words.append(("[%s]:%d" if ":" in address else "%s:%d") % [address, port])
	return " ".join(words.slice(0, NetRules.MOST_ADDRESSES) + [code])


static func new_code() -> String:
	var result := ""
	var dice := Crypto.new().generate_random_bytes(NetRules.CODE_LENGTH * 2)
	for i in NetRules.CODE_LENGTH:
		result += str(dice.decode_u16(i * 2) % 10)
	return result


static func is_code(text: String) -> bool:
	return text.length() == NetRules.CODE_LENGTH and Array(text.split("")).all(func(sign: String) -> bool: return sign >= "0" and sign <= "9")


## Kurz, eine Zeile, ohne Steuerzeichen.
static func clean_name(text: String) -> String:
	var result := ""
	for sign in text.strip_edges().left(NetRules.NAME_LENGTH * 2):
		if sign.unicode_at(0) >= 32 and sign.unicode_at(0) != 127:
			result += sign
	result = result.strip_edges().left(NetRules.NAME_LENGTH)
	return result if result else Words.of("Kolli")


static func saved_name() -> String:
	var file := ConfigFile.new()
	return clean_name(str(file.get_value("ich", "name", ""))) if name_path and file.load(name_path) == OK else clean_name("")


static func save_name(text: String) -> void:
	if name_path:
		_keep("ich", "name", clean_name(text))


## Welches Mikrofon zuletzt gewählt war. Ob es an ist, wird nie gemerkt.
static func saved_device() -> String:
	var file := ConfigFile.new()
	return str(file.get_value("stimme", "mikrofon", "")) if name_path and file.load(name_path) == OK else ""


static func save_device(title: String) -> void:
	if name_path:
		_keep("stimme", "mikrofon", title)


## Die Runde, aus der man herausflog, auch nach einem Absturz des Spiels. Leer, wenn es keine gibt oder sie zu lange her ist.
static func saved_seat() -> Array:
	if _seat[0] == "" and name_path:
		var file := ConfigFile.new()
		if file.load(name_path) == OK:
			_seat = [str(file.get_value("platz", "code", "")), str(file.get_value("platz", "schluessel", "")), str(file.get_value("platz", "zeit", "0")).to_float()]
	return _seat if is_code(_seat[0]) and absf(Time.get_unix_time_from_system() - _seat[2]) < NetRules.KEEP_SEAT else ["", "", 0.0]


static func _save_seat(to_code: String, token: String) -> void:
	_seat = [to_code, token, Time.get_unix_time_from_system()]
	if name_path:
		_keep("platz", "code", to_code)
		_keep("platz", "schluessel", token)
		_keep("platz", "zeit", str(_seat[2]))


static func _keep(section: String, key: String, value: String) -> void:
	var file := ConfigFile.new()
	file.load(name_path)
	file.set_value(section, key, value)
	file.save(name_path)


func _start(tree: SceneTree) -> void:
	if current:
		current.close()
	current = self
	_tree = tree
	name = "NetSession"
	process_mode = PROCESS_MODE_ALWAYS
	# Vor Fahrzeugen und Figuren: Was angekommen ist, gilt schon in diesem Schritt.
	process_physics_priority = -10
	Voice.device = saved_device()
	# Jede Runde beginnt mit stummem Mikrofon, auch nach einem Abriss: Einschalten ist immer eine eigene Handlung.
	Voice.mode = Voice.Mode.OFF
	voice = Voice.new(self)
	add_child(voice)
	tree.root.add_child.call_deferred(self)


func _use(line: Transport) -> void:
	transport = line
	line.joined.connect(_on_joined)
	line.left.connect(_on_left)
	line.received.connect(_on_received)


func _add_finders() -> void:
	var lan := LanFinder.new()
	lan.local = local
	_finders.append(lan)


func _seats() -> int:
	return NetRules.MAX_PLAYERS - people.size()


func _physics_process(delta: float) -> void:
	clock += delta
	for finder in _finders:
		finder.poll(delta)
	if _closing:
		return
	transport.poll()
	if _closing:
		return
	if hosts:
		_watch_lines(delta)
	elif stage != Stage.PLAY and stage != Stage.LOAD:
		_left -= delta
		if stage == Stage.SEARCH and relay and _left < NetRules.FIND_TIME - NetRules.LAN_FIRST:
			_join_online()
		elif _left <= 0.0 and _ways:
			_try_next_way()
		elif _left <= 0.0:
			fail(&"netz" if stage == Stage.SEARCH else &"offline" if _road and not _road.is_ready() else &"weg")


## Wer sich nicht vorstellt, fliegt; wer zu viel schickt, wartet.
func _watch_lines(delta: float) -> void:
	for peer: int in _lines.keys():
		var line: Dictionary = _lines[peer]
		line.rate = minf(line.rate + NetRules.GUEST_RATE * delta, NetRules.GUEST_RATE)
		if not people.has(peer) and line.hello > 0.0:
			line.hello -= delta
			if line.hello <= 0.0:
				transport.drop(peer)
	for token: String in _kept.keys():
		if _kept[token].until < clock:
			_kept.erase(token)
	for address: String in _wrong.keys():
		_wrong[address][1] -= delta
		if _wrong[address][1] <= 0.0:
			_wrong.erase(address)


## Die Szene ist da: Ab jetzt hängt die Welt an der Leitung.
func attach(game: Game) -> void:
	world = HostWorld.new(self, game) if hosts else GuestWorld.new(self, game)
	game.add_child(world)
	game.player.put_limit = func(pallet: Pallet, good: StringName) -> int:
		var room := Guide.room_on(game, pallet, good, game.player.carried)
		if room == 0:
			game.message.emit(ENOUGH)
		return room
	if hosts:
		# Gäste einer Runde, deren Lager neu lädt (Umzug), laden mit.
		for peer: int in people:
			if peer != 0:
				_welcome(peer)


func detach(from: Node) -> void:
	if world != from:
		return
	world = null
	if hosts and not _closing:
		for peer: int in people:
			tell(peer, [WAIT])
		transport.poll()


## Zu mehreren kommt nie mehr auf eine Auftragspalette, als bestellt ist: Greifen zwei im selben Augenblick, gilt der erste.
static func is_enough(game: Game, pallet: Pallet, good: StringName) -> bool:
	return current != null and Guide.room_on(game, pallet, good, []) == 0


# --- Senden -------------------------------------------------------------------------------------


func tell(peer: int, message: Array, lane := Transport.SURE) -> void:
	if peer != me or not hosts:
		transport.send(peer, NetPack.pack(message), lane)


# --- Leitung ------------------------------------------------------------------------------------


func _on_joined(peer: int) -> void:
	if hosts:
		_lines[peer] = {"hello": NetRules.JOIN_TIME, "rate": NetRules.GUEST_RATE, "bad": 0}
	else:
		tell(0, [HELLO, _version, code, my_name, _token])


func _on_left(peer: int) -> void:
	if not hosts:
		if stage == Stage.CONNECT and _ways:
			_try_next_way()
			return
		if _road and _road.why and _road.why != &"weg":
			fail(_road.why)
			return
		fail(&"ende" if transport.ended else &"weg" if stage == Stage.CONNECT else &"abbruch")
		return
	_lines.erase(peer)
	voice.forget(peer)
	marks.erase(peer)
	together.forget(peer)
	plans.forget(peer)
	if people.has(peer):
		var gone := _let_go(peer, not transport.ended)
		say("%s ist gegangen", gone)
		changed.emit()


## Nimmt jemanden aus der Runde und nennt den Namen. keeps: Der Platz bleibt eine Weile frei, falls nur die Leitung riss.
func _let_go(peer: int, keeps: bool) -> String:
	var gone: String = people[peer]
	people.erase(peer)
	var left := (world as HostWorld).release(peer) if world else {}
	if keeps and _tokens.has(peer):
		_kept[_tokens[peer]] = {"number": peer, "name": gone, "until": clock + NetRules.KEEP_SEAT, "left": left}
	_tokens.erase(peer)
	return gone


## Alle lesen es, jeder in seiner Sprache.
func say(text: String, who: String) -> void:
	if world:
		(world as HostWorld).announce(text, who)


func _on_received(peer: int, data: PackedByteArray, _lane: int) -> void:
	if hosts:
		_hear_guest(peer, data)
	else:
		var parts := NetPack.unpack(data)
		if parts[0] and parts[1] is Array and not parts[1].is_empty():
			_hear_host(parts[1])


func _hear_guest(peer: int, data: PackedByteArray) -> void:
	var line: Dictionary = _lines.get(peer, {})
	if line.is_empty() or line.bad >= NetRules.MOST_BAD:
		return
	line.rate -= 1.0
	if line.rate < 0.0:
		_scold(peer)
		return
	var parts := NetPack.unpack(data) if data.size() <= NetRules.GUEST_BYTES else [false, null]
	var message: Array = parts[1] if parts[0] and parts[1] is Array else []
	if message.is_empty() or not message[0] is int:
		_scold(peer)
	elif not people.has(peer):
		# Ältere Stände schicken weniger mit, sie sollen aber noch hören, woran es liegt.
		if message[0] == HELLO and NetPack.fits(message.slice(0, 4), [TYPE_INT, TYPE_STRING, TYPE_STRING, TYPE_STRING]):
			_greet(peer, message)
		else:
			_scold(peer)
	elif world == null:
		pass
	elif message[0] == VOICE:
		if not voice.hear_guest(peer, message):
			_scold(peer)
	elif not (world as HostWorld).hear(peer, message):
		_scold(peer)


## Unbrauchbares wird übergangen; hört es nicht auf, ist die Leitung zu.
func _scold(peer: int) -> void:
	_lines[peer].bad += 1
	if _lines[peer].bad == NetRules.MOST_BAD:
		_tokens.erase(peer)
		tell(peer, [NO, &"raus"])
		transport.drop(peer)


func _greet(peer: int, message: Array) -> void:
	var tries: Array = _wrong.get_or_add(transport.origin(peer), [0, 60.0])
	var reason := &""
	if tries[0] >= NetRules.WRONG_CODES:
		reason = &"code"
	elif message[1] != _version:
		reason = &"version"
	elif message[2] != code:
		tries[0] += 1
		reason = &"code"
	var token: String = message[4] if not reason and message.size() > 4 and message[4] is String else ""
	var number: Variant = _tokens.find_key(token) if token else null
	if number != null:
		# Schneller zurück, als hier das Schweigen auffiel: Die alte Leitung ist hin.
		_let_go(number, true)
		_lines.erase(number)
		transport.drop(number)
	if not reason and not _kept.has(token) and _seats() - _kept.size() <= 0:
		reason = &"voll"
	if reason:
		tell(peer, [NO, reason])
		transport.drop(peer)
		return
	if _kept.has(token):
		var kept: Dictionary = _kept[token]
		_kept.erase(token)
		transport.renumber(peer, kept.number)
		_lines[kept.number] = _lines[peer]
		_lines.erase(peer)
		peer = kept.number
		_back[peer] = kept.left
		people[peer] = _free_name(kept.name)
		say("%s ist wieder da", people[peer])
	else:
		token = Crypto.new().generate_random_bytes(NetRules.TOKEN_BYTES).hex_encode()
		people[peer] = _free_name(clean_name(message[3]))
		say("%s ist dabei", people[peer])
	_tokens[peer] = token
	if world:
		_welcome(peer)
	changed.emit()


## Zwei gleiche Namen wären über den Köpfen nicht zu unterscheiden.
func _free_name(wanted: String) -> String:
	var result := wanted
	var count := 2
	while result in people.values():
		result = "%s %d" % [wanted.left(NetRules.NAME_LENGTH - 2), count]
		count += 1
	return result


func _welcome(peer: int) -> void:
	transport.allow_silence(peer, NetRules.LOAD_TIME)
	tell(peer, [WELCOME, peer, (world as HostWorld).snapshot_for(peer, _back.get(peer, {})), _tokens[peer]])
	_back.erase(peer)


func _hear_host(message: Array) -> void:
	match message[0]:
		NO:
			fail(message[1] if message.size() > 1 and message[1] is StringName else &"abbruch")
		WELCOME:
			if not NetPack.fits(message, [TYPE_INT, TYPE_INT, TYPE_DICTIONARY, TYPE_STRING]):
				return
			_save_seat(code, message[3])
			me = message[1]
			snapshot = message[2]
			stage = Stage.LOAD
			transport.allow_silence(0, NetRules.LOAD_TIME)
			changed.emit()
			_load.call_deferred()
		WAIT:
			transport.allow_silence(0, NetRules.LOAD_TIME)
		VOICE:
			if world:
				voice.hear_host(message)
		_:
			if world:
				(world as GuestWorld).hear(message)


func _load() -> void:
	for finder in _finders:
		finder.stop()
	TitleMenu.skip = true
	get_tree().paused = false
	get_tree().change_scene_to_file(MAIN)


## Der Gast hat geladen und kann mitspielen.
func ready_to_play() -> void:
	stage = Stage.PLAY
	transport.allow_silence(0, NetRules.SILENCE)
	tell(0, [READY])
	changed.emit()


# --- Zeigen -------------------------------------------------------------------------------------


## Spielen gerade mehrere denselben Tag? Dann läuft er über together.
static func shares_day() -> bool:
	return current != null and current.world != null


## Zeigt allen diese Stelle. node: das Ding dort, wenn es eines ist, das alle kennen.
func point(at: Vector3, node: Node3D) -> void:
	if world == null or stage != Stage.PLAY or clock - marks.get(me, {"since": -INF}).since < NetRules.POINT_EVERY:
		return
	mark(me, at, node)
	if hosts:
		(world as HostWorld).pass_on(0, at, node)
	else:
		(world as GuestWorld).point(at, node)


## Grüßt einen Mitspieler: Die eigene Figur hebt die Arme, alle sehen es, und wer gemeint ist, liest es.
func greet(whom: int) -> void:
	if world == null or stage != Stage.PLAY or clock - _greeted < NetRules.GREET_EVERY:
		return
	_greeted = clock
	if hosts:
		(world as HostWorld).greet(0, whom)
	else:
		(world as GuestWorld).ask(&"greet", [whom])


func mark(peer: int, at: Vector3, node: Node3D) -> void:
	marks[peer] = {"at": at, "node": node, "since": clock}


# --- Ende ---------------------------------------------------------------------------------------


## Als Gast: Es geht nicht (weiter). Vor dem Laden bleibt man, wo man ist, danach geht es zum Titelbild.
func fail(reason: StringName) -> void:
	if _closing:
		return
	var text: String = REASONS.get(reason, REASONS[&"abbruch"])
	var playing := stage == Stage.LOAD or stage == Stage.PLAY
	var tree := _tree
	if reason in [&"ende", &"raus"]:
		_save_seat("", "")
	close()
	failed.emit(text)
	if playing:
		lost = reason == &"abbruch"
		notice = text
		_to_title(tree)


## Von selbst gehen. Der Gastgeber behält sein Lager und spielt allein weiter, ein Gast kommt zum Titelbild.
func leave() -> void:
	var tree := _tree
	var guest := not hosts
	close()
	if guest:
		_save_seat("", "")
		_to_title(tree)


static func _to_title(tree: SceneTree) -> void:
	TitleMenu.skip = false
	tree.paused = false
	tree.change_scene_to_file.call_deferred(MAIN)


## Beendet die Runde und räumt auf, was von ihr in der Welt steht.
## „Ada, Bo“
func names(peers: Array) -> String:
	return ", ".join(peers.map(func(peer: int) -> String: return people.get(peer, "")))


func close() -> void:
	if _closing:
		return
	_closing = true
	if hosts:
		for peer: int in people:
			tell(peer, [NO, &"ende"])
	if world and hosts:
		(world as HostWorld).release_all()
		world.queue_free()
	for finder in _finders:
		finder.stop()
	if transport is EnetTransport:
		# Die Abschiedsworte müssen noch hinaus, ehe die Leitung zugeht.
		transport.poll()
	transport.close()
	if current == self:
		current = null
	changed.emit()
	queue_free()


func _exit_tree() -> void:
	if not _closing:
		close()
