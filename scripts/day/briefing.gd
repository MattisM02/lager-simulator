class_name Briefing
extends RefCounted
## Die Ansage am Morgen: welcher besondere Tag (Variety.DAYS) und worauf das Team heute achtet.
## Reine Tabelle und Rechnung. Eine neue Ansage ist eine neue Zeile in FOCUS.

## effects: Faktoren wie in Variety.DAYS, dazu learn (Erfahrung des Personals).
## goal: diese Zahl der Statistik zählt fürs Tagesziel. base: mindestens so viele. unit: Einheit auf der Karte.
## staff: nur mit Personal. reply: was dem Team dazu einfällt.
const FOCUS := {
	&"tempo": {"name": "Tempo", "sign": &"antrieb", "effects": {&"haste": 1.15, &"staff": 1.15, &"clean": 0.88},
			"goal": &"swift", "base": 3, "unit": "flott gepackt", "reply": ["Los geht's!", "Gib Gummi!", "Puh …"]},
	&"sorgfalt": {"name": "Sorgfalt", "sign": &"haken", "effects": {&"clean": 1.15, &"haste": 0.92, &"staff": 0.9},
			"goal": &"clean", "base": 4, "unit": "sauber gefahren", "reply": ["Endlich!", "Mit Ruhe.", "Geht klar."]},
	&"auffuellen": {"name": "Auffüllen", "sign": &"palette", "effects": {&"store": 1.6, &"buy": 0.92, &"staff": 0.88},
			"goal": &"stored", "base": 5, "unit": "eingelagert", "reply": ["Machen wir.", "Voll bis oben!", "Alles klar."]},
	&"anlernen": {"name": "Anlernen", "sign": &"schulung", "effects": {&"learn": 2.0, &"staff": 0.88}, "staff": true,
			"goal": &"trained", "base": 6, "unit": "gelernt", "reply": ["Wieder was gelernt.", "Gerne!", "Ich zeig's dir."]},
}
const DAY_REPLY := ["Alles klar, Chef!", "Geht klar.", "Na dann!", "Machen wir!"]
## Was ein Faktor bewirkt, wie es auf der Karte heißt, und ob mehr gut ist.
const EFFECTS := {
	&"interval": ["Wartezeit auf Aufträge", false], &"pay": ["Lohn", true], &"own": ["Lohn für eigene Fuhren", true], &"staff": ["Tempo im Team", true],
	&"store": ["Lohn fürs Einlagern", true], &"buy": ["Einkaufspreis", false], &"clean": ["Lohn für saubere Fahrt", true], &"haste": ["Lohn für flottes Packen", true],
	&"demand": ["Lohn für eine Ware", true], &"truck": ["Prämie voller Lkw", true], &"rush": ["Eilaufträge", true], &"quirks": ["Besondere Aufträge", true], &"learn": ["Erfahrung im Team", true],
}


## Bis zu drei Tage zur Wahl. Der normale steht nur da, wenn es sonst nichts gibt: Er wäre nie die bessere Wahl.
static func days(variety: Variety, number: int) -> Array[StringName]:
	var result := variety.offers(number, 4)
	if result.size() > 1:
		result.erase(&"normal")
	return result.slice(0, 3)


## Drei Schwerpunkte. Mit Personal wechselt der dritte von Tag zu Tag.
static func focuses(number: int, staff: int) -> Array[StringName]:
	return [&"tempo", &"sorgfalt", &"anlernen" if staff > 0 and number % 2 == 0 else &"auffuellen"]


## So viele Wirkungen stehen höchstens auf einer Karte.
const MOST_LINES := 3


## [Betrag, Text, gut?] je Wirkung, so wie sie auf der Karte steht. Ohne Personal fällt weg, was nur das Personal betrifft.
static func lines(effects: Dictionary, staff: int) -> Array:
	var result := []
	for id: StringName in effects:
		if id in [&"staff", &"learn"] and staff == 0:
			continue
		var factor: float = effects[id]
		var change := roundi((factor - 1.0) * 100.0)
		if id == &"demand":
			# Nicht wie oft, sondern was es bringt: Eine gefragte Ware zahlt so viel mehr.
			result.append([Words.of("Öfter %s") % Ui.times(Balance.DEMAND_FACTOR), EFFECTS[id][0], factor > 1.0])
		elif change != 0 and EFFECTS.has(id):
			var amount := Ui.times(factor) if factor >= 2.0 else Words.of("%s%d %%") % ["+" if change > 0 else "−", absi(change)]
			result.append([amount, EFFECTS[id][0], (change > 0) == EFFECTS[id][1]])
	return result


## Die stärksten Wirkungen für die Karte, in alter Reihenfolge. Gibt es einen Nachteil, ist immer einer dabei.
static func top_lines(effects: Dictionary, staff: int) -> Array:
	var ids := effects.keys().filter(func(id: StringName) -> bool: return not lines({id: effects[id]}, staff).is_empty())
	ids.sort_custom(func(a: StringName, b: StringName) -> bool: return absf(log(effects[a])) > absf(log(effects[b])))
	var is_bad := func(id: StringName) -> bool: return not lines({id: effects[id]}, staff)[0][2]
	var top := ids.slice(0, MOST_LINES)
	if ids.any(is_bad) and not top.any(is_bad):
		top[-1] = ids.filter(is_bad)[0]
	var shown := {}
	for id: StringName in effects:
		if id in top:
			shown[id] = effects[id]
	return lines(shown, staff)


## Alles zusammen, je Wirkung eine Zeile: als Hinweis an der Karte und in der Sammlung.
static func whole(id: StringName, staff: int) -> String:
	return "\n".join(lines(day_effects(id), staff).map(func(line: Array) -> String: return "%s %s" % [line[0], Words.of(line[1])]))


## Faktoren des Tages. Zu Gast an einem anderen Standort gelten dessen.
static func day_effects(id: StringName) -> Dictionary:
	var day := Variety.day_data(id)
	var result: Dictionary = day.effects.duplicate()
	if day.has("guest"):
		var place: Dictionary = Variety.PLACES[day.guest].effects
		for key: StringName in place:
			result[key] = result.get(key, 1.0) * place[key]
	return result


## Was an einem Tag außer den Faktoren anders ist: [Text, was darin für %s steht].
static func extra(id: StringName) -> Array[String]:
	var day := Variety.day_data(id)
	if day.has("visits"):
		return ["Heute zwei Vorfälle", ""]
	if day.has("guest"):
		return [Variety.PLACES[day.guest].motto, ""]
	if day.has("one_gate"):
		return ["Alles an ein Tor", ""]
	if day.has("quirk"):
		return ["Besonders ist nur: %s", Variety.QUIRKS[day.quirk].name]
	return ["Immer die schwerste Fassung" if day.has("top") else "", ""]


## Das Ziel zu einem Schwerpunkt: fast so viel wie am besten Vergleich, dem Vortag, aber nie unter dem Grundwert.
static func target(focus: StringName, yesterday: Dictionary) -> int:
	return maxi(FOCUS[focus].base, ceili(int(yesterday.get(FOCUS[focus].goal, 0)) * Balance.DAY_GOAL_SHARE))


static func count(progress: Progress, id: StringName) -> int:
	if id == &"trained":
		return progress.skill.reduce(func(sum: int, value: int) -> int: return sum + value, 0)
	if id == &"stored":
		# Aufs Ziel des Teams zählt auch, was der Einlagerer wegräumt.
		return progress.stat(&"stored") + progress.stat(&"stowed")
	if id == &"quirks":
		return progress.variety.total()
	return progress.stat(id)
