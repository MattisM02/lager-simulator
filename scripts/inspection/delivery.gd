class_name Delivery
extends RefCounted
## Eine Lieferung am Prüfplatz: was bestellt war, was der Lieferschein behauptet und was wirklich
## auf der Palette steht. Ob etwas davon nicht zusammenpasst, sagt Inspection.

## Leergewicht einer Palette und Gewicht einer vollen Kiste, in kg.
const PALLET_WEIGHT := 25
const CRATE_WEIGHT := {&"aepfel": 12, &"gurken": 10, &"nektarinen": 11, &"zitronen": 12}

var number := 0
var supplier := ""

# Bestellschein
var ordered_good: StringName
var ordered_count := 0
var ordered_origin := ""

# Lieferschein
var noted_good: StringName
var noted_count := 0
var noted_weight := 0
var noted_lot := ""

# Palettenschein, klebt an der Palette
var label_lot := ""
var label_origin := ""
## Haltbar bis, als Tag des Jahres. `needed` ist der früheste Tag, den das Lager noch annimmt.
var best_before := 0
var needed := 0

## Die Kisten von unten nach oben, vier je Lage.
var crates: Array[StringName] = []
## Was mit jeder Kiste los ist: &"" in Ordnung, &"faul" oder &"schmuggel".
var flaws: Array[StringName] = []
## Was in der Schmuggelkiste steckt.
var loot := ""
## Was Waage und Thermometer am Prüfplatz zeigen.
var weight := 0
var temperature := 0.0
## Was der Lieferung absichtlich mitgegeben wurde; nur zum Nachsehen, geurteilt wird nach dem Stand.
var anomalies: Array[StringName] = []
## Eilsendung: Der Kunde wartet schon, Tempo zählt mehrfach.
var express := false


## Die Ware, aus der die Palette überwiegend besteht. Bei Gleichstand die untere.
func main_good() -> StringName:
	var counts := {}
	var best: StringName = &""
	for good in crates:
		counts[good] = counts.get(good, 0) + 1
		if best == &"" or counts[good] > counts[best]:
			best = good
	return best


## Was die Ladung wirklich wiegt, ohne Zutaten wie Schmuggelware.
func plain_weight() -> int:
	var result := PALLET_WEIGHT
	for good in crates:
		result += int(CRATE_WEIGHT[good])
	return result


## Tag des Jahres als "TT.MM.", ohne Schaltjahr und über den Jahreswechsel hinweg.
static func date(day: int) -> String:
	const MONTHS: Array[int] = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
	var left := posmod(day - 1, 365)
	for month in MONTHS.size():
		if left < MONTHS[month]:
			return "%02d.%02d." % [left + 1, month + 1]
		left -= MONTHS[month]
	return ""
