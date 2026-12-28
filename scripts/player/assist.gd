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

# --- Andocken der leeren Gabel (Einstellung „Einfahrhilfe“) ---

## Ab diesem Abstand zwischen Gabel und Palette lenkt sie mit, bei höchstens so viel Versatz und Schräglage.
const DOCK_RANGE := 2.6
const DOCK_SIDE := 0.75
const DOCK_ANGLE := deg_to_rad(24.0)
## Auf so weit voraus liegenden Punkt der Palettenachse zielt sie.
const DOCK_AHEAD := 1.0
## So viel des Lenkeinschlags nutzt sie höchstens; wer selbst lenkt, übersteuert sie sofort.
const DOCK_FORCE := 0.6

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
