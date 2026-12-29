extends TestCase
## Die Stimme ohne Spiel und ohne Mikrofon: packen, Pausen, Verlust, Verzögerung, Entfernung. Nur erzeugte Töne.


class Line:
	extends NetSession
	var out: Array = []

	func _init() -> void:
		hosts = false
		stage = Stage.PLAY

	func _physics_process(_delta: float) -> void:
		pass

	func tell(_peer: int, message: Array, _lane := Transport.SURE) -> void:
		out.append(message)


var _line: Line
var _tone: ToneSource


func clean_up() -> void:
	Input.action_release(Voice.TALK)
	Voice.mode = Voice.Mode.OFF
	Voice.make_source = func() -> VoiceSource: return VoiceSource.Mic.new()
	if _line:
		NetSession.current = null
		_line._closing = true
		_line = null
	Settings.close()
	await super()


func _speaker(mode: Voice.Mode) -> Voice:
	_tone = ToneSource.new()
	Voice.make_source = func() -> VoiceSource: return _tone
	_line = Line.new()
	NetSession.current = _line
	var voice := Voice.new(_line)
	_line.voice = voice
	_line.add_child(voice)
	voice.set_physics_process(false)
	add_child(_line)
	voice.set_mode(mode)
	return voice


func _run(voice: Voice, seconds: float) -> Array:
	_line.out.clear()
	for i in roundi(seconds * 60.0):
		voice._physics_process(1.0 / 60.0)
	return _line.out.duplicate()


static func _snr(clean: PackedFloat32Array, made: PackedFloat32Array) -> float:
	var signal_sum := 0.0
	var off := 0.0
	for i in clean.size():
		signal_sum += clean[i] * clean[i]
		off += (clean[i] - made[i]) * (clean[i] - made[i])
	return 10.0 * log(signal_sum / maxf(off, 1e-12)) / log(10.0)


func _blocks(count: int) -> Array[PackedFloat32Array]:
	var tone := ToneSource.new(VoiceCodec.RATE)
	tone.talks = false
	var result: Array[PackedFloat32Array] = []
	for i in count:
		var block := PackedFloat32Array()
		for k in VoiceCodec.BLOCK:
			block.append(tone.sample(float(i * VoiceCodec.BLOCK + k) / VoiceCodec.RATE))
		result.append(block)
	return result


func test_voice_packing_keeps_the_sound() -> void:
	var codec := VoiceCodec.new()
	var all := PackedFloat32Array()
	var back := PackedFloat32Array()
	var blocks := _blocks(25)
	for i in blocks.size():
		var data := codec.pack(blocks[i])
		check(data.size() == VoiceCodec.BYTES, "%d Bytes" % data.size())
		# Der erste Block schwingt sich ein.
		if i > 0:
			all.append_array(blocks[i])
			back.append_array(VoiceCodec.unpack(data))
	check(_snr(all, back) > 20.0, "Abstand zum Fehler nur %.1f dB" % _snr(all, back))
	# Jeder Block für sich, in beliebiger Reihenfolge.
	check(VoiceCodec.unpack(PackedByteArray([1, 2])).is_empty(), "Nimmt Bruchstücke")
	var dice := RandomNumberGenerator.new()
	for i in 200:
		var junk := PackedByteArray()
		junk.resize(VoiceCodec.BYTES)
		for k in junk.size():
			junk[k] = dice.randi() & 255
		var made := VoiceCodec.unpack(junk)
		check(made.size() == VoiceCodec.BLOCK and Array(made).all(func(value: float) -> bool: return absf(value) <= 1.0), "Unsinn wird zu laut")


func test_voice_microphone_stays_shut() -> void:
	check(Voice.mode == Voice.Mode.OFF, "An, ohne dass es jemand einschaltet")
	check(not ProjectSettings.get_setting(VoiceSource.Mic.SWITCH), "Aufnahme im Projekt erlaubt")
	check(not VoiceSource.Mic.new().open(""), "Tests kommen ans Mikrofon")
	var voice := _speaker(Voice.Mode.OFF)
	Input.action_press(Voice.TALK)
	check(_run(voice, 1.0).is_empty() and not voice.sending and voice._source == null, "Sendet, obwohl aus")


func test_voice_key_opens_and_shuts() -> void:
	var voice := _speaker(Voice.Mode.KEY)
	_tone.talks = false
	check(_run(voice, 1.0).is_empty() and not voice.sending, "Sendet ohne Taste")
	Input.action_press(Voice.TALK)
	var sent := _run(voice, 1.0)
	check(voice.sending and absi(sent.size() - 50) <= 2, "%d Pakete in einer Sekunde" % sent.size())
	Input.action_release(Voice.TALK)
	sent = _run(voice, 0.5)
	check(not voice.sending and sent.size() == 1 and sent[0][2], "Nach dem Loslassen gehen %d hinaus" % sent.size())
	check(Array(VoiceCodec.unpack(sent[0][3])).slice(60).all(func(value: float) -> bool: return absf(value) < 0.05), "Nach dem Loslassen ist noch etwas zu hören")
	Input.action_press(Voice.TALK)
	_run(voice, 0.2)
	voice.set_mode(Voice.Mode.OFF)
	check(_tone.closed and not voice.sending and _line.out[-1][2], "Aus lässt das Mikrofon offen")


func test_voice_pauses_cost_nothing() -> void:
	for mode: Voice.Mode in [Voice.Mode.KEY, Voice.Mode.OPEN]:
		var voice := _speaker(mode)
		Input.action_press(Voice.TALK)
		_tone.loud = 0.0
		check(_run(voice, 2.0).is_empty(), "Rauschen geht hinaus")
		_tone.loud = 0.5
		var sent := _run(voice, 14.0)
		# Von 2 s sind 0,9 Rede, dazu Vorlauf und Nachlaufen.
		check(sent.size() < 50 * 14 * 0.75 and sent.size() > 50 * 14 * 0.5, "%d Pakete" % sent.size())
		check(sent.filter(func(message: Array) -> bool: return message[2]).size() >= 6, "Kein Ende je Satz")
		_line._closing = true
		_line.queue_free()
		_line = null
		await physics_frames(1)


func test_voice_open_microphone_can_be_muted() -> void:
	var voice := _speaker(Voice.Mode.OPEN)
	check(not _run(voice, 1.0).is_empty(), "Automatisch sendet nicht")
	var event := InputEventAction.new()
	event.action = Voice.TALK
	event.pressed = true
	voice._unhandled_input(event)
	_run(voice, 0.1)
	check(_run(voice, 2.0).is_empty() and voice.muted, "Stumm sendet weiter")
	voice._unhandled_input(event)
	check(not _run(voice, 1.0).is_empty(), "Bleibt stumm")
	Settings.change(&"schwelle", -20)
	_tone.loud = 0.05
	_run(voice, 0.6)
	check(_run(voice, 2.0).is_empty(), "Leiser als die Schwelle")


func test_voice_any_microphone_rate_fits() -> void:
	for rate: float in [8000.0, 16000.0, 44100.0, 48000.0, 96000.0]:
		var voice := _speaker(Voice.Mode.KEY)
		voice._raw.clear()
		var tone := ToneSource.new(rate)
		tone.talks = false
		tone.noise = 0.0
		voice._thin(tone.take(0.5), rate)
		check(absi(voice._raw.size() - 8000) <= 2, "%d Hz: %d Werte" % [rate, voice._raw.size()])
		var loudest := 0.0
		for value in voice._raw:
			loudest = maxf(loudest, absf(value))
		check(loudest > 0.3 and loudest < 0.6, "%d Hz: %.2f laut" % [rate, loudest])
		_line._closing = true
		_line.queue_free()
		_line = null
		await physics_frames(1)


## Spielt count Pakete über eine Leitung und misst. Gibt {bridged, delay, steps, played}: Verzögerung ohne Lautsprecher in Sekunden.
static func listen(blocks: Array[PackedFloat32Array], loss: float, jitter: float, seed_number := 1) -> Dictionary:
	var dice := RandomNumberGenerator.new()
	dice.seed = seed_number
	var codec := VoiceCodec.new()
	var stream := VoiceStream.new()
	var mail := []
	for i in blocks.size():
		var data := codec.pack(blocks[i])
		if dice.randf() >= loss:
			mail.append([(i + 1) * 0.02 + dice.randf() * jitter, i, i == blocks.size() - 1, data])
	mail.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var steepest := 0.0
	var before := 0.0
	var late: Array[float] = []
	var time := 0.0
	var due := 0.0
	while time < blocks.size() * 0.02 + 1.0:
		while mail and mail[0][0] <= time:
			var letter: Array = mail.pop_front()
			stream.take(letter[1], letter[2], letter[3])
		if stream.speaking or stream.is_ready():
			due += 1.0 / 60.0
			while due >= 0.02 or not stream.speaking:
				due = maxf(due - 0.02, 0.0)
				var made := stream.pull()
				if made.is_empty():
					break
				late.append(time - (stream._next - 1) * 0.02)
				for value in made:
					steepest = maxf(steepest, absf(value - before))
					before = value
		time += 1.0 / 60.0
	return {"bridged": stream.bridged, "played": stream.played, "delay": late.reduce(func(sum: float, each: float) -> float: return sum + each, 0.0) / maxi(late.size(), 1), "steps": steepest}


func test_voice_survives_loss_and_jitter() -> void:
	var blocks := _blocks(500)
	var clean := listen(blocks, 0.0, 0.0)
	check(clean.bridged == 0 and clean.played == 500, "Ohne Verlust: %s" % clean)
	var steady := listen(blocks, 0.0, 0.03)
	check(steady.bridged <= 3, "Schwankung von 30 ms knackt: %s" % steady)
	var rough := listen(blocks, 0.05, 0.03)
	check(rough.bridged > 10 and rough.bridged < 45 and rough.played > 470, "5 %% Verlust: %s" % rough)
	check(rough.steps < clean.steps * 1.6, "Knackst: %s statt %s" % [rough.steps, clean.steps])
	check(rough.delay < 0.13, "Verzögerung %s" % rough)
	# Lange still, dann der nächste Satz mit späterer Nummer.
	var stream := VoiceStream.new()
	var data := VoiceCodec.new().pack(blocks[0])
	for start: int in [0, 5000]:
		for i in 4:
			stream.take(start + i, i == 3, data)
		var count := 0
		while not stream.pull().is_empty():
			count += 1
		check(count == 4 and not stream.speaking, "Satz ab %d: %d Blöcke" % [start, count])
	for i in 1000:
		stream.take(9000 + i * 3, false, data)
	check(stream._waiting.size() <= NetRules.VOICE_MOST_WAITING, "Sammelt ohne Grenze")


func test_voice_fades_with_distance_and_walls() -> void:
	var last := INF
	for distance in range(0, 30):
		var now := VoiceMouth.db(distance, 0.0)
		check(now <= last, "Bei %d m lauter als davor" % distance)
		check(VoiceMouth.db(distance, 1.0) < now or now <= -80.0, "Eine Wand macht nichts leiser")
		last = now
	check(VoiceMouth.db(1.0, 0.0) == NetRules.VOICE_DB and VoiceMouth.db(NetRules.VOICE_RANGE, 0.0) <= -80.0, "Nah %s, weit %s" % [VoiceMouth.db(1, 0), last])
	check(VoiceMouth.cut(3.0, 1.0) < VoiceMouth.cut(20.0, 0.0) and VoiceMouth.cut(20.0, 0.0) < VoiceMouth.cut(1.0, 0.0), "Dumpfheit falsch geordnet")
	var sums: Array[float] = []
	for cutoff: float in [NetRules.VOICE_CUT_NEAR, NetRules.VOICE_CUT_WALL]:
		var stream := VoiceStream.new()
		stream.cutoff = cutoff
		var codec := VoiceCodec.new()
		var hiss := PackedFloat32Array()
		for i in VoiceCodec.BLOCK:
			hiss.append(0.4 * sin(TAU * 4000.0 * i / VoiceCodec.RATE))
		for i in 4:
			stream.take(i, i == 3, codec.pack(hiss))
		stream.pull()
		stream.pull()
		sums.append(stream.loud)
	check(sums[1] < sums[0] * 0.4, "Hinter der Wand bleiben die Höhen: %s" % [sums])
