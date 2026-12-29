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
	&"code": "Diesen Code gibt es nicht", &"voll": "Die Runde ist voll", &"version": "Ihr habt verschiedene Spielversionen",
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
## Adresse und Anschluss der Vermittlung fürs Internet; leer: nur lokales Netz.
static var matchmaker := NetRules.MATCHMAKER
static var matchmaker_port := NetRules.MATCHMAKER_PORT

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

var _finders: Array[Finder] = []
var _left := 0.0
var _version := "%d %s" % [NetRules.PROTOCOL, ProjectSettings.get_setting("application/config/version", "")]
## Nummer -> {hello: Zeit bis zum Gruß, rate: übrige Nachrichten, bad: unbrauchbare}
var _lines := {}
var _wrong := {}
var _closing := false
## Hängt erst im nächsten Bild am Baum, kann aber vorher schon enden.
var _tree: SceneTree


static func is_guest() -> bool:
	return current != null and not current.hosts


## Darf hier nur der Gastgeber ran? Sagt es dem Gast gleich. Vor allem, was in dieser Ausbaustufe noch gesperrt ist.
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
	session._use(enet)
	session._add_finders()
	for finder in session._finders:
		finder.named.connect(func(given: String) -> void:
			session.code = given
			session._finders[0].stop()
			session._finders[0].announce(given, enet, session.port, session._seats)
			session.changed.emit())
		finder.announce(session.code, enet, session.port, session._seats)
	return session


## Sucht den Gastgeber zu diesem Code und tritt bei. Klappt es, lädt die Szene als Gast neu.
static func join(tree: SceneTree, to_code: String, who: String, line: Transport = null) -> NetSession:
	var session := NetSession.new()
	session.my_name = clean_name(who)
	session.code = to_code
	session._left = NetRules.FIND_TIME
	session._start(tree)
	if line:
		session.stage = Stage.CONNECT
		session._left = NetRules.JOIN_TIME
		session._use(line)
		return session
	var enet := EnetTransport.new()
	session._use(enet)
	session._add_finders()
	for finder in session._finders:
		finder.found.connect(func(address: String, at: int) -> void:
			if session.stage == Stage.SEARCH:
				session.stage = Stage.CONNECT
				session._left = NetRules.JOIN_TIME
				enet.join(address, at))
		finder.refused.connect(session.fail)
		finder.seek(to_code, enet)
	return session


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
	if matchmaker:
		_finders.append(NetFinder.new(matchmaker, matchmaker_port))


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
		if _left <= 0.0:
			fail(&"code" if stage == Stage.SEARCH else &"weg")


## Wer sich nicht vorstellt, fliegt; wer zu viel schickt, wartet.
func _watch_lines(delta: float) -> void:
	for peer: int in _lines.keys():
		var line: Dictionary = _lines[peer]
		line.rate = minf(line.rate + NetRules.GUEST_RATE * delta, NetRules.GUEST_RATE)
		if not people.has(peer) and line.hello > 0.0:
			line.hello -= delta
			if line.hello <= 0.0:
				transport.drop(peer)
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
		tell(0, [HELLO, _version, code, my_name])


func _on_left(peer: int) -> void:
	if not hosts:
		fail(&"ende" if transport.ended else &"weg" if stage == Stage.CONNECT else &"abbruch")
		return
	_lines.erase(peer)
	voice.forget(peer)
	if people.has(peer):
		var gone: String = people[peer]
		people.erase(peer)
		if world:
			(world as HostWorld).release(peer)
		say("%s ist gegangen", gone)
		changed.emit()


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
		if message[0] == HELLO and NetPack.fits(message, [TYPE_INT, TYPE_STRING, TYPE_STRING, TYPE_STRING]):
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
	elif _seats() <= 0:
		reason = &"voll"
	if reason:
		tell(peer, [NO, reason])
		transport.drop(peer)
		return
	people[peer] = _free_name(clean_name(message[3]))
	say("%s ist dabei", people[peer])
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
	tell(peer, [WELCOME, peer, (world as HostWorld).snapshot_for(peer)])


func _hear_host(message: Array) -> void:
	match message[0]:
		NO:
			fail(message[1] if message.size() > 1 and message[1] is StringName else &"abbruch")
		WELCOME:
			if not NetPack.fits(message, [TYPE_INT, TYPE_INT, TYPE_DICTIONARY]):
				return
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


# --- Ende ---------------------------------------------------------------------------------------


## Als Gast: Es geht nicht (weiter). Vor dem Laden bleibt man, wo man ist, danach geht es zum Titelbild.
func fail(reason: StringName) -> void:
	if _closing:
		return
	var text: String = REASONS.get(reason, REASONS[&"abbruch"])
	var playing := stage == Stage.LOAD or stage == Stage.PLAY
	var tree := _tree
	close()
	failed.emit(text)
	if playing:
		notice = text
		_to_title(tree)


## Von selbst gehen. Der Gastgeber behält sein Lager und spielt allein weiter, ein Gast kommt zum Titelbild.
func leave() -> void:
	var tree := _tree
	var guest := not hosts
	close()
	if guest:
		_to_title(tree)


static func _to_title(tree: SceneTree) -> void:
	TitleMenu.skip = false
	tree.paused = false
	tree.change_scene_to_file.call_deferred(MAIN)


## Beendet die Runde und räumt auf, was von ihr in der Welt steht.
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
