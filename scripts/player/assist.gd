class_name Assist
## Alle Werte der Bedienhilfen an einem Ort. Abschalten kann sie der Spieler in den Einstellungen.
## Zeiten in Sekunden, Längen in Metern.

# --- Greifen (Einstellung „Zielhilfe“) ---

## Um so viel darf man neben eine Kiste am Boden blicken, und sie gilt trotzdem als angesehen.
const LOOK_WIDTH := 0.4
## Ohne Zielhilfe muss man die Kiste selbst treffen.
const LOOK_WIDTH_EXACT := 0.18
## So weit reicht der Arm zu einer Kiste am Boden, gemessen vom Auge.
const FLOOR_REACH := 3.2
## Vom Fahrzeug aus reicht er etwas weiter, dafür muss man hinsehen.
const VEHICLE_REACH := 3.4
## Am Steuer gibt es kein Fadenkreuz, dafür kommt nur in Frage, was der Auftrag braucht.
const VEHICLE_WIDTH := 0.75
## Zu früh gedrückt: So lange gilt E noch, wenn gleich darauf etwas in Reichweite kommt.
const BUFFER := 0.25
## Gehaltene Taste vor Kisten am Boden: Wartezeit bis zur zweiten und dann je weiterer.
const SWEEP_HOLD := 0.3
const SWEEP_NEXT := 0.18
## Je länger man sammelt, desto schneller geht es: Jeder Griff kürzt die Pause um diesen Anteil, höchstens bis hierher.
const SWEEP_FASTER := 0.12
const SWEEP_LEAST := 0.09

# --- Aufräumen (Einstellung „Zielhilfe“ für Zeichen und Wurfweite) ---

## So viel Kaputtes fasst der Sack an der Hüfte.
const SACK := 12
## So weit trifft man in den Behälter, wenn man ihn ansieht.
const BIN_REACH := 3.4
## Zeichen über dem, was herumliegt: bis zu dieser Entfernung, höchstens so viele.
const SIGN_RANGE := 7.0
const SIGNS := 14
## So oft wird nachgesehen, ob etwas Unerreichbares herumliegt.
const STUCK_LOOK := 0.2
## Was erreichbar war und noch dort liegt, wird erst nach dieser Zeit wieder geprüft.
const STUCK_AGAIN := 6.0

# --- Andocken der leeren Gabel (Einstellung „Einfahrhilfe“) ---

## Ab diesem Abstand zwischen Gabel und Palette lenkt sie mit, bei höchstens so viel Versatz und Schräglage.
const DOCK_RANGE := 2.6
const DOCK_SIDE := 0.75
const DOCK_ANGLE := deg_to_rad(24.0)
## Auf so weit voraus liegenden Punkt der Palettenachse zielt sie.
const DOCK_AHEAD := 1.0
## So viel des Lenkeinschlags nutzt sie höchstens; wer selbst lenkt, übersteuert sie sofort.
const DOCK_FORCE := 0.6
## R zu früh angetippt: So lange nimmt die Gabel die Palette noch auf, sobald sie sitzt.
const PICK_WAIT := 1.5
## Verkeilt ist, wer so lange Gas gibt, vor und zurück, und dabei nicht so weit kommt. So weit rutscht er höchstens heraus.
const WEDGE_TIME := 1.6
const WEDGE_MOVE := 0.12
const WEDGE_FAR := 0.6

# --- Absteigen ---

## Langsamer als das steigt man ab. Ist man schneller, bremst E das Fahrzeug zuerst.
const STEP_OFF := 1.2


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
