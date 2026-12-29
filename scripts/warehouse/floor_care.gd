class_name FloorCare
## Merkt sich, wo der Hallenboden frisch gewischt ist. Der Boden-Shader liest daraus zwei Werte:
## r = wie sauber (kommt langsam wieder als Schmutz zurück), g = wie feucht (trocknet rasch).
## Ohne Wischen kostet es nichts.

## Kantenlänge eines Feldes in Metern; die Ränder macht der Shader weich.
const CELL := 0.2
## So lange glänzt es feucht nach (s).
const DRYING := 14.0
## So oft wird das Bild für den Shader höchstens erneuert (s).
const SHOW_STEP := 0.1

const OLD_SIZE := Vector2i(int(48.0 / CELL + 0.5), int(70.0 / CELL + 0.5))

static var _wide := int(round((Hall.EAST - Hall.WEST) / CELL))
static var _deep := int(round((Hall.MAX_SOUTH - Hall.NORTH) / CELL))
static var _clean := PackedByteArray()
static var _wet := {}
static var _image: Image
static var _picture: ImageTexture
static var _changed := false
static var _wait := 0.0
static var _next := 0
static var _owed := 0.0


## Das Bild für den Boden-Shader. Alles auf Anfang: Der Boden ist so schmutzig wie immer.
static func reset() -> ImageTexture:
	_clean = PackedByteArray()
	_clean.resize(_wide * _deep)
	_wet.clear()
	_image = Image.create(_wide, _deep, false, Image.FORMAT_RG8)
	if _picture == null:
		_picture = ImageTexture.create_from_image(_image)
	_picture.update(_image)
	_changed = false
	return _picture


## Wischt einen Streifen um middle; across zeigt quer zur Fahrt.
static func wipe(middle: Vector3, across: Vector3, breadth: float, length: float) -> void:
	var side := Vector3(across.x, 0, across.z).normalized()
	var ahead := side.cross(Vector3.UP)
	var steps := Vector2i(maxi(int(breadth / CELL * 1.5), 1), maxi(int(length / CELL * 1.5), 1))
	for i in steps.x + 1:
		for k in steps.y + 1:
			var at := middle + side * breadth * (float(i) / steps.x - 0.5) * 0.9 + ahead * length * (float(k) / steps.y - 0.5)
			var cell := _cell(at)
			if cell >= 0:
				_clean[cell] = 255
				_wet[cell] = 1.0
				_put(cell)


## 0 = wie immer, 1 = frisch gewischt
static func cleanness(at: Vector3) -> float:
	var cell := _cell(at)
	return _clean[cell] / 255.0 if cell >= 0 and not _clean.is_empty() else 0.0


static func is_damp(at: Vector3) -> bool:
	return _wet.has(_cell(at))


## Trocknet und lässt den Schmutz zurückkommen, je Bild nur ein paar Felder.
static func tick(delta: float) -> void:
	if _clean.is_empty():
		return
	_owed += delta * _clean.size() / 60.0
	var count := mini(int(_owed), _clean.size())
	_owed -= count
	var less := maxi(roundi(Balance.DIRT_RETURNS * 255.0), 0)
	for i in count:
		var cell := _next
		_next = (_next + 1) % _clean.size()
		if _clean[cell] > 0:
			_clean[cell] = maxi(_clean[cell] - less, 0)
			_put(cell)
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = SHOW_STEP
	for cell: int in _wet.keys():
		_wet[cell] -= SHOW_STEP / DRYING
		if _wet[cell] <= 0.0:
			_wet.erase(cell)
		_put(cell)
	if _changed:
		_changed = false
		_picture.update(_image)


static func to_save() -> PackedByteArray:
	return _clean.compress(FileAccess.COMPRESSION_ZSTD) if _clean.count(0) < _clean.size() else PackedByteArray()


static func from_save(data: PackedByteArray) -> void:
	reset()
	if data.is_empty():
		return
	var loaded := data.decompress(_wide * _deep, FileAccess.COMPRESSION_ZSTD)
	if loaded.size() == OLD_SIZE.x * OLD_SIZE.y:
		# Bis Aufteilung 2 war die Halle kleiner.
		for i in loaded.size():
			_clean[_cell(Vector3(-24.0 + (i % OLD_SIZE.x + 0.5) * CELL, 0, -18.0 + (i / OLD_SIZE.x + 0.5) * CELL))] = loaded[i]
	elif loaded.size() == _clean.size():
		_clean = loaded
	else:
		return
	for cell in _clean.size():
		if _clean[cell] > 0:
			_put(cell)
	_picture.update(_image)


static func _cell(at: Vector3) -> int:
	var x := int(floor((at.x - Hall.WEST) / CELL))
	var y := int(floor((at.z - Hall.NORTH) / CELL))
	return y * _wide + x if x >= 0 and y >= 0 and x < _wide and y < _deep else -1


static func _put(cell: int) -> void:
	_changed = true
	_image.set_pixel(cell % _wide, cell / _wide, Color(_clean[cell] / 255.0, _wet.get(cell, 0.0), 0))
