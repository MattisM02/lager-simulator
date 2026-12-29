class_name Incidents
extends Node
## Kleine Vorfälle zwischen der Arbeit: ein Besuch am Empfang, ein Lkw zu früh, jemand braucht Hilfe. Dazu mittags
## die Kantine. Alles freiwillig und kurz; wer nicht mag, verliert nichts. Ein neuer Vorfall ist eine neue Zeile in LIST.
## Was heute los ist, steht als einfache Werte in today, step und active: Daraus ergibt sich, was man sieht und hört.

## Wer von draußen kommt: Besuch im Sakko, Fahrer in Arbeitsjacke und Jeans.
const GUESTS := {
	&"besuch": [
		{"body": "f101", "head": "f170", "hat": &"ohne", "hair": Color(0.3, 0.16, 0.07, 0.9), "age": 0.5, "jacket": Color(0.5, 0.36, 0.22), "trousers": Color(0.09, 0.1, 0.13), "habit": &"ruecken", "soil": 0.0, "mood": {"smile": 0.6, "brows": 0.3}},
		{"body": "m107", "head": "m102", "hat": &"ohne", "age": 0.4, "skin": Vector3(0.42, 0.27, 0.2), "jacket": Color(0.3, 0.34, 0.4), "trousers": Color(0.34, 0.28, 0.2), "habit": &"vorn", "soil": 0.0, "mood": {"smile": 0.45, "brows": 0.2}},
	],
	&"lkw": [
		{"body": "m107", "head": "m101", "hat": &"kappe", "hat_color": Color(0.07, 0.08, 0.1), "age": 0.7, "hair": Color(0.5, 0.5, 0.48, 0.8), "jacket": Color(0.46, 0.07, 0.05), "trousers": Color(0.1, 0.17, 0.32), "habit": &"huefte_rechts", "soil": 0.6, "beard": 0.7, "girth": 0.05, "mood": {"smile": 0.1, "brows": -0.1}},
		{"body": "f101", "head": "sf004", "hat": &"muetze", "hat_color": Color(0.35, 0.12, 0.07), "plaid": Color(0.3, 0.05, 0.03), "gloves": Color(0.2, 0.2, 0.2), "jacket": Color(0.08, 0.3, 0.2), "trousers": Color(0.1, 0.17, 0.32), "habit": &"verschraenkt", "soil": 0.5, "mood": {"smile": 0.3, "brows": 0.1}},
	],
}

## news: Meldung, wenn es losgeht. note: So kündigt es die Pinnwand am Vortag an. steps: [Ort, Taste, Wegweiser, Zeichen].
## says: was dort jemand sagt; person: steht am ersten Ort. thing: liegt am ersten Ort. effects: Faktoren wie in
## Variety.DAYS, für Balance.INCIDENT_LASTS. pays: Dank in Geld. done: Meldung danach. staff: nur mit Personal.
const LIST := {
	&"besuch": {"news": "Besuch am Empfang", "note": "Morgen kommt Besuch.\nBitte freundlich gucken.", "person": true, "says": "Schönes Lager!\nZeigen Sie mal?",
			"steps": [[&"empfang", "E  Begrüßen", "Zum Empfang", &"worte"]], "effects": {&"pay": 1.1}, "done": "Guter Eindruck"},
	&"handschuh": {"news": "Jemand vermisst einen Handschuh", "note": "Rechter Handschuh weg.\nWer ihn findet:\nzum Empfang!", "thing": true,
			"steps": [[&"halle", "E  Handschuh aufheben", "Handschuh", &"hand"], [&"empfang", "E  Abgeben", "Zum Empfang", &"hand"]], "pays": true, "done": "Finderlohn"},
	&"lkw": {"news": "Lkw ist zu früh da", "note": "Morgen könnte ein Lkw\nzu früh kommen.", "person": true, "says": "Bin zu früh.\nStört das?",
			"steps": [[&"rampe", "E  Früh annehmen", "Zum Wareneingang", &"verladen"]], "effects": {&"buy": 0.85}, "done": "Früh entladen, Ware günstiger"},
	&"kaffee": {"news": "Der Kaffee ist alle", "note": "Kaffee reicht bis morgen.\nVielleicht.",
			"steps": [[&"vorrat", "E  Bohnen holen", "Zum Vorrat", &"kiste"], [&"kaffee", "E  Auffüllen", "Zur Kaffeemaschine", &"tropfen"]],
			"effects": {&"staff": 1.15, &"haste": 1.1}, "done": "Kaffee läuft"},
	&"hilfe": {"news": "Jemand aus dem Team braucht dich", "note": "Morgen lernen wir\nwieder was dazu.", "says": "Kannst du mal kurz?", "staff": true,
			"steps": [[&"kollege", "E  Kurz zeigen", "Zum Kollegen", &"schulung"]], "effects": {&"learn": 2.0, &"staff": 1.1}, "done": "Jetzt klappt's"},
	&"post": {"news": "Post am Empfang", "note": "Morgen kommt Post.\nBitte nicht als\nUntersetzer nehmen.",
			"steps": [[&"empfang", "E  Brief mitnehmen", "Zum Empfang", &"vertraege"], [&"buero", "E  Brief öffnen", "Ins Büro", &"vertraege"]], "pays": true, "done": "Dankesbrief mit Scheck"},
	&"karte": {"news": "Geburtstagskarte an der Pinnwand", "note": "Morgen hat wer Geburtstag.\nKarte hängt dann hier.",
			"steps": [[&"pinnwand", "E  Unterschreiben", "Zur Pinnwand", &"worte"]], "effects": {&"staff": 1.1, &"own": 1.05}, "done": "Das Team freut sich"},
}
## Was das Essen des Tages bringt, je Gericht aus Pinboard.MENU.
const LUNCH: Array[Dictionary] = [{&"clean": 1.2}, {&"haste": 1.2}, {&"own": 1.1}, {&"clean": 1.2}, {&"store": 1.25}]
const DONE := 99
const REACH := 1.8
## In der Halle liegt Verlorenes am ersten freien dieser Plätze.
const LOST: Array[Vector3] = [Vector3(5.0, 0, -13.5), Vector3(-6.0, 0, -12.5), Vector3(0.0, 0, -9.0), Vector3(20.5, 0, -8.0), Vector3(20.0, 0, 2.0)]

## Vorfall von heute und von morgen, beide stehen morgens fest: Die Pinnwand soll recht behalten.
var today := &""
var tomorrow := &""
## −1: noch nicht so weit, 0 …: dieser Schritt steht an, DONE: erledigt oder vorbei.
var step := -1
## Was gerade wirkt: Vorfall oder &"mittag" -> bis zu dieser Uhrzeit in Minuten.
var active := {}
var ate := false
## Der wievielte Vorfall heute dran ist: Am Tag der offenen Tür sind es zwei.
var turn := 0

var _game: Game
var _shown := ""
var _figure: Node3D
var _speech: Speech
var _marker: GlyphSprite
var _spoke := false
var _told_lunch := false


func _init(game: Game) -> void:
	name = "Incidents"
	_game = game


# --- Ablauf, entscheidet nur der Host -----------------------------------------------------------


## Ein neuer Morgen.
func begin(number: int) -> void:
	var staff := 0 if _game.crew == null else _game.crew.members().size()
	today = tomorrow if tomorrow != &"" else pick(number, staff)
	tomorrow = pick(number + 1, staff)
	step = -1
	active = {}
	ate = false
	turn = 0
	_told_lunch = false
	_apply()


## Reihum, nie zweimal hintereinander dasselbe. Am ersten Tag hat man genug zu lernen.
static func pick(number: int, staff: int) -> StringName:
	if number < 2:
		return &""
	var open := LIST.keys().filter(func(id: StringName) -> bool: return staff > 0 or not LIST[id].has("staff"))
	return open[number * 5 % open.size()]


## Wann es heute losgeht: mal am Vormittag, mal nach dem Essen.
static func starts(number: int) -> float:
	return Balance.INCIDENT_STARTS[number % Balance.INCIDENT_STARTS.size()]


## Die Uhrzeiten von heute.
func times() -> Array:
	return Variety.DAYS[_game.progress.variety.today].get("visits", [starts(_game.day.number)])


## Was danach noch kommt: jemand von draußen, der heute noch nicht da war.
func _next_guest() -> StringName:
	return &"lkw" if today == &"besuch" else &"besuch"


func is_open() -> bool:
	return step >= 0 and step < DONE


func _process(_delta: float) -> void:
	var day := _game.day
	if not day.running or not day.is_working():
		if _shown != "":
			_show()
		return
	if NetSession.is_guest():
		_show()
		return
	var all := times()
	if step == DONE and turn + 1 < all.size() and day.minutes >= all[turn + 1]:
		turn += 1
		today = _next_guest()
		step = -1
	var at: float = all[mini(turn, all.size() - 1)]
	if step == -1 and today != &"" and day.minutes >= at:
		# Ist das Team heute gar nicht da, ruft auch niemand nach Hilfe.
		var away: bool = LIST[today].has("staff") and _game.progress.variety.effect(&"staff") == 0.0
		step = DONE if away else 0
		if not away:
			_game.message.emit(LIST[today].news)
	elif step == 0 and day.minutes > at + Balance.INCIDENT_WAITS:
		# Es hat sich von selbst erledigt.
		step = DONE
	if day.is_lunch() and not ate and not _told_lunch:
		_told_lunch = true
		_game.message.emit("Mittag: Die Kantine hat auf")
	for id: StringName in active.keys():
		if day.minutes >= active[id]:
			active.erase(id)
			_apply()
	_show()


## Einen Schritt weiter. Klare Werte rein, damit es später auch der Host für jemand anderen tun kann.
func advance() -> void:
	if not is_open():
		return
	step += 1
	var data: Dictionary = LIST[today]
	if step < (data.steps as Array).size():
		return
	step = DONE
	if data.has("effects"):
		active[today] = _game.day.minutes + Balance.INCIDENT_LASTS
		_apply()
	if data.has("pays"):
		_game.pay_goal(thanks())
	_game.message.emit(tr(data.done) + result(data))


func eat() -> void:
	if ate or not _game.day.is_lunch():
		return
	ate = true
	active[&"mittag"] = _game.day.minutes + Balance.INCIDENT_LASTS
	_apply()
	_game.message.emit(tr("Guten Appetit") + result({"effects": dish_effects()}))


## Dank in Geld: ein kleiner Teil von dem, was der Vortag gebracht hat.
func thanks() -> int:
	return maxi(roundi(_game.day.earned_before() * Balance.INCIDENT_THANKS), Balance.INCIDENT_THANKS_LEAST)


func dish_effects() -> Dictionary:
	return LUNCH[(_game.day.number - 1) % LUNCH.size()]


## Hinten an der Meldung: was es gebracht hat.
func result(data: Dictionary) -> String:
	if data.has("pays"):
		return " · +" + Ui.euro(thanks())
	var staff := _game.crew.members().size()
	var lines := Briefing.lines(data.effects, staff)
	return " · %s %s" % [lines[0][0], tr(lines[0][1])] if lines else ""


func _apply() -> void:
	var moment := {}
	for id: StringName in active:
		var effects: Dictionary = dish_effects() if id == &"mittag" else LIST[id].effects
		for key: StringName in effects:
			moment[key] = moment.get(key, 1.0) * float(effects[key])
	_game.progress.variety.moment = moment


func to_save() -> Dictionary:
	return {"today": today, "tomorrow": tomorrow, "step": step, "turn": turn, "active": active.duplicate(), "ate": ate}


func from_save(data: Dictionary) -> void:
	today = data.get("today", &"")
	tomorrow = data.get("tomorrow", &"")
	if not LIST.has(today):
		today = &""
	if not LIST.has(tomorrow):
		tomorrow = &""
	step = data.get("step", -1)
	turn = data.get("turn", 0)
	ate = data.get("ate", false)
	active = {}
	for id: Variant in data.get("active", {}):
		if LIST.has(id) and LIST[id].has("effects") or id == &"mittag":
			active[StringName(id)] = float(data.active[id])
	_apply()


# --- Orte und Handgriffe ------------------------------------------------------------------------


func place(id: StringName) -> Vector3:
	match id:
		&"empfang":
			return Vector3(33.85, Entrance.FLOOR, 16.98)
		&"rampe":
			return Vector3(-6.6, 0, -15.6)
		&"vorrat":
			return Vector3(38.4, Entrance.FLOOR, 4.1)
		&"kaffee":
			return Vector3(Entrance.HALLWAY_EAST + 1.0, Entrance.FLOOR, 14.7)
		&"buero":
			return Office.DESK
		&"pinnwand":
			return Vector3(Entrance.HALLWAY_EAST - 0.8, Entrance.FLOOR, 9.4)
		&"theke":
			return Vector3(38.3, Entrance.FLOOR, Entrance.COUNTER + 0.8)
		&"kollege":
			var member := _colleague()
			return member.global_position if member else Entrance.HALL_SPOT
	var grid := _game.crew.grid()
	for spot in LOST:
		if not grid.is_usable() or grid.is_free(spot):
			return spot
	return LOST[0]


func _colleague() -> CrewMember:
	var members := _game.crew.members()
	return members[_game.day.number % members.size()] if members else null


func _current() -> Array:
	return LIST[today].steps[step] if is_open() else []


func _near(spot: Vector3) -> bool:
	var way := spot - _game.player.global_position
	return absf(way.y) < 0.9 and Vector2(way.x, way.z).length() < REACH


## Wie Day._at_hand(): [Text zur Taste E, was dann geschieht] oder leer.
func at_hand() -> Array:
	var now := _current()
	if now and _near(place(now[0])):
		return [now[1], _use]
	if _game.day.is_lunch() and not ate and _near(place(&"theke")):
		return [tr("E  Essen: %s") % tr(Pinboard.dish(_game.day.number)), _wish.bind(&"eat", [])]
	return []


func _use() -> void:
	var spot := place(_current()[0]) + Vector3.UP
	Noises.play(_game.entrance, &"clothes", spot)
	_wish(&"errand", [step])


## In einer Runde erledigt jeder mit: Gäste fragen den Host, der die Meldung dazu an alle gibt.
func _wish(what: StringName, args: Array) -> void:
	if NetSession.is_guest():
		(NetSession.current.world as GuestWorld).ask(what, args)
	else:
		act(what, args)


## near sagt, ob der Mensch dort steht. Ein Schritt zählt nur, solange er noch dran ist.
func act(what: StringName, args: Array, near := Callable()) -> void:
	if not _game.day.is_working():
		return
	if what == &"eat":
		if not near.is_valid() or near.call(place(&"theke")):
			eat()
	elif is_open() and args[0] == step and (not near.is_valid() or near.call(place(_current()[0]))):
		advance()


## Wer schon etwas trägt, dem zeigt der Wegweiser, wohin damit: [Text, Ort, Zeichen] oder leer.
func way() -> Array:
	var now := _current()
	return [now[2], place(now[0]), now[3]] if now and step > 0 else []


# --- Zu sehen -----------------------------------------------------------------------------------


func _show() -> void:
	var now := _current() if _game.day.is_working() else []
	var key := "%s%d" % [today, step] if now else ""
	if key != _shown:
		_shown = key
		_spoke = false
		if _figure:
			_figure.queue_free()
			_figure = null
			_speech = null
		if _marker == null:
			_marker = GlyphSprite.new(0.24)
			_marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			_marker.modulate = Ui.ACCENT
			_marker.visibility_range_end = 14.0
			_game.add_child(_marker)
		_marker.id = now[3] if now else &""
		if now and step == 0:
			_build_figure(place(now[0]))
	if now.is_empty():
		return
	if _figure is Avatar:
		(_figure as Avatar).update(null, 0.0, false, 0.0, false)
	var at := place(now[0])
	var member := _colleague() if now[0] == &"kollege" else null
	_marker.global_position = at + Vector3.UP * (2.55 if _figure and LIST[today].has("person") or member else 1.5 if step > 0 or not LIST[today].has("thing") else 0.6)
	if not _spoke and LIST[today].has("says") and step == 0 and at.distance_to(_game.player.global_position) < 5.0:
		_spoke = true
		if member:
			member.say(tr(LIST[today].says))
		elif _speech:
			_speech.show_text(tr(LIST[today].says))
			var tween := _speech.create_tween()
			tween.tween_method(_speech.fade, 0.0, 1.0, 0.15)
			tween.tween_interval(3.5)
			tween.tween_method(_speech.fade, 1.0, 0.0, 0.3)
			tween.tween_callback(_speech.hide)


func _build_figure(at: Vector3) -> void:
	var data: Dictionary = LIST[today]
	if data.has("person"):
		var person := Avatar.new()
		var faces: Array = GUESTS[today]
		person.outfit = Crew.outfit(0).merged({"gear": []}, true).merged(faces[_game.day.number / LIST.size() % faces.size()], true)
		_figure = person
		_game.add_child(person)
		person.dress(false)
		# Kommt von draußen: ein wenig Licht von vorn, sonst steht das Gesicht im Schatten.
		var light := OmniLight3D.new()
		light.position = Vector3(0.25, 1.85, -0.95)
		light.light_energy = 0.5
		light.light_specular = 0.1
		light.omni_range = 1.9
		light.light_color = Color(1.0, 0.95, 0.88)
		person.add_child(light)
		person.position = at + (Vector3(-0.1, 0, 0) if today == &"besuch" else Vector3.ZERO)
		person.rotation.y = PI / 2 if today == &"besuch" else PI
		_speech = Speech.new()
		_speech.position.y = 2.12
		person.add_child(_speech)
		_speech.hide()
	elif data.has("thing"):
		_figure = Node3D.new()
		_game.add_child(_figure)
		_figure.position = at
		var geo := Geo.new()
		var skin := Geo.textured("concrete", Color(0.8, 0.45, 0.06), 3.0)
		geo.box(skin, Vector3(0.1, 0.03, 0.12), Vector3(0, 0.017, 0), Vector3.ZERO, 0.014)
		geo.box(Geo.material(Color(0.1, 0.12, 0.14), 0.95), Vector3(0.09, 0.034, 0.07), Vector3(0, 0.018, 0.09), Vector3.ZERO, 0.012)
		for i in 4:
			geo.box(skin, Vector3(0.021, 0.022, 0.075 + 0.01 * (i % 3)), Vector3(-0.038 + i * 0.025, 0.014, -0.09), Vector3(0, 8 - i * 5, 0), 0.01)
		geo.box(skin, Vector3(0.024, 0.022, 0.065), Vector3(0.066, 0.014, -0.015), Vector3(0, -42, 0), 0.01)
		geo.instance(_figure, "Glove")
