class_name Momentum
extends RefCounted
## Gibt der Figur Masse: Der Körper zieht beim Losrennen und Bremsen weich nach, legt sich nach vorn oder zurück und in
## die Kurve. Nur das Aussehen; wo die Figur wirklich ist, ändert sich nicht.

## So straff (1/s) folgt der Körper; größer heißt weniger Nachziehen.
const FOLLOWS := 28.0
## Vorlage (rad) beim Gehen, Joggen und Sprint
const LEANS := [0.02, 0.09, 0.26]
## Losrennen und Bremsen: Rumpf (rad), Hüfte vor oder zurück (m) und in die Knie (m) bei vollem Einsatz
const START := Vector3(0.24, 0.07, 0.05)
const BRAKE := Vector3(-0.3, -0.17, 0.1)
## Beschleunigung (m/s²), die als voller Einsatz gilt, und wie schnell (1/s) er kommt und vergeht
const FULL := 14.0
const COMES := 18.0
const GOES := 4.0
## In der Kurve: Anteil der echten Schräglage, Höchstwert (rad), und wie viel davon aus der Hüfte kommt
const BANKS := 0.75
const BANK_MOST := 0.3
const BANK_HIPS := 0.55
const HIP_HIGH := 0.95

## So weit (m, Welt) ist der Körper gerade hinter der Figur.
var trail := Vector3.ZERO
## Tempo des Körpers (m/s)
var speed := 0.0
## -1 volle Bremse, 1 volles Losrennen
var effort := 0.0
## Neigung des Rumpfs: x nach vorn, y zur Seite
var lean := Vector2.ZERO
## Hüfte gegenüber den Füßen, im Skelett: x links, y hoch, z vorn
var hips := Vector3.ZERO
var _at := Vector3.INF
var _runs := Vector3.ZERO
var _half := 0.0
var _share := 1.0
var _bank := 0.0


## at: wo die Figur ist, goes: ihr Tempo, spin: Drehung (rad/s), gear: siehe GaitMix. loose: Nichts hält den Körper fest.
func follow(at: Vector3, goes: float, spin: float, gear: float, loose: bool, step: float) -> void:
	_share = move_toward(_share, 1.0 if loose else 0.0, step * 4.0)
	if not _at.is_finite() or _at.distance_squared_to(at) > 1.0:
		# Versetzt, nicht gelaufen
		trail = Vector3.ZERO
		_runs = Vector3.ZERO
		_half = goes
		speed = goes
	else:
		trail -= (at - _at) * Vector3(1, 0, 1)
	_at = at
	# Feder ohne Überschwingen, bei jeder Bildrate gleich
	var fades := exp(-FOLLOWS * step)
	var pull := _runs + trail * FOLLOWS
	trail = (trail + pull * step) * fades
	_runs = (_runs - pull * FOLLOWS * step) * fades
	_half = lerpf(goes, _half, fades)
	var before := speed
	speed = lerpf(goes, lerpf(_half, speed, fades), _share)
	var push := clampf((speed - before) / maxf(step, 0.001) / FULL, -1.0, 1.0)
	effort = lerpf(effort, push, 1.0 - exp(-(COMES if absf(push) > absf(effort) else GOES) * step))
	_bank = lerpf(_bank, clampf(atan(spin * speed / 9.8) * BANKS, -BANK_MOST, BANK_MOST), 1.0 - exp(-8.0 * step))
	var most := START if effort > 0.0 else BRAKE
	var runs: float = lerpf(LEANS[0], LEANS[1], gear) if gear < 1.0 else lerpf(LEANS[1], LEANS[2], gear - 1.0)
	var moves := smoothstep(0.0, 1.0, speed)
	# Wer bremst, richtet sich sofort auf.
	lean = Vector2(runs * moves * (1.0 - maxf(-effort, 0.0)) + most.x * absf(effort), -_bank * (1.0 - BANK_HIPS))
	hips = Vector3(HIP_HIGH * _bank * BANK_HIPS, -most.z * absf(effort), most.y * absf(effort))


## So weit ist der Körper zu sehen hinter der Figur. Wer etwas trägt, bleibt bei seinen Händen.
func offset() -> Vector3:
	return trail * _share


## Der Körper bleibt, wo die Figur ist (Ich-Sicht, Fahrzeug).
func rest() -> void:
	_at = Vector3.INF
	trail = Vector3.ZERO
	effort = 0.0
	_bank = 0.0
	lean = Vector2.ZERO
	hips = Vector3.ZERO
