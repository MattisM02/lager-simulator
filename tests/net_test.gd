extends TestCase
## Mehrspieler, Seite des Gastgebers: Ein nachgebauter Gast schickt rohe Nachrichten über eine Leitung mit Verzögerung und Verlust.
## Zwei echte Spiele gegeneinander prüft together_test.gd in eigenen Programmen.

var _game: Game
var _host: NetSession
var _line: LoopTransport


## Ein Gast ohne Spiel: merkt sich, was der Gastgeber schickt.
class Guest:
	var line: LoopTransport
	var truth := {}
	var heard: Array[Array] = []
	var number := -1
	var refused := &""
	var gone := false
	var ack := 0
	var snapshot := {}
	var clock := 0.0
	var token := ""
	var _asked := 0

	func _init(host: LoopTransport) -> void:
		line = LoopTransport.pair(host)
		line.left.connect(func(_peer: int) -> void: gone = true)
		line.received.connect(_hear)

	func say(message: Array, lane := Transport.SURE) -> void:
		line.send(0, NetPack.pack(message), lane)

	func hello(code: String, title := "Ada", version := "") -> void:
		say([NetSession.HELLO, version if version else NetSession.current._version, code, title, token])

	func pose(at: Vector3) -> void:
		clock += 0.05
		say([NetSession.POSE, clock, false, PackedFloat32Array([at.x, at.y, at.z, 0, 0])])

	func seat(at: Vector3, yaw: float, fork: float) -> void:
		clock += 0.05
		say([NetSession.POSE, clock, true, PackedFloat32Array([at.x, at.z, yaw, 0, 0, fork, 0, 0])])

	func wish(what: StringName, args: Array) -> void:
		_asked += 1
		say([NetSession.WISH, _asked, what, args])

	func is_answered() -> bool:
		return ack >= _asked

	func _hear(_peer: int, data: PackedByteArray, _lane: int) -> void:
		var message: Array = NetPack.unpack(data)[1]
		heard.append(message)
		match message[0]:
			NetSession.NO:
				refused = message[1]
			NetSession.WELCOME:
				number = message[1]
				snapshot = message[2]
				token = message[3]
				say([NetSession.READY])
			NetSession.WORLD:
				ack = message[1]
				var news: Dictionary = NetPack.unpack(message[2])[1] if message[2] else {}
				for kind: StringName in news:
					truth.get_or_add(kind, {}).merge(news[kind], true)

	func id_of(kind: StringName, fits: Callable) -> int:
		for id: int in truth[kind]:
			if truth[kind][id] is Array and fits.call(truth[kind][id]):
				return id
		return 0


func _open(delay := 0.0, loss := 0.0) -> void:
	_game = add_scene("res://scenes/main.tscn")
	_game.player.capture_mouse = false
	_line = LoopTransport.new()
	_line.delay = delay
	_line.jitter = delay * 0.5
	_line.loss = loss
	_host = NetSession.open(get_tree(), "Host", _line)
	_host.attach(_game)
	await physics_frames(3)


func _join(title := "Ada", token := "") -> Guest:
	var guest := Guest.new(_line)
	guest.token = token
	guest.hello(_host.code, title)
	await _until(guest, func() -> bool: return not guest.truth.is_empty() or guest.refused != &"")
	return guest


## Lässt die Leitung laufen, bis es so weit ist, höchstens 5 Sekunden Spielzeit.
func _until(guest: Guest, done: Callable) -> bool:
	for i in 300:
		guest.line.poll()
		if done.call():
			return true
		await get_tree().physics_frame
	return false


func _ask(guest: Guest, what: StringName, args: Array) -> void:
	guest.wish(what, args)
	check(await _until(guest, guest.is_answered), "Keine Antwort auf %s" % what)


func clean_up() -> void:
	Voice.mode = Voice.Mode.OFF
	Voice.make_source = func() -> VoiceSource: return VoiceSource.Mic.new()
	if NetSession.current:
		NetSession.current.close()
	NetSession.notice = ""
	NetSession.lost = false
	NetSession._seat = ["", "", 0.0]
	await super()


# --- Bausteine ------------------------------------------------------------------------------------


func test_net_values_survive_the_wire() -> void:
	var value := {&"a": [1, -1, 0, 127, 128, -70000, 1 << 62, -(1 << 62)], "b": Vector3(1, 2, 3), 3: [true, false, null, 0.1, 0.5, INF],
			&"c": Transform3D(Basis(Vector3.UP, 1.0), Vector3(4, 5, 6)), "d": PackedByteArray([1, 2]), "e": Vector2(1, 2),
			"f": PackedFloat32Array([1.5]), "g": PackedInt32Array([-5]), "h": "Grüße €🙂", "i": {}, "j": [], "k": Color.RED, "l": Vector2i(-3, 4)}
	var back := NetPack.unpack(NetPack.pack(value))
	check(back[0] and back[1] == value, "Kommt anders an: %s" % [back[1]])
	check(back[1][&"a"][0] is int and back[1].keys()[0] is StringName, "Typen gehen verloren")


func test_net_broken_bytes_are_refused_quietly() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	var good := NetPack.pack([1, "abc", {&"x": [Vector3.ONE, 2.5]}, PackedFloat32Array([1, 2])])
	for i in good.size():
		check(not NetPack.unpack(good.slice(0, i))[0], "Abgeschnitten nach %d Bytes gilt noch" % i)
	for i in 3000:
		var junk := PackedByteArray()
		if i % 2:
			junk = good.duplicate()
			junk[dice.randi() % junk.size()] = dice.randi() & 255
		else:
			for k in dice.randi_range(0, 40):
				junk.append(dice.randi() & 255)
		NetPack.unpack(junk)
	# Eine Liste mit einer Milliarde Einträgen und eine, die endlos verschachtelt ist.
	check(not NetPack.unpack(PackedByteArray([NetPack.LIST, 255, 255, 255, 127]))[0], "Erfundene Länge")
	var deep := PackedByteArray()
	for i in 100:
		deep.append_array([NetPack.LIST, 1])
	check(not NetPack.unpack(deep)[0], "Zu tief verschachtelt")
	check(not NetPack.fits([NAN], [TYPE_FLOAT]) and not NetPack.fits([1], [TYPE_FLOAT]) and NetPack.fits([1.0], [TYPE_FLOAT]), "Prüfung der Typen")


func test_net_motion_is_smooth_despite_jitter() -> void:
	var buffer := MotionBuffer.new([1])
	var dice := RandomNumberGenerator.new()
	dice.seed = 3
	var mail := []
	# 2 m/s geradeaus, 20 Pakete je Sekunde, 60 bis 100 ms unterwegs, jedes zehnte fehlt.
	for i in 100:
		if dice.randf() > 0.1:
			mail.append([i * 0.05 + 0.06 + dice.randf() * 0.04, i * 0.05])
	var last := NAN
	var worst := 0.0
	for frame in 300:
		var now := frame / 60.0
		while mail and mail[0][0] <= now:
			var sent: float = mail.pop_front()[1]
			buffer.push(sent, PackedFloat32Array([sent * 2.0, 0.0]), now)
		if buffer.is_empty() or now < 0.5:
			continue
		var at := buffer.sample(now)[0]
		if not is_nan(last):
			worst = maxf(worst, absf(at - last - 2.0 / 60.0))
		last = at
	check(worst < 0.025, "Ruckt um bis zu %.3f m" % worst)
	buffer.jump(PackedFloat32Array([0, 3.1]))
	buffer.push(10.0, PackedFloat32Array([0, 3.1]), 10.0)
	buffer.push(10.1, PackedFloat32Array([0, -3.1]), 10.1)
	check(absf(absf(buffer.sample(10.15)[1]) - PI) < 0.05, "Dreht sich außen herum: %s" % buffer.sample(10.15)[1])


func test_net_codes_and_names() -> void:
	var codes := {}
	for i in 200:
		var code := NetSession.new_code()
		check(NetSession.is_code(code), "Kein Code: %s" % code)
		codes[code] = true
	check(codes.size() > 195, "Codes wiederholen sich")
	check(not NetSession.is_code("12345") and not NetSession.is_code("12a456") and not NetSession.is_code("1234567"), "Falscher Code gilt")
	check(NetSession.clean_name("  A\nb\u0007  ") == "Ab" and NetSession.clean_name("x".repeat(99)).length() == NetRules.NAME_LENGTH, "Name bleibt schmutzig")
	check(NetSession.clean_name(" ") != "", "Leerer Name")


func test_net_lan_search_finds_only_the_right_code() -> void:
	var host := LanFinder.new()
	host.local = true
	host.announce("123456", null, 4711, func() -> int: return 2)
	var results := []
	for code: String in ["123456", "654321"]:
		var seeker := LanFinder.new()
		seeker.local = true
		seeker.found.connect(func(address: String, port: int) -> void: results.append([code, address, port]))
		seeker.seek(code, null)
		for i in 40:
			seeker.poll(0.05)
			host.poll(0.05)
			OS.delay_msec(1)
		seeker.stop()
	host.stop()
	check(results == [["123456", "127.0.0.1", 4711]], "Gefunden: %s" % [results])


func test_net_lan_search_calls_from_every_card() -> void:
	check(LanFinder.calls_for("192.168.178.20") == ["255.255.255.255", "192.168.178.255", "192.168.255.255", "192.255.255.255"],
			"Ruft: %s" % [LanFinder.calls_for("192.168.178.20")])
	for address in LanFinder.own_addresses(false):
		check(address.is_valid_ip_address() and not address.begins_with("127.") and not address.begins_with("169.254."), "Unbrauchbare Karte")


func test_net_pasted_address() -> void:
	check(NetSession.read_way("192.0.2.7:47999 123456") == {"ways": [["192.0.2.7", 47999]], "code": "123456"}, "Mit Anschluss")
	check(NetSession.read_way(" 654321\n192.0.2.7, 2001:db8::7 [2001:db8::8]:5 ") == {"ways": [["192.0.2.7", NetRules.GAME_PORT],
			["2001:db8::7", NetRules.GAME_PORT], ["2001:db8::8", 5]], "code": "654321"}, "Mehrere")
	check(NetSession.read_way("hallo 1.2.3 1.2.3.4:99999 12345") == {"ways": [], "code": ""}, "Unsinn")
	check(NetSession.read_way("1.2.3.4 ".repeat(40)).ways.size() == NetRules.MOST_ADDRESSES, "Zu viele")


## Erste Adresse tot, zweite richtig: So kommt man auch über IPv6 oder ein virtuelles Netz zum Host.
func test_net_second_address_gets_through() -> void:
	var host := EnetTransport.new()
	var port := host.host(0, 1, true)
	var guest := EnetTransport.new()
	var here := [0]
	guest.joined.connect(func(_peer: int) -> void: here[0] += 1)
	check(guest.join("127.0.0.1", 9), "Erste Adresse")
	guest.poll()
	check(guest.join("127.0.0.1", port), "Zweite Adresse")
	for i in 200:
		host.poll()
		guest.poll()
		if here[0]:
			break
		OS.delay_msec(5)
	check(here[0] == 1, "Kommt nicht durch")
	guest.close()
	host.close()


func test_net_firewall_rules_are_read_right() -> void:
	var exe := "C:/Spiele/PicknPack.exe"
	var rule := "v2.32|Action=%s|Active=%s|Dir=In|Protocol=17|App=C:\\Spiele\\PicknPack.exe|Name=Spiel|"
	check(Firewall.shuts_out("x\r\n" + rule % ["Block", "TRUE"], exe), "Sperre übersehen")
	check(not Firewall.shuts_out(rule % ["Allow", "TRUE"] + "\n" + rule % ["Block", "FALSE"], exe), "Erlaubt gilt als gesperrt")
	check(not Firewall.shuts_out(rule % ["Block", "TRUE"], "C:/Anderswo/PicknPack.exe"), "Fremde Regel")


## Steht im Test für den Dienst: spricht dieselbe Sprache wie dienst/src/index.js, für einen Host und einen Gast.
class Service:
	var url := ""
	var host: WebSocketPeer
	var guest: WebSocketPeer
	var letters := 0
	## Damit kommt jeder an die Tür: Antwort statt Einlass.
	var refuses := ""
	var _server := TCPServer.new()
	var _new: Array[WebSocketPeer] = []

	func _init() -> void:
		_server.listen(0, "127.0.0.1")
		url = "ws://127.0.0.1:%d" % _server.get_local_port()

	func poll() -> void:
		while _server.is_connection_available():
			var line := WebSocketPeer.new()
			line.inbound_buffer_size = 1 << 22
			line.outbound_buffer_size = 1 << 22
			line.max_queued_packets = 4096
			line.accept_stream(_server.take_connection())
			_new.append(line)
		for line in _new.duplicate():
			line.poll()
			if line.get_ready_state() != WebSocketPeer.STATE_OPEN:
				continue
			_new.erase(line)
			if refuses:
				line.send_text(JSON.stringify({"t": "zu", "grund": refuses}))
				guest = line
			elif host == null or host.get_ready_state() != WebSocketPeer.STATE_OPEN:
				host = line
				host.send_text('{"t":"offen","code":"424242","key":"k"}')
			else:
				guest = line
				guest.send_text('{"t":"da"}')
				host.send_text('{"t":"kommt","n":7}')
		for line: WebSocketPeer in [host, guest]:
			if line == null:
				continue
			line.poll()
			while line.get_available_packet_count() > 0:
				var data := line.get_packet()
				if line.was_string_packet():
					continue
				letters += 1
				if line == guest and host and host.get_ready_state() == WebSocketPeer.STATE_OPEN:
					host.put_packet(PackedByteArray([7]) + data)
				elif line == host and guest and guest.get_ready_state() == WebSocketPeer.STATE_OPEN:
					guest.put_packet(data.slice(5))


func _relay_pair(service: Service, post: Array) -> Array[RelayTransport]:
	var lines: Array[RelayTransport] = [RelayTransport.new(), RelayTransport.new()]
	for i in 2:
		lines[i].joined.connect(func(peer: int) -> void: post.append([i, "da", peer]))
		lines[i].left.connect(func(peer: int) -> void: post.append([i, "weg", peer]))
		lines[i].received.connect(func(peer: int, data: PackedByteArray, lane: int) -> void: post.append([i, peer, data.get_string_from_utf8(), lane]))
	lines[0].host(service.url, "8 1", "111111")
	await _turn(service, lines, func() -> bool: return lines[0].is_ready())
	lines[1].join(service.url, "8 1", "424242")
	await _turn(service, lines, func() -> bool: return post.size() >= 2)
	return lines


func _turn(service: Service, lines: Array, done: Callable) -> bool:
	for i in 400:
		service.poll()
		for line: RelayTransport in lines:
			line.poll()
		if done.call():
			return true
		OS.delay_msec(5)
	return false


func test_net_online_line_bundles_letters() -> void:
	var service := Service.new()
	var post := []
	var lines := await _relay_pair(service, post)
	check(post == [[0, "da", 7], [1, "da", 0]] or post == [[1, "da", 0], [0, "da", 7]], "Beide da: %s" % [post])
	post.clear()
	await _turn(service, lines, func() -> bool: return Time.get_ticks_msec() - lines[0]._last > 200)
	var before := service.letters
	for i in 5:
		lines[0].send(7, ("lage %d" % i).to_utf8_buffer(), Transport.LATEST)
	lines[0].send(7, "sicher".to_utf8_buffer())
	lines[0].send(7, "ton".to_utf8_buffer(), Transport.VOICE)
	lines[0].send(3, "niemand".to_utf8_buffer())
	check(await _turn(service, lines, func() -> bool: return post.size() >= 3), "Nichts kommt an: %s" % [post])
	check(post == [[1, 0, "lage 4", Transport.LATEST], [1, 0, "sicher", Transport.SURE], [1, 0, "ton", Transport.VOICE]], "Kam an: %s" % [post])
	check(service.letters - before <= 2, "%d Briefe" % (service.letters - before))
	lines[1].send(0, "zurück".to_utf8_buffer())
	await _turn(service, lines, func() -> bool: return post.size() >= 4)
	check(post[-1] == [0, 7, "zurück", Transport.SURE], "Vom Gast: %s" % [post[-1]])
	# Kaputte Briefe tun nichts.
	service.guest.put_packet(PackedByteArray([0, 255, 255, 255, 255, 1]))
	service.guest.put_packet(PackedByteArray([1, 2]))
	service.guest.send_text("kein json")
	service.host.put_packet(PackedByteArray())
	await _turn(service, lines, func() -> bool: return false if post.size() < 5 else true)
	check(post.size() == 4 and lines[1].why == &"", "Unsinn wirkt: %s" % [post])
	# Der Dienst macht für heute zu.
	service.guest.send_text('{"t":"zu","grund":"ausgelastet"}')
	service.host.send_text('{"t":"zu","grund":"ausgelastet"}')
	await _turn(service, lines, func() -> bool: return post.size() >= 6)
	check(lines[0].why == &"ausgelastet" and lines[1].why == &"ausgelastet" and [0, "weg", 7] in post and [1, "weg", 0] in post, "Schluss: %s" % [post])


func test_net_online_host_gets_the_code_back() -> void:
	var service := Service.new()
	var post := []
	var lines := await _relay_pair(service, post)
	service.host.close(4999)
	check(await _turn(service, lines, func() -> bool: return [0, "weg", 7] in post), "Host merkt den Abriss nicht")
	lines[0]._again = 1
	check(await _turn(service, lines, func() -> bool: return lines[0].is_ready()) and lines[0].why == &"", "Kommt nicht wieder")
	for line in lines:
		line.close()


func test_net_online_refusals_are_told() -> void:
	var service := Service.new()
	service.refuses = "version"
	var line := RelayTransport.new()
	var gone := [0]
	line.left.connect(func(_peer: int) -> void: gone[0] += 1)
	line.join(service.url, "7 1", "424242")
	await _turn(service, [line], func() -> bool: return line.why != &"")
	check(line.why == &"version" and gone[0] == 1, "Grund: %s, %d-mal" % [line.why, gone[0]])


func test_net_silence_ends_the_line_in_time() -> void:
	var host := EnetTransport.new()
	var guest := EnetTransport.new()
	var port := host.host(0, 3, true)
	guest.join("127.0.0.1", port)
	var seen := []
	host.joined.connect(func(peer: int) -> void:
		seen.append("da")
		host.allow_silence(peer, 0.6))
	host.left.connect(func(_peer: int) -> void: seen.append("weg"))
	for i in 100:
		host.poll()
		guest.poll()
		if i % 10 == 0:
			guest.send(0, PackedByteArray([1]))
		OS.delay_msec(10)
	check(seen == ["da"], "Wer redet, bleibt: %s" % [seen])
	for i in 90:
		host.poll()
		OS.delay_msec(10)
	check(seen == ["da", "weg"], "Verstummt: %s" % [seen])
	host.close()
	guest.close()


func test_net_joining_shows_everyone_the_world() -> void:
	await _open()
	var ada := await _join()
	check(ada.number > 0 and _host.people[ada.number] == "Ada", "Nicht dabei: %s" % [_host.people])
	check(ada.truth[&"pallets"].size() == get_tree().get_nodes_in_group("pallets").size(), "Paletten fehlen")
	check(ada.truth[&"vehicles"].size() == get_tree().get_nodes_in_group("vehicles").size(), "Fahrzeuge fehlen")
	check(ada.truth[&"game"][&"money"] == _game.money, "Geld stimmt nicht")
	check(ada.truth[&"people"][0][0] == "Host", "Der Host fehlt")
	_game.money += 5
	await _until(ada, func() -> bool: return ada.truth[&"game"][&"money"] == _game.money)
	check(ada.truth[&"game"][&"money"] == _game.money, "Neues Geld kommt nicht an")
	var twin := await _join()
	check(_host.people[twin.number] == "Ada 2", "Zwei gleiche Namen: %s" % [_host.people])


func test_net_wrong_code_version_and_full_round_are_refused() -> void:
	await _open()
	for case: Array in [["000000" if _host.code != "000000" else "111111", "", &"code"], [_host.code, "0 alt", &"version"]]:
		var guest := Guest.new(_line)
		guest.hello(case[0], "Eva", case[1])
		await _until(guest, func() -> bool: return guest.gone)
		check(guest.refused == case[2] and guest.gone, "%s statt %s" % [guest.refused, case[2]])
	for i in NetRules.MAX_PLAYERS - 1:
		await _join("Gast")
	var late := await _join()
	check(late.refused == &"voll" and _host.people.size() == NetRules.MAX_PLAYERS, "Einer zu viel: %s" % late.refused)


func test_net_guessing_codes_is_limited() -> void:
	await _open()
	var guest := Guest.new(_line)
	await physics_frames(2)
	# Alle über dieselbe Adresse, auch über mehrere Leitungen hinweg.
	_host._wrong[_line.origin(1)] = [NetRules.WRONG_CODES, 60.0]
	guest.hello(_host.code)
	await _until(guest, func() -> bool: return guest.gone)
	check(guest.refused == &"code", "Nach zu vielen Versuchen kommt man trotzdem hinein")


# --- Handgriffe -----------------------------------------------------------------------------------


## Eine Palette im Fach und ein Platz davor.
func _stocked() -> Pallet:
	for pallet: Pallet in get_tree().get_nodes_in_group("pallets"):
		if pallet.rack and pallet.crates.size() >= 8 and pallet.global_position.y < 0.5:
			return pallet
	return null


func _stand_at(guest: Guest, at: Vector3) -> void:
	var person: RemotePlayer = (_host.world as HostWorld).people[guest.number]
	person.claimed = Vector3(at.x, 0, at.z)
	guest.pose(Vector3(at.x, 0, at.z))
	await _until(guest, func() -> bool: return person.has_meta(&"pose"))


func test_net_two_hands_on_the_same_crate() -> void:
	await _open()
	var ada := await _join("Ada")
	var bob := await _join("Bob")
	var pallet := _stocked()
	var id: int = pallet.get_meta(&"net")
	var good: StringName = pallet.crates.back()
	pallet.crates.resize(1)
	good = pallet.crates[0]
	pallet._refresh()
	await _stand_at(ada, pallet.global_position)
	await _stand_at(bob, pallet.global_position)
	ada.wish(&"take", [id, 1, good])
	bob.wish(&"take", [id, 1, good])
	for guest: Guest in [ada, bob]:
		await _until(guest, guest.is_answered)
	var world := _host.world as HostWorld
	var held: int = world.people[ada.number].carried.size() + world.people[bob.number].carried.size()
	check(held == 1 and pallet.crates.is_empty(), "%d Kisten aus einer" % held)
	check(ada.truth[&"people"][ada.number][1].size() + bob.truth[&"people"][bob.number][1].size() == 1, "Die Gäste sehen es anders")


func test_net_host_checks_reach_and_amount() -> void:
	await _open()
	var ada := await _join()
	var pallet := _stocked()
	var id: int = pallet.get_meta(&"net")
	var before := pallet.crates.size()
	var good: StringName = pallet.crates.back()
	var person: RemotePlayer = (_host.world as HostWorld).people[ada.number]
	await _stand_at(ada, pallet.global_position + Vector3(12, 0, 0))
	await _ask(ada, &"take", [id, 1, good])
	check(person.carried.is_empty(), "Greift über zwölf Meter")
	await _stand_at(ada, pallet.global_position)
	for count: int in [0, -3, 999]:
		await _ask(ada, &"take", [id, count, good])
	await _ask(ada, &"take", [id, 1, &"gibt es nicht"])
	await _ask(ada, &"take", [987654, 1, good])
	await _ask(ada, &"put", [id, 1, good])
	await _ask(ada, &"lower", [0, 0])
	await _ask(ada, &"fork", [id])
	check(person.carried.is_empty() and pallet.crates.size() == before, "Unmögliches ging: %s" % [person.carried])
	await _ask(ada, &"take", [id, 1, good])
	check(person.carried == [good] and pallet.crates.size() == before - 1, "Erlaubtes geht nicht")
	check(_host.people.has(ada.number), "Wegen Wünschen hinausgeworfen, die nur nicht gingen")


func test_net_nobody_runs_faster_than_allowed() -> void:
	await _open()
	var ada := await _join()
	var person: RemotePlayer = (_host.world as HostWorld).people[ada.number]
	var start := person.claimed
	ada.pose(start + Vector3(0, 0, 30))
	await _until(ada, func() -> bool: return ada.heard.any(func(message: Array) -> bool: return message[0] == NetSession.PLACE))
	check(person.claimed == start, "Gesprungen nach %s" % person.claimed)
	check(ada.heard.any(func(message: Array) -> bool: return message[0] == NetSession.PLACE), "Wird nicht zurückgestellt")


func test_net_a_vehicle_has_one_driver() -> void:
	await _open()
	var ada := await _join("Ada")
	var bob := await _join("Bob")
	var jack: Vehicle = get_tree().get_nodes_in_group("vehicles").filter(func(vehicle: Vehicle) -> bool: return vehicle is PalletJack)[0]
	var id: int = jack.get_meta(&"net")
	for guest: Guest in [ada, bob]:
		await _stand_at(guest, jack.global_position + Vector3(1, 0, 0))
		await _ask(guest, &"enter", [id])
	check((jack.driver as RemotePlayer).shown_name == "Ada", "Am Steuer: %s" % jack.driver)
	check((_host.world as HostWorld).people[bob.number].vehicle == null, "Zwei am Steuer")
	check(not _game.player._usable(jack), "Der Host kann in ein besetztes Fahrzeug steigen")
	# Ada verschwindet, während sie fährt: Es ist wieder frei.
	ada.line.close()
	await _until(bob, func() -> bool: return jack.driver == null)
	check(jack.driver == null and _game.player._usable(jack), "Bleibt besetzt")
	await _until(bob, func() -> bool: return bob.truth[&"vehicles"][id][2] == -1)
	check(bob.truth[&"vehicles"][id][2] == -1 and bob.truth[&"people"][ada.number] == null, "Bob sieht Ada noch")


## Trägt jemand schon das Letzte heran, schickt der Wegweiser niemanden mehr danach.
func test_net_guide_counts_what_others_carry() -> void:
	await _open()
	_game.day.changed = true
	_game.day.phase = Day.Phase.WORK
	var ada := await _join()
	var good: StringName = _stocked().crates.back()
	_game.orders.resize(1)
	_game.orders[0].lines = {good: 4}
	_game.orders[0].quirks.clear()
	var jack: Vehicle = get_tree().get_nodes_in_group("vehicles").filter(func(vehicle: Vehicle) -> bool: return vehicle is PalletJack)[0]
	jack.global_position = Hall.EMPTY_STACK - Vector3(0, 0, jack.load_z)
	_game.player.enter(jack)
	jack.grab(Pallet.create())
	await physics_frames(60)
	_game.player.leave()
	check(jack.load_pallet != null, "Keine Palette")
	check(Guide.next_step(_game).get("note") == "4×", "Allein: %s" % [Guide.next_step(_game)])
	var person: RemotePlayer = (_host.world as HostWorld).people[ada.number]
	person.carried.assign([good, good, good])
	check(Guide.next_step(_game).get("note") == "1×", "Zu zweit: %s" % [Guide.next_step(_game)])
	person.carried.append(good)
	check(Guide.next_step(_game).is_empty(), "Schickt trotzdem los: %s" % [Guide.next_step(_game)])
	# Jemand ist schneller aufgestiegen, das Letzte hat man aber selbst in der Hand: Es gehört noch darauf.
	jack.load_pallet.add_crate(good)
	person.carried.clear()
	jack.driver = person
	_game.player.carried.assign([good, good, good])
	check(Guide.next_step(_game).get("sign") == &"abstellen", "Rest in der Hand vergessen: %s" % [Guide.next_step(_game)])
	_game.player.carried.clear()
	check(Guide.next_step(_game).get("sign") != &"abstellen", "Ohne Ware zum fremden BT: %s" % [Guide.next_step(_game)])
	jack.driver = null


## Reißt die Leitung, ist der Platz noch da: gleiche Nummer, dieselbe Stelle, und was man trug.
func test_net_a_lost_guest_gets_the_old_seat_back() -> void:
	await _open()
	var ada := await _join()
	var bob := await _join("Bob")
	var pallet := _stocked()
	await _stand_at(ada, pallet.global_position + Vector3(0, 0, 1.0))
	var good: StringName = pallet.crates.back()
	await _ask(ada, &"take", [pallet.get_meta(&"net"), 2, good])
	var world := _host.world as HostWorld
	var spot: Vector3 = world.people[ada.number].claimed
	check(world.people[ada.number].carried == [good, good], "Trägt %s" % [world.people[ada.number].carried])
	ada.line.cut()
	await physics_frames(20)
	check(not _host.people.has(ada.number) and get_tree().get_nodes_in_group("lying").size() == 2, "Nicht abgelegt")
	var other := await _join("Ada")
	check(other.number != ada.number and world.people[other.number].carried.is_empty(), "Ohne Schlüssel auf dem Platz")
	var again := await _join("Ada", ada.token)
	check(again.number == ada.number, "Nummer %d statt %d" % [again.number, ada.number])
	check(world.people[again.number].carried == [good, good], "Wieder da mit %s" % [world.people[again.number].carried])
	check(world.people[again.number].claimed.distance_to(spot) < 0.1 and (again.snapshot.player[0] as Vector3).distance_to(spot) < 0.1, "Steht woanders")
	check(get_tree().get_nodes_in_group("lying").is_empty(), "Liegt doppelt da")
	# Die Leitung trägt auch danach: Wünsche kommen unter der alten Nummer an.
	await _ask(again, &"put", [pallet.get_meta(&"net"), 2, good])
	check(world.people[again.number].carried.is_empty(), "Wunsch kam nicht an")
	check(bob.refused == &"" and _host.people.size() == 4, "Runde: %s" % [_host.people])


## Wer schneller zurück ist, als das Schweigen auffällt, verdrängt die eigene tote Leitung, auch vom Steuer.
func test_net_coming_back_before_the_host_noticed() -> void:
	await _open()
	var ada := await _join()
	var jack: Vehicle = get_tree().get_nodes_in_group("vehicles").filter(func(vehicle: Vehicle) -> bool: return vehicle is PalletJack)[0]
	await _stand_at(ada, jack.global_position + Vector3(1.0, 0, 0))
	await _ask(ada, &"enter", [jack.get_meta(&"net")])
	var world := _host.world as HostWorld
	check(jack.driver == world.people[ada.number], "Sitzt nicht")
	var again := await _join("Ada", ada.token)
	check(again.number == ada.number and _host.people.size() == 2, "Runde: %s" % [_host.people])
	check(jack.driver == world.people[again.number], "Nicht wieder am Steuer")
	await physics_frames(30)
	check(_host.people.has(again.number), "Die alte Leitung warf die neue hinaus")


func test_net_a_kept_seat_ends() -> void:
	await _open()
	var ada := await _join()
	ada.line.cut()
	await physics_frames(5)
	check(_host._kept.size() == 1, "Platz nicht frei gehalten")
	_host.clock += NetRules.KEEP_SEAT + 1.0
	await physics_frames(2)
	var late := await _join("Ada", ada.token)
	check(late.number != ada.number and _host._kept.is_empty(), "Platz gilt noch")
	late.line.close()
	await physics_frames(5)
	check(_host._kept.is_empty(), "Wer selbst geht, hält keinen Platz")


## Mitten in der Schicht dazu: Alles, was gerade los ist, kommt an.
func test_net_joining_in_the_middle_of_a_shift() -> void:
	await _open()
	_game.day.changed = true
	_game.day.phase = Day.Phase.WORK
	var ada := await _join()
	var pallet := _stocked()
	await _stand_at(ada, pallet.global_position + Vector3(0, 0, 1.0))
	var good: StringName = pallet.crates.back()
	await _ask(ada, &"take", [pallet.get_meta(&"net"), 1, good])
	LooseCrate.drop(_game, &"aepfel", Transform3D(Basis.IDENTITY, Vector3(4, 0.5, 6)))
	_game.orders[0].rush = 50.0
	_game.money = 777
	await physics_frames(60)
	var bob := await _join("Bob")
	check(await _until(bob, func() -> bool: return bob.truth[&"people"].has(ada.number)), "Sieht Ada nicht")
	check(bob.truth[&"people"][ada.number][1] == [good], "Ada trägt %s" % [bob.truth[&"people"][ada.number]])
	check(bob.id_of(&"lying", func(state: Array) -> bool: return state[0] == &"aepfel") > 0, "Kiste am Boden fehlt")
	check(bob.truth[&"game"][&"money"] == 777 and bob.truth[&"game"][&"phase"][0] == Day.Phase.WORK, "Stand: %s" % [bob.truth[&"game"][&"phase"]])
	check(bob.truth[&"game"][&"orders"].size() == _game.orders.size() and bob.truth[&"game"][&"orders"][0][7], "Aufträge fehlen")


func test_net_pointing_reaches_the_others() -> void:
	await _open()
	var ada := await _join()
	var bob := await _join("Bob")
	var pallet := _stocked()
	var id: int = pallet.get_meta(&"net")
	await _stand_at(ada, pallet.global_position)
	var told := func(guest: Guest) -> Array: return guest.heard.filter(func(message: Array) -> bool: return message[0] == NetSession.EVENT and message[1] == &"point")
	await _ask(ada, &"point", [pallet.global_position, id])
	await _until(bob, func() -> bool: return not told.call(bob).is_empty())
	check(told.call(bob).size() == 1 and told.call(bob)[0].slice(2) == [ada.number, pallet.global_position, id], "Bob: %s" % [told.call(bob)])
	check(told.call(ada).is_empty() and _host.marks[ada.number].node == pallet, "Beim Host: %s" % [_host.marks])
	# Zu weit weg und zu oft geht nicht hinaus.
	await _ask(ada, &"point", [Vector3(0, 0, 500), 0])
	for i in 5:
		ada.wish(&"point", [pallet.global_position, id])
	await _until(ada, ada.is_answered)
	await physics_frames(10)
	bob.line.poll()
	check(told.call(bob).size() <= 2, "%d Zeichen" % told.call(bob).size())
	_host.clock += 1.0
	_host.point(Vector3(1, 0, 2), null)
	await _until(bob, func() -> bool: return told.call(bob).any(func(message: Array) -> bool: return message[2] == 0))
	check(told.call(bob)[-1].slice(2) == [0, Vector3(1, 0, 2), 0], "Vom Host: %s" % [told.call(bob)[-1]])


func test_net_greeting_reaches_everyone_once() -> void:
	await _open()
	var ada := await _join()
	var bob := await _join("Bob")
	await _stand_at(ada, _game.player.global_position + Vector3(2, 0, 0))
	await _stand_at(bob, _game.player.global_position + Vector3(3, 0, 0))
	var told := func(guest: Guest) -> Array: return guest.heard.filter(func(message: Array) -> bool: return message[0] == NetSession.EVENT and message[1] == &"greet")
	var world := _host.world as HostWorld
	for i in 5:
		ada.wish(&"greet", [bob.number])
	await _until(bob, func() -> bool: return not told.call(bob).is_empty())
	await physics_frames(5)
	bob.line.poll()
	check(told.call(bob) == [[NetSession.EVENT, &"greet", ada.number, bob.number]], "Bob: %s" % [told.call(bob)])
	check(world.people[ada.number]._avatar._cheer > 0.0, "Ada hebt die Arme nicht")
	# Den Host grüßen, und jemanden, den es nicht gibt.
	_host.clock += NetRules.GREET_EVERY
	var said: Array = []
	_game.message.connect(func(text: String) -> void: said.append(text))
	await _ask(ada, &"greet", [0])
	_host.clock += NetRules.GREET_EVERY
	await _ask(ada, &"greet", [99])
	check(said.size() == 1 and "Ada" in said[0], "Host liest: %s" % [said])
	bob.line.poll()
	check(not bob.heard.any(func(message: Array) -> bool: return message[0] == NetSession.EVENT and message[1] == &"message" and said[0] == message[2]), "Bob liest, was dem Host gilt")


## Auch Gäste fahren die Scheuersaugmaschine: Der Gastgeber saugt mit und sagt den anderen, wie voll sie ist.
func test_net_a_guest_scrubs_the_floor() -> void:
	await _open()
	var ada := await _join()
	var bob := await _join("Bob")
	var scrubber: Scrubber = get_tree().get_nodes_in_group("vehicles").filter(func(vehicle: Vehicle) -> bool: return vehicle is Scrubber)[0]
	var id: int = scrubber.get_meta(&"net")
	scrubber.global_transform = Transform3D(Basis.IDENTITY, Vector3(0, 0, 8))
	await physics_frames(10)
	await _stand_at(ada, Vector3(1.0, 0, 8))
	await _ask(ada, &"enter", [id])
	check(scrubber.driver != null, "Steigt nicht auf")
	Spills.pour(Vector3(0, 0, 5.5), &"milch", 1.0)
	await physics_frames(120)
	var wet := Spills.total()
	await _ask(ada, &"scrub", [true])
	check(scrubber.working, "Bürsten bleiben oben")
	await physics_frames(50)
	for i in 160:
		ada.clock += 0.05
		ada.say([NetSession.POSE, ada.clock, true, PackedFloat32Array([0, 8.0 - i * 0.03, 0, 0.6, 0, 0, 0, 0])])
		ada.line.poll()
		bob.line.poll()
		await physics_frames(3)
	check(Spills.total() < wet * 0.8, "Noch %.2f von %.2f l" % [Spills.total(), wet])
	check(scrubber.dirty > 0.1 and FloorCare.cleanness(Vector3(0, 0, 6)) > 0.8, "Tank %.2f, sauber %.2f" % [scrubber.dirty, FloorCare.cleanness(Vector3(0, 0, 6))])
	await _until(bob, func() -> bool: return bob.truth[&"vehicles"][id][6] == true)
	check(bob.truth[&"vehicles"][id][6] and absf(bob.truth[&"vehicles"][id][7] - scrubber.dirty) <= NetRules.TANK_STEP, "Bob: %s" % [bob.truth[&"vehicles"][id]])


## Geräte holen den Ton unterschiedlich grob ab, von 10 ms bis zu den 200 ms mancher Funkkopfhörer. Gezählt wird, wie viel Stille
## mitten im Reden herauskommt, wie viel überbrückt und wie viel verworfen wird. hang: ein Bild von 120 ms je Sekunde.
func _hear_through(piece: float, hang := false) -> Dictionary:
	var pace := SpeakerPace.new()
	var voice := VoiceStream.new()
	var pack := VoiceCodec.new().pack(PackedFloat32Array(range(VoiceCodec.BLOCK).map(func(i: int) -> float: return sin(i * 0.2) * 0.3)))
	var filled := 0.0
	var clock := 0.0
	var taken := 0.0
	var sent := 0
	var spoken := 0.0
	var holes := 0.0
	var most := 0.0
	var frame := 0
	var early := 0
	while clock < 20.0:
		frame += 1
		if clock < 2.0:
			early = voice.tossed
		var delta := 0.12 if hang and frame % 60 == 0 else 1.0 / 60
		clock += delta
		# Immer 0,9 s reden, 1,1 s schweigen.
		while spoken < clock:
			var beat := fmod(spoken, 2.0)
			if beat < 0.9:
				voice.take(sent, beat >= 0.88, pack)
				sent += 1
			spoken += 0.02
		while taken + piece < clock:
			taken += piece
			# Im ersten Satz lernt es noch. Pausen zählen nicht.
			if clock > 2.0 and voice.speaking:
				holes += maxf(piece - filled, 0.0)
			filled = maxf(filled - piece, 0.0)
		if voice.speaking or voice.is_ready():
			var more := [0.0]
			pace.feed(voice, filled, clock, func(_block: PackedFloat32Array) -> bool:
				more[0] += 0.02
				return true, func(length: float) -> void: more[0] += length)
			filled += more[0]
		most = maxf(most, filled)
	return {"holes": holes, "bridged": float(voice.bridged) / voice.played, "tossed": voice.tossed - early, "trimmed": voice.trimmed, "lost": sent - voice.played, "most": most, "piece": pace.piece()}


func test_net_voice_fits_any_speaker() -> void:
	for piece: float in [0.01, 0.032, 0.064, 0.096, 0.15, 0.2]:
		var got := _hear_through(piece)
		check(got.holes < 0.02 and got.bridged < 0.03 and got.tossed == 0 and got.trimmed < 10 and got.lost < 25, "Stück %d ms: %s" % [piece * 1000, got])
		check(got.most < piece + 0.1, "Stück %d ms: Vorrat bis %d ms" % [piece * 1000, got.most * 1000])
	# Hängt das Spiel, hält es das nicht für ein grobes Gerät.
	var hung := _hear_through(0.01, true)
	check(hung.piece < 0.05, "Hänger als Gerät gemerkt: %s" % hung)
	# Und ein Gerät, das nicht mehr da ist, wird vergessen.
	var pace := SpeakerPace.new()
	pace.see(0.3, 0.0)
	pace.see(0.1, 0.016)
	check(pace.piece() > 0.15, "Merkt das Stück nicht: %.3f" % pace.piece())
	for i in 1400:
		pace.see(0.1, 0.032 + i * 0.016)
	check(pace.piece() < 0.01, "Vergisst nicht: %.3f" % pace.piece())


## Eine Runde mit Ada am Morgen eines neuen Tages.
func _morning() -> Guest:
	await _open()
	_game.day.arrive()
	var ada := await _join()
	return ada


func _day(guest: Guest) -> Array:
	return guest.truth[&"game"][&"round"]


func test_net_day_a_guest_clocks_in_for_all() -> void:
	var ada := await _morning()
	var day := _game.day
	await _ask(ada, &"stamp", [])
	check(day.phase == Day.Phase.MORNING, "Stempelt aus der Ferne")
	await _stand_at(ada, Entrance.CLOCK)
	await _ask(ada, &"stamp", [])
	check(day.phase == Day.Phase.MEETING, "Eingestempelt: %d" % day.phase)
	check(await _until(ada, func() -> bool: return ada.truth[&"game"][&"phase"][0] == Day.Phase.MEETING), "Kommt nicht an")


func test_net_day_guests_wish_and_the_host_decides() -> void:
	var ada := await _morning()
	var day := _game.day
	day._stamp()
	await physics_frames(10)
	day.meeting.open()
	var view: MeetingView = _game.get_node("Hud")._meeting
	check(view.is_open, "Karten fehlen")
	check(await _until(ada, func() -> bool: return _day(ada)[0]), "Gast sieht die Besprechung nicht")
	check(_day(ada)[2] == Array(view.ids), "Andere Karten: %s" % [_day(ada)[2]])
	var wanted: StringName = view.ids.back()
	await _ask(ada, &"wish", [&"unsinn"])
	check(_host.together.wishes.is_empty(), "Nimmt Unsinn an")
	await _ask(ada, &"wish", [wanted])
	await physics_frames(3)
	check(_host.together.wishes == {ada.number: wanted} and view._chips.back().get_child_count() == 1, "Wunsch: %s" % [_host.together.wishes])
	check(day.phase == Day.Phase.MEETING and day.meeting.choice == &"", "Gast hat entschieden")
	await _ask(ada, &"wish", [wanted])
	check(_host.together.wishes.is_empty(), "Wunsch geht nicht zurück")
	view._waited = 1.0
	view.choose(0)
	check(await _until(ada, func() -> bool: return _day(ada)[1] != &"" and _day(ada)[2] == Array(view.ids)), "Zweite Reihe fehlt beim Gast")
	view._waited = 1.0
	view.choose(0)
	check(day.phase == Day.Phase.WORK, "Schicht beginnt nicht")
	check(await _until(ada, func() -> bool: return not _day(ada)[0] and ada.truth[&"game"][&"phase"][0] == Day.Phase.WORK), "Gast bleibt in der Besprechung")


## Feierabend ist, wenn alle ausgestempelt haben; der Tag wechselt, wenn alle fertig sind.
## Vorfall und Mittag: Wer dort steht, erledigt es für alle, entschieden wird beim Host.
func test_net_guest_does_the_errand() -> void:
	await _open()
	_game.day.running = true
	var incidents := _game.day.incidents
	incidents.today = &"besuch"
	incidents.step = 0
	_game.day.minutes = Incidents.starts(_game.day.number) + 1.0
	var ada := await _join()
	await _stand_at(ada, Entrance.CLOCK + Vector3(0, 0, 30))
	await _ask(ada, &"errand", [0])
	check(incidents.step == 0, "Von weit weg erledigt")
	await _stand_at(ada, incidents.place(Incidents.LIST[&"besuch"].steps[0][0]))
	await _ask(ada, &"errand", [1])
	check(incidents.step == 0, "Falscher Schritt zählt")
	await _ask(ada, &"errand", [0])
	check(incidents.step == Incidents.DONE, "Schritt nicht erledigt: %d" % incidents.step)
	_game.day.minutes = Balance.DAY_LUNCH.x + 1.0
	await _stand_at(ada, incidents.place(&"theke"))
	await _ask(ada, &"eat", [])
	check(incidents.ate, "Gast kann nicht essen")


## Der Aufstieg bringt neue Ware. Gäste melden das selbst, vom Host kommt es nicht noch einmal.
func test_net_new_goods_are_told_once() -> void:
	await _open()
	var ada := await _join()
	_game.message.emit("Neu im Sortiment: Salz")
	_game.message.emit("Danach")
	var texts := func() -> Array: return ada.heard.filter(func(message: Array) -> bool: return message[0] == NetSession.EVENT and message[1] == &"message").map(func(message: Array) -> String: return message[2])
	check(await _until(ada, func() -> bool: return "Danach" in texts.call()), "Meldung fehlt: %s" % [texts.call()])
	check(texts.call().all(func(text: String) -> bool: return not text.begins_with("Neu im")), "Doppelt: %s" % [texts.call()])


func test_net_day_ends_together() -> void:
	await _open()
	var day := _game.day
	day.running = true
	day._before = {}
	day._count()
	var ada := await _join()
	await _stand_at(ada, Entrance.CLOCK)
	await _ask(ada, &"stamp", [])
	check(_host.together.stamped.is_empty(), "Vor Feierabend ausgestempelt")
	day.minutes = Balance.DAY_END + 1.0
	_game.progress.earn(1000)
	await _ask(ada, &"stamp", [])
	check(day.phase == Day.Phase.WORK and _host.together.stamped.has(ada.number), "Endet für alle mit dem Ersten")
	check("Kolli" in _host.together.waiting_text(_host.together.stamped) or _host.people[0] in _host.together.waiting_text(_host.together.stamped), "Wartet auf niemanden")
	_host.together.stamp()
	check(day.phase == Day.Phase.EVENING and _host.together.result.earned == 1000, "Kein Feierabend: %s" % [_host.together.result])
	check(await _until(ada, func() -> bool: return _day(ada)[7].get("earned") == 1000), "Bilanz fehlt beim Gast")
	# Eine abgebrochene Heimfahrt zählt so weit, wie sie kam.
	check(_host.together.ride_share(1.0, 0, 0.5) == roundi(Drive.bonus(1.0, 1000) / 4.0), "Halber Weg: %d" % _host.together.ride_share(1.0, 0, 0.5))
	# Die Heimfahrt zahlt anteilig und nur einmal.
	var money := _game.money
	await _ask(ada, &"home", [1.0, 0, 1.0])
	await _ask(ada, &"home", [1.0, 0, 1.0])
	check(_game.money - money == roundi(Drive.bonus(1.0, 1000) / 2.0), "Heimfahrt: %d" % (_game.money - money))
	var number := day.number
	await _ask(ada, &"ready", [])
	check(day.number == number, "Wartet nicht auf den Host")
	day._go_home(false)
	day.go_on()
	check(day.number == number + 1 and day.phase == Day.Phase.MORNING, "Kein neuer Tag")
	check(_host.together.ready.is_empty() and _host.together.result.is_empty(), "Rest vom Vortag")
	await _until(ada, func() -> bool: return ada.truth[&"game"][&"phase"][1] == number + 1)
	var at: Vector3 = (_host.world as HostWorld).people[ada.number].claimed
	check(at.distance_to(Day.car_spot(ada.number)) < 0.1 and at.distance_to(_game.player.global_position) > 0.6, "Ada steht bei %s" % at)


func test_net_day_does_not_wait_forever() -> void:
	await _open()
	var day := _game.day
	day.running = true
	var ada := await _join()
	day.minutes = Balance.DAY_END + 1.0
	_host.together.stamp()
	check(day.phase == Day.Phase.WORK, "Wartet nicht auf Ada")
	_host.together.tick(NetRules.STAMP_WAIT + 0.1)
	check(day.phase == Day.Phase.EVENING, "Frist gilt nicht")
	var number := day.number
	day._go_home(false)
	day.go_on()
	check(day.number == number, "Wechselt ohne Ada")
	# Wer geht, hält niemanden auf.
	ada.line.close()
	await physics_frames(5)
	check(day.number == number + 1, "Wartet auf jemanden, der weg ist")


func test_net_guests_suggest_and_the_host_buys() -> void:
	await _open()
	var ada := await _join()
	_game.money = 100000
	var id: StringName = Progress.UPGRADES.keys().filter(func(each: StringName) -> bool: return _game.progress.is_open(each))[0]
	var had := _game.progress.count(id)
	await _ask(ada, &"buy", [&"unsinn"])
	await _ask(ada, &"buy", [id])
	check(_game.progress.count(id) == had and _game.money == 100000 and _host.together.wants == {id: [ada.number]}, "Vorschlag: %s" % [_host.together.wants])
	check(await _until(ada, func() -> bool: return _day(ada)[8].has(id)), "Gast sieht den Vorschlag nicht")
	var hud: Hud = _game.get_node("Hud")
	hud.toggle_shop()
	check(hud._shop.chosen() == id and hud._shop._cards[id].askers.get_child_count() == 1, "Laden zeigt den Vorschlag nicht")
	hud._shop._buy(id)
	check(_game.progress.count(id) == had + 1 and _host.together.wants.is_empty(), "Gekauft, Vorschlag bleibt: %s" % [_host.together.wants])
	hud.toggle_shop()
	_host.together.free = true
	var money := _game.money
	var price := _game.progress.price(id)
	await _ask(ada, &"buy", [id])
	check(_game.progress.count(id) == had + 2 and _game.money == money - price, "Freier Einkauf geht nicht")
	_game.money = 0
	await _ask(ada, &"buy", [id])
	check(_game.progress.count(id) == had + 2 and _game.money == 0, "Kauft ohne Geld")
	# Was sich nicht mehr kaufen lässt, bleibt nicht als Vorschlag stehen.
	var locked: StringName = Progress.UPGRADES.keys().filter(func(each: StringName) -> bool: return not _game.progress.is_open(each))[0]
	_host.together.wants[locked] = [ada.number]
	_host.together.tick(0.0)
	check(_host.together.wants.is_empty(), "Vorschlag bleibt stehen, obwohl es ihn nicht mehr gibt")


## Planung: Gäste zeigen einen Umriss, der Host baut oder lehnt ab. Frei geht es sofort, und Unsinn ändert nichts.
func test_net_guests_plan_and_the_host_builds() -> void:
	await _open()
	var ada := await _join()
	var planner: Planner = _game.get_node("Planner")
	var spot := _rack_spot(planner)
	var racks := func() -> int: return get_tree().get_nodes_in_group("stores").size()
	var had: int = racks.call()
	_game.money = 100000
	var plans := _host.plans
	var build := func(item: StringName, at: Vector3) -> void: await _ask(ada, &"plan", [&"bauen", item, at, 0.0, Vector3.ZERO])
	await build.call(&"unsinn", spot)
	await build.call(&"regal", Vector3(1e6, 0, 0))
	await _ask(ada, &"plan", [&"sprengen", &"regal", spot, 0.0, Vector3.ZERO])
	await _ask(ada, &"plan", [&"abriss", &"regal", spot, 0.0, Vector3.ZERO])
	await _ask(ada, &"unplan", [77])
	check(plans.plans.is_empty(), "Unsinn steht in der Planung: %s" % [plans.plans])
	await build.call(&"regal", spot)
	check(plans.plans.size() == 1 and racks.call() == had and _game.money == 100000, "Vorschlag hat schon gebaut")
	check(plans.at(spot + Vector3(0.5, 0, 0.2)) == plans.plans.keys()[0] and plans.at(spot + Vector3(0, 0, 3)) == 0, "Umriss nicht zu treffen")
	await build.call(&"regal", spot)
	check(plans.plans.is_empty(), "Noch einmal dasselbe nimmt nichts zurück")
	await build.call(&"regal", spot)
	plans.decline(plans.plans.keys()[0])
	check(plans.plans.is_empty() and racks.call() == had, "Ablehnen geht nicht")
	await build.call(&"regal", spot)
	check(plans.accept(plans.plans.keys()[0]) and racks.call() == had + 1 and _game.money == 100000 - Rack.PRICE, "Annehmen baut nicht: %d" % _game.money)
	check(plans.plans.is_empty(), "Gebaut, Umriss bleibt")
	await physics_frames(2)
	await _ask(ada, &"plan", [&"abriss", &"regal", spot, 0.0, Vector3.ZERO])
	check(plans.plans.size() == 1 and plans.accept(plans.plans.keys()[0]), "Abriss nicht vorgeschlagen")
	await _until(ada, func() -> bool: return racks.call() == had)
	check(racks.call() == had, "Regal steht noch")
	# Niemand kann die Planung zustellen, und mit der Person gehen ihre Vorschläge.
	for i in NetRules.PLANS_MOST + 3:
		plans.on_plan(ada.number, [&"bauen", &"boden", spot, i * 0.001 + (PI if i % 2 else 0.0), Vector3.ZERO])
		plans.plans[plans.plans.keys().back()][3] = spot + Vector3(0, 0, 0.2 * (i + 1))
	check(plans.plans.size() == NetRules.PLANS_MOST, "%d Umrisse von einer Person" % plans.plans.size())
	_host.together.free = true
	plans.forget(ada.number)
	check(plans.plans.is_empty(), "Umrisse bleiben")
	await build.call(&"regal", spot)
	check(racks.call() == had + 1 and plans.plans.is_empty(), "Freigegeben und nicht gebaut")
	_game.money = 0
	await build.call(&"regal", spot + Vector3(0, 0, 30))
	check(_game.money == 0 and racks.call() == had + 1, "Ohne Geld gebaut")


func _rack_spot(planner: Planner) -> Vector3:
	var area := _game.hall.floor_rect()
	for z in range(int(area.position.y) + 2, int(area.end.y) - 1):
		for x in range(int(area.position.x) + 3, int(area.end.x) - 3, 2):
			if planner.problem(&"regal", Vector3(x, 0, z), 0.0) == "":
				return Vector3(x, 0, z)
	return Vector3.ZERO


## Ware, Halle, Anruf und Funk: Der Vorschlag steht an der Kachel, das Tun des Hosts erledigt ihn.
func test_net_guests_suggest_goods_calls_and_the_radio() -> void:
	await _open()
	var ada := await _join()
	var asks := _host.plans.asks
	_game.money = 100000
	await _ask(ada, &"suggest", [&"ware", &"gold"])
	await _ask(ada, &"suggest", [&"ware", &"aepfel"])
	await _ask(ada, &"suggest", [&"halle", &""])
	check(PlansTogether.who(&"ware", &"aepfel") == [ada.number] and PlansTogether.who(&"halle") == [ada.number] and asks.size() == 2 and _game.money == 100000, "Vorschläge: %s" % [asks])
	check(_game.order_goods(&"aepfel") and PlansTogether.who(&"ware", &"aepfel").is_empty(), "Bestellt, Vorschlag bleibt")
	check(await _until(ada, func() -> bool: return ada.truth[&"game"].get(&"coming", []).any(func(entry: Array) -> bool: return entry[1] == &"aepfel")), "Gäste erfahren nichts von der Bestellung")
	var before := _game.crates_coming(&"aepfel")
	_game.follow_deliveries(_game.shared_deliveries())
	check(_game.is_on_the_way(&"aepfel") and _game.crates_coming(&"aepfel") == before, "Beim Gast ist nichts unterwegs")
	_game.progress.stats[&"shipped"] = Game.CALL_AFTER
	_game.call_left = 0.0
	_game.orders.clear()
	await _stand_at(ada, Vector3(20, 0, 0))
	await _ask(ada, &"suggest", [&"anruf", &""])
	check(PlansTogether.who(&"anruf").is_empty(), "Anruf von weit weg")
	var desk := Hall.DESK_SPOT.get_center()
	await _stand_at(ada, Vector3(desk.x, 0, desk.y))
	await _ask(ada, &"suggest", [&"anruf", &""])
	check(PlansTogether.who(&"anruf") == [ada.number] and "Ada" in _game.call_hint(), "Anruf nicht vorgeschlagen: %s" % _game.call_hint())
	check(_game.call_customer() and PlansTogether.who(&"anruf").is_empty(), "Angerufen, Vorschlag bleibt")
	_game.day.focus = &"tempo"
	_game.day.minutes = Balance.DAY_START + 60.0
	await _stand_at(ada, Office.RADIO)
	await _ask(ada, &"suggest", [&"funk", &"sorgfalt"])
	check(PlansTogether.who(&"funk", &"sorgfalt") == [ada.number] and _game.day.focus == &"tempo", "Funk: %s" % [asks])
	_host.together.free = true
	await _ask(ada, &"suggest", [&"funk", &"sorgfalt"])
	check(_game.day.focus == &"sorgfalt" and _game.day.radioed, "Freigegeben, aber nicht umgestellt")


## Päckchen liegen für alle da, und wer darüber läuft, sammelt sie ein.
func test_net_guest_picks_up_parcels() -> void:
	await _open()
	var ada := await _join()
	var parcels := _game.parcels
	parcels.start()
	check(parcels.is_running(), "Keine Runde")
	check(await _until(ada, func() -> bool: return ada.truth[&"game"].get(&"parcels", [0, 0, 0, []])[3].size() == Parcels.COUNT), "Gast sieht keine Päckchen")
	var money := _game.money
	await _stand_at(ada, parcels._parcels[0].position)
	await _until(ada, func() -> bool: return parcels.found == 1)
	check(parcels.found == 1 and _game.money > money, "Gast sammelt nicht ein")


## Mehr Leute, mehr Arbeit: Jede Person bringt Aufträge mit, und wer geht, nimmt sie wieder mit.
func test_net_more_hands_more_orders() -> void:
	await _open()
	var alone := [Balance.MAX_ORDERS, Balance.ORDER_INTERVAL]
	check([_game.progress.max_orders(), _game.progress.order_interval()] == alone, "Allein in der Runde ändert sich etwas")
	var ada := await _join()
	check(_game.progress.max_orders() == alone[0] + Balance.HANDS_ORDERS, "Zu zweit %d Aufträge" % _game.progress.max_orders())
	check(is_equal_approx(_game.progress.order_interval(), alone[1] * Balance.HANDS_INTERVAL[1]), "Zu zweit alle %.0f s" % _game.progress.order_interval())
	ada.line.close()
	await physics_frames(5)
	check([_game.progress.max_orders(), _game.progress.order_interval()] == alone, "Wieder allein, Last bleibt")


## Das Mikrofon bleibt zu, bis man es selbst einschaltet: beim Hosten, beim Beitreten und beim Wiederverbinden.
func test_net_microphone_starts_shut_every_time() -> void:
	var opened := [0]
	var before := Voice.make_source
	Voice.make_source = func() -> VoiceSource:
		opened[0] += 1
		return ToneSource.new()
	Voice.mode = Voice.Mode.OPEN
	await _open()
	await _join()
	await physics_frames(20)
	check(Voice.mode == Voice.Mode.OFF and opened[0] == 0, "Beim Hosten offen")
	for i in 2:
		Voice.mode = Voice.Mode.KEY if i else Voice.Mode.OPEN
		var session := NetSession.join(get_tree(), "123456", "Ada")
		await physics_frames(5)
		check(Voice.mode == Voice.Mode.OFF and session.voice._source == null and opened[0] == 0, "Beim Beitreten offen")
		session.close()
		await physics_frames(2)
	Voice.make_source = before


## Jeder braucht einen BT: Der Host stellt Leih-BT hin, sie stehen nie im Spielstand und gehen wieder.
func test_net_everyone_gets_a_jack() -> void:
	await _open()
	var jacks := func() -> int: return get_tree().get_nodes_in_group("vehicles").filter(func(each: Vehicle) -> bool: return each is PalletJack).size()
	var had: int = jacks.call()
	var saved: int = _game.to_save().vehicles.size()
	await physics_frames(80)
	check(jacks.call() == had, "Allein kommt ein Leih-BT")
	var ada := await _join()
	await _until(ada, func() -> bool: return jacks.call() == 2)
	check(jacks.call() == 2, "%d BT für zwei" % jacks.call())
	var loan: Vehicle = get_tree().get_nodes_in_group("vehicles").filter(func(each: Vehicle) -> bool: return each.loan)[0]
	var held := Pallet.create()
	held.fill([&"aepfel", &"aepfel"])
	loan.grab(held)
	var save := _game.to_save()
	check(save.vehicles.size() == saved, "Leih-BT im Spielstand")
	check(save.pallets.any(func(entry: Array) -> bool: return entry[1] == held.data() and entry[0].origin.y == 0.0), "Die Palette vom Leih-BT fehlt im Spielstand")
	ada.line.close()
	await physics_frames(140)
	check(jacks.call() == 2, "Leih-BT ist samt Palette weg")
	loan.load_pallet = null
	held.queue_free()
	var loans: LoanJacks = _game.get_node("LoanJacks")
	var money := _game.money
	loans._charge(2)
	check(_game.money == money, "Kostenlos, zahlt aber")
	loans.rent = 40
	loans._charge(3)
	check(_game.money == money - 40, "Miete fehlt: %d" % (money - _game.money))
	_game.player.global_position = loan.global_position + Vector3(8, 0, 0)
	await physics_frames(140)
	check(jacks.call() == had, "Leih-BT bleibt stehen")


## Zusammen führt jeden sein eigener Auftrag, und wer schon packt, behält seinen.
func test_net_everyone_is_led_to_an_own_order() -> void:
	await _open()
	var ada := await _join()
	var person: Player = (_host.world as HostWorld).people[ada.number]
	while _game.orders.size() < 2:
		_game._new_order(false)
	var mine := Guide._open_for(_game, _game.player)
	var theirs := Guide._open_for(_game, person)
	check(mine.size() == _game.orders.size() and theirs.size() == mine.size() - 1, "Beide sehen dieselben Aufträge: %d, %d" % [mine.size(), theirs.size()])
	var first := Order.best_for(mine, null)
	check(not theirs.has(first), "Beide werden zum selben Auftrag geführt")
	person.carried.append(first.lines.keys()[0])
	check(Guide._open_for(_game, person).has(first) and not Guide._open_for(_game, _game.player).has(first), "Wer schon trägt, verliert den Auftrag")
	person.carried.clear()
	_game.orders.resize(1)
	check(Guide._open_for(_game, person).size() == 1, "Beim letzten Auftrag hilft niemand mehr")
	# Die Palette der einen Person steht auf dem BT, ein zweiter ist frei: Trotzdem packt man dort mit.
	await _until(ada, func() -> bool: return get_tree().get_nodes_in_group("vehicles").any(func(each: Vehicle) -> bool: return each.loan))
	var jack: Vehicle = get_tree().get_nodes_in_group("vehicles").filter(func(each: Vehicle) -> bool: return each is PalletJack and not each.loan)[0]
	var held := Pallet.create()
	held.fill([_game.orders[0].lines.keys()[0]])
	jack.grab(held)
	jack.keeper = person
	check(Guide._carrier(_game.player, _game) == jack, "Führt beim letzten Auftrag vom BT des anderen weg")
	jack.driver = person
	check(Guide._carrier(_game.player, _game) == jack and not Guide.next_step(_game).is_empty(), "Fährt der andere, steht man nur daneben")
	jack.driver = null
	_game._new_order(false)
	check(Guide._carrier(_game.player, _game) == null, "Führt trotz freiem Auftrag nicht zum eigenen BT")


func test_net_leaving_sets_everything_free() -> void:
	await _open()
	var ada := await _join()
	var pallet := _stocked()
	await _stand_at(ada, pallet.global_position)
	var good: StringName = pallet.crates.back()
	await _ask(ada, &"take", [pallet.get_meta(&"net"), 1, good])
	var crates := func() -> int:
		return get_tree().get_nodes_in_group("lying").size() + get_tree().get_nodes_in_group("pallets").reduce(
				func(sum: int, each: Pallet) -> int: return sum + each.crates.size(), 0)
	var before: int = crates.call()
	ada.line.close()
	await physics_frames(5)
	check(crates.call() == before + 1, "Die Kiste des Gegangenen ist weg")
	check(_host.people.size() == 1 and get_tree().get_nodes_in_group("player").size() == 1, "Seine Figur steht noch da")


## Ein Gast packt, fährt und verlädt einen ganzen Auftrag, über eine schlechte Leitung.
func test_net_a_guest_ships_an_order_over_a_bad_line() -> void:
	await _open(0.09, 0.1)
	var ada := await _join()
	var world := _host.world as HostWorld
	var person: RemotePlayer = world.people[ada.number]
	var pallet := _stocked()
	var good: StringName = pallet.crates.back()
	_game.orders.resize(1)
	_game.orders[0].lines = {good: 2}
	_game.orders[0].quirks.clear()
	var jack: Vehicle = get_tree().get_nodes_in_group("vehicles").filter(func(vehicle: Vehicle) -> bool: return vehicle is PalletJack)[0]
	var jack_id: int = jack.get_meta(&"net")
	await _stand_at(ada, jack.global_position + Vector3(1, 0, 0))
	await _ask(ada, &"enter", [jack_id])
	# An den Stapel der leeren Paletten.
	jack.global_position = Hall.EMPTY_STACK - Vector3(0, 0, jack.load_z)
	person.enter(jack)
	person.claimed = jack.global_position
	world._guests[ada.number].way = 5.0
	ada.seat(jack.global_position, 0.0, 0.0)
	await _ask(ada, &"fork", [0])
	check(jack.load_pallet != null, "Keine leere Palette aufgenommen")
	await _ask(ada, &"leave", [jack.global_position + Vector3(-1.05, 0, 0)])
	await _stand_at(ada, pallet.global_position)
	await _ask(ada, &"take", [pallet.get_meta(&"net"), 2, good])
	check(person.carried.size() == 2, "Trägt %s" % [person.carried])
	await _stand_at(ada, jack.global_position + Vector3(1, 0, 0))
	await _ask(ada, &"put", [jack.load_pallet.get_meta(&"net"), 2, good])
	check(jack.load_pallet.crates == [good, good], "Auf der Palette: %s" % [jack.load_pallet.crates])
	await _ask(ada, &"enter", [jack_id])
	var lane := Hall.outbound_lane(_game.orders[0].lane).get_center()
	jack.global_position = Vector3(lane.x, 0, lane.y) - Vector3(0, 0, jack.load_z)
	person.enter(jack)
	person.claimed = jack.global_position
	ada.seat(jack.global_position, 0.0, 0.0)
	var money := _game.money
	await _ask(ada, &"lower", [0, 0])
	check(_game.progress.stat(&"shipped") == 1 and _game.money > money, "Nicht bezahlt")
	await _until(ada, func() -> bool: return ada.truth[&"game"][&"money"] == _game.money)
	check(ada.truth[&"game"][&"money"] == _game.money, "Der Gast sieht den Lohn nicht")
	check(ada.heard.any(func(message: Array) -> bool: return message[0] == NetSession.EVENT and message[1] == &"paid"), "Keine Meldung vom Lohn")


# --- Stapeln, Werfen, Rufen ------------------------------------------------------------------------


## Ein Auftrag und dafür eine leere Palette auf einem BT in der Hallenmitte.
func _work(lines: Dictionary) -> Vehicle:
	_game.orders.resize(1)
	_game.orders[0].lines = lines
	_game.orders[0].quirks.clear()
	_game.orders[0].helper = -1
	var jack: Vehicle = get_tree().get_nodes_in_group("vehicles").filter(func(vehicle: Vehicle) -> bool: return vehicle is PalletJack)[0]
	jack.grab(Pallet.create())
	await physics_frames(10)
	return jack


func _give(guest: Guest, crates: Array, broken := {}) -> RemotePlayer:
	var person: RemotePlayer = (_host.world as HostWorld).people[guest.number]
	person.carry(crates)
	person.hurt = broken
	return person


func test_net_two_at_once_never_pack_too_much() -> void:
	await _open()
	var ada := await _join("Ada")
	var bob := await _join("Bob")
	var good: StringName = _stocked().crates.back()
	var jack := await _work({good: 4})
	var id: int = jack.load_pallet.get_meta(&"net")
	var people: Array[RemotePlayer] = []
	for guest: Guest in [ada, bob]:
		people.append(_give(guest, [good, good, good]))
		await _stand_at(guest, jack.load_pallet.global_position)
	# Beide sehen eine leere Palette und stellen im selben Augenblick ab, der Host danach auch noch.
	ada.wish(&"put", [id, 2, good])
	bob.wish(&"put", [id, 2, good])
	ada.wish(&"put", [id, 1, good])
	bob.wish(&"put", [id, 1, good])
	for guest: Guest in [ada, bob]:
		await _until(guest, guest.is_answered)
	check(jack.load_pallet.crates.size() == 4, "Auf der Palette: %d von 4" % jack.load_pallet.crates.size())
	check(people[0].carried.size() + people[1].carried.size() == 2, "In den Händen: %s %s" % [people[0].carried, people[1].carried])
	check(bob.heard.any(func(message: Array) -> bool: return message[0] == NetSession.EVENT and message[1] == &"message"), "Niemand sagt, warum")
	_game.player.global_position = jack.load_pallet.global_position + Vector3(1.2, 0, 0)
	_game.player.carry([good])
	_game.player._move_crate(jack.load_pallet, true)
	check(jack.load_pallet.crates.size() == 4 and _game.player.carried.size() == 1, "Der Host stellt zu viel darauf")


func test_net_stacking_packs_together() -> void:
	await _open()
	var ada := await _join("Ada")
	var bob := await _join("Bob")
	var good := &"milch"
	var grip := Goods.grip(good)
	var jack := await _work({good: grip * 8})
	var pallet := jack.load_pallet
	var id: int = pallet.get_meta(&"net")
	var crates := []
	crates.resize(grip)
	crates.fill(good)
	var person := _give(ada, crates, {good: 1})
	_give(bob, crates)
	for guest: Guest in [ada, bob]:
		await _stand_at(guest, pallet.global_position)
	await _ask(ada, &"set", [id, good, grip, Vector3(5, 0, 0), false])
	check(pallet.crates.is_empty() and person.carried.size() == grip, "Stellt neben die Palette")
	var spot: Vector2 = Stack._spots(Stack.shape(good).tile)[0]
	var at := Vector3(spot.x, 0, spot.y)
	# Beide auf denselben Platz: Der zweite Block kommt obenauf oder gar nicht, nie ineinander.
	ada.wish(&"set", [id, good, grip, at, bool(Stack.shape(good).turned)])
	bob.wish(&"set", [id, good, grip, at, bool(Stack.shape(good).turned)])
	for guest: Guest in [ada, bob]:
		await _until(guest, guest.is_answered)
	check(pallet.stack != null and pallet.stack.pieces[0].hurt == 1, "Eingedrücktes ist wieder heil")
	for i in pallet.stack.pieces.size():
		for k in i:
			check(pallet.stack.pieces[i].at.y >= pallet.stack.pieces[k].top() - 0.01, "Zwei Blöcke stecken ineinander")
	check(ada.truth[&"pallets"][id][0] == pallet.data(), "Ada sieht einen anderen Stapel: %s" % [ada.truth[&"pallets"][id][0]])
	var top: Stack.Piece = pallet.stack.pieces.back()
	await _ask(bob, &"unset", [id, good, top.count, top.at])
	var held: int = pallet.crates.size() + get_tree().get_nodes_in_group("player").reduce(func(sum: int, who: Player) -> int: return sum + who.carried.size(), 0)
	check(held == grip * 2, "Aus %d Packungen wurden %d" % [grip * 2, held])


func test_net_a_collapse_is_the_same_for_all() -> void:
	await _open()
	var ada := await _join()
	var good := &"mehl" if Packs.CATALOG.has(&"mehl") else &"milch"
	var grip := Goods.grip(good)
	var jack := await _work({good: grip * 4})
	var pallet := jack.load_pallet
	pallet.add_crates(good, grip * 2)
	await physics_frames(10)
	pallet.collapse(null)
	await _until(ada, func() -> bool: return ada.truth.get(&"lying", {}).values().any(func(state: Variant) -> bool: return state is Array))
	var there := func() -> int: return get_tree().get_nodes_in_group("lying").reduce(func(sum: int, heap: Fallen) -> int: return sum + (0 if heap.broken else heap.count), 0)
	var seen: int = ada.truth[&"lying"].values().reduce(func(sum: int, state: Variant) -> int: return sum + (state[3] if state is Array and not state[2] else 0), 0)
	check(there.call() > 0 and seen == there.call(), "Der Gast sieht %d liegen, der Host %d" % [seen, there.call()])
	check(ada.heard.any(func(message: Array) -> bool: return message[0] == NetSession.EVENT and message[1] == &"fell"), "Ohne Krach")
	var id := ada.id_of(&"lying", func(state: Array) -> bool: return not state[2])
	var heap := (_host.world as HostWorld)._known(id) as Fallen
	var many := mini(heap.count, grip)
	await _stand_at(ada, heap.global_position)
	await _ask(ada, &"pick", [id])
	check((_host.world as HostWorld).people[ada.number].carried.size() == many, "Hebt den Haufen nicht auf")
	await _ask(ada, &"lay", [heap.global_position if is_instance_valid(heap) else (_host.world as HostWorld).people[ada.number].claimed])
	check((_host.world as HostWorld).people[ada.number].carried.is_empty(), "Legt ihn nicht wieder hin")


func test_net_throwing_has_a_limit() -> void:
	await _open()
	var ada := await _join()
	var good: StringName = _stocked().crates.back()
	var person := _give(ada, [good, good])
	var hand := Transform3D(Basis.IDENTITY, person.claimed + Vector3(0, 1.2, 0))
	await _ask(ada, &"throw", [hand.translated(Vector3(30, 0, 0)), Vector3(0, 0, 3), Vector3.ZERO])
	check(person.carried.size() == 2, "Wirft von woanders")
	ada.wish(&"throw", [hand, Vector3(0, 0, 500), Vector3(900, 0, 0)])
	var fastest := 0.0
	for i in 60:
		ada.line.poll()
		await get_tree().physics_frame
		for crate: Node in get_tree().get_nodes_in_group("lying"):
			fastest = maxf(fastest, (crate as LooseCrate).linear_velocity.length())
	check(person.carried.size() == 1 and fastest > 1.0 and fastest < LooseCrate.THROWN, "Fliegt mit %.1f m/s" % fastest)


func test_net_everyone_calls_their_own_jack() -> void:
	await _open()
	var ada := await _join("Ada")
	var bob := await _join("Bob")
	_game.progress.owned[&"ruf"] = 1
	var jack: Vehicle = get_tree().get_nodes_in_group("vehicles").filter(func(vehicle: Vehicle) -> bool: return vehicle is PalletJack)[0]
	var id: int = jack.get_meta(&"net")
	await _stand_at(ada, jack.global_position + Vector3(0, 0, 5))
	await _stand_at(bob, jack.global_position + Vector3(1, 0, 0))
	await physics_frames(20)
	await _ask(ada, &"call", [])
	var start := jack.global_position
	check(jack.pilot != null and jack.pilot != _game.summon, "Kommt nicht zu Ada")
	await _until(ada, func() -> bool: return jack.global_position.distance_to(start) > 0.3)
	check(jack.global_position.distance_to(start) > 0.3, "Fährt nicht los")
	check(ada.truth[&"vehicles"][id][5] == ada.number, "Niemand sieht, zu wem er fährt")
	_game.summon.call_jack()
	check(jack.pilot != _game.summon, "Der Host nimmt Ada den BT weg")
	await _ask(bob, &"enter", [id])
	await physics_frames(3)
	check(jack.driver != null and jack.pilot == null, "Fährt von selbst, obwohl Bob aufsitzt")


# --- Stimme ---------------------------------------------------------------------------------------


func _says(guest: Guest, count: int, from := 0) -> void:
	var data := VoiceCodec.new().pack(Voice._silence())
	for i in count:
		guest.say([NetSession.VOICE, from + i, i == count - 1, data], Transport.VOICE)


func _voices(guest: Guest) -> Array:
	return guest.heard.filter(func(message: Array) -> bool: return message[0] == NetSession.VOICE)


func test_net_voice_reaches_only_those_nearby() -> void:
	await _open()
	var ada := await _join("Ada")
	var bob := await _join("Bob")
	var cem := await _join("Cem")
	var world := _host.world as HostWorld
	var at: Vector3 = world.people[ada.number].claimed
	world.people[bob.number].claimed = at + Vector3(4, 0, 0)
	world.people[cem.number].claimed = at + Vector3(NetRules.VOICE_RANGE + NetRules.VOICE_EXTRA + 1.0, 0, 0)
	_game.player.global_position = at + Vector3(0, 0, NetRules.VOICE_RANGE + NetRules.VOICE_EXTRA + 1.0)
	_says(ada, 10)
	for i in 10:
		for guest: Guest in [ada, bob, cem]:
			guest.line.poll()
		await get_tree().physics_frame
	check(_voices(bob).size() == 10 and _voices(bob)[0][1] == ada.number, "Bob hört %d von 10" % _voices(bob).size())
	check(_voices(cem).is_empty(), "Cem hört, obwohl zu weit weg")
	check(_voices(ada).is_empty(), "Ada hört sich selbst")
	check(_host.voice.heard == 0, "Der Host hört, obwohl zu weit weg")
	_game.player.global_position = at + Vector3(0, 0, 3)
	_says(ada, 10, 20)
	await physics_frames(12)
	check(_host.voice.heard == 10, "Der Host hört %d von 10" % _host.voice.heard)
	var mouth: VoiceMouth = world.people[ada.number].mouth()
	check(mouth.bus == &"Stimmen" and mouth.global_position.distance_to(world.people[ada.number].global_position) < 2.0, "Kommt nicht aus der Figur")
	_host.voice.toggle_quiet(ada.number)
	_says(ada, 5, 40)
	await physics_frames(12)
	check(_host.voice.heard == 10 and _host.voice.volume(ada.number) == 0, "Stumm geschaltet und doch zu hören")


func test_net_host_speaks_to_guests() -> void:
	await _open()
	var ada := await _join()
	var tone := ToneSource.new()
	Voice.make_source = func() -> VoiceSource: return tone
	await _until(ada, func() -> bool: return not _voices(ada).is_empty() or _game.get_tree().get_frame() % 60 == 0)
	check(_voices(ada).is_empty(), "Der Host sendet, ohne sein Mikrofon einzuschalten")
	_host.voice.set_mode(Voice.Mode.OPEN)
	check(await _until(ada, func() -> bool: return _voices(ada).size() > 20), "Ada hört nichts")
	check(_voices(ada)[0][1] == 0 and _host.voice.sending, "Falsche Nummer")


func test_net_voice_has_limits() -> void:
	await _open()
	var ada := await _join("Ada")
	var bob := await _join("Bob")
	var world := _host.world as HostWorld
	world.people[bob.number].claimed = world.people[ada.number].claimed
	_says(ada, 140)
	for i in 5:
		bob.line.poll()
		await get_tree().physics_frame
	check(_voices(bob).size() <= NetRules.VOICE_RATE + 6, "%d Pakete auf einmal weitergereicht" % _voices(bob).size())
	await physics_frames(60)
	var data := VoiceCodec.new().pack(Voice._silence())
	for junk: Array in [[], [1], [1, false], [-1, false, data], [1, false, PackedByteArray()], [1, false, "laut"], [1.5, false, data], [1, false, PackedByteArray([1, 2, 3])]]:
		bob.heard.clear()
		ada.say([NetSession.VOICE] + junk)
		await physics_frames(3)
		bob.line.poll()
		check(_voices(bob).is_empty(), "Reicht weiter: %s" % [junk])
	check(not ada.gone and _host.people.has(ada.number), "Schon wenige kaputte Pakete werfen hinaus")


func test_net_voice_page_shows_only_in_a_round() -> void:
	await _open()
	var ada := await _join("Ada")
	var pause: PauseMenu = _game.get_node("Hud")._pause
	pause.open()
	pause._turn(1)
	pause.show_tab(4)
	check(pause._tabs.keys()[pause._open_tab] == PauseMenu.VOICE and pause._lines.size() == 5, "Zeilen: %s" % [pause._lines])
	pause._rows[&"mikrofon"]._set_to(Voice.Mode.KEY)
	check(Voice.mode == Voice.Mode.KEY, "Einschalten geht nicht")
	pause._choose(4)
	pause._press()
	check(_host.voice.volume(ada.number) == 0 and pause._rows[&"person0"].value_text() == tr("Stumm"), "Enter schaltet Ada nicht stumm")
	pause._press()
	check(_host.voice.volume(ada.number) == 100, "Ada bleibt stumm")
	pause.close()
	_host.close()
	pause.open()
	pause._turn(1)
	pause.show_tab(9)
	check(pause._tabs.keys()[pause._open_tab] != PauseMenu.VOICE, "Stimme ohne Runde")
	pause.close()


# --- Unfug ----------------------------------------------------------------------------------------


func test_net_garbage_ends_the_line_but_not_the_game() -> void:
	await _open()
	var ada := await _join("Ada")
	var eve := await _join("Eve")
	var dice := RandomNumberGenerator.new()
	dice.seed = 11
	var shapes := [[], [99], ["x"], [NetSession.POSE], [NetSession.POSE, 1.0, false, PackedFloat32Array([NAN, 0, 0, 0, 0])], [NetSession.POSE, 1.0, true, PackedFloat32Array()],
			[NetSession.WISH, 1], [NetSession.WISH, 1, &"take", [1]], [NetSession.WISH, 1, &"kaputt", []], [NetSession.WISH, 1, &"drop", [Transform3D(), Vector3(INF, 0, 0)]],
			[NetSession.WELCOME, 1, {}], [NetSession.WORLD, 1, PackedByteArray()], [NetSession.HELLO, "", "", ""]]
	for i in 40:
		eve.say(shapes[i % shapes.size()])
		var junk := PackedByteArray()
		for k in dice.randi_range(1, 60):
			junk.append(dice.randi() & 255)
		eve.line.send(0, junk)
	eve.line.send(0, NetPack.pack([NetSession.WISH, 1, &"take", ["x".repeat(2000)]]))
	await _until(eve, func() -> bool: return eve.gone)
	await physics_frames(3)
	check(eve.gone and not _host.people.has(eve.number), "Darf ewig Unfug schicken")
	check(_host.people.has(ada.number), "Ada ist mit hinausgeflogen")
	_game.money += 1
	check(await _until(ada, func() -> bool: return ada.truth[&"game"][&"money"] == _game.money), "Danach geht nichts mehr")


func test_net_flooding_ends_the_line() -> void:
	await _open()
	var eve := await _join("Eve")
	for i in 400:
		eve.pose(Vector3.ZERO)
	await _until(eve, func() -> bool: return eve.gone)
	check(eve.gone, "Überschüttet den Host ungestraft")


func test_net_closing_tells_the_guests_and_keeps_the_hall() -> void:
	await _open()
	var ada := await _join()
	var pallets := get_tree().get_nodes_in_group("pallets").size()
	_host.close()
	await _until(ada, func() -> bool: return ada.gone)
	check(ada.refused == &"ende" and ada.gone, "Kein Abschied: %s" % ada.refused)
	check(NetSession.current == null and get_tree().get_nodes_in_group("pallets").size() == pallets, "Das Lager des Hosts hat gelitten")
