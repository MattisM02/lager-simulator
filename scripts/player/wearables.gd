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
	&"ohr": "Ohr",
	&"weste": "Weste",
	&"ruecken": "Rücken",
	&"guertel": "Gürtel",
	&"haende": "Hände",
	&"schuhe": "Schuhe",
}
## gear: angehängtes Teil (Avatar._add_gear, WearParts), color: seine Farbe oder die von Weste, Handschuhen, Schuhen.
## ears: Es sitzt über den Ohren, dort ist dann kein Platz mehr.
## on_helmet: Der Helm bleibt darunter auf. covers: So viel vom Haar deckt es zu, sonst sticht es durch; press: wie weit in Metern.
const LIST := {
	&"strickmuetze": {"name": "Rote Strickmütze", "slot": &"kopf", "tier": 0, "gear": &"strickmuetze", "color": Color(0.55, 0.05, 0.06), "covers": true},
	&"kappe": {"name": "Blaue Kappe", "slot": &"kopf", "tier": 0, "gear": &"schirmkappe", "color": Color(0.03, 0.12, 0.38), "covers": true},
	&"handschuhe_rot": {"name": "Rote Handschuhe", "slot": &"haende", "tier": 0, "color": Color(0.62, 0.06, 0.05)},
	&"weste_limette": {"name": "Limettenweste", "slot": &"weste", "tier": 0, "color": Color(0.62, 0.95, 0.08)},
	&"schutzbrille": {"name": "Schutzbrille", "slot": &"gesicht", "tier": 0, "gear": &"brille"},
	&"weste_blau": {"name": "Blaue Weste", "slot": &"weste", "tier": 0, "color": Color(0.05, 0.2, 0.62)},
	&"schuhe_gelb": {"name": "Gelbe Schuhe", "slot": &"schuhe", "tier": 0, "color": Color(0.85, 0.6, 0.04)},
	&"bleistift": {"name": "Bleistift am Ohr", "slot": &"gesicht", "tier": 0, "gear": &"bleistift"},
	&"pflaster": {"name": "Pflaster auf der Nase", "slot": &"gesicht", "tier": 0, "gear": &"pflaster"},
	&"zollstock": {"name": "Zollstock", "slot": &"guertel", "tier": 0, "gear": &"zollstock"},
	&"schuhe_weiss": {"name": "Weiße Schuhe", "slot": &"schuhe", "tier": 0, "color": Color(0.8, 0.8, 0.78)},
	&"handschuhe_gruen": {"name": "Grüne Handschuhe", "slot": &"haende", "tier": 0, "color": Color(0.08, 0.4, 0.12)},
	&"handschuhe_gelb": {"name": "Gelbe Handschuhe", "slot": &"haende", "tier": 1, "color": Color(0.85, 0.62, 0.05)},
	&"sonnenbrille": {"name": "Sonnenbrille", "slot": &"gesicht", "tier": 1, "gear": &"sonnenbrille"},
	&"stirnlampe": {"name": "Helm mit Stirnlampe", "slot": &"kopf", "tier": 1, "gear": &"stirnlampe", "on_helmet": true},
	&"weste_petrol": {"name": "Petrolweste", "slot": &"weste", "tier": 1, "color": Color(0.02, 0.42, 0.46)},
	&"schluesselbund": {"name": "Schlüsselbund", "slot": &"guertel", "tier": 1, "gear": &"schluessel"},
	&"schuhe_gruen": {"name": "Grüne Schuhe", "slot": &"schuhe", "tier": 1, "color": Color(0.05, 0.42, 0.14)},
	&"weste_pink": {"name": "Pinke Weste", "slot": &"weste", "tier": 1, "color": Color(0.85, 0.08, 0.36)},
	&"trinkflasche": {"name": "Trinkflasche", "slot": &"guertel", "tier": 1, "gear": &"trinkflasche"},
	&"rollenturm": {"name": "Turm aus Kleberollen", "slot": &"ruecken", "tier": 1, "gear": &"rollenturm"},
	&"rote_nase": {"name": "Rote Nase", "slot": &"gesicht", "tier": 1, "gear": &"rote_nase"},
	&"sternbrille": {"name": "Sternenbrille", "slot": &"gesicht", "tier": 2, "gear": &"sternbrille"},
	&"zylinder": {"name": "Zylinder aus Pappe", "slot": &"kopf", "tier": 2, "gear": &"zylinder", "covers": true, "press": 0.03},
	&"feuerloescher": {"name": "Feuerlöscher zum Umhängen", "slot": &"ruecken", "tier": 2, "gear": &"feuerloescher"},
	&"quietscheente": {"name": "Helm mit Quietscheente", "slot": &"kopf", "tier": 3, "gear": &"quietscheente", "on_helmet": true},
	&"kleinregal": {"name": "Regal auf dem Rücken", "slot": &"ruecken", "tier": 3, "gear": &"kleinregal"},
	&"schuhe_gold": {"name": "Goldene Schuhe", "slot": &"schuhe", "tier": 3, "color": Color(1.0, 0.76, 0.26), "metal": true},
	&"schiebermuetze": {"name": "Schiebermütze", "slot": &"kopf", "tier": 2, "gear": &"schiebermuetze", "color": Color(0.30, 0.22, 0.14), "covers": true, "press": 0.045},
	&"kopfhoerer": {"name": "Große Kopfhörer", "slot": &"kopf", "tier": 2, "gear": &"kopfhoerer", "color": Color(0.05, 0.62, 0.66), "ears": true},
	&"abroller": {"name": "Klebebandabroller", "slot": &"guertel", "tier": 2, "gear": &"abroller"},
	&"rundumleuchte": {"name": "Helm mit Rundumleuchte", "slot": &"kopf", "tier": 2, "gear": &"rundumleuchte", "on_helmet": true},
	&"kleinpalette": {"name": "Palette auf dem Rücken", "slot": &"ruecken", "tier": 2, "gear": &"kleinpalette"},
	&"obstschale": {"name": "Obstschale auf dem Kopf", "slot": &"kopf", "tier": 2, "gear": &"obstschale", "covers": true},
	&"propeller": {"name": "Helm mit Propeller", "slot": &"kopf", "tier": 3, "gear": &"propeller", "on_helmet": true},
	&"pylonhut": {"name": "Pylonenhut", "slot": &"kopf", "tier": 3, "gear": &"pylonhut", "covers": true, "press": 0.03},
	&"kartonfluegel": {"name": "Kartonflügel", "slot": &"ruecken", "tier": 3, "gear": &"kartonfluegel"},
	&"handschuhe_gold": {"name": "Goldene Handschuhe", "slot": &"haende", "tier": 3, "color": Color(1.0, 0.76, 0.26), "metal": true},
	&"sackkarre": {"name": "Goldene Sackkarre", "slot": &"ruecken", "tier": 4, "gear": &"sackkarre"},
	&"paketkopf": {"name": "Paketkopf", "slot": &"kopf", "tier": 3, "gear": &"paketkopf", "covers": true, "ears": true},
	&"obstkiste": {"name": "Obstkiste zum Umhängen", "slot": &"ruecken", "tier": 3, "gear": &"obstkiste"},
	&"weste_gold": {"name": "Goldene Weste", "slot": &"weste", "tier": 4, "color": Color(1.0, 0.82, 0.36), "metal": true},
	&"einzelhoerer": {"name": "Einzelhörer", "slot": &"ohr", "tier": 4, "gear": &"einzelhoerer"},
	&"klebebandkrone": {"name": "Klebebandkrone", "slot": &"kopf", "tier": 4, "gear": &"klebebandkrone"},
	&"bierhelm": {"name": "Bierhelm", "slot": &"kopf", "tier": 2, "gear": &"bierhelm", "color": Color(0.72, 0.04, 0.035), "covers": true},
	&"seifenblasenhelm": {"name": "Seifenblasenhelm", "slot": &"kopf", "tier": 3, "gear": &"seifenblasenhelm", "color": Color(0.0, 0.56, 0.6), "covers": true},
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
