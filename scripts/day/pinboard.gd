class_name Pinboard
extends Node3D
## Große Pinnwand im Flur: Schichtplan, Speiseplan, Sicherheit, Zahlen aus dem Spiel und Zettel vom Team.
## Die Tafel schaut nach +Z. Ein neuer Zettel ist eine neue Zeile in NOTES oder eine Karte in _cards().

const SIZE := Vector2(3.3, 1.35)
const PER_METER := 640.0

## Speiseplan, reihum je Tag.
const MENU: Array[String] = ["Linsensuppe mit Brot", "Nudeln mit Tomatensoße", "Kartoffelpuffer", "Gemüsepfanne mit Reis", "Reste der Woche"]
const WEEKDAYS: Array[String] = ["Mo", "Di", "Mi", "Do", "Fr"]
## Aushänge des Teams; jeden Tag hängen andere drei da.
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
var _texts := {}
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
	# Name: Mitte, Größe, Drehung, Papier
	for card: Array in [
		[&"schicht", Vector2(-1.27, 0.12), Vector2(0.6, 0.86), 0.5, Color(0.95, 0.95, 0.93)], [&"essen", Vector2(-0.6, 0.2), Vector2(0.58, 0.7), -1.2, Color(0.98, 0.94, 0.8)],
		[&"sicher", Vector2(0.08, 0.3), Vector2(0.62, 0.52), 0.8, Color(0.98, 0.82, 0.25)], [&"heute", Vector2(0.1, -0.29), Vector2(0.58, 0.5), -0.6, Color(0.93, 0.95, 0.97)],
		[&"zeiten", Vector2(0.76, 0.24), Vector2(0.56, 0.62), 1.5, Color(0.95, 0.95, 0.93)],
		[&"zettel0", Vector2(-0.62, -0.42), Vector2(0.5, 0.32), 3.0, Color(0.75, 0.9, 0.7)], [&"zettel1", Vector2(0.75, -0.36), Vector2(0.5, 0.34), -3.5, Color(0.98, 0.86, 0.5)],
		[&"zettel2", Vector2(1.34, 0.24), Vector2(0.48, 0.34), 2.0, Color(0.95, 0.75, 0.72)],
	]:
		_card(geo, card[0], card[1], card[2], card[3], card[4])
	geo.box(Geo.material(Color(0.6, 0.75, 0.9), 0.95), Vector3(0.44, 0.31, 0.002), Vector3(1.34, -0.28, 0.026), Vector3(0, 0, -2))
	var sea := Geo.material(Color(0.1, 0.35, 0.6), 0.9)
	geo.box(sea, Vector3(0.42, 0.12, 0.001), Vector3(1.34, -0.36, 0.0275), Vector3(0, 0, -2))
	geo.sphere(Geo.material(Color(0.98, 0.8, 0.2), 0.9), 0.035, Vector3(1.45, -0.2, 0.026), Vector3(1, 1, 0.05), 16)
	geo.instance(self, "Board", true).layers = Layers.INDOOR
	_game.day.began.connect(refresh.unbind(1))
	refresh.call_deferred()


func _card(geo: Geo, id: StringName, at: Vector2, size: Vector2, turn: float, tone: Color) -> void:
	geo.box(Geo.material(tone, 0.95), Vector3(size.x, size.y, 0.002), Vector3(at.x, at.y, 0.024 + _texts.size() * 0.0006), Vector3(0, 0, turn))
	var pins := [Color(0.75, 0.08, 0.06), Color(0.1, 0.3, 0.65), Color(0.1, 0.5, 0.2)]
	geo.sphere(Geo.material(pins[_texts.size() % 3], 0.35), 0.013, Vector3(at.x, at.y + size.y / 2 - 0.025, 0.034), Vector3.ONE, 10)
	var label := Geo.sign_text(self, "", Vector3(at.x, at.y - 0.012, 0.0265 + _texts.size() * 0.0006), 0.03, Color(0.1, 0.12, 0.16))
	label.font_size = 40
	label.pixel_size = 1.0 / PER_METER / (1.7 if id.begins_with("zettel") else 1.32)
	label.width = (size.x - 0.06) / label.pixel_size
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.rotation_degrees.z = turn
	label.line_spacing = 3
	label.layers = Layers.INDOOR
	_texts[id] = label


## Andere Sprache, andere Zettel.
func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready() and not _texts.is_empty() and _game and _game.crew:
		refresh()


## Neuer Tag, neue Zettel.
func refresh() -> void:
	var number := _game.day.number
	var progress := _game.progress
	var team := _game.crew.members().map(func(member: CrewMember) -> String: return member.nickname)
	var plan := PackedStringArray([tr("SCHICHTPLAN"), tr("Tag %d · 6 bis 15 Uhr") % number, "", tr("Leitung: du")])
	for who: String in team.slice(0, 9):
		plan.append(who)
	if team.size() > 9:
		plan.append(tr("und %d weitere") % (team.size() - 9))
	if team.is_empty():
		plan.append_array([tr("Lager: auch du"), tr("Putzen: rate mal")])
	_write(&"schicht", plan)

	var food := PackedStringArray([tr("SPEISEPLAN"), ""])
	for i in MENU.size():
		food.append(("› " if i == (number - 1) % MENU.size() else "") + tr(WEEKDAYS[i]) + "  " + tr(MENU[i]))
	_write(&"essen", food)
	_write(&"sicher", [tr("SICHERHEIT GEHT VOR"), "", tr("Tage ohne Unfall: %d") % (number - 1), tr("Schuhe an, Augen auf,"), tr("Gabeln runter.")])

	var days := Briefing.days(progress.variety, _game.day.season()).map(func(id: StringName) -> String: return "• " + tr(Variety.DAYS[id].name))
	_write(&"heute", PackedStringArray([tr("HEUTE MÖGLICH"), ""]) + PackedStringArray(days) + PackedStringArray(["", tr("Ansage nach dem Stempeln")]))
	var best := PackedStringArray([tr("BESTZEITEN"), ""])
	if progress.pace > 0.0:
		for crates: int in [12, 24, 36]:
			best.append(tr("%d Kisten: %s") % [crates, Order.clock(progress.pace * (crates + Progress.WAY_CRATES))])
	else:
		best.append(tr("Noch keine. Trau dich!"))
	best.append_array(["", tr("Verladen: %d") % progress.stat(&"shipped"), tr("Längste Serie: %d") % progress.stat(&"best_streak")])
	_write(&"zeiten", best)
	for i in 3:
		_write(StringName("zettel%d" % i), [tr(NOTES[(number * 3 + i) % NOTES.size()])])


func _write(id: StringName, lines: PackedStringArray) -> void:
	(_texts[id] as Label3D).text = "\n".join(lines)
