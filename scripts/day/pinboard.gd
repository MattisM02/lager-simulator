class_name Pinboard
extends Node3D
## Große Pinnwand im Flur: Schichtplan, Speiseplan, Sicherheit, Zahlen aus dem Spiel und Zettel vom Team.
## Die Tafel schaut nach +Z. Ein neuer Zettel ist eine neue Zeile in NOTES oder eine Karte in _cards().

const SIZE := Vector2(3.3, 1.35)
## Schrifthöhe in Metern und Tinte.
const EM := Lettering.NOTICE
const INK := Color(0.05, 0.06, 0.09)
## Was man heute wissen oder tun kann, hängt hell da. Alles andere ist vergilbt und blasser geschrieben.
const LOUD: Array[StringName] = [&"heute", &"zettel0"]
const FADED := Color(0.66, 0.55, 0.41)
const FADE := 0.65

## Speiseplan, reihum je Tag.
const MENU: Array[String] = ["Linsensuppe mit Brot", "Nudeln mit Tomatensoße", "Kartoffelpuffer", "Gemüsepfanne mit Reis", "Reste der Woche"]
## Aushänge des Teams; jeden Tag hängen andere zwei da.
const NOTES: Array[String] = [
	"Wer hat meinen Joghurt gegessen?\nIch finde es heraus.\nJonas",
	"Fahrrad zu verkaufen.\nFast alle Teile dabei.",
	"Bitte keine Rennen\nmit der Ameise!\n(Rekord: 41 Sekunden)",
	"Suche Mitfahrgelegenheit.\nBringe Brötchen mit.",
	"Gefunden: ein linker Handschuh.\nGesucht: der rechte.",
	"Die Kaffeekasse ist leer.\nDer Kaffee auch.",
	"Fußball am Donnerstag.\nWir brauchen ein Tor.\nUnd einen Torwart.",
	"Wer Paletten umwirft,\nbringt Kuchen mit.",
]

var _game: Game
## Zettel -> [Überschrift, Text] und [Mitte, Größe, Drehung]
var _texts := {}
var _sizes := {}
var _shown := ""


func _init(game: Game) -> void:
	name = "Pinboard"
	_game = game


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var geo := Geo.new()
	var wood := Geo.textured("wood", Color(0.75, 0.62, 0.47), 0.9)
	geo.box(Geo.textured("concrete", Color(0.62, 0.43, 0.25), 1.4), Vector3(SIZE.x, SIZE.y, 0.02), Vector3(0, 0, 0.012))
	for side: float in [-1.0, 1.0]:
		geo.box(wood, Vector3(SIZE.x + 0.08, 0.05, 0.045), Vector3(0, side * SIZE.y / 2, 0.022), Vector3.ZERO, 0.006)
		geo.box(wood, Vector3(0.05, SIZE.y + 0.08, 0.045), Vector3(side * SIZE.x / 2, 0, 0.022), Vector3.ZERO, 0.006)
	# Name: Mitte, Größe, Drehung, Papier. Lieber wenige große Zettel: Aus anderthalb Metern muss man sie lesen können.
	for card: Array in [
		[&"schicht", Vector2(-1.29, 0.0), Vector2(0.62, 1.16), 0.5, Color(0.95, 0.95, 0.93)],
		[&"essen", Vector2(-0.52, 0.33), Vector2(0.84, 0.54), -1.2, Color(0.98, 0.94, 0.8)], [&"heute", Vector2(-0.52, -0.31), Vector2(0.84, 0.6), 0.6, Color(0.93, 0.95, 0.97)],
		[&"sicher", Vector2(0.36, 0.33), Vector2(0.82, 0.54), 0.8, Color(0.98, 0.82, 0.25)], [&"zettel0", Vector2(0.35, -0.31), Vector2(0.76, 0.54), 2.4, Color(0.75, 0.9, 0.7)],
		[&"zeiten", Vector2(1.21, 0.33), Vector2(0.78, 0.54), -0.8, Color(0.95, 0.95, 0.93)], [&"zettel1", Vector2(1.2, -0.31), Vector2(0.76, 0.54), -2.6, Color(0.98, 0.86, 0.5)],
	]:
		_card(geo, card[0], card[1], card[2], card[3], card[4])
	geo.instance(self, "Board", true).layers = Layers.INDOOR
	_game.day.began.connect(refresh.unbind(1))
	_game.day.bet_taken.connect(refresh)
	refresh.call_deferred()


func _card(geo: Geo, id: StringName, at: Vector2, size: Vector2, turn: float, tone: Color) -> void:
	if id not in LOUD:
		tone = tone.lerp(FADED, FADE)
	geo.box(Geo.material(tone, 0.95), Vector3(size.x, size.y, 0.002), Vector3(at.x, at.y, 0.024 + _texts.size() * 0.0006), Vector3(0, 0, turn))
	var pins := [Color(0.75, 0.08, 0.06), Color(0.1, 0.3, 0.65), Color(0.1, 0.5, 0.2)]
	geo.sphere(Geo.material(pins[_texts.size() % 3], 0.35), 0.013, Vector3(at.x, at.y + size.y / 2 - 0.025, 0.034), Vector3.ONE, 10)
	var middle := Vector3(at.x, at.y, 0.0265 + _texts.size() * 0.0006)
	var labels: Array[Label3D] = []
	for part in 2:
		var label := Geo.sign_text(self, "", middle, EM, INK if id in LOUD else INK.lerp(tone, 0.25))
		label.width = (size.x - 0.07) / label.pixel_size
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		label.rotation_degrees.z = turn
		label.line_spacing = 0
		# Etwa so fein, wie man es aus der Nähe sieht: Feiner flimmert die Schrift.
		label.font_size = 48
		label.layers = Layers.INDOOR
		labels.append(label)
	# Die Überschrift ist mit dickem Stift geschrieben.
	labels[0].font = Ui.hall_font()
	_texts[id] = labels
	_sizes[id] = [middle, size, turn]


## Andere Sprache, andere Zettel.
func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready() and not _texts.is_empty() and _game and _game.crew:
		refresh()


static func dish(number: int) -> String:
	return MENU[(number - 1) % MENU.size()]


## Neuer Tag, neue Zettel.
func refresh() -> void:
	var number := _game.day.number
	var progress := _game.progress
	var team := _game.crew.members().map(func(member: CrewMember) -> String: return member.nickname)
	var plan := PackedStringArray([tr("Leitung: du")])
	plan.append_array(PackedStringArray(team.slice(0, 8)))
	if team.size() > 8:
		plan.append(tr("und %d weitere") % (team.size() - 8))
	if team.is_empty():
		plan.append_array([tr("Lager: auch du"), tr("Putzen: rate mal")])
	_write(&"schicht", tr("TAG %d") % number, plan)
	_write(&"essen", tr("HEUTE IN DER KANTINE"), [tr(dish(number)), tr("11:30 bis 12:15")])
	_write(&"sicher", tr("%d TAGE OHNE UNFALL") % (number - 1), [tr("Schuhe an, Gabeln runter.")])
	var days := Briefing.days(progress.variety, _game.day.season()).map(func(id: StringName) -> String: return "• " + Variety.day_name(id))
	_write(&"heute", tr("HEUTE MÖGLICH"), PackedStringArray(days))
	var best := PackedStringArray([tr("Noch keine. Trau dich!")])
	if progress.pace > 0.0:
		best = [tr("24 Kisten: %s") % Order.clock(progress.pace * (24 + Progress.WAY_CRATES)), tr("Längste Serie: %d") % progress.stat(&"best_streak")]
	_write(&"zeiten", tr("BESTZEIT"), best)
	var bet := _game.day.bet
	if bet.id == &"":
		_write(&"zettel0", "", [tr(NOTES[number % NOTES.size()])])
	else:
		var stakes := tr("Gewonnen: +%d %% Lohn\nVerloren: −%d %% Lohn") % [roundi(Balance.BET_WIN * 100), roundi(Balance.BET_LOSS * 100)]
		_write(&"zettel0", tr("DIE WETTE GILT") if bet.taken else tr("WETTE"), [bet.text(), stakes])
	# Der andere Zettel verrät, was morgen los ist.
	var next := _game.day.incidents.tomorrow
	_write(&"zettel1", "", [tr(Incidents.LIST[next].note if next != &"" else NOTES[(number + 3) % NOTES.size()])])


## Überschrift oben, der Text darunter, zusammen mittig auf dem Zettel. Was nicht passt, wird kleiner geschrieben.
func _write(id: StringName, title: String, lines: PackedStringArray) -> void:
	var labels: Array = _texts[id]
	var place: Array = _sizes[id]
	var room: Vector2 = place[1] - Vector2(0.07, 0.1)
	labels[0].text = title
	labels[1].text = "\n".join(lines)
	var gap := 0.025 if title != "" else 0.0
	var shares: Array[float] = [1.0, 1.0]
	var heights: Array[float] = [0.0, 0.0]
	for i in 2:
		var label: Label3D = labels[i]
		if label.text == "":
			continue
		var font := Crew.tag_font(label)
		var most := room.y * 0.45 if i == 0 else room.y - heights[0] - gap
		for attempt in 14:
			label.pixel_size = EM * shares[i] / label.font_size
			label.width = room.x / label.pixel_size
			var box := font.get_multiline_string_size(label.text, HORIZONTAL_ALIGNMENT_CENTER, label.width, label.font_size)
			for word in label.text.replace("\n", " ").split(" "):
				box.x = maxf(box.x, font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, label.font_size).x)
			heights[i] = box.y * label.pixel_size
			if box.x <= label.width and heights[i] <= most:
				break
			shares[i] *= 0.93
	var top := (heights[0] + gap + heights[1]) / 2 - 0.012
	var basis := Basis(Vector3.BACK, deg_to_rad(place[2]))
	for i in 2:
		labels[i].position = place[0] + basis * Vector3(0, top - (heights[0] + gap if i == 1 else 0.0), 0)
