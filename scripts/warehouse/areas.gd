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
const COOL_GATES: Array[float] = [-23.0, -29.0, -35.0]

## Warenannahme: Hier stehen gelieferte Paletten, bis der BT sie holt.
const INBOUND := Rect2(-39.2, 25.0, 6.0, 12.0)
## Versandstellplätze vor den Toren im Warenausgang, je Ladebahn 10 × 3 m.
const OUTBOUND := Rect2(-39.2, -3.5, 10.0, 15.0)
## Bereitstellplatz „Sonstige ab“ für Reserve: in Gang 1, am Südende der westlichen Regalspalte.
const STAGING := Rect2(4.0, -6.5, 6.0, 9.5)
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
## So viel Platz bleibt zwischen zwei Regalreihen: vier Ameisen nebeneinander.
const AISLE_GAP := 4.8
## Ladestation der Ameisen, rechts wenn man hereinkommt.
const CHARGING := Rect2(18.6, 5.0, 5.4, 11.0)
## Müll und Pappresse.
const WASTE := Rect2(-9.5, 44.0, 9.0, 8.0)
const BOSS_OFFICE := Rect2(10.0, 36.9, 14.0, 15.1)
## Öffnung vom Flur in der Ostwand (Mitte z).
const ENTRY := 24.5

## Was erst durch Ausbau dazukommt, in der Reihenfolge des Freischaltens. Alles Übrige ist von Anfang an offen.
const ZONES := {&"gang_1": AISLE_1, &"obst": FRUIT, &"gang_2": AISLE_2, &"aktuell": PROMO, &"kuehle": COOL}


## Bereich, in dem diese Stelle liegt, oder &"" für offene Fläche.
static func zone_at(at: Vector2) -> StringName:
	for zone: StringName in ZONES:
		if (ZONES[zone] as Rect2).has_point(at):
			return zone
	return &""


## Plätze für Regale in einem Gang: je Reihe zwei Regale nebeneinander links und rechts vom Mittelweg,
## Rücken an Rücken, dazwischen AISLE_GAP. Von Süden nach Norden, die nächsten zuerst.
static func rack_spots(zone: StringName) -> Array[Vector3]:
	const STEP := Rack.DEPTH * 2 + 0.2 + AISLE_GAP
	var result: Array[Vector3] = []
	var area: Rect2 = ZONES[zone]
	var z := area.end.y - Rack.DEPTH / 2 - 0.2
	while z - Rack.DEPTH - 0.8 > area.position.y:
		for back: float in [0.0, Rack.DEPTH + 0.2]:
			for side: float in [1.0, -1.0]:
				for place in 2:
					var out := AISLE_WAY_WIDTH / 2 + 0.15 + Store.LENGTH / 2 + place * (Store.LENGTH + 0.1)
					var at := Vector3(AISLE_WAY + side * out, 0, z - back)
					# Vor „Sonstige ab“ bleibt Platz für den Stapler.
					if not STAGING.grow_side(SIDE_TOP, AISLE_GAP - 0.1).has_point(Vector2(at.x, at.z + Rack.DEPTH / 2)):
						result.append(at)
		z -= STEP
	return result
