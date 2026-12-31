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
## Dasselbe zum Umstellen vorbereitet, je Ausgangssprache.
static var _whole: Array[Dictionary] = []
static var _shapes: Array[Array] = []
const PLACE := "%[-+0-9.]*[a-z]"
## So sehen Einträge für Beträge aus: „%s €“, „+€%s/s“, „%sM“.
const AMOUNT := "^\\+?€?%s( €)?(/s)?([TBM]| (Mio|Mrd|Bio)\\.)?$"


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	_pairs.clear()
	_whole.clear()
	_shapes.clear()
	for file in ResourceLoader.list_directory(FOLDER):
		if file.ends_with(".po"):
			var words: Translation = load(FOLDER + file)
			TranslationServer.add_translation(words)
			for german in words.get_message_list():
				_pairs.append(PackedStringArray([german, words.get_message(german)]))


## Deutsch -> Englisch, egal welche Sprache eingestellt ist.
static func english() -> Dictionary[String, String]:
	_load()
	var result: Dictionary[String, String] = {}
	for pair in _pairs:
		result[pair[0]] = pair[1]
	return result


## Stellt um, was zu sehen ist, auch mitten im Spiel. Texte aus Teilen erneuern sich bei NOTIFICATION_TRANSLATION_CHANGED
## oder beim nächsten Auffrischen.
static func use(language: int) -> void:
	_load()
	if TranslationServer.get_locale() == LANGUAGES[language]:
		return
	TranslationServer.set_locale(LANGUAGES[language])
	var tree := Engine.get_main_loop() as SceneTree
	if tree and tree.root:
		_turn_all(tree.root)
		# Gezeichnete Schrift merkt den Wechsel nicht von selbst.
		tree.root.propagate_call(&"queue_redraw")


## Schreibt um, was aus Teilen gebaut wurde und deshalb noch in der alten Sprache dasteht, auch im Lager und in
## verborgenen Fenstern. Was Godot selbst übersetzt, bleibt, wie es ist.
static func _turn_all(root: Node) -> void:
	if _shapes.is_empty():
		_learn()
	for type: String in ["Label", "Label3D", "Button"]:
		for part: Node in root.find_children("*", type, true, false):
			var said: String = part.text
			if said == "" or not part.can_auto_translate() or part.atr(said) != said or _whole[1 if is_english() else 0].has(said):
				continue
			var now := "\n".join(Array(said.split("\n")).map(turn))
			if now != said:
				part.text = now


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
	if _shapes.is_empty():
		_learn()
	if _whole[from].has(text):
		return _whole[from][text]
	var plain := RegEx.create_from_string("^(max\\. )?[+−–×]?[\\d.,]+( kg| m| t)?$").search(text)
	if plain:
		# Steht dort schon das Komma der Zielsprache, ist die Zahl fertig.
		if RegEx.create_from_string("\\d%s\\d{1,2}(\\D|$)" % ("\\." if from == 0 else ",")).search(text):
			return text
		var start := plain.get_string(1).length()
		return text.left(start) + text.substr(start).replace(",", ";").replace(".", ",").replace(";", ".")
	# Das Vorzeichen gehört vor den ganzen Betrag: +1.500 € und +€1,500.
	if RegEx.create_from_string("^[+−](€[\\d.,]+[TBM]?|[\\d.,]+( \\w+\\.)? €)$").search(text):
		return text.left(1) + turn(text.substr(1))
	# Menge vor der Ware: „20× Gurken“, „4/12 Mehl“.
	var amount := RegEx.create_from_string("^[\\d/]+ ?×? (?=\\D)").search(text)
	if amount:
		var good := turn(text.substr(amount.get_end()))
		if good != text.substr(amount.get_end()):
			return amount.get_string() + good
	var best := ""
	var found: RegExMatch
	for shape: Array in _shapes[from]:
		found = (shape[0] as RegEx).search(text)
		if found:
			best = shape[1]
			break
	if found == null:
		# Zwei Sätze oder Name und Wirkung, einzeln übersetzt.
		for mark: String in [": ", " · ", "."]:
			var at := text.find(mark)
			if at > 0:
				var rest := text.substr(at + mark.length())
				return turn(text.left(at)) + mark + (turn(rest) if rest else "")
		return text
	var place := RegEx.create_from_string(PLACE)
	var result := best
	for i in range(1, found.get_group_count() + 1):
		var gap := place.search(result)
		var inside := turn(found.get_string(i)).replace("%", "\u0001")
		result = result.left(gap.get_start()) + inside + result.substr(gap.get_end())
	return result.replace("%%", "%").replace("\u0001", "%")


## Die englische Fassung eines deutschen Eintrags, egal welche Sprache gerade gilt.
static func in_english(text: String) -> String:
	if _shapes.is_empty():
		_learn()
	return _whole[0].get(text, text)


## Bereitet das Umstellen einmal vor: ganze Einträge zum Nachschlagen, Einträge mit Lücken als Muster, die genauesten zuerst.
static func _learn() -> void:
	_whole.clear()
	var place := RegEx.create_from_string(PLACE)
	for from in 2:
		var whole := {}
		var shapes := []
		for pair in _pairs:
			if not whole.has(pair[from]):
				whole[pair[from]] = pair[1 - from]
			if place.search(pair[from]):
				var fixed := place.sub(pair[from], "", true).replace("%%", "%").length()
				if fixed > 0:
					shapes.append([RegEx.create_from_string("(?s)^" + _pattern(pair[from], place) + "$"), pair[1 - from], fixed, shapes.size()])
		shapes.sort_custom(func(a: Array, b: Array) -> bool: return a[2] > b[2] or a[2] == b[2] and a[3] < b[3])
		_whole.append(whole)
		_shapes.append(shapes)


static func _pattern(template: String, place: RegEx) -> String:
	# In Beträge gehört nur eine Zahl, sonst würde aus „HUB“ eine Milliarde.
	var hole := "([+−]?\\d[\\d.,]*(?: (?:Mio|Mrd|Bio)\\.|[MBT])?)" if RegEx.create_from_string(AMOUNT).search(template) else "(.+?)"
	var result := ""
	var at := 0
	for gap in place.search_all(template):
		result += _literal(template.substr(at, gap.get_start() - at)) + ("(-?\\d+)" if gap.get_string().ends_with("d") else hole)
		at = gap.get_end()
	return result + _literal(template.substr(at))


static func _literal(text: String) -> String:
	return RegEx.create_from_string("[\\\\^$.|?*+()\\[\\]{}]").sub(text.replace("%%", "%"), "\\$0", true)


## Ein Name mitten im Satz: Englisch schreibt ihn dort klein.
static func inside(name: String) -> String:
	var text := of(name)
	return text.left(1).to_lower() + text.substr(1) if is_english() else text


const FEMININE: Array[String] = ["Ameise", "Hand-Ameise", "Lange Ameise", "Scheuersaugmaschine"]


## Wohin man etwas stellt: auf „die Ameise“, auf „den BT“.
static func onto(name: String) -> String:
	if is_english():
		return "the " + inside(name)
	return ("die " if name in FEMININE else "den ") + name


## Eine Zahl mit Nachkommastellen: 1,5 oder 1.5.
static func decimal(value: float, digits := 1) -> String:
	var text := "%.*f" % [digits, value]
	return text if is_english() else text.replace(".", ",")
