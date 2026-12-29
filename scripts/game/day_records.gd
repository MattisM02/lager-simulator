class_name DayRecords
## Tagesrekorde: Jeder besondere Tag hat seinen eigenen, und drei Marken dazu. So lohnt sich morgens auch ein Tag, den man
## schon kennt. Gezählt wird, was der Tag betont, und nur selbst Verladenes.

## Was gezählt wird: Zähler aus Briefing.count -> Marken für Bronze, Silber, Gold und wie es heißt.
const COUNTS := {
	&"own": {"marks": Balance.RECORD_OWN, "unit": "selbst verladen"},
	&"clean": {"marks": Balance.RECORD_CLEAN, "unit": "saubere Fahrten"},
	&"quirks": {"marks": Balance.RECORD_QUIRKS, "unit": "Besonderheiten"},
}


static func has(day: StringName) -> bool:
	return day != &"normal"


## Was an diesem Tag zählt, folgt aus seiner Wirkung.
static func counts(day: StringName) -> StringName:
	var data: Dictionary = Variety.DAYS[day]
	if data.effects.has(&"quirks"):
		return &"quirks"
	return &"clean" if data.effects.has(&"clean") else &"own"


## So viele Marken bringt dieses Ergebnis: 0 bis 3.
static func medals(day: StringName, value: int) -> int:
	return (COUNTS[counts(day)].marks as Array).filter(func(mark: int) -> bool: return value >= mark).size()


## Was für die nächste Marke fehlt, 0 wenn es keine mehr gibt.
static func next_mark(day: StringName, value: int) -> int:
	var have := medals(day, value)
	var marks: Array = COUNTS[counts(day)].marks
	return marks[have] if have < marks.size() else 0


## Eine Zeile für die Karte am Morgen.
static func line(day: StringName, best: int) -> String:
	var mark := next_mark(day, best)
	var unit := Words.of(COUNTS[counts(day)].unit)
	if mark == 0:
		return Words.of("Rekord: %d %s") % [best, unit]
	return Words.of("%s ab %d %s") % [Words.of(Rarities.MEDALS[medals(day, best)].name), mark, unit]
