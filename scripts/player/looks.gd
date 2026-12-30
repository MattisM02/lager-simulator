class_name Looks
## Gesicht und Körper der Spielfigur: was man am Spind einstellen kann und wie daraus das outfit für Avatar wird.
## Gespeichert wird nur, was vom Gewohnten abweicht ({} = die Figur wie immer). Eine neue Einstellung ist eine neue Zeile.

## Auswahl aus options, sonst ein Regler von from bis to in steps Schritten. shape: verformt den Kopf, siehe HeadShape.
const FACE := {
	&"head": {"name": "Kopf", "heads": true},
	&"tone": {"name": "Haut", "colors": [Vector3(1.0, 1.0, 1.0), Vector3(1.1, 1.05, 1.02), Vector3(0.98, 0.88, 0.78), Vector3(0.82, 0.68, 0.56), Vector3(0.62, 0.47, 0.37), Vector3(0.44, 0.31, 0.24)]},
	&"hair": {"name": "Haarfarbe", "colors": [Color(0, 0, 0, 0), Color(0.025, 0.02, 0.018, 0.92), Color(0.09, 0.045, 0.022, 0.9), Color(0.24, 0.12, 0.05, 0.9), Color(0.42, 0.14, 0.05, 0.88),
			Color(0.62, 0.42, 0.18, 0.88), Color(0.44, 0.4, 0.35, 0.9), Color(0.85, 0.82, 0.75, 0.9), Color(0.04, 0.22, 0.42, 0.9), Color(0.45, 0.06, 0.24, 0.9)]},
	&"hairdo": {"name": "Frisur", "options": HairStyles.NAMES},
	&"eyes": {"name": "Augen", "colors": [Color(0, 0, 0, 0), Color(0.2, 0.09, 0.03), Color(0.42, 0.27, 0.08), Color(0.2, 0.36, 0.14), Color(0.16, 0.36, 0.62), Color(0.42, 0.47, 0.5)]},
	&"moustache": {"name": "Schnurrbart", "options": ["Keiner", "Kurz", "Buschig"]},
	&"beard": {"name": "Bart", "from": 0.0, "to": 2.0, "zero": 0.0},
	&"age": {"name": "Alter", "from": 0.0, "to": 1.0, "zero": 0.0},
	&"freckles": {"name": "Sommersprossen", "from": 0.0, "to": 1.0, "zero": 0.0},
	&"smile": {"name": "Mund", "from": -0.8, "to": 0.8, "zero": 0.5, "mood": true},
	&"brows": {"name": "Brauen", "from": -0.8, "to": 0.8, "zero": 0.5, "mood": true},
	&"nose": {"name": "Nase", "from": -1.0, "to": 1.0, "zero": 0.5, "shape": true},
	&"nose_wide": {"name": "Nasenbreite", "from": -1.0, "to": 1.0, "zero": 0.5, "shape": true},
	&"jaw": {"name": "Kiefer", "from": -1.0, "to": 1.0, "zero": 0.5, "shape": true},
	&"chin": {"name": "Kinn", "from": -1.0, "to": 1.0, "zero": 0.5, "shape": true},
	&"cheeks": {"name": "Wangen", "from": -1.0, "to": 1.0, "zero": 0.5, "shape": true},
	&"ears": {"name": "Ohren", "from": -1.0, "to": 1.0, "zero": 0.5, "shape": true},
	&"lips": {"name": "Lippen", "from": -1.0, "to": 1.0, "zero": 0.5, "shape": true},
	&"long": {"name": "Gesichtslänge", "from": -1.0, "to": 1.0, "zero": 0.5, "shape": true},
	&"wide": {"name": "Gesichtsbreite", "from": -1.0, "to": 1.0, "zero": 0.5, "shape": true},
}
const BODY := {
	&"body": {"name": "Statur", "options": ["Schlank", "Kräftig", "Zierlich"]},
	&"girth": {"name": "Bauch", "from": 0.0, "to": 0.075, "zero": 0.0},
	&"bulk": {"name": "Schultern und Arme", "from": -0.006, "to": 0.01, "zero": 0.375},
	&"bare": {"name": "Helm tragen", "options": ["Ja", "Nein"]},
	&"helmet": {"name": "Helm", "colors": [Color(0, 0, 0, 0), Color(0.95, 0.95, 0.92), Color(0.98, 0.75, 0.05), Color(0.1, 0.3, 0.75), Color(0.1, 0.5, 0.2), Color(0.75, 0.06, 0.05), Color(0.06, 0.065, 0.075)]},
	&"cloth": {"name": "Arbeitshose", "colors": [Color(0, 0, 0, 0), Color(0.09, 0.11, 0.17), Color(0.2, 0.21, 0.23), Color(0.16, 0.26, 0.13), Color(0.3, 0.06, 0.07), Color(0.25, 0.2, 0.13), Color(0.05, 0.3, 0.32)]},
}
const BODIES: Array[String] = ["m107", "m108", "f101"]
## Alle Köpfe passen auf jeden Körper derselben Größe.
const HEADS := {false: ["m107", "m102", "m105", "m108", "m101"], true: ["f101", "f170", "sf003", "sf004"]}
## Köpfe mit einem Zopf im Netz, und wo er anfängt.
const TAILS := {"f170": 0.125, "sf003": 0.128, "sf004": 0.128}
## Köpfe mit eigener voller Frisur im Netz: Darunter ist kein Schädel, rasiert geht hier nicht.
const FULL_HAIR: Array[String] = ["m105", "f101", "sf003", "sf004"]
const STEPS := 8


static func all() -> Dictionary:
	return FACE.merged(BODY)


static func is_slider(id: StringName) -> bool:
	return all()[id].has("from")


## So viele Stellungen hat eine Einstellung.
static func count(id: StringName, look: Dictionary) -> int:
	var row: Dictionary = all()[id]
	if row.has("heads"):
		return HEADS[is_small(look)].size()
	return STEPS + 1 if row.has("from") else row.get("options", row.get("colors")).size()


static func standard(id: StringName) -> int:
	return roundi(all()[id].get("zero", 0.0) * STEPS)


static func chosen(id: StringName, look: Dictionary) -> int:
	return clampi(look.get(id, standard(id)), 0, count(id, look) - 1)


static func is_small(look: Dictionary) -> bool:
	return BODIES[clampi(look.get(&"body", 0), 0, 2)].begins_with("f")


static func value(id: StringName, look: Dictionary) -> float:
	var row: Dictionary = all()[id]
	return lerpf(row.from, row.to, chosen(id, look) / float(STEPS))


## Eine Einstellung ändern. Was wieder beim Gewohnten ist, fällt heraus; ein anderer Körper beginnt mit seinem ersten Kopf.
static func change(look: Dictionary, id: StringName, to: int) -> Dictionary:
	var result := look.duplicate()
	result[id] = clampi(to, 0, count(id, look) - 1)
	if id == &"body" and is_small(result) != is_small(look):
		result.erase(&"head")
	if result.get(id) == standard(id):
		result.erase(id)
	return _fitted(result) if id == &"body" else result


## Passt die Frisur nicht auf den Kopf, kommt die ähnlichste, die passt; sonst das eigene Haar des Kopfes.
static func _fitted(look: Dictionary) -> Dictionary:
	if fits(look):
		return look
	var result := look.duplicate()
	result[&"hairdo"] = HairStyles.LIST.find({&"locken": &"bob", &"bob": &"zopf"}.get(HairStyles.LIST[look[&"hairdo"]], &"") if is_small(look) else &"")
	if result[&"hairdo"] == 0:
		result.erase(&"hairdo")
	return _fitted(result)


## Passt die Frisur auf diesen Kopf?
static func fits(look: Dictionary) -> bool:
	var style := HairStyles.LIST[chosen(&"hairdo", look)]
	var head: String = HEADS[is_small(look)][chosen(&"head", look)]
	# Der lange blonde Pony schaut auch unter dem Bob hervor.
	return not (style in HairStyles.SHAVED and head in FULL_HAIR or style == &"bob" and head == "f101")


## Nur Bekanntes und nur gültige Stellungen: für Spielstände und Mitspieler.
static func checked(data: Dictionary) -> Dictionary:
	var result := {}
	var body: Variant = data.get(&"body", 0)
	if body is int:
		result = change(result, &"body", body)
	for id: Variant in data:
		if id is StringName and all().has(id) and data[id] is int and id != &"body":
			result = change(result, id, data[id])
	return _fitted(result)


static func random(rng: RandomNumberGenerator) -> Dictionary:
	var result := change({}, &"body", rng.randi_range(0, 2))
	for id: StringName in [&"head", &"tone"]:
		result = change(result, id, rng.randi_range(0, count(id, result) - 1))
	result = change(result, &"hair", rng.randi_range(0, 6))
	for id: StringName in [&"nose", &"nose_wide", &"jaw", &"chin", &"cheeks", &"ears", &"lips", &"long", &"wide", &"smile", &"brows", &"bulk"]:
		result = change(result, id, roundi(clampf(rng.randfn(count(id, result) / 2.0 - 0.5, 1.6), 0.0, STEPS)))
	result = change(result, &"hairdo", rng.randi_range(0, HairStyles.LIST.size() - 1))
	result = _fitted(result)
	result = change(result, &"eyes", rng.randi_range(0, count(&"eyes", result) - 1))
	result = change(result, &"bare", 1)
	for id: StringName in [&"age", &"girth"]:
		result = change(result, id, rng.randi_range(0, 5) if rng.randf() < 0.4 else 0)
	if not is_small(result):
		result = change(result, &"beard", rng.randi_range(0, STEPS) if rng.randf() < 0.5 else 0)
		result = change(result, &"moustache", rng.randi_range(1, 2) if rng.randf() < 0.3 else 0)
	return result


## Wie Avatar.outfit; {} heißt: die Figur, wie sie immer war.
static func outfit(look: Dictionary) -> Dictionary:
	if look.is_empty():
		return {}
	var tone: Vector3 = FACE[&"tone"].colors[chosen(&"tone", look)]
	var result := {
		"body": BODIES[chosen(&"body", look)], "head": HEADS[is_small(look)][chosen(&"head", look)],
		"vest": Color(0, 0, 0, 0), "cloth": BODY[&"cloth"].colors[chosen(&"cloth", look)], "helmet": BODY[&"helmet"].colors[chosen(&"helmet", look)],
		"tone": tone, "skin": Color(tone.x, tone.y, tone.z), "hair": FACE[&"hair"].colors[chosen(&"hair", look)],
		"mood": {}, "shape": {}, "soil": 0.45, "hairdo": HairStyles.LIST[chosen(&"hairdo", look)], "iris": FACE[&"eyes"].colors[chosen(&"eyes", look)],
		"moustache": chosen(&"moustache", look), "bare": chosen(&"bare", look) == 1,
	}
	if result.hair.a == 0.0 and (result.hairdo != &"" or result.moustache > 0):
		result.hair = HairStyles.NATURAL
	if result.hairdo in HairStyles.SHAVED:
		result["shaved"] = true
	if result.hairdo != &"":
		result["cut"] = TAILS.get(result.head, 0.0)
	if result.hairdo in [&"rasiert", &"irokese"]:
		result.shape[&"dome"] = 1.0
	if result.moustache == 1:
		result["lip_hair"] = 1.0
	for id: StringName in [&"beard", &"age", &"freckles", &"girth", &"bulk"]:
		result[String(id)] = value(id, look)
	for id: StringName in FACE:
		if FACE[id].has("mood"):
			result.mood[String(id)] = value(id, look)
		elif FACE[id].has("shape") and look.has(id):
			result.shape[id] = value(id, look)
	return result
