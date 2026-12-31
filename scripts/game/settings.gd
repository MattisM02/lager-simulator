class_name Settings
extends Object
## Einstellungen des Spielers. Sie gelten für jeden Spielstand und liegen in einer eigenen Datei.
## Ohne open() bleibt alles auf der Vorgabe und nichts wird geschrieben, so laufen Tests und Werkzeuge.

const PATH := "user://einstellungen.cfg"
const SECTION := "spiel"
## Automatik: bei der Grafikstufe sonst eine Game.Quality, bei der Größe eine Stufe aus UiScale.
const AUTO := -1
## Kantenglättung über mehrere Bilder statt SMAA.
const FSR2 := 1
## Lautstärken und Maus in Prozent, Sichtfeld in Grad.
const DEFAULTS := {&"gesamt": 100, &"welt": 100, &"oberflaeche": 100, &"maus": 100, &"umkehren": 0,
		&"sichtfeld": 75, &"vollbild": 0, &"grafik": AUTO, &"glaettung": 0, &"groesse": AUTO,
		&"zielhilfe": 1, &"einfahren": 1, &"tasten": 0, &"ducken": 0, &"bewegung": 1, &"sprache": 0, &"randtempo": 100,
		# Den Rundgang mit Matze schon gesehen? Steht in keinem Menü.
		&"rundgang": 0}
## Kleinster und größter Wert.
const LIMITS := {&"gesamt": [0, 100], &"welt": [0, 100], &"oberflaeche": [0, 100], &"maus": [20, 300],
		&"umkehren": [0, 1], &"sichtfeld": [60, 100], &"vollbild": [0, 1], &"grafik": [AUTO, 2], &"glaettung": [0, FSR2], &"groesse": [AUTO, 2],
		&"zielhilfe": [0, 1], &"einfahren": [0, 1], &"tasten": [0, 1], &"ducken": [0, 1], &"bewegung": [0, 1], &"sprache": [0, 1], &"randtempo": [0, 200], &"rundgang": [0, 1]}
const BUSES := {&"gesamt": &"Master", &"welt": &"Welt", &"oberflaeche": &"Oberflaeche"}

static var _values := DEFAULTS.duplicate()
static var _path := ""


## Liest die Datei und wendet alles an, was nicht zum Spiel selbst gehört.
static func open(path := PATH) -> void:
	_path = path
	_values = DEFAULTS.duplicate()
	var file := ConfigFile.new()
	if FileAccess.file_exists(path) and file.load(path) == OK:
		for id: StringName in DEFAULTS:
			var value: Variant = file.get_value(SECTION, id, DEFAULTS[id])
			if value is int or value is float:
				_values[id] = clampi(int(value), LIMITS[id][0], LIMITS[id][1])
	if not file.has_section_key(SECTION, "sprache"):
		_values[&"sprache"] = Words.of_system()
	_apply(&"sprache")
	Keymap.read(file)
	_apply(&"groesse")
	for id: StringName in BUSES:
		_apply(id)
	if _values[&"vollbild"]:
		_apply(&"vollbild")


## Zurück auf die Vorgaben, ohne Datei.
static func close() -> void:
	_path = ""
	_values = DEFAULTS.duplicate()
	Keymap.reset_all()
	_apply(&"sprache")
	_apply(&"groesse")
	for id: StringName in BUSES:
		_apply(id)


## Ohne Datei spricht das Spiel Deutsch, gleich auf welchem Rechner.
static func _static_init() -> void:
	_apply(&"sprache")


static func value(id: StringName) -> int:
	return _values[id]


static func change(id: StringName, to: int) -> void:
	to = clampi(to, LIMITS[id][0], LIMITS[id][1])
	if to == _values[id]:
		return
	_values[id] = to
	_apply(id)


## Einmal beim Schließen des Menüs, nicht bei jedem Pixel am Regler.
static func save() -> void:
	if _path == "":
		return
	var file := ConfigFile.new()
	# Was eine andere Fassung des Spiels dort abgelegt hat, bleibt stehen.
	if FileAccess.file_exists(_path):
		file.load(_path)
	Keymap.write(file)
	for id: StringName in _values:
		file.set_value(SECTION, id, _values[id])
	file.save(_path)


## Womit eine Blickbewegung malgenommen wird.
static func look() -> Vector2:
	var speed: float = _values[&"maus"] / 100.0
	return Vector2(speed, -speed if _values[&"umkehren"] else speed)


static func _apply(id: StringName) -> void:
	if id == &"sprache":
		Words.use(_values[id])
	elif BUSES.has(id):
		# Quadratisch: Halb am Regler klingt auch halb so laut.
		var part: float = _values[id] / 100.0
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index(BUSES[id]), linear_to_db(maxf(part * part, 0.0001)))
	elif id == &"groesse":
		UiScale.refresh()
	elif id == &"vollbild" and DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if _values[id] else DisplayServer.WINDOW_MODE_WINDOWED)
