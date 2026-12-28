class_name Balance
## Alle Stellschrauben des Spiels an einem Ort: Tempo, Preise, Löhne, Auftragsraten, Ausbauten.
## Hier ändern, speichern, starten – die anderen Klassen lesen nur von hier, auch die Texte im Laden.
## Zeiten in Sekunden, Tempo in m/s, Geld in Euro. Bei Vector2 liegt der Wert zufällig zwischen x und y.
## Ziele und Aufgaben stehen in progress.gd, Ein- und Verkaufspreise der Waren in goods.gd.

# --- Start und Halle ---

const START_MONEY := 1500
## Startgeld obendrauf je Stern nach einem Umzug.
const STAR_MONEY := 1000
const RACK_PRICE := 450
## Ein Stück Bodenreihe mit drei Plätzen für Obstpaletten.
const FLOOR_PRICE := 150
## Freier Gang zwischen zwei Bodenreihen: Hier muss der BT mit Palette durch und an den Enden wenden.
const FLOOR_AISLE := 3.8
## Höhe der Regalböden. Dazwischen müssen eine volle Palette, der Holm und das Anheben passen.
const RACK_LEVELS: Array[float] = [0.0, 2.3, 4.6]
const EXTENSION_PRICE := 3000
## Volle Regalreihe: so viele Regale nebeneinander heben alle Erlöse um diesen Anteil.
const ROW_GROUP := 4
const ROW_BONUS := 0.02

# --- Paletten ---

## Lagen je voller Palette, vier Kisten je Lage: sieben Lagen sind samt Holz 1,82 m hoch.
## Gepackte Paletten sind immer 1,8 bis 2 m hoch.
const PALLET_LAYERS := 7
## So viele Kisten nimmt oder stellt ein Griff, wenn man so viele tragen kann.
const GRIP_CRATES := 4

# --- Aufträge ---

## So viele Aufträge liegen höchstens an, und so oft kommt ein neuer (jeweils ohne Ausbau).
const MAX_ORDERS := 4
const ORDER_INTERVAL := 45.0
## Grundgebühr je Auftrag und je Sorte darin; dazu kommt der Verkaufspreis der Kisten.
const ORDER_FEE := 5
const KIND_FEE := 14
## Mit jedem Auftrag zahlen die Kunden so viel mehr Grundgebühr, bis so viele geschafft sind.
const FEE_GROWTH := 5
const GROWTH_ORDERS := 15
## Jeder Auftrag füllt eine ganze Palette, in vollen Lagen. So viele Sorten sind darin, zuerst und später;
## je Auftragsnummer rückt die Obergrenze alle drei, die Untergrenze ab MORE_KINDS_FROM nach.
const ORDER_KINDS := Vector2i(2, 4)
const MORE_KINDS_FROM := 9
## Die ersten Aufträge sind Obst, dann kommt sicher einer mit Regalware, danach ist es dieser Anteil.
const FRUIT_FIRST := 2
const SHELF_SHARE := 0.35
## So viel mehr zahlt der Kunde am Express-Tor.
const EXPRESS := 1.5
## Fährt ein Lkw voll ab, gibt es diesen Anteil vom Lohn seiner Aufträge obendrauf.
const FULL_TRUCK := 0.1
## Eilaufträge: Dauer, Lohn und Pause dazwischen.
const RUSH_TIME := 150.0
const RUSH_FACTOR := 2.0
const RUSH_PAUSE := Vector2(90.0, 170.0)
## Eine gefragte Ware zahlt so lange ein Mehrfaches.
const DEMAND_TIME := 120.0
const DEMAND_FACTOR := 4.0
const DEMAND_PAUSE := Vector2(140.0, 240.0)
## Anruf am Leitstand: Pause danach, Zuschlag und wie viele Aufträge vorher verladen sein müssen.
const CALL_PAUSE := 120.0
const CALL_FACTOR := 1.5
const CALL_AFTER := 2

# --- Wareneingang und Einlagern ---

const DELIVERY_TIME := 5.0
## Angeliefert werden immer volle Paletten.
const DELIVERY_CRATES := PALLET_LAYERS * 4
## Prämie fürs Einlagern. Wer die Fachmitte auf PRECISE Meter trifft, bekommt das Doppelte.
const STORE_PAY := 24.0
const PRECISE := 0.12
## Tour: Wer die nächste Palette rasch einlagert, bekommt je Palette so viel mehr, bis zur TOUR_FULL-ten.
const TOUR_TIME := 35.0
const TOUR_STEP := 0.5
const TOUR_FULL := 3

# --- Selbst packen und fahren ---

## So lange zählt der nächste Griff noch zur Folge; je Griff gibt es so viele Euro mehr.
const GRIP_TIME := 9.0
const MAX_GRIPS := 10
const GRIP_PAY := 1.0
## Zuschlag für schnelles Packen: bis zu welchem Vielfachen der Bestzeit es wie viel mehr gibt.
const HASTE: Array[Dictionary] = [
	{"name": "Neue Bestzeit", "short": "Bestzeit", "within": 1.0, "factor": 1.5},
	{"name": "Flott gepackt", "short": "Flott", "within": 1.3, "factor": 1.2},
]
## Serie: So lange nach einer Verladung zählt die nächste noch dazu; jede bringt so viel mehr.
const STREAK_TIME := 100.0
const STREAK_STEP := 0.1
const MAX_STREAK := 10
## Saubere Fahrt: so viele Meter ohne Anstoßen, dann zahlt der Auftrag das Mehrfache.
const CLEAN_WAY := 10.0
const CLEAN_FACTOR := 1.2

# --- Zu Fuß ---

const WALK_SPEED := 4.5
const JUMP_VELOCITY := 4.2
## So viele Kisten trägt man ohne Tragegurt, und so viele mehr mit jeder Stufe davon.
const MAX_CARRIED := 4
const CARRY_STEP := 2
## Rennen: so viel schneller, so viele Sekunden am Stück, so lange zum Verschnaufen.
const SPRINT := 1.4
const BREATH := 6.0
const RECOVER := 5.0

# --- Fahrzeuge: Preis, Höchsttempo vor und zurück, Beschleunigung, Bremse ---

const BICYCLE := {"forward": 6.4, "reverse": 0.9, "acceleration": 2.6, "braking": 6.0}
const PALLET_JACK := {"price": 1500, "forward": 3.6, "reverse": 2.2, "acceleration": 2.4, "braking": 5.0}
const LONG_JACK := {"price": 6000, "forward": 5.0, "reverse": 3.0, "acceleration": 2.8, "braking": 5.5}
const FORKLIFT := {"price": 4000, "forward": 4.4, "reverse": 3.4, "acceleration": 1.9, "braking": 4.6}
## So schnell heben und senken die Gabeln.
const FORK_SPEED := 0.75

# --- Ausbauten ---

## Ein Ausbau kostet base * growth^Stufe und wird ab der Lagerstufe `level` angeboten.
## Mit `after` erst, wenn jener andere gekauft ist; er übernimmt dann dessen Platz im Laden.
const UPGRADES := {
	&"vertraege": {"name": "Bessere Verträge", "group": "Geschäft", "base": 220, "growth": 1.5, "max": 30, "level": 1},
	&"schuhe": {"name": "Leichte Schuhe", "group": "Selbst arbeiten", "base": 180, "growth": 1.55, "max": 8, "level": 1},
	&"tragen": {"name": "Tragegurt", "group": "Selbst arbeiten", "base": 400, "growth": 2.6, "max": 3, "level": 2},
	&"auftraege": {"name": "Mehr Kunden", "group": "Geschäft", "base": 450, "growth": 1.75, "max": 10, "level": 2},
	&"personal": {"name": "Kommissionierer", "group": "Personal", "base": 900, "growth": 1.9, "max": 8, "level": 3},
	&"einkauf": {"name": "Mengenrabatt", "group": "Geschäft", "base": 500, "growth": 1.6, "max": 10, "level": 3},
	&"antrieb": {"name": "Stärkere Motoren", "group": "Selbst arbeiten", "base": 600, "growth": 1.8, "max": 6, "level": 4},
	&"tor": {"name": "Express-Tor", "group": "Geschäft", "base": 2500, "growth": 1.0, "max": 1, "level": 4},
	&"solar": {"name": "Solardach", "group": "Geschäft", "base": 20000, "growth": 1.9, "max": 10, "level": 16, "after": &"tor"},
	&"schulung": {"name": "Schulung", "group": "Personal", "base": 800, "growth": 1.65, "max": 12, "level": 4},
	&"hydraulik": {"name": "Schnelle Hydraulik", "group": "Selbst arbeiten", "base": 550, "growth": 1.8, "max": 6, "level": 5},
	&"einkaeufer": {"name": "Einkäufer", "group": "Personal", "base": 3500, "growth": 1.0, "max": 1, "level": 5},
	&"bahn": {"name": "Förderbahn", "group": "Personal", "base": 60000, "growth": 1.25, "max": 20, "level": 20, "after": &"einkaeufer"},
	&"fluegel": {"name": "Zweite Halle", "group": "Personal", "base": 12000, "growth": 1.9, "max": 5, "level": 12},
}
## Was jede Stufe eines Ausbaus bringt. Die ersten drei wirken mit jeder Stufe als Faktor auf das
## Ergebnis der vorigen, die übrigen zählen einfach zusammen.
const CONTRACT_STEP := 1.12
const INTERVAL_STEP := 0.84
const TRAINING_STEP := 0.9
const WALK_STEP := 0.07
const DRIVE_STEP := 0.06
const FORK_STEP := 0.2
const DISCOUNT_STEP := 0.04
## Geld ohne Aufträge, Euro je Sekunde und Stufe.
const WING_INCOME := 2.0
const SOLAR_INCOME := 1.5
const BELT_INCOME := 2.0

# --- Personal ---

## Sekunden je Auftrag für jemanden ohne Schulung.
const WORK_TIME := 80.0
## Ab wie viel Erfahrung eine Arbeitskraft Stufe 2, 3, 4 … hat, und wie viel schneller jede Stufe macht.
const SKILL_STEPS: Array[int] = [3, 8, 16, 28, 45, 70, 105, 155, 230]
const SKILL_PACE := 0.08
## Angespornt arbeitet man so lange mit diesem Tempo; danach braucht es eine Weile, bis es wieder zieht.
const BOOST := 25.0
const BOOST_REST := 35.0
const BOOST_PACE := 2.0
## Bei geschlossenem Spiel arbeitet das Personal höchstens so lange weiter, mit diesem Anteil des Verdiensts.
const MAX_AWAY := 8 * 3600
const AWAY_SHARE := 0.5

# --- Stufen und dauerhafte Boni ---

## Erfahrung für die zweite Lagerstufe; jede weitere braucht so viel mal mehr.
const XP_FIRST := 200.0
const XP_GROWTH := 1.6
## Aufschlag auf alle Erlöse je Lagerstufe, je Meilensteinstufe und je Stern.
const LEVEL_BONUS := 0.05
const TIER_BONUS := 0.02
const STAR_BONUS := 0.25
## Umsatz für den ersten Stern. Für n Sterne braucht es über alle Standorte n hoch STAR_POWER mal so viel.
const STAR_PRICE := 1500000.0
const STAR_POWER := 3.0
## Früher kosteten n Sterne n² mal so viel. Damit rechnen ältere Spielstände um, was ihre Sterne wert sind.
const OLD_STAR_PRICE := 120000.0
## Ab welcher Lagerstufe man umziehen kann.
const MOVE_LEVEL := 15
## Warenkunde: ab so vielen verkauften Kisten steigt eine Sorte auf. Jede Stufe hebt ihren Preis.
const GOOD_STEPS: Array[int] = [80, 240, 560, 1200, 2400, 4800, 9600, 19200, 38400]
const GOOD_BONUS := 0.1
## Fahrpraxis: Meter mit Palette auf der Gabel, je Fahrzeug gezählt.
const PRACTICE_STEPS: Array[int] = [60, 160, 360, 750, 1500, 3000, 6000, 12000, 24000]
const PRACTICE_BONUS := 0.05
## Lohn der Aufgaben: ein durchschnittlicher Auftrag, mal `worth` aus der Liste in progress.gd.
const TASK_ORDER := 150.0
## Mit jeder Runde durch die Liste wird das Pensum größer, bis zum Doppelten.
const TASK_GROWTH := 0.25

# --- Paketrunde ---

const PARCEL_COUNT := 5
const PARCEL_TIME := 70.0
const PARCEL_PAUSE := Vector2(110.0, 190.0)
const PARCEL_PAY := 15.0
## Mit dem Fahrrad eingesammelt gibt es das Mehrfache.
const PARCEL_BIKE := 2.0
## Prämie für die ganze Runde, in Päckchen gerechnet.
const PARCEL_FULL := 5.0
## Jede so vielte Runde liegt draußen auf dem Hof: weitere Wege, mehr Zeit, mehr Lohn.
const PARCEL_YARD_EVERY := 3
const PARCEL_YARD_TIME := 95.0
const PARCEL_YARD_PAY := 1.5

# --- Abwechslung: Besonderheiten von Aufträgen und Tagen (die Tabellen stehen in variety.gd) ---

## So viele Sekunden dauert ein Tag nach eigener Uhr, solange kein Arbeitstag ihn vorgibt.
const VARIETY_DAY := 600.0
## Anteil der neuen Aufträge mit einer Besonderheit, und wie viele davon höchstens zugleich offen sind.
const QUIRK_SHARE := 0.4
const QUIRK_MOST := 2
## So viele der besonderen Aufträge haben die Eigenheit des Standorts (siehe Variety.PLACES).
const PLACE_SHARE := 0.5
## So oft kommt die schwerste Fassung, die man schon kann, und so oft zwei Besonderheiten auf einmal.
const QUIRK_TOP := 0.65
const QUIRK_PAIRS := 0.35
## So oft muss eine Fassung gelingen, bis die nächstschwerere dazukommt.
const QUIRK_GRADES: Array[int] = [3, 7, 13, 22]
## So lange lässt das Personal einen besonderen Auftrag für dich liegen.
const QUIRK_HOLD := 240.0
## Fristen je Stufe in Sekunden, aus Läufen von tools/play_first_order.gd mit typ= abgeleitet.
## Doppelfuhre, Abstand der beiden Paletten: ruhig 125–141, normal 82–100, geübt 59–65; steht die zweite fertig
## neben dem Tor, 21–23. Darunter geht es nur mit beiden zugleich auf dem großen BT.
const PAIR_TIMES: Array[float] = [140.0, 100.0, 65.0, 35.0, 15.0]
## Abholfenster, so lange nach dem Abholer war man da: ruhig 65–154, normal 0–85, geübt meist unter 30.
const WINDOW_TIMES: Array[float] = [120.0, 75.0, 45.0, 25.0, 12.0]
## Das Ziel dahinter, als Anteil der Zeit, die der angenommene Spielertyp für einen Auftrag braucht (siehe
## CurveModel.PLAYERS): Die erste Stufe lässt Normalen Luft, die letzte verlangt von Geübten Vorbereitung.
const DEADLINE_EASY := 1.25
const DEADLINE_HARD := 0.25
## Nach so vielen Sekunden kommt der Abholer.
const WINDOW_WAIT := Vector2(100.0, 170.0)
## So lange vorher schlägt der Wegweiser den Auftrag vor: etwa so lange, wie man zum Packen braucht.
const WINDOW_LEAD := 60.0

# --- Regen ---

## Wann der erste Schauer kommt, Pause danach und Dauer.
const RAIN_FIRST := Vector2(150, 260)
const RAIN_PAUSE := Vector2(280, 520)
const RAIN_LENGTH := Vector2(75, 125)
## Solange es richtig regnet, zahlt jeder Auftrag mehr.
const RAIN_PAY := 1.25

# --- Arbeitstag ---

## Uhrzeiten in Minuten seit Mitternacht: Man steht am Auto, Schichtbeginn, letzter neuer Auftrag, Feierabend.
const DAY_ARRIVE := 5 * 60 + 45
const DAY_START := 6 * 60
const DAY_LAST_ORDER := 14 * 60 + 30
const DAY_END := 15 * 60
## Bis dahin führt der Wegweiser noch durch angefangene eigene Arbeit, danach zur Stempeluhr. Sie bleibt über Nacht stehen.
const DAY_OVERTIME := 16 * 60 + 30
## Wer überzieht, für den bleibt die Uhr hier stehen.
const DAY_LATEST := 18 * 60
## So viele Sekunden dauert die Schicht von DAY_START bis DAY_END.
const DAY_LENGTH := 600.0
## So viele Sekunden braucht die Uhr am Morgen vom Auto bis zum Schichtbeginn.
const DAY_MORNING := 45.0
## Nach dem Stempeln kommt der erste neue Auftrag des Tages so bald.
const DAY_FIRST_ORDER := 4.0
## Taste so lange halten, um den Weg am Morgen oder zum Auto zu überspringen.
const DAY_SKIP := 0.7
## Tagesziel zur Ansage: so viel vom Vortag muss es werden, und so viel vom Verdienst des Tages gibt es dafür dazu.
const DAY_GOAL_SHARE := 0.9
const DAY_GOAL_BONUS := 0.1
## Zwischen diesen Uhrzeiten geht in die Kantine, wer gerade nichts zu tun hat.
const DAY_LUNCH := Vector2(11 * 60 + 30, 12 * 60 + 15)
