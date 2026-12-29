class_name Words
extends Object
## Sprache des Spiels. Im Code steht Deutsch, der deutsche Text ist zugleich der Schlüssel: Beschriftungen übersetzen sich selbst,
## zusammengesetzte Sätze stehen in tr("… %s …") % wert, in statischen Funktionen in Words.of(…). Jede Datei in translations/en/
## wird geladen; ein neuer Bereich bringt einfach seine eigene mit. Was fehlt, listet tools/words.gd.

const FOLDER := "res://translations/en/"
const LANGUAGES: Array[String] = ["de", "en"]

static var _loaded := false
## Alle Einträge aus translations/en/: [deutsch, englisch].
static var _pairs: Array[PackedStringArray] = []


## Stellt um, was zu sehen ist, auch mitten im Spiel. Texte aus Teilen erneuern sich bei NOTIFICATION_TRANSLATION_CHANGED
## oder beim nächsten Auffrischen.
static func use(language: int) -> void:
	if not _loaded:
		_loaded = true
		_pairs.clear()
		for file in ResourceLoader.list_directory(FOLDER):
			if file.ends_with(".po"):
				var words: Translation = load(FOLDER + file)
				TranslationServer.add_translation(words)
				for german in words.get_message_list():
					_pairs.append(PackedStringArray([german, words.get_message(german)]))
	if TranslationServer.get_locale() == LANGUAGES[language]:
		return
	TranslationServer.set_locale(LANGUAGES[language])
	var tree := Engine.get_main_loop() as SceneTree
	if tree and tree.root:
		# Gezeichnete Schrift merkt den Wechsel nicht von selbst.
		tree.root.propagate_call(&"queue_redraw")


## Sprache des Rechners; alles außer Deutsch bekommt Englisch.
static func of_system() -> int:
	return 0 if OS.get_locale_language() == "de" else 1


static func is_english() -> bool:
	return TranslationServer.get_locale().begins_with("en")


## Wie tr(), auch in statischen Funktionen.
static func of(text: String) -> String:
	return String(TranslationServer.translate(text))


## Wie tr_n(): Einzahl, Mehrzahl, Anzahl.
static func many(one: String, more: String, count: int) -> String:
	return String(TranslationServer.translate_plural(one, more, count))


## Ein fertiger Satz aus der anderen Sprache in dieser: für Meldungen, die beim Umschalten schon dastehen.
## Er sucht den Eintrag, der am genauesten passt, und zieht auch um, was darin eingesetzt ist.
static func turn(text: String) -> String:
	var from := 0 if is_english() else 1
	for pair in _pairs:
		if pair[from] == text:
			return pair[1 - from]
	var plain := RegEx.create_from_string("^[+−–×]?[\\d.,]+$")
	if plain.search(text):
		return text.replace(",", ";").replace(".", ",").replace(";", ".")
	# Das Vorzeichen gehört vor den ganzen Betrag: +1.500 € und +€1,500.
	if RegEx.create_from_string("^[+−](€[\\d.,]+[TBM]?|[\\d.,]+( \\w+\\.)? €)$").search(text):
		return text.left(1) + turn(text.substr(1))
	var place := RegEx.create_from_string("%[-+0-9.]*[a-z]")
	var best: PackedStringArray = []
	var found: RegExMatch
	var most := 0
	for pair in _pairs:
		var fixed := place.sub(pair[from], "", true).replace("%%", "%")
		if fixed.length() <= most or not place.search(pair[from]):
			continue
		var pattern := RegEx.create_from_string("(?s)^" + _pattern(pair[from], place) + "$")
		var hit := pattern.search(text)
		if hit:
			most = fixed.length()
			best = pair
			found = hit
	if found == null:
		# Zwei Sätze oder Name und Wirkung, einzeln übersetzt.
		for mark: String in [": ", " · ", "."]:
			var at := text.find(mark)
			if at > 0:
				var rest := text.substr(at + mark.length())
				return turn(text.left(at)) + mark + (turn(rest) if rest else "")
		return text
	var result := best[1 - from]
	for i in range(1, found.get_group_count() + 1):
		var gap := place.search(result)
		var inside := turn(found.get_string(i)).replace("%", "\u0001")
		result = result.left(gap.get_start()) + inside + result.substr(gap.get_end())
	return result.replace("%%", "%").replace("\u0001", "%")


static func _pattern(template: String, place: RegEx) -> String:
	var result := ""
	var at := 0
	for gap in place.search_all(template):
		result += _literal(template.substr(at, gap.get_start() - at)) + ("(-?\\d+)" if gap.get_string().ends_with("d") else "(.+?)")
		at = gap.get_end()
	return result + _literal(template.substr(at))


static func _literal(text: String) -> String:
	return RegEx.create_from_string("[\\\\^$.|?*+()\\[\\]{}]").sub(text.replace("%%", "%"), "\\$0", true)


## Ein Name mitten im Satz: Englisch schreibt ihn dort klein.
static func inside(name: String) -> String:
	var text := of(name)
	return text.left(1).to_lower() + text.substr(1) if is_english() else text


## Eine Zahl mit Nachkommastellen: 1,5 oder 1.5.
static func decimal(value: float, digits := 1) -> String:
	var text := "%.*f" % [digits, value]
	return text if is_english() else text.replace(".", ",")
