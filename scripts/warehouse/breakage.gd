class_name Breakage
## Anschluss an die Lachen: Zerbricht etwas, läuft sein Inhalt aus. Spills und die Scheuersaugmaschine entstehen im
## Zweig grafik; sobald es diese Datei hier gibt, ruft pour() dort Spills.pour(ort, art, liter, richtung) auf.

const SPILLS := "res://scripts/warehouse/spills.gd"

## Zuletzt Ausgelaufenes: [Ort, Art, Liter, Richtung], für Tests.
static var last := []


static func can_break(good: StringName) -> bool:
	return Packs.BREAKS.has(good)


static func pour(at: Vector3, good: StringName, packs: int, way: Vector3) -> void:
	var inside: Array = Packs.BREAKS[good]
	last = [at, inside[0], inside[1] * packs, way]
	if ResourceLoader.exists(SPILLS):
		load(SPILLS).pour(at, inside[0], inside[1] * packs, way)
