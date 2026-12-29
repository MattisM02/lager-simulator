class_name Wobble
extends Node
## Lässt einen unsicheren Stapel sich neigen, knarzen und zuletzt den betroffenen Teil abstürzen.
## Läuft nur, solange sich etwas bewegt; ein fester Stapel kostet nichts.

const LEAN := 0.03
const FALLING := 0.1
const WARN := Color(1.0, 0.22, 0.12)

## So weit hat sich der Stapel beim Fahren aufgeschaukelt, ab 1 fällt etwas.
var swing := 0.0
## So lange schaukelt er schon über der Kippgrenze.
var _over := 0.0
## Rahmen um den Block, an dem es liegt.
var _mark := MeshInstance3D.new()
var _pallet: Pallet
var _left := INF
var _lean := 0.0
var _time := 0.0
## Block -> [noch so viel zu hoch (m), Falltempo], wenn unter ihm etwas herausgezogen wurde.
var _slips := {}


func _init(pallet: Pallet) -> void:
	_pallet = pallet
	name = "Wobble"
	_mark.mesh = _frame()
	_mark.layers = Layers.FLOATING
	_mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mark.hide()
	pallet.add_child(_mark)


## Nach jeder Änderung am Stapel.
func wake() -> void:
	set_process(true)
	if _pallet.stack == null or _pallet.stack.risk() < 1.0:
		_left = INF


## Diese Blöcke rutschen um so viele Meter nach.
func slip(drops: Dictionary) -> void:
	for piece: Stack.Piece in drops:
		if drops[piece] > 0.001:
			_slips[piece] = Vector2(drops[piece], 0.0)
	if _slips:
		_show({})
		set_process(true)


## Zeigt die Neigung und dazu, was noch nachrutscht.
func _show(tilts: Dictionary) -> void:
	for piece: Stack.Piece in _slips:
		tilts[piece] = Transform3D(Basis.IDENTITY, Vector3.UP * _slips[piece].x) * (tilts.get(piece, Transform3D.IDENTITY) as Transform3D)
	_pallet.bend(tilts)


func _fall(delta: float) -> void:
	for piece: Stack.Piece in _slips.keys():
		var slip: Vector2 = _slips[piece]
		slip.y += 9.81 * delta
		slip.x -= slip.y * delta
		_slips[piece] = slip
		if slip.x <= 0.0:
			_slips.erase(piece)
			PackNoises.hit(_pallet.get_parent(), piece.good, _pallet.global_transform * piece.at, Balance.SET_DOWN)


## Rempler und ruppiges Fahren. Nur was ohnehin wackelt, schaukelt sich auf.
func shake(strength: float) -> void:
	var worst := _worst()
	var risk := maxf(worst.risk, _pallet.stack.tilt()) if worst else 0.0
	if risk < 0.5:
		return
	swing = minf(swing + strength * risk * Stack.rules().ride, Balance.SWING_MOST)
	set_process(true)


func is_warning() -> bool:
	return _left < INF or swing > 0.3


func _worst() -> Stack.Piece:
	var result: Stack.Piece = null
	if _pallet.stack:
		for piece in _pallet.stack.pieces:
			if result == null or piece.loose and not result.loose or piece.risk > result.risk and piece.loose == result.loose:
				result = piece
	return result


func _process(delta: float) -> void:
	var slipping := not _slips.is_empty()
	_fall(delta)
	var worst := _worst()
	var tilt := _pallet.stack.tilt() if worst else 0.0
	# Kippt eher die ganze Palette oder nur ein Teil?
	var whole := worst != null and tilt >= 0.5 and tilt >= worst.risk and not worst.loose
	var risk := maxf(worst.risk, tilt) if worst else 0.0
	if risk < 0.5:
		swing = 0.0
		_over = 0.0
		_mark.hide()
		if _lean > 0.0 or slipping:
			_lean = 0.0
			_show({})
		set_process(not _slips.is_empty())
		return
	_time += delta
	swing = maxf(swing - delta * Balance.SWING_CALM, 0.0)
	if risk >= 1.0 and _left == INF:
		_left = Stack.rules().delay
	if worst.loose:
		# In der Luft hält nichts: Das fällt gleich.
		_left = minf(_left, Balance.LOOSE_DELAY)
	_left -= delta
	_over = _over + delta if swing >= 1.0 else 0.0
	if _left <= 0.0 or _over >= Stack.rules().rescue:
		_left = INF
		_over = 0.0
		_mark.hide()
		swing = 0.0
		_lean = 0.0
		_pallet.collapse(null if whole else worst)
		return
	var near := maxf(minf(swing, 1.0), 1.0 - _left / Stack.rules().delay if _left < INF else 0.0)
	var goal := LEAN * risk + FALLING * near
	_lean = lerpf(_lean, goal, 1.0 - exp(-6.0 * delta))
	var moving := is_warning()
	if moving:
		PackNoises.wobble(_pallet.get_parent(), _pallet.global_position + Vector3.UP, near)
	var tilts := _bent(null if whole else worst, _lean * (1.0 + (0.45 * sin(_time * 7.0) if moving else 0.0)))
	_show(tilts)
	_show_mark(null if whole else worst, near if moving else 0.0, tilts.get(_pallet.stack.pieces[0] if whole else worst, Transform3D.IDENTITY))
	if not moving and _slips.is_empty() and absf(_lean - goal) < 0.0005:
		set_process(false)


## Pocht rot um den Block, an dem es liegt, oder um die ganze Ladung.
func _show_mark(worst: Stack.Piece, near: float, tilt: Transform3D) -> void:
	_mark.visible = near > 0.0
	if near <= 0.0:
		return
	var box := AABB()
	for piece in [worst] if worst else _pallet.stack.pieces:
		var size: Vector3 = piece.size()
		var own := AABB(piece.at - Vector3(size.x / 2, 0, size.z / 2), size)
		box = box.merge(own) if box.has_volume() else own
	_mark.transform = Transform3D(Basis.IDENTITY, Vector3.UP * Pallet.SIZE.y) * tilt * Transform3D(Basis.from_scale(box.size + Vector3.ONE * 0.02), box.get_center())
	_mark.transparency = 0.0 if Assist.calm() else 0.35 + 0.35 * sin(_time * lerpf(6.0, 14.0, near))


## Kanten eines Würfels mit der Seite 1, für alle Stapel derselbe.
const THICK := 0.05
static var _edges: Mesh
static func _frame() -> Mesh:
	if _edges == null:
		var look := StandardMaterial3D.new()
		look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		look.albedo_color = WARN
		# Auch durch Ware hindurch zu sehen: Oft steht gerade davor etwas.
		look.no_depth_test = true
		var geo := Geo.new()
		for a: float in [-0.5, 0.5]:
			for b: float in [-0.5, 0.5]:
				geo.box(look, Vector3(1, THICK, THICK), Vector3(0, a, b))
				geo.box(look, Vector3(THICK, 1, THICK), Vector3(a, 0, b))
				geo.box(look, Vector3(THICK, THICK, 1), Vector3(a, b, 0))
		_edges = geo.mesh()
	return _edges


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
