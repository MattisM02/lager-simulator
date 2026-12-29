class_name Meeting
extends Node3D
## Die Besprechung am Morgen: Das Team kommt durch den Eingang, stellt sich im Lager in den Kreis und
## antwortet auf die Ansage. Gewählt wird in MeetingView, gerechnet in Briefing.

signal opened
signal closed

## Hier in der Nähe der Tür wird ein freier Kreis gesucht.
const NEAR := Vector3(16.5, 0, -2.5)
## So weit steht man auseinander, und so groß wird der Kreis höchstens.
const ELBOW := 1.05
const SMALLEST := 2.3
const LARGEST := 4.4
## Breite der Schrift auf dem Papier der Tafel (Meter) und ihre Größe, solange alles passt.
const CHART_WIDTH := 0.62
const CHART_FONT := 96
## Wer an den Rand des Kreises tritt, beginnt die Besprechung.
const REACH := 1.1
## Zwischen zweien, die aus der Kantine loslaufen (Sekunden).
const STAGGER := 0.9
## So lange schauen die anderen zu dem, der etwas sagt (Sekunden).
const LISTEN := 1.3

var is_open := false
var centre := NEAR
var radius := SMALLEST
var choice := &""

var _game: Game
var _found := false
var _placed := 0
var _listen := 0.0
var _chart: Node3D
var _chart_text: Label3D


func _init(game: Game) -> void:
	name = "Meeting"
	_game = game


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_build_chart()


## Neuer Morgen: Alle sind noch in der Kantine.
func call_in() -> void:
	is_open = false
	choice = &""
	_found = false
	_placed = 0
	_chart.hide()


## Platz des Chefs: die Lücke im Kreis, von der Tür aus vorn.
func spot() -> Vector3:
	return centre + Vector3(radius, 0, 0)


## Jedes Bild am Morgen und während der Besprechung.
func tick() -> void:
	if not _found:
		_found = _find()
		if not _found:
			return
		_chart.position = centre + Vector3(-radius - 0.2, 0, 0.0)
		_chart.rotation.y = PI / 2
		_show_day(&"")
		_chart.show()
	var members := _game.crew.members()
	_listen = maxf(_listen - get_process_delta_time(), 0.0)
	for i in mini(_placed, members.size()):
		# Man schaut den Boss an, und kurz den, der gerade etwas sagt.
		var speaker := _speaker_for(i, members.size())
		members[i].heeds = members[speaker].position if speaker >= 0 and _listen > 0.0 else _game.player.global_position
	while _placed < members.size():
		_game.crew.gather(_placed, _place(_placed), centre, _placed * STAGGER)
		_placed += 1


func reached() -> bool:
	var player := _game.player
	return _found and player.vehicle == null and Vector2(player.global_position.x - spot().x, player.global_position.z - spot().z).length() < REACH


## Wer noch unterwegs ist, steht ab jetzt im Kreis.
func open() -> void:
	is_open = true
	var members := _game.crew.members()
	for i in mini(_placed, members.size()):
		members[i].arrive_now()
	opened.emit()


func choose_day(id: StringName) -> void:
	choice = id
	_show_day(id)
	_react(Briefing.DAY_REPLY, false)


func choose_focus(id: StringName) -> void:
	is_open = false
	_react(Briefing.FOCUS[id].reply, true)
	closed.emit()


## Beim Gast: Der Host hat begonnen, den Tag gewählt oder ist fertig.
func follow(on: bool, day: StringName) -> void:
	if on and not is_open:
		open()
	if day != choice and day != &"":
		choose_day(day)
	if not on and is_open:
		is_open = false
		closed.emit()


## Antwort auf eine Ansage über Funk, von da, wo jeder gerade steht.
func answer(id: StringName) -> void:
	_react(Briefing.FOCUS[id].reply, false)


## Die Ansage steht den Tag über an der Tafel, bis der Kreis sich auflöst.
func dismiss() -> void:
	_chart.hide()


## Ein paar sagen etwas, zum Schluss nicken alle, dann geht jeder an seine Arbeit.
func _react(texts: Array, nod: bool) -> void:
	if nod and not _game.crew.members().is_empty():
		Noises.play(_game, &"agree", centre + Vector3.UP * 1.6)
	var members := _game.crew.members()
	_listen = LISTEN
	for i in members.size():
		if _speaks(i, members.size()):
			members[i].say(tr(texts[i % texts.size()]), i * 0.12)
		if nod:
			get_tree().create_timer(0.08 * i + 0.1).timeout.connect(members[i].agree)


## Nicht alle reden durcheinander: höchstens drei, über den Kreis verteilt.
func _speaks(index: int, count: int) -> bool:
	return index % ceili(count / 3.0) == 0


## Wem man zuhört, oder −1: Wer selbst spricht, schaut den Boss an.
func _speaker_for(index: int, count: int) -> int:
	return -1 if _speaks(index, count) else index - index % ceili(count / 3.0)


## Platz im Kreis. Gegenüber der Tür bleibt die Tafel frei, zur Tür hin die Lücke für den Chef.
func _place(index: int) -> Vector3:
	var count := maxi(_game.crew.members().size(), 1)
	# Abwechselnd links und rechts, von der Tafel aus nach vorn
	var side := 1.0 if index % 2 == 0 else -1.0
	var rows := ceili(count / 2.0)
	var part := (index / 2 + 0.5) / rows
	var angle := PI - side * lerpf(0.42, PI - 0.5, part)
	return centre + Vector3(cos(angle), 0, sin(angle)) * radius


func _find() -> bool:
	var grid := _game.crew.grid()
	if not grid.is_usable():
		return false
	var count := _game.crew.members().size()
	radius = clampf(count * ELBOW / (TAU - 1.4) + 0.6, SMALLEST, LARGEST)
	var best := INF
	for x in 11:
		for z in 13:
			var at := Vector3(NEAR.x + 2.0 - x * 1.2, 0, NEAR.z + (z - 5) * 1.2)
			var far := at.distance_to(NEAR)
			if far < best and _is_clear(grid, at):
				best = far
				centre = at
	return true


func _is_clear(grid: WalkGrid, at: Vector3) -> bool:
	for i in 16:
		var out := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 16)
		if not grid.is_free(at + out * radius) or not grid.is_free(at + out * radius * 0.5):
			return false
	for group: StringName in [&"pallets", &"vehicles"]:
		for thing: Node3D in get_tree().get_nodes_in_group(group):
			if thing.global_position.distance_to(at) < radius + 1.2:
				return false
	return grid.is_free(at)


func _build_chart() -> void:
	_chart = Node3D.new()
	_chart.name = "Chart"
	add_child(_chart)
	var geo := Geo.new()
	var steel := Geo.material(Color(0.55, 0.57, 0.6), 0.4, 0.7)
	var paper := Geo.material(Color(0.93, 0.93, 0.9), 0.95)
	for side: float in [-1.0, 1.0]:
		geo.rod(steel, 0.016, Vector3(side * 0.42, 0, 0.12), Vector3(side * 0.3, 1.9, 0), 8)
	geo.rod(steel, 0.016, Vector3(0, 0, -0.55), Vector3(0, 1.85, -0.02), 8)
	geo.box(steel, Vector3(0.8, 1.12, 0.02), Vector3(0, 1.38, 0.03), Vector3(-3, 0, 0), 0.004)
	geo.box(paper, Vector3(0.72, 1.02, 0.012), Vector3(0, 1.36, 0.048), Vector3(-3, 0, 0))
	geo.box(steel, Vector3(0.78, 0.03, 0.07), Vector3(0, 0.83, 0.08))
	geo.instance(_chart, "Stand", true)
	_chart_text = Geo.sign_text(_chart, "", Vector3(0, 1.42, 0.066), 0.15, Color(0.1, 0.2, 0.45))
	_chart_text.rotation_degrees.x = -3
	_chart_text.width = CHART_WIDTH / _chart_text.pixel_size
	_chart_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _show_day(id: StringName) -> void:
	_chart_text.text = tr("Tag %d") % _game.day.number + ("\n\n" + tr(Variety.DAYS[id].name) if id != &"" else "")
	# Lange Wörter wie „Betriebsausflug“ werden kleiner geschrieben, statt über den Rand zu laufen.
	var font := _chart_text.font if _chart_text.font else ThemeDB.fallback_font
	var widest := 0.0
	for word: String in _chart_text.text.split("\n"):
		for part in word.split(" "):
			widest = maxf(widest, font.get_string_size(part, HORIZONTAL_ALIGNMENT_LEFT, -1, CHART_FONT).x)
	_chart_text.font_size = mini(CHART_FONT, floori(CHART_FONT * _chart_text.width / maxf(widest, 1.0)))
