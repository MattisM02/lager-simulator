class_name Rarities
## Seltene Kunden: Aufträge mit Namen, die mehreres zugleich verlangen. Wer alles schafft, bekommt ihren Stempel, erst in
## Bronze, dann in Silber und Gold, jedes Mal eine Stufe schwerer. Wer etwas verfehlt, bekommt den Lohn wie sonst,
## und der Kunde kommt wieder. Ein neuer Kunde ist eine neue Zeile in LIST.

## kind: Obst (&"boden") oder Regalware (&"regal"). quirks: aus Variety.QUIRKS, in der Schwierigkeit des Stempels.
## also: was dazu gelingen muss, siehe ALSO.
const LIST := {
	&"zoo": {"name": "Zoo", "kind": &"boden", "quirks": [&"folge"]},
	&"schule": {"name": "Grundschule", "kind": &"boden", "quirks": [&"ruhig"]},
	&"feuerwehr": {"name": "Feuerwehr", "kind": &"boden", "quirks": [&"fenster"]},
	&"saftbar": {"name": "Saftbar", "kind": &"boden", "quirks": [&"folge"], "also": &"clean"},
	&"stadtlauf": {"name": "Stadtlauf", "kind": &"boden", "quirks": [&"folge"], "also": &"haste"},
	&"zirkus": {"name": "Zirkus", "kind": &"boden", "quirks": [&"folge", &"ruhig"]},
	&"kreuzfahrt": {"name": "Kreuzfahrtschiff", "kind": &"boden", "quirks": [&"folge", &"fenster"]},
	&"hotel": {"name": "Grandhotel", "kind": &"boden", "quirks": [&"folge", &"ruhig"], "also": &"clean"},
	&"botschaft": {"name": "Botschaft", "kind": &"boden", "quirks": [&"ruhig", &"fenster"]},
	&"sternekueche": {"name": "Sterneküche", "kind": &"boden", "quirks": [&"folge", &"ruhig", &"fenster"]},
	&"wohnheim": {"name": "Wohnheim", "kind": &"regal", "quirks": [&"fenster"]},
	&"kita": {"name": "Kita", "kind": &"regal", "quirks": [&"ruhig"]},
	&"museum": {"name": "Museum", "kind": &"regal", "quirks": [&"ruhig"], "also": &"clean"},
	&"filmset": {"name": "Filmset", "kind": &"regal", "quirks": [&"fenster"], "also": &"haste"},
	&"berghuette": {"name": "Berghütte", "kind": &"regal", "quirks": [&"ruhig"], "also": &"haste"},
	&"theater": {"name": "Theater", "kind": &"regal", "quirks": [&"fenster"], "also": &"clean"},
	&"expedition": {"name": "Expedition", "kind": &"regal", "quirks": [&"ruhig", &"fenster"]},
	&"raumfahrt": {"name": "Raumfahrt", "kind": &"regal", "quirks": [&"ruhig", &"fenster"], "also": &"clean"},
}
## Was man ohnehin messen kann, hier aber verlangt ist.
const ALSO := {&"clean": "saubere Fahrt", &"haste": "flott"}
## Die drei Stempel, auch für die Tagesrekorde.
const MEDALS: Array[Dictionary] = [
	{"name": "Bronze", "color": Color(0.80, 0.50, 0.28)},
	{"name": "Silber", "color": Color(0.78, 0.82, 0.88)},
	{"name": "Gold", "color": Color(1.0, 0.80, 0.25)},
]


static func name_of(id: StringName) -> String:
	return LIST[id].name


## Stehen noch alle Besonderheiten? Ist eine verstrichen, ist der Auftrag wieder ein gewöhnlicher.
static func is_whole(order: Order) -> bool:
	return order.quirks.size() == (LIST[order.rare].quirks as Array).size()


## Ist alles geschafft, wenn man diese Palette jetzt verlädt? Fahrt und Tempo müssen schon am Auftrag stehen.
static func is_met(order: Order, pallet: Pallet) -> bool:
	if order.rare == &"" or pallet == null or not is_whole(order):
		return false
	match LIST[order.rare].get("also", &""):
		&"clean" when order.clean <= 1.0: return false
		&"haste" when order.haste <= 1.0: return false
	return order.quirks.all(func(quirk: Quirk) -> bool: return quirk.is_met(order, pallet))


## So steht es auf der Karte: Kunde und was dazu noch verlangt ist.
static func title(order: Order) -> String:
	var also: StringName = LIST[order.rare].get("also", &"")
	return Words.of(name_of(order.rare)) + (" · " + Words.of(ALSO[also]) if also else "")
