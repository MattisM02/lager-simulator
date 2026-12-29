extends "res://tools/play_first_order.gd"
## Zwei echte Spiele auf diesem Rechner spielen zusammen einen Auftrag: Beide Bots richten sich nur nach ihren Anzeigen.
##   godot --headless --path . -s res://tools/play_together.gd -- paar <Ordner> [verzug=80] [verlust=5] [kurz] [bild]
## verzug in Millisekunden je Richtung, verlust in Prozent. „kurz“ probt nur Beitreten, Tragen, Fahren und Abbruch,
## „bild“ öffnet zwei Fenster und legt Bilder ab, „ton“ nimmt den echten Tontreiber (Windows), stumm geschaltet. Endet mit 0, wenn alles klappte.
## Jedes Spiel bekommt einen eigenen Ordner für Spielstand und Einstellungen; ohne den startet es nicht.

const HOME := "mehrspieler_probe"

var _net_folder := ""
var _role := ""
var _whole_day := false
var _short := false
## Höchster Lohn, der für den Auftrag angezeigt wurde.
var _pay := 0
var _pictures := false
## „leute=3“: So viele Bots arbeiten gleichzeitig, gemessen wird, wie oft jemand nichts zu tun hat.
var _many := 0
var _problems: PackedStringArray = []


func _run() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	_role = args[0]
	_net_folder = args[1]
	_short = "kurz" in args
	_whole_day = "tag" in args
	_pictures = "bild" in args
	_most = 0
	for arg in args:
		if arg.begins_with("verzug="):
			EnetTransport.lag = int(arg.get_slice("=", 1)) / 1000.0
		elif arg.begins_with("verlust="):
			EnetTransport.loss = int(arg.get_slice("=", 1)) / 100.0
		elif arg.begins_with("online="):
			# Beide gehen über den Dienst, etwa „npm run lokal“ in dienst/.
			NetSession.relay = arg.get_slice("=", 1)
			NetSession.only_online = true
		elif arg.begins_with("leute="):
			_many = int(arg.get_slice("=", 1))
	if _role == "paar":
		await _start_both(args)
		return
	if HOME not in OS.get_user_data_dir():
		printerr("Kein eigener Ordner: %s" % OS.get_user_data_dir())
		quit(2)
		return
	# Der Stand der letzten Probe; dieser Ordner gehört nur diesem Werkzeug.
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.SAVE_PATH))
	AudioServer.set_bus_mute(0, true)
	NetSession.local = true
	NetSession.name_path = ""
	# Beide „reden“ mit einem erzeugten Ton.
	Voice.make_source = func() -> VoiceSource: return ToneSource.new()
	TitleMenu.skip = true
	if _role == "host":
		await _play_host()
	else:
		await _play_guest()
	if NetSession.only_online:
		print("Online: %.1f Briefe/s in %.0f s" % [RelayTransport.letters / (Time.get_ticks_msec() / 1000.0), Time.get_ticks_msec() / 1000.0])
	for problem in _problems:
		print("FEHLER %s" % problem)
	if current_scene is Game and is_instance_valid(_player) and not _short:
		var where: Node3D = _player.vehicle if _player.vehicle else _player
		print("steht bei %s, Ziel %s, Weg %s" % [where.global_position, _goal, _path])
	print("FERTIG %s" % ("gut" if _problems.is_empty() else "schlecht"))
	quit(0 if _problems.is_empty() else 1)


func _start_both(args: PackedStringArray) -> void:
	DirAccess.make_dir_recursive_absolute(_net_folder)
	for old: String in ["code.txt", "bereit.txt", "stand.txt", "gesehen.txt", "los.txt", "an_den_funk.txt", "an_den_leitstand.txt", "bereit1.txt", "bereit2.txt", "bereit3.txt"]:
		DirAccess.remove_absolute(_net_folder.path_join(old))
	var pids := {}
	for role: String in ["host", "gast", "gast2", "gast3"].slice(0, maxi(_many, 2)):
		var home := _net_folder.path_join(HOME).path_join(role)
		DirAccess.make_dir_recursive_absolute(home)
		for each: String in ["APPDATA", "XDG_DATA_HOME", "HOME"]:
			OS.set_environment(each, home)
		var call: PackedStringArray = ["--path", ProjectSettings.globalize_path("res://"), "--log-file", _net_folder.path_join(role + ".log")]
		call.append_array(["--screen", "1", "--resolution", "1280x720"] if _pictures else ["--headless"])
		# Nach --headless, das sonst wieder den stummen Treiber nimmt. Der holt in Stücken von 96 ms ab, wie manche Funkkopfhörer.
		call.append_array(["--audio-driver", "WASAPI" if "ton" in args else "Dummy"])
		call.append_array(["-s", "res://tools/play_together.gd", "--", role])
		call.append_array(args.slice(1))
		pids[role] = OS.create_process(OS.get_executable_path(), call)
	var bad := false
	var limit := Time.get_ticks_msec() + (120000 if _short else 600000)
	for role: String in pids:
		while OS.is_process_running(pids[role]) and Time.get_ticks_msec() < limit:
			OS.delay_msec(50)
		if OS.is_process_running(pids[role]):
			OS.kill(pids[role])
			print("%s: hängt" % role)
			bad = true
		var told := FileAccess.get_file_as_string(_net_folder.path_join(role + ".log"))
		# Nicht der Rückgabewert: Der Gast der kurzen Probe stürzt mit Absicht ab.
		if "FERTIG gut" not in told or "SCRIPT ERROR" in told:
			bad = true
		print("--- %s" % role)
		print(told)
	print("PAAR %s" % ("schlecht" if bad else "gut"))
	quit(1 if bad else 0)


## Zu viel gepackt nimmt man auch wieder herunter; das kommt allein nie vor.
func _means(step: Dictionary) -> bool:
	if not step.get("wrong", false) or step.sign == &"abstellen":
		return super(step)
	var shines := "zurücknehmen" in _hud._prompt_text.text
	if shines:
		# Beim Umhersehen leuchtet das nur kurz: gleich zugreifen, nicht erst im nächsten Takt.
		_frame -= _frame % 20
	return shines


func _expect(fine: bool, text: String) -> void:
	print("%s %s" % ["ok  " if fine else "ROT ", text])
	if not fine:
		_problems.append(text)


func _wait_for(done: Callable, seconds := 30.0) -> bool:
	var until := Time.get_ticks_msec() + seconds * 1000.0
	while Time.get_ticks_msec() < until:
		if done.call():
			return true
		await physics_frame
	return false


func _take_over() -> void:
	# Der Bot liest deutsche Hinweise.
	TranslationServer.set_locale("de")
	_game = current_scene
	_player = _game.player
	_player.capture_mouse = false
	_hud = _game.get_node("Hud")


func _snap(title: String) -> void:
	if _pictures:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(_net_folder.path_join("%s_%s.png" % [_role, title]))


func _play_host() -> void:
	change_scene_to_file(NetSession.MAIN)
	await _wait_for(func() -> bool: return current_scene is Game and current_scene.is_node_ready() and not current_scene.curtained, 60)
	_take_over()
	_game.day.changed = true
	_player.dress(true)
	_game.day._stamp()
	# Die Besprechung kennt day_test; hier geht es gleich an die Arbeit.
	_game.day.open_shift(&"normal", &"tempo")
	_game.day._put(Vector3(7.5, 0, 9.5), 0.0)
	_game.orders.resize(1)
	_game.orders[0].lines = {&"aepfel": 6, &"zitronen": 6}
	_game.orders[0].quirks.clear()
	_game.orders[0].lane = 1
	_game._order_timer = 100000.0
	_game.crew._grid.scan(_game.hall.floor_rect())
	var session := NetSession.open(self, "Bo")
	if NetSession.only_online:
		session.go_online()
		_expect(await _wait_for(func() -> bool: return session.online != &"sucht") and session.online == &"an", "Online offen: %s" % session.online)
	session.attach(_game)
	_expect(Voice.mode == Voice.Mode.OFF, "Mikrofon aus beim Hosten")
	if not _many:
		# Beide sollen auf eine Palette packen; mit zwei BT wäre der eine Auftrag oft fertig, bevor der andere da ist.
		_game.get_node("LoanJacks").queue_free()
	Voice.mode = Voice.Mode.OPEN
	var file := FileAccess.open(_net_folder.path_join("code.txt"), FileAccess.WRITE)
	file.store_string(session.code)
	file.close()
	if _many:
		await _load_host(session)
		return
	_expect(await _wait_for(func() -> bool: return session.people.size() == 2, 40), "Gast ist da")
	var world := session.world as HostWorld
	var guest: RemotePlayer = world.people[world.people.keys()[0]]
	if _whole_day:
		await _day_host(session, guest.peer)
		return
	_expect(await _wait_for(func() -> bool: return guest.has_meta(&"pose"), 40), "Gast bewegt sich")
	if _short:
		# Nach dem Wiederkommen ist es eine neue Figur unter derselben Nummer.
		var number := guest.peer
		_expect(await _wait_for(func() -> bool: return world.people[number].carried.size() > 0), "Gast trägt eine Kiste")
		_expect(await _wait_for(func() -> bool: return session.marks.has(number), 90), "Gast ist wieder da und zeigt auf etwas")
		guest = world.people[number]
		_expect(await _wait_for(func() -> bool: return guest.vehicle is Scrubber and guest.vehicle.dirty > 0.0), "Gast wischt, der Tank füllt sich auch hier")
		_expect(await _wait_for(func() -> bool: return guest.vehicle is PalletJack), "Gast sitzt am Steuer")
		var jack := guest.vehicle
		var from := jack.global_position if jack else Vector3.ZERO
		_expect(await _wait_for(func() -> bool: return jack and jack.global_position.distance_to(from) > 1.0), "Fahrzeug des Gasts fährt auch hier")
		# Der Gast stürzt mitten in der Fahrt ab.
		var silent := Time.get_ticks_msec()
		_expect(await _wait_for(func() -> bool: return session.people.size() == 1, NetRules.SILENCE + 4.0), "Abbruch bemerkt")
		print("nach %.1f s" % ((Time.get_ticks_msec() - silent) / 1000.0))
		_expect(jack and jack.driver == null and root.find_children("Mitspieler*", "", true, false).filter(func(node: Node) -> bool: return not node.is_queued_for_deletion()).is_empty(), "Fahrzeug frei, Figur weg")
		_game.save_game()
		_expect(FileAccess.file_exists(Game.SAVE_PATH), "Spielstand des Hosts geschrieben")
		return
	# Lädt der Gast langsam, packte der Host sonst allein.
	await _wait_for(func() -> bool: return FileAccess.file_exists(_net_folder.path_join("bereit.txt")), 60)
	var began := Time.get_ticks_msec()
	var walked := 0.0
	var last := guest.global_position
	while Time.get_ticks_msec() - began < 360000 and _game.progress.stat(&"shipped") < 1:
		_frame += 1
		_play()
		if _game.orders:
			_pay = maxi(_pay, _game.reward_for(_game.orders[0], true))
		await _note()
		walked += guest.global_position.distance_to(last)
		last = guest.global_position
		if _frame % 240 == 0:
			await _snap("%02d" % (_frame / 240))
		await physics_frame
	_release()
	_expect(_game.progress.stat(&"shipped") == 1, "Auftrag zusammen verladen nach %d s, Konto %d" % [(Time.get_ticks_msec() - began) / 1000, _game.money])
	_expect(walked > 5.0, "Gast war unterwegs: %.0f m" % walked)
	_expect(not guest.has_meta(&"packed") or guest.get_meta(&"packed") > 0, "Gast hat mitgepackt")
	var seconds := (Time.get_ticks_msec() - began) / 1000.0
	_expect(session.voice.heard > 100, "Stimme des Gasts gehört: %d Pakete, überbrückt %.1f %%" % [session.voice.heard, _bridged(guest)])
	print("Leitung: %.1f kB/s hinaus, %.1f kB/s herein, Laufzeit %.0f ms" % [session.transport.sent / seconds / 1000.0, session.transport.got / seconds / 1000.0, session.transport.ping(1) * 1000.0])
	await create_timer(2.0).timeout
	print("STAND %s" % _state())
	var out := FileAccess.open(_net_folder.path_join("stand.txt"), FileAccess.WRITE)
	out.store_string("%s|%d" % [_state(), _pay])
	out.close()
	await _wait_for(func() -> bool: return FileAccess.file_exists(_net_folder.path_join("gesehen.txt")))
	session.leave()
	await create_timer(1.0).timeout


func _play_guest() -> void:
	var path := _net_folder.path_join("code.txt")
	await _wait_for(func() -> bool: return FileAccess.file_exists(path) and FileAccess.get_file_as_string(path).length() == 6, 60)
	var session := NetSession.join(self, FileAccess.get_file_as_string(path), "Ada")
	session.failed.connect(func(text: String) -> void: print("Gescheitert: %s" % text))
	_expect(await _wait_for(func() -> bool: return is_instance_valid(session) and session.stage == NetSession.Stage.PLAY and current_scene is Game and not (current_scene as Game).curtained, 60), "Beigetreten")
	if _problems:
		return
	_take_over()
	_expect(await _wait_for(func() -> bool: return (session.world as GuestWorld)._started), "Welt ist da")
	_expect(not _game._keeps_save(), "Gast schreibt keinen Spielstand")
	await create_timer(0.3).timeout
	_expect(Voice.mode == Voice.Mode.OFF and session.voice._source == null, "Mikrofon aus beim Dazukommen")
	Voice.mode = Voice.Mode.OPEN
	if _many:
		await _load_guest(session)
		return
	_game.crew._grid.scan(_game.hall.floor_rect())
	if _short:
		await _short_guest()
		return
	if _whole_day:
		await _day_guest(session)
		return
	FileAccess.open(_net_folder.path_join("bereit.txt"), FileAccess.WRITE).close()
	var began := Time.get_ticks_msec()
	var most := 0
	while Time.get_ticks_msec() - began < 370000 and is_instance_valid(session) and is_instance_valid(_game) and _game.progress.stat(&"shipped") < 1:
		_frame += 1
		_play()
		if _game.orders:
			_pay = maxi(_pay, _game.reward_for(_game.orders[0], true))
		await _note()
		most = maxi(most, _player.carried.size())
		if _frame % 240 == 0:
			await _snap("%02d" % (_frame / 240))
		await physics_frame
	_release()
	if not is_instance_valid(_game):
		_expect(false, "Runde zu früh zu Ende: %s" % NetSession.notice)
		return
	_expect(_game.progress.stat(&"shipped") == 1, "Auftrag kommt auch hier als verladen an")
	var host := (session.world as GuestWorld).person(0)
	_expect(session.voice.heard > 100, "Stimme des Hosts gehört: %d Pakete, überbrückt %.1f %%" % [session.voice.heard, _bridged(host)])
	_expect(most > 0, "Hat Kisten getragen, bis zu %d" % most)
	var file := _net_folder.path_join("stand.txt")
	await _wait_for(func() -> bool: return FileAccess.file_exists(file))
	await create_timer(0.3).timeout
	print("STAND %s" % _state())
	var told := FileAccess.get_file_as_string(file).split("|")
	_expect(told[0] == _state(), "Beide Welten sind gleich")
	_expect(absi(int(told[1]) - _pay) <= 5, "Gleicher Lohn angezeigt: %s und %d" % [told[1], _pay])
	FileAccess.open(_net_folder.path_join("gesehen.txt"), FileAccess.WRITE).close()
	_expect(await _wait_for(func() -> bool: return NetSession.current == null, 15), "Ende der Runde bemerkt")
	_expect(NetSession.notice == NetSession.REASONS[&"ende"], "Meldung: %s" % NetSession.notice)
	_expect(not FileAccess.file_exists(Game.SAVE_PATH), "Kein Spielstand beim Gast")
	await create_timer(1.0).timeout


func _bridged(person: RemotePlayer) -> float:
	var stream := person.mouth().voice
	_expect(stream.played > 100, "Davon abgespielt: %d" % stream.played)
	print("Pakete: gesprochen %d, " % NetSession.current.voice.spoken
			+ "an %d = gespielt %d + zu spät %d + verworfen %d + aufgeholt %d + übrig %d + wartet %d, fehlt %d; überbrückt %d" % stream.ledger())
	print("Lautsprecher %s: genommen %d, abgelehnt %d, mitten im Satz leer %d" % [AudioServer.get_driver_name(), person.mouth().given, person.mouth().refused, person.mouth().dry])
	return 100.0 * stream.bridged / maxi(stream.played, 1)


## Die Leitung reißt: Das Spiel findet von selbst zurück auf den alten Platz, mit der Kiste in der Hand.
func _come_back() -> void:
	var old := NetSession.current
	var was := old.get_instance_id()
	var number := old.me
	var held := _player.carried.duplicate()
	var stood := _player.global_position
	if old.transport is EnetTransport:
		(old.transport as EnetTransport)._peers[0].reset()
	else:
		(old.transport as RelayTransport)._ws.close(4999)
	old.fail(&"abbruch")
	var began := Time.get_ticks_msec()
	if DisplayServer.get_name() == "headless":
		# Ohne Fenster gibt es kein Titelbild, das es von selbst versucht.
		await _wait_for(func() -> bool: return current_scene is Game and current_scene.is_node_ready() and current_scene != _game, 60)
		var layer := CanvasLayer.new()
		current_scene.add_child(layer)
		var menu := TogetherMenu.new(current_scene)
		layer.add_child(menu)
		menu.open(NetSession.notice, NetSession.lost)
	_expect(await _wait_for(func() -> bool:
			var now := NetSession.current
			return now and now.get_instance_id() != was and now.stage == NetSession.Stage.PLAY and now.world and (now.world as GuestWorld)._started, 60),
			"Von selbst wieder verbunden")
	print("nach %.1f s" % ((Time.get_ticks_msec() - began) / 1000.0))
	if _problems:
		return
	_take_over()
	_game.crew._grid.scan(_game.hall.floor_rect())
	_expect(NetSession.current.me == number, "Dieselbe Nummer")
	_expect(_player.carried == held, "Trägt wieder %s" % [_player.carried])
	_expect(_player.global_position.distance_to(stood) < 0.5, "Steht, wo man war")
	NetSession.current.point(_player.global_position + Vector3(0, 0, 2), null)
	await create_timer(0.5).timeout


## Kiste nehmen, ablegen, aufsteigen, losfahren und mitten in der Fahrt verschwinden.
func _short_guest() -> void:
	var pallet: Pallet = get_nodes_in_group("pallets").filter(func(each: Pallet) -> bool: return each.rack != null and each.crates.size() > 4 and each.global_position.y < 0.5).reduce(func(best: Pallet, each: Pallet) -> Pallet:
			return each if each.global_position.distance_to(_player.global_position) < best.global_position.distance_to(_player.global_position) else best)
	var id: int = pallet.get_meta(&"net")
	print("Weg von %s zu %s" % [_player.global_position, pallet.global_position])
	await _go_to(pallet.global_position)
	print("Angekommen bei %s, %.1f Bilder/s" % [_player.global_position, Engine.get_frames_per_second()])
	var before := pallet.crates.size()
	_player._move_crate(pallet, false)
	_expect(not _player.carried.is_empty(), "Kiste sofort in der Hand")
	await create_timer(0.8).timeout
	_expect(not _player.carried.is_empty() and pallet.crates.size() < before, "Kiste bleibt nach der Antwort des Hosts")
	await _come_back()
	while not _player.carried.is_empty():
		_player.put_down()
	await create_timer(0.8).timeout
	_expect(get_nodes_in_group("lying").size() > 0, "Kisten liegen am Boden")
	var scrubber: Scrubber = get_nodes_in_group("vehicles").filter(func(each: Vehicle) -> bool: return each is Scrubber)[0]
	await _go_to(scrubber.global_position)
	_player.enter(scrubber)
	await create_timer(0.6).timeout
	scrubber.set_working(true)
	await create_timer(1.0).timeout
	_expect(_player.vehicle == scrubber and scrubber.working, "Bürsten unten")
	_move(&"forward")
	# Danach stünde sie am Stellplatz, wo der Tank von selbst abläuft.
	await create_timer(1.3).timeout
	_release()
	_expect(scrubber.dirty > 0.0 and FloorCare.cleanness(scrubber.to_global(Vector3(0, 0, Scrubber.LIP_Z + 0.5))) > 0.5, "Boden ist sauber, Tank %.4f l" % scrubber.dirty)
	await create_timer(1.5).timeout
	_player.leave()
	await create_timer(0.6).timeout
	var jack: Vehicle = get_nodes_in_group("vehicles").filter(func(each: Vehicle) -> bool: return each is PalletJack)[0]
	await _go_to(jack.global_position + Vector3(1.0, 0, 0))
	_player.enter(jack)
	await create_timer(0.6).timeout
	_expect(_player.vehicle == jack, "Sitzt auf dem BT")
	_move(&"forward")
	await create_timer(2.0).timeout
	_expect(jack.speed > 0.5, "Fährt")
	_expect(id > 0, "Palette hat eine Nummer")
	print("FERTIG %s" % ("gut" if _problems.is_empty() else "schlecht"))
	# Weg ohne Abschied, wie bei einem Absturz.
	OS.kill(OS.get_process_id())


## Auf dem Wegeplan hinüber, in erlaubtem Tempo, bis man danebensteht.
func _go_to(at: Vector3) -> void:
	_path = PackedVector3Array()
	for i in 900:
		_frame += 1
		var here := _player.global_position
		if Vector2(here.x - at.x, here.z - at.z).length() < 1.3:
			return
		var next := _next_point(at)
		_player.global_position = here.move_toward(Vector3(next.x, here.y, next.z), 0.06)
		await physics_frame


## Woran sich vergleichen lässt, ob beide dasselbe sehen.
func _state() -> String:
	var pallets := get_nodes_in_group("pallets").map(func(pallet: Pallet) -> String:
		return "%s@%.1f,%.1f" % [pallet.crates.size(), pallet.global_position.x, pallet.global_position.z])
	pallets.sort()
	var vehicles := get_nodes_in_group("vehicles").map(func(vehicle: Vehicle) -> String:
		return "%s@%.1f,%.1f" % [vehicle.title, vehicle.global_position.x, vehicle.global_position.z])
	vehicles.sort()
	return "Geld %d, Aufträge %d, Kisten am Boden %d, Paletten %d (%d), %s" % [_game.money, _game.orders.size(), get_nodes_in_group("lying").size(),
			pallets.size(), hash(pallets), vehicles]


## Ein ganzer Tag zu zweit, vom Auto bis zum nächsten Morgen. „tag“
func _day_host(session: NetSession, ada: int) -> void:
	var day := _game.day
	var shared := session.together
	var world := session.world as HostWorld
	await _wait_for(func() -> bool: return FileAccess.file_exists(_net_folder.path_join("bereit.txt")))
	day.number += 1
	day.arrive()
	_expect(await _wait_for(func() -> bool: return day.phase == Day.Phase.MEETING, 60), "Gast hat für alle gestempelt")
	day._put(day.meeting.spot(), PI / 2)
	_expect(await _wait_for(func() -> bool: return _hud._meeting.is_open), "Besprechung offen")
	_expect(await _wait_for(func() -> bool: return shared.wishes.has(ada)), "Wunsch des Gasts da")
	_expect(world.people[ada].claimed.distance_to(day.meeting.spot()) < 3.0, "Gast steht dabei")
	await _snap("besprechung")
	await create_timer(0.5).timeout
	_hud._meeting.choose(_hud._meeting.ids.find(shared.wishes[ada]))
	_expect(await _wait_for(func() -> bool: return shared.wishes.has(ada)), "Wunsch für den Schwerpunkt da")
	_hud._meeting.choose(0)
	_expect(day.phase == Day.Phase.WORK, "Schicht läuft")
	_expect(await _wait_for(func() -> bool: return not shared.wants.is_empty()), "Vorschlag des Gasts da")
	_hud.toggle_shop()
	await create_timer(0.4).timeout
	await _snap("laden")
	_hud.toggle_shop()
	_expect(await _wait_for(func() -> bool: return not session.plans.plans.is_empty()), "Bauvorschlag des Gasts da")
	_player.toggle_plan()
	await create_timer(3.0).timeout
	_expect(await _wait_for(func() -> bool: return PlansTogether.who(PlansTogether.GOOD, &"aepfel") == [ada]), "Warenvorschlag da")
	await create_timer(0.5).timeout
	await _snap("planung")
	_game.money = 5000
	_expect(_game.order_goods(&"aepfel"), "Host bestellt")
	# Mit echter Eingabe: Maus links ja, rechts nein, am Gamepad A und B.
	for how: Array in [[MOUSE_BUTTON_LEFT, true, "Linksklick"], [MOUSE_BUTTON_RIGHT, false, "Rechtsklick"], [JOY_BUTTON_A, true, "A"], [JOY_BUTTON_B, false, "B"]]:
		_expect(await _wait_for(func() -> bool: return not session.plans.plans.is_empty()), "Nächster Vorschlag da")
		await create_timer(1.2).timeout
		var racks := get_nodes_in_group("stores").size()
		var nr: int = session.plans.plans.keys()[0]
		await _point_at(session.plans.plans[nr][3])
		_expect((_game.get_node("Planner") as Planner).pointed_plan() == nr, "Zeigt auf den Vorschlag")
		if how[2] == "Linksklick":
			await _snap("zeigen")
		_send(how[0], how[2].length() == 1)
		await create_timer(0.3).timeout
		_expect(not session.plans.plans.has(nr) and get_nodes_in_group("stores").size() == racks + int(how[1]), "%s: %s" % [how[2], "gebaut" if how[1] else "abgelehnt"])
		_expect(_player.rig.is_plan(), "Bleibt in der Planung")
	_player.toggle_plan()
	# Der Gast nimmt selbst zurück, dann geht er an Funkgerät und Leitstand.
	var step := func(file: String) -> bool: return FileAccess.file_exists(_net_folder.path_join(file))
	_expect(await _wait_for(step.bind("an_den_funk.txt")), "Gast ist mit der Planung fertig")
	world._place(world.people[ada], Office.RADIO, 0.0)
	_expect(await _wait_for(func() -> bool: return day.focus != &"" and session.plans.asks.keys().any(func(key: String) -> bool: return key.begins_with("funk"))), "Wunsch über Funk da: %s" % [session.plans.asks])
	_expect(await _wait_for(step.bind("an_den_leitstand.txt")), "Gast ist am Funk fertig")
	_game.progress.stats[&"shipped"] = Game.CALL_AFTER
	_game.call_left = 0.0
	_game.orders.resize(1)
	var desk := Hall.DESK_SPOT.get_center()
	world._place(world.people[ada], Vector3(desk.x, 0, desk.y), 0.0)
	_expect(await _wait_for(func() -> bool: return PlansTogether.who(PlansTogether.CALL) == [ada]), "Wunsch nach einem Anruf da")
	# Freier Einkauf: Der Gast bestellt jetzt selbst, genau eine Palette.
	shared.free = true
	var had := _game.money
	_expect(await _wait_for(func() -> bool: return _game.is_on_the_way(&"gurken")), "Gast hat selbst bestellt")
	await create_timer(1.0).timeout
	_expect(_game.crates_coming(&"gurken") == Goods.per_pallet(&"gurken") and _game.money < had, "Genau eine Palette, %d € bezahlt" % (had - _game.money))
	await create_timer(1.0).timeout
	_game.progress.earn(1000)
	day.minutes = Balance.DAY_END + 1.0
	_expect(await _wait_for(func() -> bool: return shared.stamped.has(ada)), "Gast hat ausgestempelt")
	shared.stamp()
	_expect(day.phase == Day.Phase.EVENING, "Feierabend für beide")
	day._go_home(false)
	await create_timer(0.5).timeout
	_hud._day.proceed()
	var number := day.number
	_expect(day.number == number and _hud._day._waits, "Host wartet in der Bilanz")
	await _wait_for(func() -> bool: return session.people[ada] in _hud._day._onward.text)
	_expect(session.people[ada] in _hud._day._onward.text, "Knopf sagt: %s" % _hud._day._onward.text)
	await _snap("bilanz")
	shared.left = minf(shared.left, 24.0)
	_expect(await _wait_for(func() -> bool: return day.number == number + 1, 90), "Neuer Tag nach der Frist")
	await create_timer(2.5).timeout
	_expect(not _hud._day.is_open and _player.has_control(), "Host steht frei am Auto")
	_expect(world.people[ada].claimed.distance_to(Day.car_spot(ada)) < 0.5, "Gast steht beim Host am Auto, %s" % world.people[ada].claimed)
	FileAccess.open(_net_folder.path_join("gesehen.txt"), FileAccess.WRITE).close()
	await create_timer(3.0).timeout
	session.leave()


func _day_guest(session: NetSession) -> void:
	var day := _game.day
	var shared := session.together
	var number := day.number
	FileAccess.open(_net_folder.path_join("bereit.txt"), FileAccess.WRITE).close()
	_expect(await _wait_for(func() -> bool: return day.number == number + 1), "Neuer Tag kommt an")
	_expect(day.phase == Day.Phase.MORNING and not day.changed, "In Alltagskleidung am Auto")
	await create_timer(1.0).timeout
	Input.action_press(&"skip_way")
	_expect(await _wait_for(func() -> bool: return day.phase == Day.Phase.MEETING), "Weg übersprungen und gestempelt")
	Input.action_release(&"skip_way")
	_expect(await _wait_for(func() -> bool: return _hud._meeting.is_open), "Sieht die Besprechung")
	await create_timer(0.6).timeout
	_hud._meeting.choose(0)
	_expect(await _wait_for(func() -> bool: return _hud._meeting._chips[0].get_child_count() == 1), "Eigener Wunsch steht auf der Karte")
	_expect(session.people.size() == 2, "Kennt sich und den Host: %s" % session.people)
	await _snap("besprechung")
	_expect(await _wait_for(func() -> bool: return _hud._meeting._second and _hud._meeting.ids.size() > 1), "Sieht die zweite Reihe")
	await create_timer(0.6).timeout
	_hud._meeting.choose(1)
	_expect(await _wait_for(func() -> bool: return day.phase == Day.Phase.WORK), "Schicht läuft")
	_expect(await _wait_for(func() -> bool: return not _hud._meeting.is_open and _player.has_control()), "Karten sind weg, frei beweglich")
	_hud.toggle_shop()
	_expect(_hud._shop.is_open, "Laden geht auf")
	var money := _game.money
	_hud._shop._buy(_hud._shop.chosen())
	_expect(await _wait_for(func() -> bool: return shared.wants.has(_hud._shop.chosen())), "Eigener Vorschlag steht im Laden")
	_expect(_game.money == money, "Nichts ausgegeben")
	await create_timer(0.4).timeout
	await _snap("laden")
	_hud.toggle_shop()
	_player.toggle_plan()
	var planner: Planner = _game.get_node("Planner")
	var racks := get_nodes_in_group("stores").size()
	for i in 6:
		planner.place(&"regal", _free_spot(planner), 0.0)
		_expect(await _wait_for(func() -> bool: return session.plans.plans.size() == 1), "Eigener Umriss steht in der Planung")
		if i == 0:
			_expect(not _hud._notices.toasts().any(func(each: Control) -> bool: return "schlägt vor" in each.get_meta(&"text", "")), "Keine Meldung über den eigenen Vorschlag")
			_game.order_goods(&"aepfel")
			_game.look_at_spot(session.plans.plans.values()[0][3])
			await create_timer(3.0).timeout
			await _snap("planung")
		elif i > 3:
			_game.look_at_spot(session.plans.plans.values()[0][3])
			await create_timer(1.2).timeout
			await _point_at(session.plans.plans.values()[0][3])
			await _snap("zeigen")
			_send(JOY_BUTTON_B if i == 5 else MOUSE_BUTTON_RIGHT, i == 5)
		_expect(await _wait_for(func() -> bool: return session.plans.plans.is_empty()), "Umriss %d ist weg" % i)
		if i == 0:
			_expect(await _wait_for(func() -> bool: return _game.is_on_the_way(&"aepfel") and _game.crates_coming(&"aepfel") > 0), "Sieht, dass die Ware unterwegs ist")
	await create_timer(0.5).timeout
	_expect(get_nodes_in_group("stores").size() == racks + 2, "Zwei Regale stehen auch hier")
	_player.toggle_plan()
	await create_timer(1.0).timeout
	_say_done("an_den_funk.txt")
	_expect(await _wait_for(func() -> bool: return _player.global_position.distance_to(Office.RADIO) < 1.0), "Am Funkgerät")
	await create_timer(0.5).timeout
	_expect("Ansage" in day.offer(), "Angebot: %s" % day.offer())
	_key(KEY_E, true)
	_key(KEY_E, false)
	_expect(await _wait_for(func() -> bool: return _hud._meeting.is_open), "Funkansicht offen")
	await create_timer(0.7).timeout
	var other := 0 if _hud._meeting.ids[0] != day.focus else 1
	var focus := day.focus
	_hud._meeting.choose(other)
	_expect(await _wait_for(func() -> bool: return not PlansTogether.who(PlansTogether.RADIO, _hud._meeting.ids[other]).is_empty()), "Eigener Wunsch ist angekommen")
	_expect(day.focus == focus, "Ansage bleibt, bis der Host zustimmt")
	if not _hud._meeting.is_open:
		_key(KEY_E, true)
		_key(KEY_E, false)
	await create_timer(0.9).timeout
	await _snap("funk")
	if _hud._meeting.is_open:
		# Die laufende Ansage ist vorgewählt und ändert nichts.
		_key(KEY_E, true)
		_key(KEY_E, false)
	_expect(await _wait_for(func() -> bool: return _player.has_control()), "Funk zu, frei beweglich")
	_say_done("an_den_leitstand.txt")
	_expect(await _wait_for(func() -> bool: return _player.at_desk() and _game.can_call()), "Am Leitstand")
	await create_timer(0.7).timeout
	_key(KEY_E, true)
	_key(KEY_E, false)
	_expect(await _wait_for(func() -> bool: return not PlansTogether.who(PlansTogether.CALL).is_empty()), "Anruf vorgeschlagen")
	await create_timer(0.4).timeout
	await _snap("leitstand")
	print("Leitstand: %s" % _game.call_hint())
	_expect(await _wait_for(func() -> bool: return shared.free), "Einkauf ist frei")
	_game.order_goods(&"gurken")
	_expect(await _wait_for(func() -> bool: return _game.is_on_the_way(&"gurken")), "Eigene Bestellung ist unterwegs")
	_expect(await _wait_for(func() -> bool: return day.is_over()), "Feierabend auf der Uhr")
	await _go_to(Entrance.CLOCK)
	await create_timer(0.3).timeout
	_expect(day.use(), "An der Uhr: %s" % day.offer())
	_expect(await _wait_for(func() -> bool: return day.phase == Day.Phase.EVENING), "Feierabend für beide")
	var results: Array = []
	day.ended.connect(func(result: Dictionary) -> void: results.append(result))
	day._go_home()
	_expect(_hud._day.drive != null, "Fährt selbst")
	_hud._day.drive.pedals = Vector2(0.5, 0.0)
	_expect(await _wait_for(func() -> bool: return _hud._day._soon.visible), "Restzeit steht da: %s" % _hud._day._soon_text.text)
	await create_timer(3.0).timeout
	await _snap("fahrt")
	_expect(await _wait_for(func() -> bool: return results.size() == 1, 90), "Fahrt endet mit der Bilanz, %d s vorher" % shared.left)
	_expect(results[0].get("earned", 0) >= 1000 and results[0].get("ride", 0) > 0, "Bilanz mit Fahrtbonus: %s" % [results])
	await create_timer(1.2).timeout
	_expect(_hud._day.is_open, "Bilanz ist offen")
	await _snap("bilanz")
	# Nicht weiterdrücken: Die Frist holt einen trotzdem in den neuen Tag.
	_expect(await _wait_for(func() -> bool: return day.number == number + 2, 90), "Neuer Tag ohne eigenes Zutun")
	await create_timer(2.0).timeout
	_expect(not _hud._day.is_open and _player.has_control() and day.phase == Day.Phase.MORNING, "Frei am Auto")
	await _wait_for(func() -> bool: return FileAccess.file_exists(_net_folder.path_join("gesehen.txt")))


## Ein Platz, an dem ein Regal stehen kann.
func _free_spot(planner: Planner) -> Vector3:
	var area := _game.hall.floor_rect()
	for z in range(int(area.position.y) + 2, int(area.end.y) - 1):
		for x in range(int(area.position.x) + 3, int(area.end.x) - 3, 2):
			if planner.problem(&"regal", Vector3(x, 0, z), 0.0) == "":
				return Vector3(x, 0, z)
	return Vector3.ZERO


## Reicht die Arbeit für alle? „leute=3“
func _load_host(session: NetSession) -> void:
	session.together.free = true
	_expect(await _wait_for(func() -> bool: return session.people.size() == _many, 90), "%d Leute da" % _many)
	_game.orders.clear()
	_game._order_timer = 0.0
	_game.money = 20000
	await _wait_for(func() -> bool: return range(1, _many).all(func(i: int) -> bool: return FileAccess.file_exists(_net_folder.path_join("bereit%d.txt" % i))), 60)
	FileAccess.open(_net_folder.path_join("los.txt"), FileAccess.WRITE).close()
	await _work_for(240)
	print("LAST Leute %d, verladen %d, Konto %d" % [_many, _game.progress.stat(&"shipped"), _game.money])
	await create_timer(3.0).timeout


func _load_guest(session: NetSession) -> void:
	FileAccess.open(_net_folder.path_join("bereit%d.txt" % session.me), FileAccess.WRITE).close()
	await _wait_for(func() -> bool: return FileAccess.file_exists(_net_folder.path_join("los.txt")), 90)
	await _work_for(238)


## Spielt so viele Sekunden und zählt, wie lange es nichts zu tun gibt.
func _work_for(seconds: int) -> void:
	var began := Time.get_ticks_msec()
	var idle := 0
	var reasons := {}
	var open := 0
	var frames := 0
	while Time.get_ticks_msec() - began < seconds * 1000 and is_instance_valid(_game) and _game.day.is_working():
		_frame += 1
		frames += 1
		_play()
		var step := _hud._waypoint.step()
		if step.is_empty() or not step.has("at") or not (step.at as Vector3).is_finite():
			idle += 1
			var why := "%s %s %s" % [step.get("key", ""), step.get("sign", ""), step.get("note", "")] if step else "kein Schritt"
			reasons[why] = reasons.get(why, 0) + 1
		open += _game.orders.size()
		await physics_frame
	_release()
	print("LAST ohne Arbeit %d %%, Aufträge offen im Mittel %.1f von %d, Bilder %d" % [100.0 * idle / frames, float(open) / frames, _game.progress.max_orders(), frames])
	print("LAST warum: %s" % [reasons])


func _say_done(file: String) -> void:
	FileAccess.open(_net_folder.path_join(file), FileAccess.WRITE).close()


## Die Maus auf eine Stelle am Boden, als Ereignis wie von der Hand.
func _point_at(at: Vector3) -> void:
	for i in 2:
		var event := InputEventMouseMotion.new()
		event.position = root.get_final_transform() * _player.rig.camera.unproject_position(at)
		event.global_position = event.position
		event.relative = Vector2(5, 5)
		Input.parse_input_event(event)
		await process_frame
		await process_frame


func _send(button: int, pad: bool) -> void:
	if pad and _pictures:
		# Im Fenster klickt das Gamepad am echten Mauszeiger, und der gehört dem, der davorsitzt.
		pad = false
		button = MOUSE_BUTTON_LEFT if button == JOY_BUTTON_A else MOUSE_BUTTON_RIGHT
	for down: bool in [true, false]:
		var event: InputEvent
		if pad:
			event = InputEventJoypadButton.new()
		else:
			event = InputEventMouseButton.new()
			event.position = root.get_final_transform() * (_game.get_node("Planner") as Planner)._mouse()
			event.global_position = event.position
		event.button_index = button
		event.pressed = down
		Input.parse_input_event(event)
