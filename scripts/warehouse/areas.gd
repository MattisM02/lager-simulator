class_name Areas
extends RefCounted
## Aufteilung der Halle nach Mattis' Skizze. Alle Maße in Metern, x nach Osten, z nach Süden (Rect2 = x, z).
## Reine Zahlen: Wer etwas in der Halle hinstellt oder ansteuert, nimmt sie von hier.

## Die Halle innen, samt Kühle und den ersten beiden Gängen.
const HALL := Rect2(-56.0, -42.0, 80.0, 94.0)
## Lichte Höhe unter den Bindern.
const CLEAR_HEIGHT := 11.8

## Tore an der Westwand, Mitte je Tor (z).
const INBOUND_GATES: Array[float] = [34.0, 28.0]
const OUTBOUND_GATES: Array[float] = [4.0, -2.0]
## Drittes Tor im Warenausgang, kommt mit dem Ausbau dazu.
const EXPRESS_GATE := 10.0
## Ebenerdiges Tor zum Hinausfahren.
const DRIVE_GATE := 16.0
## Tore der Kühle.
const COOL_GATES: Array[float] = [-21.0, -26.5, -32.0]

## Warenannahme: Hier stehen gelieferte Paletten, bis der BT sie holt.
const INBOUND := Rect2(-55.2, 25.0, 6.0, 12.0)
## Versandstellplätze vor den Toren im Warenausgang, je Ladebahn 10 × 3 m.
const OUTBOUND := Rect2(-55.2, -3.5, 10.0, 15.0)
## Versandstellplatz und Bereitstellplatz „Sonstige ab“ liegen nebeneinander am Südende der Gänge. Von Norden kommen
## Kommissionierer und Stapler, von Süden der BT: So kreuzen sie sich nicht.
const SHIPPING := Rect2(-1.0, -1.5, 6.4, 6.0)
const STAGING := Rect2(7.4, -1.5, 8.0, 6.0)
## Davor dreht der BT mit seiner langen Gabel, zwei nebeneinander. Hier steht nie etwas, auch keine Säule.
const TURNING := Rect2(-1.0, 4.5, 18.5, 9.0)
## Raster der Paletten auf beiden Flächen (x, z), ab der Ecke mit den kleinsten Werten.
const PITCH := Vector2(1.6, 2.0)
## Beschriftete Flächen: Text, Fläche und Mitte des Schriftfelds (x).
const FIELDS: Array[Array] = [["Sonstige ab", STAGING, STAGING.position.x + STAGING.size.x + 0.55], ["Versand", SHIPPING, SHIPPING.position.x + SHIPPING.size.x + 0.55]]
## Obst in Bodenreihen. Westlich davon wendet der BT vor den Ladebahnen.
const FRUIT := Rect2(-38.0, -12.0, 23.0, 22.0)
## Ausbau „Aktuell“: Bodenplätze für Aktionsware in Doppelreihen.
const PROMO := Rect2(-39.0, 21.0, 22.0, 22.0)
## Ihre Ostwand ist zugleich die Westwand der Gänge.
const COOL := Rect2(-56.0, -42.0, 44.0, 24.0)
## Rolltor der Kühle in ihrer Südwand: Mitte (x), lichte Breite.
const COOL_DOOR := -44.0
const COOL_DOOR_WIDTH := 4.0
## Gänge von Süden nach Norden, je zwei Doppelreihen.
const AISLE_1 := Rect2(-12.0, -21.0, 36.0, 19.5)
const AISLE_2 := Rect2(-12.0, -42.0, 36.0, 21.0)
## So viele Abteile stehen in einer Reihe am Stück, und das wievielte hat unten statt Ware den Müllbeutel.
const ROW_LENGTH := 7
const ROW_BAG := 3
## Von Abteil zu Abteil in einer Reihe und die Länge einer ganzen.
const BAY := Store.LENGTH + 0.08
const ROW_SPAN := (ROW_LENGTH - 1) * BAY + Store.LENGTH
## Westkante der Reihen in den Gängen und in der Kühle. An beiden Enden bleibt ein Weg.
const ROWS_WEST := -2.1
const COOL_ROWS_WEST := -38.1
## Mitte der südlichsten Doppelreihe, von dort geht es im gleichen Abstand nach Norden. Dieselben Linien haben die Dachbinder;
## an jeder zweiten steht eine Säule in der Lücke zwischen den Rücken.
const FIRST_ROW := -9.0
const ROW_STEP := 8.0
## Doppelreihen je Bereich, die nächste zum Versand zuerst.
const DOUBLE_ROWS := {&"gang_1": [-9.0, -17.0], &"gang_2": [-25.0, -33.0], &"kuehle": [-25.0, -33.0]}
## Lücke zwischen zwei Reihen Rücken an Rücken.
const BACK_GAP := 0.9
## Fahrweg westlich der Reihen, an dem alle Gassen anfangen, und der schmalere im Osten.
const WEST_WAY := Rect2(-10.1, -42.0, 8.0, 55.5)
const EAST_WAY := Rect2(18.0, -42.0, 6.0, 40.5)
## So viel Platz bleibt mindestens zwischen zwei Regalreihen: vier Ameisen nebeneinander.
const AISLE_GAP := 4.8
## Ladestation der Ameisen, rechts wenn man hereinkommt.
const CHARGING := Rect2(18.6, 5.0, 5.4, 11.0)
## Müll und Pappresse.
const WASTE := Rect2(-9.5, 44.0, 9.0, 8.0)
const BOSS_OFFICE := Rect2(14.5, 36.9, 9.5, 15.1)
## Palettenwerkstatt im Erdgeschoss darunter, Tor nach Norden (Mitte x, Breite, Höhe). Dahinter liegt der Lagerraum,
## den man vom Flur aus betritt. Am Arbeitsplatz werden Paletten repariert.
const WORKSHOP := Rect2(16.3, 37.0, 7.7, 9.2)
const WORKSHOP_GATE := Vector3(20.1, 4.4, 3.3)
const WORKBENCH := Vector3(20.1, 0, 43.4)
## Öffnung vom Flur in der Ostwand (Mitte z).
const ENTRY := 24.5

## Ganze Bereiche, in der Reihenfolge des Freischaltens.
const ROOMS := {&"gang_1": AISLE_1, &"obst": FRUIT, &"gang_2": AISLE_2, &"aktuell": PROMO, &"kuehle": COOL}
## Was davon erst durch Ausbau dazukommt. Alles Übrige ist von Anfang an offen: Am ersten Tag steht schon Obst im
## Westen seiner Fläche.
const ZONES := {&"gang_1": AISLE_1, &"obst": Rect2(-24.0, -12.0, 9.0, 22.0),
		&"gang_2": AISLE_2, &"aktuell": PROMO, &"kuehle": COOL}
## Womit ein Bereich gekauft wird (Balance.ZONES) und mit der wievielten Stufe.
const BOUGHT_AS := {&"gang_1": [&"gang", 1], &"obst": [&"obst", 1], &"gang_2": [&"gang", 2], &"aktuell": [&"aktuell", 1], &"kuehle": [&"kuehle", 1]}


## Bereich, in dem diese Stelle liegt, oder &"" für offene Fläche.
static func zone_at(at: Vector2) -> StringName:
	for zone: StringName in ROOMS:
		if (ROOMS[zone] as Rect2).has_point(at):
			return zone
	return &""


## So heißen die Bereiche im Spiel.
const TITLES := {&"gang_1": "Gang 1", &"obst": "Obst", &"gang_2": "Gang 2", &"aktuell": "Aktuell", &"kuehle": "Kühle"}


## Plätze für Regale in einem Bereich: Doppelreihen Rücken an Rücken zu je ROW_LENGTH Abteilen, die nächste Reihe zuerst.
static func rack_spots(zone: StringName) -> Array[Vector3]:
	var result: Array[Vector3] = []
	for line: float in row_lines(zone):
		result.append_array(row_spots(zone, line))
	return result


## Mitten (z) der einzelnen Reihen eines Bereichs, von Süden nach Norden.
static func row_lines(zone: StringName) -> Array[float]:
	var result: Array[float] = []
	for middle: float in DOUBLE_ROWS.get(zone, []):
		for back: float in [1.0, -1.0]:
			result.append(middle + back * (BACK_GAP + Rack.DEPTH) / 2)
	return result


static func row_spots(zone: StringName, line: float) -> Array[Vector3]:
	var result: Array[Vector3] = []
	var west := COOL_ROWS_WEST if zone == &"kuehle" else ROWS_WEST
	for place in ROW_LENGTH:
		result.append(Vector3(west + Store.LENGTH / 2 + place * BAY, 0, line))
	return result


## Halteplätze: Hier warten Fahrzeuge, ohne einen Weg, ein Regal, einen Stellplatz oder ein Tor zu versperren.
## [Mitte (x, z), Richtung der Gabel im Bogenmaß um y, Gerät: &"bt" oder &"klein" für Ameisen und Stapler].
const HOLD_SIZES := {&"bt": Vector2(1.8, 6.5), &"klein": Vector2(1.8, 4.0)}
const HOLDS: Array[Array] = [
	# Gegenüber vom Wendeplatz, südlich vom Hauptweg
	[Vector2(3.25, 19.8), PI / 2, &"bt"], [Vector2(10.75, 19.8), PI / 2, &"bt"], [Vector2(-4.5, 19.8), PI / 2, &"klein"], [Vector2(-9.5, 19.8), PI / 2, &"klein"],
	# Wareneingang und Ausgangstore
	[Vector2(-49.25, 19.9), PI / 2, &"bt"], [Vector2(-41.95, 19.9), PI / 2, &"bt"],
	# Obst
	[Vector2(-11.05, -4.5), 0.0, &"klein"], [Vector2(-11.05, 2.0), 0.0, &"klein"],
	# Leere Paletten
	[Vector2(-38.5, -16.95), PI / 2, &"klein"], [Vector2(-34.0, -16.95), PI / 2, &"klein"],
	# Reihenenden von Gang 1 und 2
	[Vector2(-11.05, -13.0), 0.0, &"klein"], [Vector2(-11.05, -17.0), 0.0, &"klein"], [Vector2(-11.05, -21.0), 0.0, &"klein"],
	[Vector2(-11.05, -29.0), 0.0, &"klein"], [Vector2(-11.05, -33.0), 0.0, &"klein"], [Vector2(-11.05, -37.0), 0.0, &"klein"],
	# Kühle
	[Vector2(-53.0, -40.7), PI / 2, &"klein"], [Vector2(-48.0, -40.7), PI / 2, &"klein"],
]


## Grundfläche eines Halteplatzes.
static func hold_area(hold: Array) -> Rect2:
	var size: Vector2 = HOLD_SIZES[hold[2]]
	if absf(sin(hold[1])) > 0.5:
		size = Vector2(size.y, size.x)
	return Rect2((hold[0] as Vector2) - size / 2, size)
