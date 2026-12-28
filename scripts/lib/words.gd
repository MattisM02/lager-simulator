class_name Words
extends Object
## Sprache des Spiels. Im Code steht Deutsch, der deutsche Text ist zugleich der Schlüssel: Beschriftungen übersetzen sich selbst,
## zusammengesetzte Sätze stehen in tr("… %s …") % wert, in statischen Funktionen in Words.of(…). Jede Datei in translations/en/
## wird geladen; ein neuer Bereich bringt einfach seine eigene mit. Was fehlt, listet tools/words.gd.

const FOLDER := "res://translations/en/"
const LANGUAGES: Array[String] = ["de", "en"]

static var _loaded := false


## Stellt um, was zu sehen ist, auch mitten im Spiel. Texte aus Teilen erneuern sich bei NOTIFICATION_TRANSLATION_CHANGED
## oder beim nächsten Auffrischen.
static func use(language: int) -> void:
	if not _loaded:
		_loaded = true
		for file in ResourceLoader.list_directory(FOLDER):
			if file.ends_with(".po"):
				TranslationServer.add_translation(load(FOLDER + file))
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


## Ein Name mitten im Satz: Englisch schreibt ihn dort klein.
static func inside(name: String) -> String:
	var text := of(name)
	return text.left(1).to_lower() + text.substr(1) if is_english() else text


## Eine Zahl mit Nachkommastellen: 1,5 oder 1.5.
static func decimal(value: float, digits := 1) -> String:
	var text := "%.*f" % [digits, value]
	return text if is_english() else text.replace(".", ",")
