extends SceneTree
## Listet deutsche Texte ohne englische Übersetzung, fertig zum Einfügen in eine Datei unter translations/en/.
##   godot --headless --path . -s res://tools/words.gd [-- alt]
## Mit „alt“ kommen die Einträge dazu, deren deutscher Text nirgends mehr im Code steht.

const CODE := "res://scripts"
## In diesen Aufrufen stehen Texte für den Spieler.
const CALLS := "(\\btr|\\btr_n|Words\\.of|Words\\.many)\\($"
## Daran erkennt man deutschen Text: Umlaute, Großschreibung, mehrere Wörter, Prozent, Euro.
const GERMAN := "[äöüßÄÖÜ]|^[^a-zA-Z]*[A-Z][a-z]+|[a-z] [a-zA-Z]|[A-Z] [a-zäöü]{2}|[A-Z]{3}|%%|.€|€."
## Ein kleines Wort wie „selbst“ sieht aus wie eine Kennung. Text ist es, wenn es gleich angezeigt wird ...
const SHOWN := "\\.(text|tooltip_text) = $"
## ... oder wenn es in einer Liste aus lauter Texten neben einem steht, der sicher einer ist: ["Aufträge", "selbst", "Kisten"]
const LIST := "\\[\"[^\"]*\"(, \"[^\"]*\")+\\]"
## Nach diesen Anfängen steht kein Text für den Spieler: Namen von Knoten, Dateien, Gruppen, Schilder an der Wand.
const SILENT := "(&|\\^|\\$|%|@\\w+\\(|\\b(instance|collider|get_node\\w*|has_node|find_child\\w*|load|set_shader_parameter|is_action\\w*" \
		+ "|get_action\\w*|assert|push_\\w+|print\\w*|get_setting|get_environment|has_section_key|set_meta|get_meta|has_meta|add_theme_\\w+|get_theme_\\w+" \
		+ "|_?sign_text|_?floor_text|_?wall_text|name :?=|compile|create_from_string|connect|emit_signal|add_task|contains)\\(?[^\"]*)$"
## Was in der Halle steht, bleibt deutsch: Das Lager steht in Deutschland. Auch Namen von Leuten, Firmen und Tasten im Code.
const STAYS: Array[String] = ["Kistenbach", "Hofladen", "Eis", "Flohmarkt", "Blumen", "Zu verschenken", "Sauber fahren zahlt %s", "%d m ohne Anstoßen", "NORDHUB", "WA 3 EXPRESS", "Lager Simulator", "Pick’n Pack", "Lager ", "Version %s",
	"Ayla", "Jonas", "Mira", "Emre", "Lotte", "Piotr", "Nele", "Sami", "Isabella", "Deutsch", "English", "WASD", "€/s", "Bold", "Medium", "TooltipPanel", "TooltipLabel",
	# Suchwörter in Shadern, Aufgaben im Hintergrund
	"ALPHA", "VERTEX +=", "VERTEX.", "Baustelle", "Spielstand",
	# Alphabet zum Vormalen der Schrift
	"0123456789+−.,!%×€ ABCDEFGHIJKLMNOPQRSTUVWXYZÄÖÜabcdefghijklmnopqrstuvwxyzäöüß",
	# Schlüssel im Spielstand
	"Großer BT",
	# Knochen im Gesicht
	"EyeBlinkTop", "EyeBlinkBottom", "Eye", "MouthCorner", "Cheek", "InnerEyebrow", "OuterEyebrow"]
## Gemalte Schilder, Gebäude und Lkw stehen in Großbuchstaben unter warehouse/ und day/.
const PAINTED: Array[String] = ["res://scripts/warehouse", "res://scripts/day"]
## Bei den Waren zählen nur ihr Name und die Abteilung: Marke und Inhalt sind aufgedruckt.
const WARES := "res://scripts/goods/"
const WARE_NAME := "(\"title\": |\"name\": |^const TITLE := )$"


func _initialize() -> void:
	for line in missing():
		print(line)
	if "alt" in OS.get_cmdline_user_args():
		for text in stale():
			print("# nicht mehr im Code: ", text)
	quit()


## Jeder Eintrag: Fundstelle als Kommentar, darunter msgid und ein leeres msgstr.
static func missing() -> PackedStringArray:
	var known := entries()
	var result: PackedStringArray = []
	for found in texts():
		if not known.has(found.text):
			known[found.text] = ""
			result.append("#: %s:%d\nmsgid \"%s\"\nmsgstr \"\"\n" % [found.file, found.line, found.raw])
	return result


static func stale() -> PackedStringArray:
	var code := ""
	for file in _files(CODE):
		code += FileAccess.get_file_as_string(file)
	var result: PackedStringArray = []
	for text: String in entries():
		if not code.contains("\"%s\"" % text.c_escape().replace("\u00a0", "\\u00a0").replace("\\'", "'")):
			result.append(text)
	return result


## Alle Einträge: deutscher Text -> Englisch. Die Mehrzahl ist ein eigener Eintrag mit msgstr[1].
static func entries(only := "") -> Dictionary[String, String]:
	var result: Dictionary[String, String] = {}
	var line := RegEx.create_from_string("^(msgid|msgid_plural|msgstr|msgstr\\[0\\]|msgstr\\[1\\]) \"(.*)\"$")
	for name in DirAccess.get_files_at(Words.FOLDER):
		if not name.ends_with(".po") or only and name != only:
			continue
		var one := ""
		var more := ""
		for row in FileAccess.get_file_as_string(Words.FOLDER + name).split("\n"):
			var found := line.search(row.strip_edges())
			if found == null:
				continue
			var text := _plain(found.get_string(2))
			match found.get_string(1):
				"msgid":
					one = text
				"msgid_plural":
					more = text
				"msgstr", "msgstr[0]":
					if one:
						result[one] = text
				"msgstr[1]":
					result[more] = text
	return result


## Alle Mehrzahlen: [[Einzahl, Mehrzahl]]
static func plurals() -> Array[Array]:
	var result: Array[Array] = []
	var pair := RegEx.create_from_string("msgid \"(.*)\"\\r?\\nmsgid_plural \"(.*)\"")
	for name in DirAccess.get_files_at(Words.FOLDER):
		for found in pair.search_all(FileAccess.get_file_as_string(Words.FOLDER + name)):
			result.append([_plain(found.get_string(1)), _plain(found.get_string(2))])
	return result


## Alle deutschen Texte im Code: [{file, line, raw, text}]
static func texts() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var literal := RegEx.create_from_string("\"((?:[^\"\\\\]|\\\\.)*)\"|#.*$")
	var call := RegEx.create_from_string(CALLS)
	var silent := RegEx.create_from_string(SILENT)
	var german := RegEx.create_from_string(GERMAN)
	var form := RegEx.create_from_string("%[-+0-9.*]*[a-z]")
	for file in _files(CODE):
		if file.ends_with("/words.gd"):
			continue
		var at := 0
		for row in FileAccess.get_file_as_string(file).split("\n"):
			at += 1
			for found in literal.search_all(row):
				var raw := found.get_string(1)
				if raw == "" or found.get_string().begins_with("#") or STAYS.has(raw):
					continue
				var before := row.left(found.get_start())
				if file.begins_with(WARES) and not RegEx.create_from_string(WARE_NAME).search(before):
					continue
				# Suchwörter des Ausbaubaums stehen in beiden Sprachen da und werden nie angezeigt.
				if before.ends_with("\"words\": "):
					continue
				if not call.search(before):
					# Knochen, Farbnamen und Teile der Straßenkulisse.
					if file.ends_with("/worker_face.gd") or file.contains("/road/"):
						continue
					var bare := form.sub(raw, "", true)
					if not german.search(bare) and not is_small_text(row, found.get_start()) or silent.search(before) or ClassDB.class_exists(raw) or raw.begins_with("Bip01") \
							or raw == raw.to_upper() and PAINTED.any(func(folder: String) -> bool: return file.begins_with(folder)):
						continue
				result.append({"file": file.trim_prefix("res://"), "line": at, "raw": raw, "text": _plain(raw)})
	return result


## Ob das kleingeschriebene Wort an dieser Stelle der Zeile doch ein Text für den Spieler ist.
static func is_small_text(row: String, at: int) -> bool:
	if not RegEx.create_from_string("^\"[a-zäöüß]{2,}\"").search(row.substr(at)):
		return false
	if RegEx.create_from_string(SHOWN).search(row.left(at)):
		return true
	var german := RegEx.create_from_string(GERMAN)
	for group in RegEx.create_from_string(LIST).search_all(row):
		if group.get_start() < at and at < group.get_end():
			for other in RegEx.create_from_string("\"([^\"]*)\"").search_all(group.get_string()):
				if german.search(other.get_string(1)):
					return true
	return false


static func _files(folder: String) -> PackedStringArray:
	var result: PackedStringArray = []
	for name in DirAccess.get_files_at(folder):
		if name.ends_with(".gd"):
			result.append(folder.path_join(name))
	for name in DirAccess.get_directories_at(folder):
		result.append_array(_files(folder.path_join(name)))
	return result


static func _plain(raw: String) -> String:
	return raw.c_unescape().replace("\\u00a0", "\u00a0")
