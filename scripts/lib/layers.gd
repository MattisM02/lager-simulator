class_name Layers
## Kollisionsebenen (Bitmasken).

const WORLD := 1
const PLAYER := 2
const VEHICLE := 4
const GOODS := 8
## Lose Kisten: Sie stoßen überall an, halten aber weder Leute noch Fahrzeuge auf.
const LOOSE := 16
## Schrägen: Leute und lose Kisten gehen darauf. Fahrzeuge kennen ihre Höhe aus Hall.ground_at().
const SLOPE := 64
## Das Personal: Fahrzeuge und Leute stoßen an, für alles andere ist es Luft.
const STAFF := 128
## Genaue Umrisse in Traghöhe, siehe LoadRoom.trace: Nur die Kisten in der Hand stoßen daran, Leute und Fahrzeuge nicht.
const LOAD := 256
const SOLID := WORLD | VEHICLE | GOODS
## Hier kommen Leute durch, Fahrzeuge nicht: der offene Durchgang zum Eingang.
const WALKERS_ONLY := 32

## Sichtebenen: Die Abendsonne lässt INDOOR aus, das Grundlicht wirft von SUN_SHIELD
## und TREES keinen Schatten.
const SUN_SHIELD := 4
const INDOOR := 16
const TREES := 32
## Hof, Straßen und Fassade. Die Kamera lässt OUTSIDE weg, wenn sie in der Halle steht und
## kein Tor im Bild ist. Schatten und Spiegelungen bleiben davon unberührt.
const OUTDOOR := 64
## Schwebende Beträge.
const FLOATING := 128
const OUTSIDE := OUTDOOR | TREES
## Die Abendsonne selbst. In der Halle fällt sie in den kleinen Rückspiegeln kaum auf, ihr Schatten
## kostet dort aber bis zu 800 Zeichenaufrufe.
const EVENING := 512
## Große Bauteile zusätzlich zu ihrer eigenen Ebene. Eine Spiegelung zeichnet alle sechs Seiten in einem Bild:
## Mit den tausend kleinen Dingen der Halle kostete das bis zu 9 ms, und erkennen konnte man sie nicht.
const MIRRORED := 1024
const MIRRORED_FROM := 8.0


## Merkt die großen Teile unter node für die Spiegelungen vor.
static func mirror(node: Node) -> void:
	for thing: GeometryInstance3D in node.find_children("*", "GeometryInstance3D", true, false):
		if thing.layers & 1:
			var size := (thing.global_transform.basis * thing.get_aabb().size).abs()
			if size[size.max_axis_index()] >= MIRRORED_FROM:
				thing.layers |= MIRRORED
