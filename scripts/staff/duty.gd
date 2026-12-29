class_name Duty
extends RefCounted
## Ein Auftrag an eine Person des Personals: Schritte der Reihe nach. Sie führt aus, was hier steht, und entscheidet nichts.
##   var duty := Duty.new(&"nachstellen").mount(stapler).grab(reserve).drop(regal, 0).dismount()
##   member.give(duty); member.duty_ended.connect(…)      # (duty, reason)
## Ware wird in dem Augenblick gebucht, in dem die Hand oder die Gabel sie wirklich nimmt oder absetzt.
## Orte immer aus benannten Punkten der Halle. Was unterwegs nicht mehr stimmt, beendet den Auftrag mit einem Grund.

enum Step {GO, TAKE, PUT, WAIT, USE, MOUNT, DRIVE, LIFT, GRAB, DROP, SET_DOWN, DISMOUNT}

const DONE := &"geschafft"
const REPLACED := &"abgeloest"
const NO_WAY := &"kein_weg"
const NO_GEAR := &"kein_geraet"
const NO_SPACE := &"kein_platz"
const NO_GOODS := &"ware_weg"

## Wofür, zum Beispiel &"kommissionieren" oder &"nachstellen". Nur für den, der ihn vergibt.
var kind: StringName
## Beliebiges dazu, etwa der Auftrag des Kunden.
var about: Variant
## [Step, …], der Reihe nach.
var steps: Array[Array] = []
## Der wievielte Schritt gerade läuft.
var at := 0
## Leer, solange er läuft, danach einer der Gründe oben.
var reason := &""
## Bleibt am Ende auf dem Fahrzeug, weil gleich der nächste Auftrag damit kommt.
var stays := false


func _init(what := &"", whom: Variant = null) -> void:
	kind = what
	about = whom


## Zu Fuß dorthin und in Richtung von look schauen.
func go(to: Vector3, look := Vector3.INF) -> Duty:
	return _add([Step.GO, to, look])


## So viele Kisten von Hand herunternehmen. Leere good nimmt, was oben liegt. Sie geht selbst bis an die Palette.
func take(pallet: Pallet, amount := 1, good := &"") -> Duty:
	return _add([Step.TAKE, pallet, amount, good])


## Alles aus den Händen auf diese Palette, auch wenn sie auf einer Gabel steht. plan: der fertige Stapel, wenn es einen gibt.
func put(pallet: Pallet, plan: Stack = null) -> Duty:
	return _add([Step.PUT, pallet, plan])


func wait(seconds: float) -> Duty:
	return _add([Step.WAIT, seconds])


## Freier Handgriff an point: beide Hände dorthin, am Ende ruft sie done, etwa Haube auf oder Kabel stecken.
func use(point: Node3D, seconds: float, done := Callable()) -> Duty:
	return _add([Step.USE, point, seconds, done])


## Hingehen und aufsteigen. Ist es weg oder sitzt schon jemand darauf: NO_GEAR.
func mount(vehicle: Vehicle) -> Duty:
	return _add([Step.MOUNT, vehicle])


## Mit dem Fahrzeug dorthin, am Ende in Richtung von look ausgerichtet.
func drive(to: Vector3, look := Vector3.INF) -> Duty:
	return _add([Step.DRIVE, to, look])


## Gabel auf diese Höhe. GRAB, DROP und SET_DOWN heben selbst, das hier braucht nur, wer etwas anderes will.
func lift(height: float) -> Duty:
	return _add([Step.LIFT, height])


## Hinfahren, ausrichten, heben, aufnehmen, zurücksetzen und die Gabel senken. Auch aus dem Regal.
func grab(pallet: Pallet) -> Duty:
	return _add([Step.GRAB, pallet])


## Was auf der Gabel ist, in dieses Fach stellen. Ist es belegt: NO_SPACE.
func drop(store: Store, index: int) -> Duty:
	return _add([Step.DROP, store, index])


## Was auf der Gabel ist, hier auf den Boden stellen.
func set_down(place: Transform3D) -> Duty:
	return _add([Step.SET_DOWN, place])


func dismount() -> Duty:
	return _add([Step.DISMOUNT])


## Der laufende Schritt, oder leer.
func step() -> Array:
	return steps[at] if at < steps.size() else []


func progress() -> float:
	return float(at) / maxi(steps.size(), 1)


func is_over() -> bool:
	return reason != &""


func is_done() -> bool:
	return reason == DONE


func _add(step_: Array) -> Duty:
	steps.append(step_)
	return self
