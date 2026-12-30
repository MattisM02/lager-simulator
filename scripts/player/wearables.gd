class_name Wearables
## Alle Teile, die der Automat in der Kantine ausgibt. Rein fürs Aussehen. Ein neues Teil ist eine neue Zeile in LIST.

## Fünf Stufen, von häufig bis selten. Der Name sagt, woraus das Paket ist, in dem es kommt; die Striche zeigen die Stufe auch
## ohne Farbe. Chancen: Balance.WEAR_CHANCES.
const TIERS: Array[Dictionary] = [
	{"name": "Karton", "color": Color(0.84, 0.70, 0.52)},
	{"name": "Holz", "color": Color(0.70, 0.44, 0.24)},
	{"name": "Kupfer", "color": Color(1.0, 0.50, 0.32)},
	{"name": "Silber", "color": Color(0.70, 0.86, 1.0)},
	{"name": "Gold", "color": Color(1.0, 0.80, 0.25)},
]
## Plätze am Körper, je einer trägt höchstens ein Teil.
const SLOTS := {
	&"kopf": "Kopf",
	&"gesicht": "Gesicht",
	&"weste": "Weste",
	&"ruecken": "Rücken",
	&"guertel": "Gürtel",
	&"haende": "Hände",
	&"schuhe": "Schuhe",
}
## gear: angehängtes Teil (Avatar._add_gear, WearParts), color: seine Farbe oder die von Weste, Handschuhen, Schuhen.
## on_helmet: Der Helm bleibt darunter auf. covers: So viel vom Haar deckt es zu, sonst sticht es durch; press: wie weit in Metern.
const LIST := {
	&"strickmuetze": {"name": "Rote Strickmütze", "slot": &"kopf", "tier": 0, "gear": &"muetze", "color": Color(0.55, 0.05, 0.06), "covers": true},
	&"kappe": {"name": "Blaue Kappe", "slot": &"kopf", "tier": 0, "gear": &"kappe", "color": Color(0.03, 0.12, 0.38), "covers": true},
	&"handschuhe_rot": {"name": "Rote Handschuhe", "slot": &"haende", "tier": 0, "color": Color(0.62, 0.06, 0.05)},
	&"weste_limette": {"name": "Limettenweste", "slot": &"weste", "tier": 0, "color": Color(0.62, 0.95, 0.08)},
	&"schutzbrille": {"name": "Schutzbrille", "slot": &"gesicht", "tier": 0, "gear": &"brille"},
	&"weste_blau": {"name": "Blaue Weste", "slot": &"weste", "tier": 0, "color": Color(0.05, 0.2, 0.62)},
	&"schuhe_gelb": {"name": "Gelbe Schuhe", "slot": &"schuhe", "tier": 0, "color": Color(0.85, 0.6, 0.04)},
	&"bleistift": {"name": "Bleistift am Ohr", "slot": &"gesicht", "tier": 0, "gear": &"bleistift"},
	&"handschuhe_gelb": {"name": "Gelbe Handschuhe", "slot": &"haende", "tier": 1, "color": Color(0.85, 0.62, 0.05)},
	&"sonnenbrille": {"name": "Sonnenbrille", "slot": &"gesicht", "tier": 1, "gear": &"sonnenbrille"},
	&"stirnlampe": {"name": "Helm mit Stirnlampe", "slot": &"kopf", "tier": 1, "gear": &"stirnlampe", "on_helmet": true},
	&"weste_petrol": {"name": "Petrolweste", "slot": &"weste", "tier": 1, "color": Color(0.02, 0.42, 0.46)},
	&"schluesselbund": {"name": "Schlüsselbund", "slot": &"guertel", "tier": 1, "gear": &"schluessel"},
	&"schuhe_gruen": {"name": "Grüne Schuhe", "slot": &"schuhe", "tier": 1, "color": Color(0.05, 0.42, 0.14)},
	&"schiebermuetze": {"name": "Schiebermütze", "slot": &"kopf", "tier": 2, "gear": &"schiebermuetze", "color": Color(0.30, 0.22, 0.14), "covers": true, "press": 0.045},
	&"kopfhoerer": {"name": "Große Kopfhörer", "slot": &"kopf", "tier": 2, "gear": &"kopfhoerer", "color": Color(0.05, 0.62, 0.66)},
	&"abroller": {"name": "Klebebandabroller", "slot": &"guertel", "tier": 2, "gear": &"abroller"},
	&"rundumleuchte": {"name": "Helm mit Rundumleuchte", "slot": &"kopf", "tier": 2, "gear": &"rundumleuchte", "on_helmet": true},
	&"pylonhut": {"name": "Pylonenhut", "slot": &"kopf", "tier": 3, "gear": &"pylonhut", "covers": true, "press": 0.03},
	&"kartonfluegel": {"name": "Kartonflügel", "slot": &"ruecken", "tier": 3, "gear": &"kartonfluegel"},
	&"handschuhe_gold": {"name": "Goldene Handschuhe", "slot": &"haende", "tier": 3, "color": Color(1.0, 0.62, 0.08)},
	&"sackkarre": {"name": "Goldene Sackkarre", "slot": &"ruecken", "tier": 4, "gear": &"sackkarre"},
	&"paketkopf": {"name": "Paketkopf", "slot": &"kopf", "tier": 3, "gear": &"paketkopf", "covers": true},
	&"obstkiste": {"name": "Obstkiste zum Umhängen", "slot": &"ruecken", "tier": 3, "gear": &"obstkiste"},
	&"klebebandkrone": {"name": "Klebebandkrone", "slot": &"kopf", "tier": 4, "gear": &"klebebandkrone"},
}


static func of_tier(tier: int) -> Array[StringName]:
	var result: Array[StringName] = []
	for id: StringName in LIST:
		if LIST[id].tier == tier:
			result.append(id)
	return result


static func of_slot(slot: StringName) -> Array[StringName]:
	var result: Array[StringName] = []
	for id: StringName in LIST:
		if LIST[id].slot == slot:
			result.append(id)
	return result


static func tint(id: StringName) -> Color:
	return TIERS[LIST[id].tier].color
