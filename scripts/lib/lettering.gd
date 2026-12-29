class_name Lettering
extends Object
## Schrifthöhen in der Halle an einer Stelle. Regel: Höhe = Leseabstand : 50, Schilder in Großbuchstaben.
## Neue Schilder nehmen eine dieser Stufen, keine eigene Zahl. tests/lettering_test.gd passt darauf auf.
## Ausgenommen sind Bildschirme an Fahrzeugen und schwebende Hinweise, die mit dem Abstand mitwachsen.

## Bildschirm im Büro, Etikett: gelesen aus 1,5 m.
const SCREEN := 0.03
## Aushang, Typenschild, Kennzeichen: 3 m.
const NOTICE := 0.06
## Regalplatz, Hinweis an der Wand: 7,5 m.
const RACK := 0.15
## Tor, Zeile auf einer Anzeigetafel: 15 m.
const GATE := 0.3
## Hallenschild, Stützen, Leuchttafeln: 27 m.
const HALL := 0.55
## Boden, Lkw, größte Zahl einer Leuchttafel: 50 m.
const GROUND := 1.0
const STEPS: Array[float] = [SCREEN, NOTICE, RACK, GATE, HALL, GROUND]

## Außen am Gebäude und auf dem Dach gilt die Regel nicht.
const FACADE := 1.5
const ROOF := 7.5

const FACE := "res://assets/fonts/BarlowSemiCondensed-Bold.ttf"
## Höhe der Großbuchstaben, als Anteil der Schrifthöhe.
const CAPS := 0.7

static var _face: FontVariation


## Dieselbe Schrift wie Ui.hall_font() im Zweig ui-minimal; nach dem Zusammenführen genügt eine davon.
static func face() -> Font:
	if _face == null:
		var server := TextServerManager.get_primary_interface()
		_face = FontVariation.new()
		_face.base_font = load(FACE)
		_face.opentype_features = {server.name_to_tag("tnum"): 1}
		# Großbuchstaben sitzen in der Mitte des Schilds, nicht die Zeile samt Unterlängen.
		var up := _face.base_font.get_ascent(1000)
		var down := _face.base_font.get_descent(1000)
		_face.baseline_offset = ((up + down) / 2 - (up - 1000 * CAPS / 2)) / (up + down)
	return _face
