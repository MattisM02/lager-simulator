class_name Assist
## Alle Werte der Bedienhilfen an einem Ort. Abschalten kann sie der Spieler in den Einstellungen.
## Zeiten in Sekunden, Längen in Metern.

# --- Greifen (Einstellung „Zielhilfe“) ---

## Um so viel darf man neben eine Kiste am Boden blicken, und sie gilt trotzdem als angesehen.
const LOOK_WIDTH := 0.4
## Ohne Zielhilfe muss man die Kiste selbst treffen.
const LOOK_WIDTH_EXACT := 0.18
## Ware, die niemand bestellt hat, lässt der Blick aus, wenn so knapp daneben die bestellte liegt. Seite und Höhe, nächstes zuerst.
const BESIDE_ANGLE := deg_to_rad(7.0)
const BESIDE := [Vector2(0.5, 0), Vector2(-0.5, 0), Vector2(0, 0.5), Vector2(0, -0.5), Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]
## Zurücklegen: So weit (m) steht die Palette der Ware höchstens weg, und so weit daneben darf man schauen. Sieht man dabei
## andere Ware an, gilt der kleinere Winkel.
const HOME_REACH := 3.2
const HOME_ANGLE := deg_to_rad(50.0)
const HOME_BESIDE := deg_to_rad(25.0)
## So weit reicht der Arm zu einer Kiste am Boden, gemessen vom Auge.
const FLOOR_REACH := 3.2
## Vom Fahrzeug aus reicht er etwas weiter, dafür muss man hinsehen.
const VEHICLE_REACH := 3.4
## Am Steuer gibt es kein Fadenkreuz, dafür kommt nur in Frage, was der Auftrag braucht.
const VEHICLE_WIDTH := 0.75
## Zu früh gedrückt: So lange gilt E noch, wenn gleich darauf etwas in Reichweite kommt.
const BUFFER := 0.25
## Nach dem Aufladen vom Steuer aus steigt E so lange nicht ab.
const STAY_SEATED := 0.4

# --- Aufräumen (Einstellung „Zielhilfe“ für Zeichen und Wurfweite) ---

## So viel Kaputtes fasst der Sack an der Hüfte: Eine umgekippte Palette kostet mehrere Gänge zum Behälter.
const SACK := 6
## So lange fliegt ein Teil in den Sack; man muss nicht darauf warten.
const TOSS := 0.2
## So weit trifft man in den Behälter, wenn man ihn ansieht.
const BIN_REACH := 3.4
## Zeichen über dem, was herumliegt: bis zu dieser Entfernung, höchstens so viele, nur beim Nächsten auch weiter weg.
const SIGN_RANGE := 7.0
const SIGN_NEAR := 3.0
const SIGNS := 3
## So oft wird nachgesehen, ob etwas Unerreichbares herumliegt.
const STUCK_LOOK := 0.2
## Was erreichbar war und noch dort liegt, wird erst nach dieser Zeit wieder geprüft.
const STUCK_AGAIN := 6.0

# --- Werfen ---

## So lange holt man bis zum weitesten Wurf aus; länger halten bringt nichts mehr.
const THROW_HOLD := 0.8
## Schweres braucht zum Ausholen länger: leicht und ab THROW_WEIGHTY Kilo, als Anteil davon.
const THROW_WIND := Vector2(0.55, 1.2)
const THROW_WEIGHTY := 17.0
## Drehen der Ware in der Hand: Rest mal so viel je Sekunde, aber wenigstens und höchstens so schnell (rad/s).
const TURN_EASE := 14.0
const TURN_LEAST := 1.5
const TURN_MOST := 14.0
## So viel vom eigenen Lauftempo nimmt die Kiste mit.
const THROW_RUN := 0.9
## Punkte zeigen beim Ausholen den Anfang der Flugbahn, so viele im Abstand von so vielen Sekunden. Wo sie landet, schätzt man selbst.
const THROW_DOTS := 7
const THROW_DOT_TIME := 0.055
## Beim Ausholen zieht sich der Blick zusammen (Grad), beim Loslassen schnellt er auf und federt so schnell zurück.
const THROW_SQUEEZE := 3.5
const THROW_KICK := 4.0
const THROW_SETTLE := 7.0
## Tempo (m/s) bei kurzem Druck und voll ausgeholt, für eine Packung von THROW_KILO (kg).
const THROW_SPEED := Vector2(1.2, 6.5)
const THROW_KILO := 4.0
## Einfluss des Gewichts (0 = keiner), und dieser Anteil am Tempo bleibt mindestens.
const THROW_HEAVY := 0.3
const THROW_LEAST := 0.5
## Der Arm wirft so viel höher, als man blickt (rad), höchstens bis hierher.
const THROW_LIFT := 0.35
const THROW_STEEP := 1.0
## Überschlag bei vollem Schwung (rad/s).
const THROW_SPIN := 2.5

# --- Blick an der Last vorbei ---

## So weit (m) lehnt man sich zur Seite, sobald die Last höher reicht als so weit unter die Augen.
const LEAN_OUT := 0.62
const LEAN_LOW := 0.35

# --- Andocken der leeren Gabel (Einstellung „Einfahrhilfe“) ---

## Ab diesem Abstand zwischen Gabel und Palette lenkt sie mit, bei höchstens so viel Versatz und Schräglage.
const DOCK_RANGE := 2.6
const DOCK_SIDE := 0.4
const DOCK_ANGLE := deg_to_rad(15.0)
## Auf so weit voraus liegenden Punkt der Palettenachse zielt sie.
const DOCK_AHEAD := 1.0
## So viel des Lenkeinschlags nutzt sie höchstens; wer selbst lenkt, übersteuert sie sofort.
const DOCK_FORCE := 0.5
## Schneller (m/s) hilft sie nicht: Sie richtet nur beim langsamen Einfahren aus.
const DOCK_PACE := 1.3
## R zu früh angetippt: So lange nimmt die Gabel die Palette noch auf, sobald sie sitzt.
const PICK_WAIT := 1.5
## Verkeilt ist, wer so lange Gas gibt, vor und zurück, und dabei nicht so weit kommt. So weit rutscht er höchstens heraus.
const WEDGE_TIME := 1.6
const WEDGE_MOVE := 0.12
const WEDGE_FAR := 0.6

# --- Eingeklemmt zu Fuß ---

## Wer so lange (s) laufen will, kaum vorankommt und keinen Ausweg über diese Strecke (m) hat, den lassen Fahrzeuge und Paletten durch.
const SQUEEZE_TIME := 0.7
const SQUEEZE_MOVE := 0.3
const SQUEEZE_WAY := 12.0
## So nah (m) sind die, die durchlassen.
const SQUEEZE_NEAR := 3.2
## Kommt man nicht einmal so weit (m), und Durchlassen hilft nicht: Umsetzen auf den nächsten freien Fleck, höchstens so weit weg.
const SQUEEZE_TIGHT := 2.2
const SQUEEZE_FAR := 8.0
## Die Ameise auf Ruf lässt vorbei, wenn sie in diesem Umkreis (m) etwas zustellt, das ungefähr in Laufrichtung liegt (1 = genau).
const SQUEEZE_PAST := 3.5
const SQUEEZE_AHEAD := 0.3
## Halbe Breite, mit der gerechnet wird: knapp unter der des Spielers (0,35).
const SQUEEZE_BODY := 0.34

# --- Absteigen ---

## Langsamer als das steigt man ab. Ist man schneller, bremst E das Fahrzeug zuerst.
const STEP_OFF := 1.2


# --- Zielen mit dem Gamepad: alle Werte dazu stehen hier ---

## Mit dem Stick zielt niemand so genau wie mit der Maus: So viel weiter reicht der Griff daneben (1 = wie mit der Maus).
const PAD_BESIDE := 1.6
## Beim Stapeln zieht ein passender Platz im Raster die Vorschau an, als Vielfaches von snap in Balance.STACK_RULES, und
## so viel weiter (m) hält er sie fest.
const PAD_SNAP := 1.6
const PAD_HOLD := 0.1
## Über einem passenden Platz dreht der Stick langsamer, wenn man ihn nur antippt.
const PAD_SLOW := 0.55
## Voller Ausschlag dreht nach kurzer Zeit schneller, damit weite Drehungen nicht dauern:
## ab so viel Ausschlag, nach so vielen Sekunden, so viel schneller (1 = aus).
const PAD_BOOST_FROM := 0.9
const PAD_BOOST_TIME := 0.25
const PAD_BOOST := 1.7


# --- Quersitz (der Blick geht nur mit der Lenkhilfe mit) ---

## So lange dauert es, über die Trittstufen auf den Sitz zu steigen.
const CLIMB_TIME := 0.9
## Ab diesem Tempo (m/s) geht der Blick zur neuen Fahrtrichtung, so schnell (je Sekunde).
const TURN_FROM := 0.25
const TURN_PACE := 6.0


static func aims() -> bool:
	return Settings.value(&"zielhilfe") == 1


static func docks() -> bool:
	return Settings.value(&"einfahren") == 1


## Antippen statt gedrückt halten: beim Rennen und beim Greifen mehrerer Kisten.
static func taps() -> bool:
	return Settings.value(&"tasten") == 1


## Ruhiges Bild: Das Sichtfeld bleibt fest, und das Fahrzeug wiegt den Kopf nicht mit.
static func calm() -> bool:
	return Settings.value(&"bewegung") == 0


## Wie weit daneben noch gemeint ist (Bogenmaß).
static func beside() -> float:
	return BESIDE_ANGLE * (PAD_BESIDE if Pad.active else 1.0)
