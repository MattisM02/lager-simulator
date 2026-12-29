class_name Wobble
extends Node
## Lässt einen unsicheren Stapel sich neigen, knarzen und zuletzt den betroffenen Teil abstürzen.
## Läuft nur, solange sich etwas bewegt; ein fester Stapel kostet nichts.

const LEAN := 0.03
const FALLING := 0.1

## So weit hat sich der Stapel beim Fahren aufgeschaukelt, ab 1 fällt etwas.
var swing := 0.0
var _pallet: Pallet
var _left := INF
var _lean := 0.0
var _time := 0.0


func _init(pallet: Pallet) -> void:
	_pallet = pallet
	name = "Wobble"


## Nach jeder Änderung am Stapel.
func wake() -> void:
	set_process(true)
	if _pallet.stack == null or _pallet.stack.risk() < 1.0:
		_left = INF


## Rempler und ruppiges Fahren. Nur was ohnehin wackelt, schaukelt sich auf.
func shake(strength: float) -> void:
	var worst := _worst()
	var risk := maxf(worst.risk, _pallet.stack.tilt()) if worst else 0.0
	if risk < 0.5:
		return
	swing += strength * risk * Stack.rules().ride
	set_process(true)


func is_warning() -> bool:
	return _left < INF or swing > 0.3


func _worst() -> Stack.Piece:
	var result: Stack.Piece = null
	if _pallet.stack:
		for piece in _pallet.stack.pieces:
			if result == null or piece.risk > result.risk:
				result = piece
	return result


func _process(delta: float) -> void:
	var worst := _worst()
	var tilt := _pallet.stack.tilt() if worst else 0.0
	# Kippt eher die ganze Palette oder nur ein Teil?
	var whole := worst != null and tilt >= 0.5 and tilt >= worst.risk
	var risk := maxf(worst.risk, tilt) if worst else 0.0
	if risk < 0.5:
		swing = 0.0
		if _lean > 0.0:
			_lean = 0.0
			_pallet.bend({})
		set_process(false)
		return
	_time += delta
	swing = maxf(swing - delta * 0.25, 0.0)
	if risk >= 1.0 and _left == INF:
		_left = Stack.rules().delay
	_left -= delta
	if NetSession.is_guest():
		# Ob es fällt, entscheidet der Gastgeber; bis dahin schwankt es weiter.
		_left = maxf(_left, 0.05)
		swing = minf(swing, 0.95)
	if _left <= 0.0 or swing >= 1.0:
		_left = INF
		swing = 0.0
		_lean = 0.0
		_pallet.collapse(null if whole else worst)
		return
	var goal := LEAN * risk + FALLING * maxf(swing, 1.0 - _left / Stack.rules().delay if _left < INF else 0.0)
	_lean = lerpf(_lean, goal, 1.0 - exp(-6.0 * delta))
	var moving := is_warning()
	if moving:
		PackNoises.wobble(_pallet.get_parent(), _pallet.global_position + Vector3.UP, clampf(maxf(swing, 1.0 - _left / Stack.rules().delay if _left < INF else 0.0), 0.2, 1.0))
	_pallet.bend(_bent(null if whole else worst, _lean * (1.0 + (0.45 * sin(_time * 7.0) if moving else 0.0))))
	if not moving and absf(_lean - goal) < 0.0005:
		set_process(false)


## Der wackelige Block und alles auf ihm kippt um seine tiefere Kante.
func _bent(worst: Stack.Piece, angle: float) -> Dictionary:
	var result := {}
	if worst == null:
		return _tipped(angle)
	var way := side(worst)
	var size := worst.size()
	var pivot := worst.at + Vector3(way.x * size.x / 2, 0, way.z * size.z / 2)
	if worst.why == &"last":
		# Zu schwer beladen: Es neigt sich, was darauf steht.
		pivot.y = worst.top()
	var turn := Transform3D(Basis(Vector3.UP.cross(way).normalized(), angle), Vector3.ZERO)
	var tilt := Transform3D(Basis.IDENTITY, pivot) * turn * Transform3D(Basis.IDENTITY, -pivot)
	for piece in _pallet.stack.above(worst):
		result[piece] = tilt
	if worst.why != &"last":
		result[worst] = tilt
	return result


## Die ganze Ladung neigt sich über den Rand, zu dem ihr Schwerpunkt drängt.
func _tipped(angle: float) -> Dictionary:
	var way := _pallet.stack.heavy_side()
	var pivot := Vector3(way.x * Stack.DECK.x / 2, 0, way.z * Stack.DECK.y / 2)
	var tilt := Transform3D(Basis.IDENTITY, pivot) * Transform3D(Basis(Vector3.UP.cross(way).normalized(), angle * 0.7), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -pivot)
	var result := {}
	for piece in _pallet.stack.pieces:
		result[piece] = tilt
	return result


## Wohin er kippt: nach außen, weg von der Mitte der Palette.
static func side(piece: Stack.Piece) -> Vector3:
	var out := Vector3(piece.at.x / Stack.DECK.x, 0, piece.at.z / Stack.DECK.y)
	if absf(out.x) >= absf(out.z):
		return Vector3(1.0 if out.x >= 0.0 else -1.0, 0, 0)
	return Vector3(0, 0, 1.0 if out.z >= 0.0 else -1.0)
