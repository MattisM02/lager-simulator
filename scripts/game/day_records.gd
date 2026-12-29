class_name DayRecords
## Tagesrekorde: Jeder besondere Tag hat seinen eigenen, und drei Marken dazu. So lohnt sich morgens auch ein Tag, den man
## schon kennt. Gezählt wird, was der Tag betont, und nur selbst Verladenes.
## Ein Doppeltag hat dieselben drei Marken, aber für eine muss am selben Tag beides reichen. Sein Rekord ist die Zahl der Marken.

## Was gezählt wird: Zähler aus Briefing.count -> Marken für Bronze, Silber, Gold und wie es heißt.
const COUNTS := {
	&"own": {"marks": Balance.RECORD_OWN, "unit": "selbst verladen"},
	&"clean": {"marks": Balance.RECORD_CLEAN, "unit": "saubere Fahrten"},
	&"quirks": {"marks": Balance.RECORD_QUIRKS, "unit": "Besonderheiten"},
}


static func has(day: StringName) -> bool:
	return day != &"normal"


## Was an diesem einen Tag zählt, folgt aus seiner Wirkung.
static func counts(day: StringName) -> StringName:
	var data: Dictionary = Variety.DAYS[day]
	if data.effects.has(&"quirks"):
		return &"quirks"
	return &"clean" if data.effects.has(&"clean") else &"own"


static func _halves(day: StringName) -> Array:
	return Array(Variety.parts(day)).map(func(part: String) -> StringName: return StringName(part))


## Das Ergebnis dieses Tages aus dem, was zusammenkam.
static func value_of(day: StringName, counted: Dictionary) -> int:
	if Variety.is_twin(day):
		return _halves(day).map(func(half: StringName) -> int: return medals(half, counted.get(counts(half), 0))).min()
	return counted.get(counts(day), 0)


## So viele Marken bringt dieses Ergebnis: 0 bis 3.
static func medals(day: StringName, value: int) -> int:
	if Variety.is_twin(day):
		return clampi(value, 0, Rarities.MEDALS.size())
	return (COUNTS[counts(day)].marks as Array).filter(func(mark: int) -> bool: return value >= mark).size()


## Was für die nächste Marke fehlt, 0 wenn es keine mehr gibt.
static func next_mark(day: StringName, value: int) -> int:
	var have := medals(day, value)
	var marks: Array = COUNTS[counts(day)].marks
	return marks[have] if have < marks.size() else 0


## Eine Zeile für die Karte am Morgen.
static func line(day: StringName, best: int) -> String:
	if Variety.is_twin(day):
		var at := mini(best, Rarities.MEDALS.size() - 1)
		var both := _halves(day).map(func(half: StringName) -> String:
			return "%d %s" % [COUNTS[counts(half)].marks[at], Words.of(COUNTS[counts(half)].unit)])
		return "%s: %s" % [Words.of(Rarities.MEDALS[at].name) if best <= at else Words.of("Geschafft"), " + ".join(both)]
	var mark := next_mark(day, best)
	var unit := Words.of(COUNTS[counts(day)].unit)
	if mark == 0:
		return Words.of("Rekord: %d %s") % [best, unit]
	return Words.of("%s ab %d %s") % [Words.of(Rarities.MEDALS[medals(day, best)].name), mark, unit]
