class_name Spills
extends Node3D
## Ausgelaufene Flüssigkeit auf dem Hallenboden. Von überall aufrufbar:
##   Spills.pour(ort, &"milch", 1.0)                         läuft aus
##   Spills.smash(ort, &"rotwein", 0.75, richtung)           Flasche zerbricht: Lache, Scherben, Klang
## Gerechnet wird mit einem groben Höhenfeld, und nur dort, wo gerade etwas fließt. Eine Lache, die
## zur Ruhe gekommen ist, kostet nichts mehr. Alle Lachen zusammen sind ein Zeichenaufruf.

## Kantenlänge eines Feldes in Metern. Der Rand wirkt feiner, ihn franst der Shader aus.
const CELL := 0.1
## Ein Liter auf einem Feld steht so viele Millimeter hoch.
const MM_PER_LITER := 0.001 / (CELL * CELL) * 1000.0
## Was sich mit dem Finger nicht mehr verschieben ließe (mm)
const FILM := 0.5
## Felder, die höchstens je Physikschritt gerechnet werden. Große Lachen laufen darum nur langsamer aus.
const BUDGET := 260
## Anteil der Menge, der beim Aufprall in einzelne Tropfen wegspritzt, und wie viele das sind.
const SPLASH := 0.06
const DROPS := 26
## So lange läuft eine Flasche aus (s).
const EMPTYING := 0.9
## Anteil des Schaums, der nach je 0,2 s noch steht: Nach gut acht Sekunden ist er weg.
const FOAM_KEEP := 0.93
## Fugen im Boden alle so viele Meter; darin steht die Flüssigkeit tiefer (mm).
const JOINT_STEP := 6.0
const JOINT_DEEP := 1.6
## Unebenheit der Platte (mm)
const RELIEF := 0.9
## Kacheln, in denen gezeichnet wird, in Feldern.
const TILE := 24
## Räder und Schuhe ziehen so viele Meter weit eine Spur.
const TRACK_WAY := {"wheel": 7.0, "foot": 5.0}
const FOOT_STEP := 0.68
const WHEEL_STEP := 0.18
## Klänge: Glas bricht, Flüssigkeit platscht, Kohlensäure zischt, Scherben werden aufgehoben.
const SOUNDS := {"smash": &"bottle_break", "pour": &"spill", "fizz": &"fizz", "pick": &"shards"}

## Anzeigename, Farbe, Deckkraft bei 2 mm, Höhe in Ruhe (mm), Fließfreude 0 bis 1, Rauheit
## (klein = spiegelt), "cloudy": wie trüb (0 klar, 1 deckend), wie rutschig und wie klebrig (0 bis 1), Schaum 0 bis 1, Glasfarbe der Scherben.
const KINDS := {
	&"rotwein": {"title": "Rotwein", "color": Color(0.36, 0.035, 0.12), "dense": 0.86, "cloudy": 0.04, "thick": 2.4, "flow": 0.9, "rough": 0.05, "slick": 0.55, "sticky": 0.5, "foam": 0.0, "glass": Color(0.03, 0.09, 0.04)},
	&"weisswein": {"title": "Weißwein", "color": Color(0.5, 0.42, 0.16), "dense": 0.42, "cloudy": 0.0, "thick": 2.4, "flow": 0.9, "rough": 0.04, "slick": 0.55, "sticky": 0.45, "foam": 0.0, "glass": Color(0.2, 0.28, 0.1)},
	&"wasser": {"title": "Wasser", "color": Color(0.16, 0.17, 0.17), "dense": 0.4, "cloudy": 0.0, "thick": 2.2, "flow": 1.0, "rough": 0.03, "slick": 0.6, "sticky": 0.0, "foam": 0.0, "glass": Color(0.5, 0.6, 0.62)},
	&"limo": {"title": "Limo", "color": Color(0.5, 0.27, 0.06), "dense": 0.5, "cloudy": 0.12, "thick": 2.6, "flow": 0.85, "rough": 0.05, "slick": 0.45, "sticky": 0.9, "foam": 0.35, "glass": Color(0.5, 0.6, 0.62)},
	&"bier": {"title": "Bier", "color": Color(0.5, 0.29, 0.05), "dense": 0.6, "cloudy": 0.08, "thick": 2.5, "flow": 0.9, "rough": 0.06, "slick": 0.5, "sticky": 0.55, "foam": 1.0, "glass": Color(0.2, 0.08, 0.02)},
	&"milch": {"title": "Milch", "color": Color(0.74, 0.73, 0.68), "dense": 0.98, "cloudy": 0.97, "thick": 2.9, "flow": 0.75, "rough": 0.12, "slick": 0.6, "sticky": 0.3, "foam": 0.12, "glass": Color(0.5, 0.6, 0.62)},
	&"oel": {"title": "Öl", "color": Color(0.6, 0.45, 0.06), "dense": 0.55, "cloudy": 0.06, "thick": 3.6, "flow": 0.4, "rough": 0.02, "slick": 1.0, "sticky": 0.2, "foam": 0.0, "glass": Color(0.16, 0.22, 0.08)},
	&"saft": {"title": "Saft", "color": Color(0.6, 0.35, 0.08), "dense": 0.8, "cloudy": 0.6, "thick": 2.7, "flow": 0.8, "rough": 0.08, "slick": 0.45, "sticky": 0.8, "foam": 0.0, "glass": Color(0.5, 0.6, 0.62)},
}

## Gemeldet, sobald irgendwo etwas ausläuft.
signal spilled(at: Vector3, kind: StringName, liters: float)

static var _here: Spills

## Je Feld: Höhe in mm, Farbe mit Deckkraft, Schaum und die Nummer der Sorte.
var _high := PackedFloat32Array()
var _tone := PackedColorArray()
var _foam := PackedFloat32Array()
var _sort := PackedByteArray()
## Je Feld, seit es zuletzt lief: 0 unbekannt, 1 frei, 2 dort steht etwas.
var _free := PackedByteArray()
var _stamp := PackedInt32Array()
var _step := 1
var _wide := 0
var _deep := 0
var _origin := Vector2.ZERO
var _now := PackedInt32Array()
var _next := PackedInt32Array()
var _at := 0
## Was noch ausläuft: {spot, way, left, rate, kind}
var _sources: Array[Dictionary] = []
var _relief := FastNoiseLite.new()
## Bodenhöhe je Feld, einmal gerechnet; INF heißt noch nicht.
var _grounds := PackedFloat32Array()
var _dice := RandomNumberGenerator.new()
## Eigenschaften der Sorten in der Reihenfolge von KINDS, damit das Rechnen schnell geht.
var _thick := PackedFloat32Array()
var _flow := PackedFloat32Array()
var _rough := PackedFloat32Array()
var _cloudy := PackedFloat32Array()

var _colors: Image
var _shape: Image
var _color_map: ImageTexture
var _shape_map: ImageTexture
var _dirty := false
## In diesem Takt bewegt: Jedes Feld wird danach einmal gemalt, nicht nach jedem Nachbarn.
var _moved := {}
## Kommt das Bild nicht nach, holt die Engine mehrere Takte auf einmal nach. Die Lache läuft dann
## lieber langsamer, als das Bild noch länger aufzuhalten.
var _last_frame := -1
var _show_wait := 0.0
var _foamy := {}
var _foam_wait := 0.0
var _tiles := {}
var _look := ShaderMaterial.new()
var _tint := ShaderMaterial.new()
var _sheet := MultiMeshInstance3D.new()
## Wer durch eine Lache kam -> [Meter, die noch nass sind, letzte Punkte, Farbe]
var _soaked := {}
var _left_foot := false
## Zählt hoch, wenn sich geändert hat, wo es nass ist. Das Personal plant danach neu.
var version := 0


func _init() -> void:
	name = "Spills"
	_relief.seed = 5
	_relief.frequency = 0.55
	_relief.fractal_octaves = 3
	_dice.seed = 11
	for kind: StringName in KINDS:
		_thick.append(KINDS[kind].thick)
		_flow.append(KINDS[kind].flow)
		_rough.append(KINDS[kind].rough)
		_cloudy.append(KINDS[kind].cloudy)


func _enter_tree() -> void:
	_here = self


func _exit_tree() -> void:
	if _here == self:
		_here = null


func _ready() -> void:
	_look.shader = load("res://assets/shaders/spill.gdshader")
	_look.render_priority = -1
	# Erst schluckt die Lache Licht vom Boden, dann kommen Spiegel und Schaum darüber.
	_tint.shader = load("res://assets/shaders/spill_tint.gdshader")
	_tint.render_priority = -2
	_tint.next_pass = _look
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * TILE * CELL
	plane.material = _tint
	_sheet.multimesh = MultiMesh.new()
	_sheet.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_sheet.multimesh.mesh = plane
	_sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sheet.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_sheet)


# --- Aufrufe von außen ---

## Lässt etwas auslaufen. direction: Wohin es dabei schießt, in m/s.
static func pour(at: Vector3, kind: StringName, liters: float, direction := Vector3.ZERO) -> void:
	if _here:
		_here._pour(at, kind, liters, direction)


## Eine Flasche zerbricht: Flüssigkeit, Scherben mit Etikettenrest und Klang.
static func smash(at: Vector3, kind: StringName, liters: float, direction := Vector3.ZERO) -> void:
	if _here == null:
		return
	pour(at, kind, liters, direction)
	Noises.play(_here, SOUNDS.smash, at, 0.0, 1.9)
	var middle := at + Vector3(direction.x, 0, direction.z) * 0.06
	Shards.scatter(_here, middle, KINDS[kind].glass, _here._landing)
	GlassDust.put(_here, _here._landing(at, middle), KINDS[kind].glass)


## Höhe der Flüssigkeit in mm.
static func depth(at: Vector3) -> float:
	if _here == null or _here._high.is_empty():
		return 0.0
	var cell := _here._cell(at)
	return _here._high[cell] if cell >= 0 else 0.0


static func is_wet(at: Vector3) -> bool:
	return depth(at) > FILM


static func kind_at(at: Vector3) -> StringName:
	return KINDS.keys()[_here._sort[_here._cell(at)]] if is_wet(at) else &""


## Wie viel Halt Räder hier haben: 1 trocken, darunter rutscht es.
static func hold(at: Vector3) -> float:
	var kind := kind_at(at)
	return 1.0 if kind == &"" else 1.0 - Balance.SPILL_SLIP * float(KINDS[kind].slick)


## Alles zusammen in Litern, auch was gerade noch ausläuft.
static func total() -> float:
	if _here == null:
		return 0.0
	var result := 0.0
	for cell in _here._wet_cells():
		result += _here._high[cell]
	result /= MM_PER_LITER
	for source in _here._sources:
		result += source.left
	return result


## Nasse Fläche in m².
static func area() -> float:
	return _here._wet_cells().size() * CELL * CELL if _here else 0.0


static func is_calm() -> bool:
	return _here == null or (_here._sources.is_empty() and _here._now.is_empty() and _here._next.is_empty())


static func changes() -> int:
	return _here.version if _here else 0


## Mitten aller Rasterfelder dieser Größe, in denen etwas steht.
static func wet_places(raster: float) -> Array[Vector3]:
	var found := {}
	if _here:
		for cell in _here._wet_cells():
			if _here._high[cell] > FILM:
				var at := (_here._place(cell) / raster).round()
				found[Vector2i(int(at.x), int(at.z))] = true
	var result: Array[Vector3] = []
	for at: Vector2i in found:
		result.append(Vector3(at.x, 0, at.y) * raster)
	return result


## Saugt einen Streifen leer: middle ist seine Mitte, across zeigt quer dazu, breadth quer und
## length längs in Metern. Höchstens most Liter. Gibt die aufgesaugten Liter zurück.
static func soak_up(middle: Vector3, across: Vector3, breadth: float, length: float, most := INF) -> float:
	if _here == null or _here._high.is_empty():
		return 0.0
	return _here._soak_up(middle, across, breadth, length, most)


## Räumt alles weg.
static func clear() -> void:
	if _here:
		_here._clear()


# --- Rechnen ---

func _allocate() -> void:
	if not _high.is_empty():
		return
	_origin = Vector2(Hall.WEST, Hall.NORTH)
	_wide = int(round((Hall.EAST - Hall.WEST) / CELL))
	_deep = int(round((Hall.MAX_SOUTH - Hall.NORTH) / CELL))
	var count := _wide * _deep
	_high.resize(count)
	_tone.resize(count)
	_foam.resize(count)
	_sort.resize(count)
	_free.resize(count)
	_stamp.resize(count)
	_grounds.resize(count)
	_grounds.fill(INF)
	_colors = Image.create(_wide, _deep, false, Image.FORMAT_RGBA8)
	_shape = Image.create(_wide, _deep, false, Image.FORMAT_RGBA8)
	_color_map = ImageTexture.create_from_image(_colors)
	_shape_map = ImageTexture.create_from_image(_shape)
	for look: ShaderMaterial in [_look, _tint]:
		look.set_shader_parameter("color_map", _color_map)
		look.set_shader_parameter("shape_map", _shape_map)
		look.set_shader_parameter("origin", _origin)
		look.set_shader_parameter("map_size", Vector2(_wide, _deep) * CELL)


## Nummer des Feldes oder -1 außerhalb der Halle.
func _cell(at: Vector3) -> int:
	var x := int(floor((at.x - _origin.x) / CELL))
	var y := int(floor((at.z - _origin.y) / CELL))
	return y * _wide + x if x >= 0 and y >= 0 and x < _wide and y < _deep else -1


func _place(cell: int) -> Vector3:
	return Vector3(_origin.x + (cell % _wide + 0.5) * CELL, 0, _origin.y + (cell / _wide + 0.5) * CELL)


func _pour(at: Vector3, kind: StringName, liters: float, direction: Vector3) -> void:
	if not KINDS.has(kind):
		push_error("Unbekannte Flüssigkeit: %s" % kind)
		return
	if liters <= 0.0:
		return
	_allocate()
	# Seit dem letzten Mal kann jemand Paletten verschoben haben.
	_free.fill(0)
	var way := Vector3(direction.x, 0, direction.z).limit_length(4.0)
	var spot := _open_spot(at)
	if spot < 0:
		return
	var sort: int = KINDS.keys().find(kind)
	var left := liters
	for i in DROPS:
		var part := liters * SPLASH / DROPS * _dice.randf_range(0.3, 1.7)
		var turn := _dice.randf() * TAU
		var away := _dice.randf_range(0.15, 0.3 + 0.25 * sqrt(liters)) * Vector3(cos(turn), 0, sin(turn)) + way * _dice.randf_range(0.0, 0.3)
		var cell := _cell(_place(spot) + away)
		if cell >= 0 and _is_free(cell) and _line_is_free(spot, cell):
			_add(cell, part, sort)
			left -= part
	_sources.append({"spot": _place(spot), "way": way, "left": left, "all": left, "sort": sort})
	version += 1
	Noises.play(self, SOUNDS.pour, at, linear_to_db(clampf(sqrt(liters), 0.3, 1.4)))
	if float(KINDS[kind].foam) > 0.2:
		Noises.play(self, SOUNDS.fizz, at)
	spilled.emit(at, kind, liters)


## Wo ein Bruchstück liegen bleibt: möglichst bei to, aber nie unter einer Palette oder hinter einer Wand.
func _landing(from: Vector3, to: Vector3) -> Vector3:
	var start := _open_spot(from)
	if start < 0:
		return Vector3(from.x, 0, from.z)
	for part: float in [1.0, 0.5]:
		var at := _place(start).lerp(to, part)
		var cell := _cell(at)
		if cell >= 0 and _is_free(cell) and _line_is_free(start, cell):
			return Vector3(at.x, 0, at.z)
	return _place(start) * Vector3(1, 0, 1)


## Das nächste freie Feld: Bricht die Flasche auf der Palette, läuft es daneben auf den Boden.
func _open_spot(at: Vector3) -> int:
	var middle := _cell(at)
	if middle < 0:
		return -1
	if _is_free(middle):
		return middle
	for ring in range(1, 14):
		var best := -1
		var least := INF
		for i in ring * 8:
			var turn := TAU * i / (ring * 8)
			var spot := _place(middle) + Vector3(cos(turn), 0, sin(turn)) * ring * CELL
			var cell := _cell(spot)
			if cell >= 0 and _is_free(cell) and spot.distance_squared_to(at) < least:
				least = spot.distance_squared_to(at)
				best = cell
		if best >= 0:
			return best
	return middle


func _line_is_free(from: int, to: int) -> bool:
	var start := _place(from)
	var end := _place(to)
	var steps := int(start.distance_to(end) / CELL) + 1
	for i in steps:
		var cell := _cell(start.lerp(end, float(i) / steps))
		if cell < 0 or not _is_free(cell):
			return false
	return true


## Säulen, Wände, Regalfüße und Paletten halten die Flüssigkeit auf.
func _is_free(cell: int) -> bool:
	if _free[cell] == 0:
		var query := PhysicsPointQueryParameters3D.new()
		query.position = _place(cell) + Vector3(0, 0.07, 0)
		query.collision_mask = Layers.WORLD | Layers.GOODS
		_free[cell] = 2 if get_world_3d().direct_space_state.intersect_point(query, 1) else 1
	return _free[cell] == 1


func _ground(cell: int) -> float:
	if _grounds[cell] != INF:
		return _grounds[cell]
	var x := _origin.x + (cell % _wide + 0.5) * CELL
	var z := _origin.y + (cell / _wide + 0.5) * CELL
	var deep := RELIEF * _relief.get_noise_2d(x * 3.0, z * 3.0)
	# Fugen laufen wie im Boden-Shader bei x + 3 und z.
	if absf(fposmod(x + 3.0 + JOINT_STEP / 2, JOINT_STEP) - JOINT_STEP / 2) < CELL * 0.51 or absf(fposmod(z + JOINT_STEP / 2, JOINT_STEP) - JOINT_STEP / 2) < CELL * 0.51:
		deep -= JOINT_DEEP
	_grounds[cell] = deep
	return _grounds[cell]


func _add(cell: int, liters: float, sort: int) -> void:
	var more := liters * MM_PER_LITER
	var kind: Dictionary = KINDS.values()[sort]
	var share := more / (_high[cell] + more)
	var tone: Color = kind.color
	tone.a = kind.dense
	_tone[cell] = _tone[cell].lerp(tone, share) if _high[cell] > 0.0 else tone
	_foam[cell] = lerpf(_foam[cell], kind.foam, share)
	if share > 0.5:
		_sort[cell] = sort
	_high[cell] += more
	if _foam[cell] > 0.02:
		_foamy[cell] = true
	_wake(cell)
	_paint(cell)


func _wake(cell: int) -> void:
	if _stamp[cell] != _step:
		_stamp[cell] = _step
		_next.append(cell)


func _physics_process(delta: float) -> void:
	FloorCare.tick(delta)
	if not _sources.is_empty():
		_run_out(delta)
	if _at >= _now.size():
		if not _next.is_empty():
			_now = _next
			_next = PackedInt32Array()
			_step += 1
			_at = 0
			if _step % 2:
				# Mal von vorn, mal von hinten: So läuft es in keine Richtung lieber.
				_now.reverse()
		elif not _now.is_empty():
			_now = PackedInt32Array()
			_at = 0
			version += 1
	var frame := Engine.get_process_frames()
	var last := mini(_at + (BUDGET if frame != _last_frame else 0), _now.size())
	_last_frame = frame
	while _at < last:
		_spread(_now[_at])
		_at += 1
	for cell: int in _moved:
		_paint(cell)
	_moved.clear()
	_settle_foam(delta)
	_show_wait -= delta
	if _dirty and _show_wait <= 0.0:
		_show()
	_track()


func _run_out(delta: float) -> void:
	for source in _sources:
		var part: float = minf(source.left, maxf(source.all * delta / EMPTYING, 0.004))
		source.left -= part
		# Mit Schwung schießt es voraus und wird dabei langsamer.
		var gone: float = 1.0 - source.left / source.all
		var spot: Vector3 = source.spot + source.way * 0.4 * (1.0 - (1.0 - gone) * (1.0 - gone))
		spot += Vector3(_dice.randf_range(-0.09, 0.09), 0, _dice.randf_range(-0.09, 0.09))
		var cell := _cell(spot)
		if cell < 0 or not _is_free(cell) or not _line_is_free(_cell(source.spot), cell):
			cell = _cell(source.spot)
		_add(cell, part, source.sort)
	_sources = _sources.filter(func(source: Dictionary) -> bool: return source.left > 0.00001)


## Verteilt, was auf einem Feld zu hoch steht, auf die tieferen Nachbarn. Nichts geht verloren.
func _spread(cell: int) -> void:
	var high := _high[cell]
	if high <= FILM:
		return
	var sort := _sort[cell]
	var thick := _thick[sort]
	var top := high + _ground(cell)
	var x := cell % _wide
	var moved := false
	for side in 4:
		var other: int
		match side:
			0:
				if x == 0: continue
				other = cell - 1
			1:
				if x == _wide - 1: continue
				other = cell + 1
			2: other = cell - _wide
			_: other = cell + _wide
		if other < 0 or other >= _high.size():
			continue
		var there := _high[other]
		var fall := top - there - _ground(other)
		if there <= 0.0:
			# Trockenes Neuland gibt es erst, wenn sich die Kante hoch genug aufgewölbt hat.
			if high < thick * (0.75 + 0.5 * _rand(other)) or fall < thick * 0.4 or not _is_free(other):
				continue
		elif fall < 0.12:
			continue
		var part := minf(fall * 0.2 * _flow[sort], (high - FILM) * 0.24)
		if part < 0.012:
			continue
		var share := part / (there + part)
		if there <= 0.0:
			_tone[other] = _tone[cell]
			_foam[other] = _foam[cell]
			_sort[other] = sort
		else:
			_tone[other] = _tone[other].lerp(_tone[cell], share)
			_foam[other] = lerpf(_foam[other], _foam[cell], share)
			if share > 0.5:
				_sort[other] = sort
		_high[other] = there + part
		high -= part
		top -= part
		moved = true
		if _foam[other] > 0.02:
			_foamy[other] = true
		_wake(other)
		_moved[other] = true
	if moved:
		_high[cell] = high
		_wake(cell)
		_moved[cell] = true
		# Wer höher steht, kann jetzt hierher nachlaufen.
		for near: int in [cell - 1, cell + 1, cell - _wide, cell + _wide]:
			if near >= 0 and near < _high.size() and _high[near] > high:
				_wake(near)


## Fester Zufall je Feld, 0 bis 1.
static func _rand(cell: int) -> float:
	return fposmod(sin(cell * 12.9898) * 43758.5453, 1.0)


## Schaum fällt mit der Zeit zusammen.
func _settle_foam(delta: float) -> void:
	_foam_wait -= delta
	if _foam_wait > 0.0 or _foamy.is_empty():
		return
	_foam_wait = 0.2
	for cell: int in _foamy.keys():
		_foam[cell] *= FOAM_KEEP
		if _foam[cell] < 0.05 or _high[cell] <= 0.0:
			_foam[cell] = 0.0
			_foamy.erase(cell)
		_paint(cell)


func _wet_cells() -> PackedInt32Array:
	var result := PackedInt32Array()
	for tile: int in _tiles:
		var corner := Vector2i(tile % 1000, tile / 1000) * TILE
		for y in range(corner.y, mini(corner.y + TILE, _deep)):
			for x in range(corner.x, mini(corner.x + TILE, _wide)):
				if _high[y * _wide + x] > 0.0:
					result.append(y * _wide + x)
	return result


func _soak_up(middle: Vector3, across: Vector3, breadth: float, length: float, most: float) -> float:
	var side := Vector3(across.x, 0, across.z).normalized()
	var ahead := side.cross(Vector3.UP)
	var reach := (breadth + length) / 2.0
	var from := _cell(Vector3(maxf(middle.x - reach, _origin.x + 0.01), 0, maxf(middle.z - reach, _origin.y + 0.01)))
	var result := 0.0
	var span := int(ceil(reach * 2.0 / CELL)) + 1
	if from < 0:
		return 0.0
	for row in span:
		for column in span:
			var cell := from + row * _wide + column
			if from % _wide + column >= _wide or cell >= _high.size() or _high[cell] <= 0.0:
				continue
			var off := _place(cell) - middle
			if absf(off.dot(side)) > breadth / 2 or absf(off.dot(ahead)) > length / 2 or Shards.lie_at(self, _place(cell)):
				continue
			var liters := minf(_high[cell] / MM_PER_LITER, most - result)
			result += liters
			_high[cell] = maxf(_high[cell] - liters * MM_PER_LITER, 0.0)
			if _high[cell] < 0.0001:
				_high[cell] = 0.0
			_paint(cell)
			# Was daneben hoch steht, läuft nach.
			for near: int in [cell - 1, cell + 1, cell - _wide, cell + _wide]:
				if near >= 0 and near < _high.size() and _high[near] > FILM:
					_wake(near)
			version += 1
			if result >= most:
				return result
	return result


func _clear() -> void:
	_sources.clear()
	_soaked.clear()
	for cell in _wet_cells():
		_high[cell] = 0.0
		_paint(cell)
	_now = PackedInt32Array()
	_next = PackedInt32Array()
	_at = 0
	version += 1


# --- Zeigen ---

func _paint(cell: int) -> void:
	_dirty = true
	var x := cell % _wide
	var y := cell / _wide
	var high := _high[cell]
	_shape.set_pixel(x, y, Color(sqrt(minf(high / 12.0, 1.0)), _foam[cell], _rough[_sort[cell]], _cloudy[_sort[cell]]))
	if high <= 0.0:
		return
	var tone := _tone[cell]
	_colors.set_pixel(x, y, tone)
	# Trockene Nachbarn bekommen die Farbe mit, sonst mischt sich am Rand Schwarz hinein.
	for side: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
		var near := Vector2i(x, y) + side
		if near.x >= 0 and near.y >= 0 and near.x < _wide and near.y < _deep and _high[near.y * _wide + near.x] <= 0.0:
			_colors.set_pixel(near.x, near.y, tone)
			_shape.set_pixel(near.x, near.y, Color(0, 0, _rough[_sort[cell]], _cloudy[_sort[cell]]))
	# Der Rand ragt ein wenig in die Nachbarkachel.
	for corner: Vector2i in [Vector2i(-2, -2), Vector2i(2, -2), Vector2i(-2, 2), Vector2i(2, 2)]:
		var tile := Vector2i(clampi(x + corner.x, 0, _wide - 1), clampi(y + corner.y, 0, _deep - 1)) / TILE
		_tiles[tile.x + tile.y * 1000] = true


func _show() -> void:
	_dirty = false
	_show_wait = 1.0 / 20.0
	_color_map.update(_colors)
	_shape_map.update(_shape)
	var tiles := _sheet.multimesh
	if tiles.instance_count < _tiles.size():
		tiles.instance_count = _tiles.size() + 8
	elif tiles.visible_instance_count == _tiles.size():
		return
	tiles.visible_instance_count = _tiles.size()
	var i := 0
	for tile: int in _tiles:
		var middle := _origin + (Vector2(tile % 1000, tile / 1000) + Vector2(0.5, 0.5)) * TILE * CELL
		tiles.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(middle.x, 0.009, middle.y)))
		i += 1


# --- Spuren ---

## Wer durch eine Lache fährt oder läuft, zieht ein Stück weit eine Spur in ihrer Farbe.
func _track() -> void:
	if _tiles.is_empty():
		return
	for vehicle: Vehicle in get_tree().get_nodes_in_group("vehicles"):
		if vehicle.speed != 0.0 and not vehicle.wipes():
			var points: Array[Vector3] = []
			for track in vehicle.tracks:
				points.append(vehicle.to_global(Vector3(track.x, 0, track.y)))
			_carry(vehicle, points)
	for walker: Node3D in get_tree().get_nodes_in_group("avatars"):
		var player := walker.get_parent() as Player
		if player == null or player.vehicle == null:
			_carry(walker, [walker.global_position])


func _carry(who: Node3D, points: Array[Vector3]) -> void:
	var limit: float = TRACK_WAY.wheel if who is Vehicle else TRACK_WAY.foot
	for point in points:
		if is_wet(point):
			var cell := _cell(point)
			_soaked[who] = [limit * lerpf(0.7, 1.3, KINDS.values()[_sort[cell]].sticky), points, _tone[cell]]
			return
	if not _soaked.has(who):
		return
	var state: Array = _soaked[who]
	var last: Array[Vector3] = state[1]
	var way := points[0].distance_to(last[0])
	if way < (WHEEL_STEP if who is Vehicle else FOOT_STEP):
		return
	state[0] -= way
	state[1] = points
	if state[0] <= 0.0 or way > 2.5:
		_soaked.erase(who)
		return
	var marks := get_tree().get_first_node_in_group("skid_marks") as SkidMarks
	if marks == null:
		return
	var strength := clampf(state[0] / limit, 0.0, 1.0)
	if who is Vehicle:
		for i in points.size():
			marks.lay(last[i], points[i], (who as Vehicle).tracks[i].z, strength, SkidMarks.Kind.WATER, state[2])
		return
	_left_foot = not _left_foot
	var ahead := (points[0] - last[0]).normalized() * 0.15
	var beside := ahead.cross(Vector3.UP) * (0.6 if _left_foot else -0.6)
	marks.lay(points[0] + beside - ahead, points[0] + beside + ahead, 0.11, strength, SkidMarks.Kind.FOOT, state[2])


# --- Speichern ---

func to_save() -> Dictionary:
	if _high.is_empty():
		return {}
	# Was noch ausläuft, liegt beim nächsten Mal schon am Boden.
	for source in _sources:
		_add(_cell(source.spot), source.left, source.sort)
	_sources.clear()
	var cells := _wet_cells()
	var high := PackedFloat32Array()
	var tones := PackedInt32Array()
	var more := PackedByteArray()
	for cell in cells:
		high.append(_high[cell])
		tones.append(_tone[cell].to_rgba32())
		more.append(_sort[cell])
		more.append(int(_foam[cell] * 255.0))
	return {"wide": _wide, "cells": cells, "high": high, "tones": tones, "more": more,
			"shards": Shards.to_save(self), "dust": GlassDust.to_save(self)}


func from_save(data: Dictionary) -> void:
	_clear()
	for entry: Array in data.get("shards", []):
		if entry.size() > 2:
			Shards.put(self, entry[0], entry[1], entry[2])
		else:
			# Alter Spielstand: ein Haufen statt einzelner Teile
			Shards.scatter(self, entry[0].origin, entry[1])
	for entry: Array in data.get("dust", []):
		GlassDust.put(self, entry[0], entry[1], entry[2])
	if data.get("cells", PackedInt32Array()).is_empty():
		return
	_allocate()
	_free.fill(0)
	for i: int in data.cells.size():
		var cell: int = data.cells[i]
		if not data.has("wide"):
			# Bis Aufteilung 2 war die Halle kleiner.
			var old := roundi(48.0 / CELL)
			cell = _cell(Vector3(-24.0 + (cell % old + 0.5) * CELL, 0, -18.0 + (cell / old + 0.5) * CELL))
		if cell < 0 or cell >= _high.size():
			continue
		_high[cell] = data.high[i]
		_tone[cell] = Color.hex(data.tones[i])
		_sort[cell] = mini(data.more[i * 2], KINDS.size() - 1)
		_foam[cell] = data.more[i * 2 + 1] / 255.0
		if _foam[cell] > 0.02:
			_foamy[cell] = true
		_wake(cell)
		_paint(cell)
	version += 1
