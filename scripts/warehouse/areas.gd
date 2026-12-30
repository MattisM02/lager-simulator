class_name Areas
extends RefCounted
## Aufteilung der Halle nach Mattis' Skizze. Alle Maße in Metern, x nach Osten, z nach Süden (Rect2 = x, z).
## Reine Zahlen: Wer etwas in der Halle hinstellt oder ansteuert, nimmt sie von hier.

## Die ganze Halle innen, samt Kühle und allen Gängen. Ein Gang 3 schlösse im Norden an: HALL dorthin verlängern,
## AISLE_3 ergänzen und in ZONES eintragen.
const HALL := Rect2(-40.0, -42.0, 64.0, 94.0)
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
const INBOUND := Rect2(-39.2, 25.0, 6.0, 12.0)
## Versandstellplätze vor den Toren im Warenausgang, je Ladebahn 10 × 3 m.
const OUTBOUND := Rect2(-39.2, -3.5, 10.0, 15.0)
## Bereitstellplatz „Sonstige ab“ für Reserve: in Gang 1, westlich vom Mittelweg. Die Säulen stehen neben dem Raster.
const STAGING := Rect2(4.0, -8.5, 6.4, 6.0)
## Versandstellplatz: Hier stellen Kommissionierer fertige Aufträge ab, der BT bringt sie zu den Toren im Westen.
const SHIPPING := Rect2(4.0, 4.0, 6.4, 4.0)
## Dazwischen dreht der BT mit seiner langen Gabel, auch wenn beide voll sind. Hier steht nie etwas.
const TURNING := Rect2(4.0, -2.5, 8.0, 6.5)
## Raster der Paletten auf beiden Flächen (x, z), ab der Ecke mit den kleinsten Werten.
const PITCH := Vector2(1.6, 2.0)
## Beschriftete Flächen: Text, Fläche und Mitte des Schriftfelds (x).
const FIELDS: Array[Array] = [["Sonstige ab", STAGING, STAGING.position.x + STAGING.size.x + 0.55], ["Versand", SHIPPING, SHIPPING.position.x + SHIPPING.size.x + 0.55]]
## Obst reicht bis an Gang 1 heran.
const FRUIT := Rect2(-23.0, -12.0, 27.0, 22.0)
## Ausbau „Aktuell“: Bodenplätze für Aktionsware in Doppelreihen.
const PROMO := Rect2(-23.0, 19.0, 22.0, 24.0)
## Ihre Ostwand ist zugleich die Westwand der Gänge.
const COOL := Rect2(-40.0, -42.0, 44.0, 24.0)
## Rolltor der Kühle in ihrer Südwand: Mitte (x), lichte Breite.
const COOL_DOOR := -28.0
const COOL_DOOR_WIDTH := 4.0
## Gänge von Süden nach Norden. Regalreihen stehen quer, links und rechts vom Mittelweg.
const AISLE_1 := Rect2(4.0, -22.0, 20.0, 25.0)
const AISLE_2 := Rect2(4.0, -42.0, 20.0, 20.0)
## Mittelweg der Gänge: Mitte (x) und Breite.
const AISLE_WAY := 14.0
const AISLE_WAY_WIDTH := 8.0
## Abstand von Regal zu Regal quer über den Mittelweg: Sie zählen als eine Reihe.
const ACROSS := AISLE_WAY_WIDTH + 0.3 + Store.LENGTH
## Abstand der Doppelreihen und der Dachbinder; an jeder zweiten Reihe steht eine Stütze.
const ROW_STEP := 9.0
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
## Was davon erst durch Ausbau dazukommt. Alles Übrige ist von Anfang an offen: Am ersten Tag stehen schon Obst im
## Westen seiner Fläche und die ersten Regale am Südende von Gang 1.
const ZONES := {&"gang_1": Rect2(4.0, -22.0, 20.0, 17.5), &"obst": Rect2(-8.0, -12.0, 12.0, 22.0),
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


## Plätze für Regale in einem Gang: Doppelreihen Rücken an Rücken, Stützen in der Lücke dazwischen, je zwei Regale links und
## rechts vom Mittelweg bis an die Wand. Dazwischen bleiben knapp 6 m. Von Süden nach Norden, die nächsten zuerst.
static func rack_spots(zone: StringName) -> Array[Vector3]:
	const HALF_ROW := 0.45 + Rack.DEPTH
	var result: Array[Vector3] = []
	var area: Rect2 = ROOMS[zone]
	var row := floorf((area.end.y - HALF_ROW) / ROW_STEP) * ROW_STEP
	while row - HALF_ROW > area.position.y:
		for back: float in [1.0, -1.0]:
			for side: float in [1.0, -1.0]:
				for place in 2:
					var out := AISLE_WAY_WIDTH / 2 + 0.15 + Store.LENGTH / 2 + place * (Store.LENGTH + 0.1)
					var at := Vector3(AISLE_WAY + side * out, 0, row + back * (0.45 + Rack.DEPTH / 2))
					# An „Sonstige ab“ steht nur ein Regal, das man von Norden anfährt.
					if not STAGING.grow_individual(0, 2.7, 0, TURNING.size.y).has_point(Vector2(at.x, at.z)):
						result.append(at)
		row -= ROW_STEP
	return result
