class_name Rooms
extends RefCounted
## Einrichtung der Räume am Eingang. Alles ist benutzt: schiefe Stühle, Zettel, Becher, Fußspuren.

const FLOOR := Entrance.FLOOR
const LOCKER := Vector3(0.4, 1.8, 0.48)

var _home: Entrance
var _geo := Geo.new()
var _dice := RandomNumberGenerator.new()

var _steel := Geo.material(Color(0.68, 0.7, 0.71), 0.32, 0.8)
var _dark := Geo.material(Color(0.06, 0.06, 0.065), 0.6)
var _white := Geo.material(Color(0.88, 0.89, 0.88), 0.45)
var _gray := Geo.material(Color(0.5, 0.52, 0.53), 0.5)
var _wood := Wear.wood(Color(0.9, 0.74, 0.54), 0.9)
var _red := Wear.lacquer(Color(0.7, 0.05, 0.04))
var _paper := Geo.paper(false)
var _paper_white := Geo.material(Color(0.86, 0.86, 0.82), 0.9)
var _tape := Geo.material(Color(0.8, 0.75, 0.55), 0.5)
var _card := Geo.textured("concrete", Color(0.62, 0.45, 0.28), 0.8)
var _leaf := Geo.material(Color(0.07, 0.24, 0.07), 0.75)

static var _made := {}


func _init(home: Entrance) -> void:
	_home = home
	_dice.seed = 21


## Fliesen mit Fugen. per_meter: Fliesen je Meter.
static func tiles(tint: Color, per_meter := 4.0) -> StandardMaterial3D:
	var key := [tint, per_meter]
	if not _made.has(key):
		var image := Image.create(64, 64, true, Image.FORMAT_RGB8)
		image.fill(Color.WHITE)
		image.fill_rect(Rect2i(0, 0, 64, 2), Color(0.55, 0.54, 0.52))
		image.fill_rect(Rect2i(0, 0, 2, 64), Color(0.55, 0.54, 0.52))
		image.generate_mipmaps()
		var look := StandardMaterial3D.new()
		look.albedo_color = tint
		look.albedo_texture = ImageTexture.create_from_image(image)
		look.uv1_triplanar = true
		look.uv1_world_triplanar = true
		look.uv1_scale = Vector3.ONE * per_meter
		look.roughness = 0.42
		look.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_made[key] = look
	return _made[key]


## Weicher Fleck auf Boden oder Wand.
static func stain(color: Color, strength: float) -> StandardMaterial3D:
	var key := ["stain", color, strength]
	if not _made.has(key):
		var fade := Gradient.new()
		fade.offsets = [0.0, 0.5, 1.0]
		fade.colors = [Color(1, 1, 1, strength), Color(1, 1, 1, strength * 0.6), Color(1, 1, 1, 0)]
		var spot := GradientTexture2D.new()
		spot.gradient = fade
		spot.fill = GradientTexture2D.FILL_RADIAL
		spot.fill_from = Vector2(0.5, 0.5)
		spot.fill_to = Vector2(1.0, 0.5)
		var look := StandardMaterial3D.new()
		look.albedo_color = color
		look.albedo_texture = spot
		look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		look.roughness = 1.0
		_made[key] = look
	return _made[key]


func furnish() -> void:
	_hallway()
	_men()
	_store()
	_women()
	_toilet()
	_larder()
	_kitchen()
	_canteen()
	_passage()
	_foyer()
	_wing()
	_signs()
	var things := _geo.instance(_home.inside(), "Things", true)
	things.layers = Layers.INDOOR


func _solid(size: Vector3, at: Vector3) -> void:
	_home._solid(size, at)


## Quader auf dem Boden, y zählt ab Fußboden.
func _box(mat: Material, size: Vector3, x: float, y: float, z: float, turn := 0.0, bevel := 0.0) -> void:
	_geo.box(mat, size, Vector3(x, FLOOR + y, z), Vector3(0, turn, 0), bevel)


# --- Bausteine ----------------------------------------------------------------------------------


## Spind mit Front in Richtung yaw (0 = nach +Z). own: der eigene, mit beweglicher Tür.
func _locker(at: Vector3, yaw: float, own := false) -> void:
	var tones: Array[Color] = [Color(0.36, 0.46, 0.54), Color(0.36, 0.46, 0.54), Color(0.33, 0.43, 0.51), Color(0.4, 0.48, 0.55)]
	var body := Wear.lacquer(Color(0.62, 0.64, 0.65))
	var door := Wear.lacquer(Color(1.0, 0.7, 0.1) if own else tones[_dice.randi() % tones.size()])
	var basis := Basis(Vector3.UP, deg_to_rad(yaw))
	var turn := Vector3(0, yaw, 0)
	var put := func(x: float, y: float, z: float) -> Vector3: return at + basis * Vector3(x, y, z)
	var front := LOCKER.z / 2
	if not own:
		_geo.box(body, Vector3(LOCKER.x - 0.004, LOCKER.y, LOCKER.z), put.call(0, LOCKER.y / 2, 0), turn)
		var ajar := 0.0
		_geo.box(door, Vector3(LOCKER.x - 0.024, LOCKER.y - 0.12, 0.014), put.call(0, LOCKER.y / 2 + 0.03, front + 0.007 + ajar), turn, 0.004)
		for i in 3:
			_geo.box(_dark, Vector3(0.18, 0.008, 0.004), put.call(0, LOCKER.y - 0.2 - i * 0.03, front + 0.0145), turn)
		_geo.box(_steel, Vector3(0.02, 0.09, 0.02), put.call(LOCKER.x / 2 - 0.05, 0.98, front + 0.022), turn, 0.004)
		if _dice.randf() < 0.7:
			_geo.box(_white, Vector3(0.09, 0.03, 0.004), put.call(-0.03, LOCKER.y - 0.36, front + 0.0145), turn)
		if _dice.randf() < 0.25:
			# Aufkleber und Delle
			_geo.box([_red, _leaf, _dark][_dice.randi() % 3], Vector3(0.08, 0.08, 0.003), put.call(_dice.randf_range(-0.08, 0.08), _dice.randf_range(0.8, 1.3), front + 0.0145), turn + Vector3(0, 0, _dice.randf_range(-20, 20)))
		return
	# Offener Kasten, damit man beim Umziehen hineinsieht
	for x: float in [-1.0, 1.0]:
		_geo.box(body, Vector3(0.012, LOCKER.y, LOCKER.z), put.call(x * (LOCKER.x / 2 - 0.008), LOCKER.y / 2, 0), turn)
	for y: float in [0.06, 1.48, LOCKER.y - 0.01]:
		_geo.box(body, Vector3(LOCKER.x - 0.01, 0.014, LOCKER.z), put.call(0, y, 0), turn)
	_geo.box(body, Vector3(LOCKER.x, LOCKER.y, 0.01), put.call(0, LOCKER.y / 2, -front), turn)
	_geo.box(Geo.paint(Color(1.0, 0.35, 0.02)), Vector3(0.09, 0.62, 0.32), put.call(0.05, 1.08, -0.02), turn, 0.03)
	_geo.box(Geo.material(Color(0.8, 0.82, 0.8), 0.3), Vector3(0.094, 0.05, 0.325), put.call(0.05, 0.98, -0.02), turn, 0.01)
	for x: float in [-0.08, 0.07]:
		_geo.box(_dark, Vector3(0.1, 0.1, 0.27), put.call(x, 0.12, 0.02), turn, 0.03)
	_geo.sphere(Geo.material(Color(0.92, 0.75, 0.1), 0.35), 0.13, put.call(0, 1.56, 0), Vector3(0.9, 0.75, 1.1))
	var hinge := Node3D.new()
	_home.inside().add_child(hinge)
	hinge.transform = Transform3D(basis, put.call(-LOCKER.x / 2 + 0.01, 0, front))
	var swing := Node3D.new()
	hinge.add_child(swing)
	var leaf := Geo.new()
	leaf.box(door, Vector3(LOCKER.x - 0.024, LOCKER.y - 0.12, 0.014), Vector3(LOCKER.x / 2 - 0.01, LOCKER.y / 2 + 0.03, 0.007), Vector3.ZERO, 0.004)
	leaf.box(_dark, Vector3(0.18, 0.04, 0.004), Vector3(LOCKER.x / 2, 1.42, 0.0145))
	leaf.box(_steel, Vector3(0.02, 0.09, 0.02), Vector3(LOCKER.x - 0.05, 0.98, 0.022), Vector3.ZERO, 0.004)
	leaf.instance(swing).layers = Layers.INDOOR
	swing.set_meta("open", -1.9)
	_home.add_locker(swing)


func _lockers(from: Vector3, step: Vector3, count: int, yaw: float, own := -1) -> void:
	for i in count:
		_locker(from + step * i, yaw, i == own)
	var last := from + step * (count - 1)
	var size := (last - from).abs() + (Vector3(LOCKER.x, 0, LOCKER.z) if step.x != 0.0 else Vector3(LOCKER.z, 0, LOCKER.x))
	_solid(size + Vector3.UP * LOCKER.y, (from + last) / 2 + Vector3.UP * LOCKER.y / 2)
	for i in count:
		if _dice.randf() < 0.22:
			_geo.box(_card, Vector3(0.32, 0.2, 0.26), from + step * i + Vector3.UP * (LOCKER.y + 0.1), Vector3(0, _dice.randf_range(-15, 15), 0), 0.01)


func _bench(at: Vector2, length: float, turned := false, hooks := false) -> void:
	var turn := 90.0 if turned else 0.0
	var way := Vector3(0, 0, 1) if turned else Vector3(1, 0, 0)
	var side := Vector3(1, 0, 0) if turned else Vector3(0, 0, 1)
	var center := Vector3(at.x, FLOOR, at.y)
	for i in 3:
		_geo.box(_wood, Vector3(length, 0.03, 0.1), center + side * (i - 1) * 0.115 + Vector3.UP * 0.45, Vector3(0, turn, 0), 0.008)
	for end: float in [-1.0, 1.0]:
		var foot := center + way * end * (length / 2 - 0.15)
		for edge: float in [-0.14, 0.14]:
			_geo.rod(_steel, 0.015, foot + side * edge, foot + side * edge + Vector3.UP * 0.43, 8)
		_geo.rod(_steel, 0.012, foot + side * -0.14 + Vector3.UP * 0.1, foot + side * 0.14 + Vector3.UP * 0.1, 6)
		if hooks:
			_geo.rod(_steel, 0.018, foot, foot + Vector3.UP * 1.75, 8)
	if hooks:
		_geo.box(_wood, Vector3(length - 0.2, 0.09, 0.025), center + Vector3.UP * 1.68, Vector3(0, turn, 0), 0.006)
		for i in int(length / 0.3):
			var at_hook := center + way * (-length / 2 + 0.3 + i * 0.3) + Vector3.UP * 1.64
			for edge: float in [-1.0, 1.0]:
				_geo.rod(_steel, 0.007, at_hook, at_hook + side * edge * 0.09 + Vector3.UP * 0.02, 6)
			if _dice.randf() < 0.35:
				_jacket(at_hook + side * 0.08 - Vector3.UP * 0.38, turn + 90.0)
	_solid(Vector3(0.42, 0.48, length) if turned else Vector3(length, 0.48, 0.42), center + Vector3.UP * 0.24)
	# Schuhe darunter
	for i in 2:
		var spot := center + way * _dice.randf_range(-length * 0.35, length * 0.35)
		for shoe: float in [-0.06, 0.06]:
			_geo.box([_dark, _wood, _gray][_dice.randi() % 3], Vector3(0.09, 0.1, 0.27), spot + way * shoe + Vector3.UP * 0.055, Vector3(0, turn + _dice.randf_range(-20, 20), 0), 0.03)


func _jacket(at: Vector3, turn: float) -> void:
	var tones := [Color(0.1, 0.14, 0.22), Color(0.22, 0.09, 0.07), Color(0.15, 0.18, 0.12), Color(1.0, 0.35, 0.02)]
	var cloth := Geo.material(tones[_dice.randi() % tones.size()], 0.95)
	_geo.box(cloth, Vector3(0.12, 0.66, 0.3), at, Vector3(0, turn, 3), 0.05)
	_geo.box(cloth, Vector3(0.07, 0.56, 0.09), at + Basis(Vector3.UP, deg_to_rad(turn)) * Vector3(0.02, -0.04, 0.18), Vector3(6, turn, 0), 0.03)


## Waschbecken mit Spiegel an einer Wand. out: von der Wand weg.
func _sink(at: Vector3, out: Vector3) -> void:
	var turn := rad_to_deg(atan2(out.x, out.z))
	var way := Basis(Vector3.UP, deg_to_rad(turn))
	_geo.box(_white, Vector3(0.52, 0.16, 0.4), at + out * 0.2 + Vector3.UP * 0.8, Vector3(0, turn, 0), 0.05)
	_geo.box(_gray, Vector3(0.38, 0.01, 0.26), at + out * 0.22 + Vector3.UP * 0.88, Vector3(0, turn, 0))
	_geo.cylinder(_white, 0.06, 0.7, at + out * 0.12 + Vector3.UP * 0.4)
	_geo.rod(_steel, 0.013, at + out * 0.05 + Vector3.UP * 0.9, at + out * 0.05 + Vector3.UP * 1.02, 8)
	_geo.rod(_steel, 0.011, at + out * 0.05 + Vector3.UP * 1.02, at + out * 0.18 + Vector3.UP * 1.0, 8)
	_geo.box(Geo.material(Color(0.62, 0.68, 0.7), 0.05, 0.95), Vector3(0.5, 0.6, 0.01), at + out * 0.012 + Vector3.UP * 1.5, Vector3(0, turn, 0))
	_geo.box(_white, Vector3(0.1, 0.2, 0.09), at + out * 0.05 + way * Vector3(0.4, 1.2, 0), Vector3(0, turn, 0), 0.02)


## Stahlrohrregal mit Kartons und Kanistern.
func _shelf(from: Vector3, length: float, turned: bool, boards := 4) -> void:
	var size := Vector3(0.42, 0.025, length) if turned else Vector3(length, 0.025, 0.42)
	for x: float in [-0.5, 0.5]:
		for z: float in [-0.5, 0.5]:
			_geo.box(_gray, Vector3(0.035, 1.9, 0.035), from + Vector3(x * (size.x - 0.03), 0.95, z * (size.z - 0.03)))
	for i in boards:
		var y := 0.12 + i * 0.52
		_geo.box(_steel, size, from + Vector3.UP * y)
		var along := -length / 2 + 0.2
		while along < length / 2 - 0.15:
			var wide := _dice.randf_range(0.18, 0.36)
			if _dice.randf() < 0.82:
				var tall := _dice.randf_range(0.14, 0.36)
				var spot := from + Vector3.UP * (y + 0.013 + tall / 2) + (Vector3(0, 0, along) if turned else Vector3(along, 0, 0))
				if _dice.randf() < 0.65:
					_geo.box(_card, Vector3(0.3, tall, wide - 0.03) if turned else Vector3(wide - 0.03, tall, 0.3), spot, Vector3(0, _dice.randf_range(-6, 6), 0), 0.006)
				else:
					var tone: Color = [Color(0.12, 0.3, 0.55), Color(0.85, 0.85, 0.82), Color(0.65, 0.12, 0.08), Color(0.2, 0.42, 0.2)][_dice.randi() % 4]
					_geo.cylinder(Geo.material(tone, 0.45), minf(wide * 0.42, 0.11), tall, spot, Vector3.ZERO, -1.0, 14)
			along += wide + 0.02
	_solid(Vector3(size.x, 1.9, size.z), from + Vector3.UP * 0.95)


func _chair(at: Vector2, turn: float) -> void:
	var seat := Geo.material(Color(0.75, 0.33, 0.1), 0.6)
	var basis := Basis(Vector3.UP, deg_to_rad(turn))
	var put := func(x: float, y: float, z: float) -> Vector3: return Vector3(at.x, FLOOR, at.y) + basis * Vector3(x, y, z)
	_geo.box(seat, Vector3(0.4, 0.025, 0.4), put.call(0, 0.45, 0), Vector3(0, turn, 0), 0.012)
	_geo.box(seat, Vector3(0.38, 0.26, 0.022), put.call(0, 0.74, 0.2), Vector3(8, turn, 0), 0.01)
	for x: float in [-0.17, 0.17]:
		_geo.rod(_steel, 0.011, put.call(x, 0, -0.18), put.call(x, 0.44, -0.16), 6)
		_geo.rod(_steel, 0.011, put.call(x, 0, 0.2), put.call(x, 0.85, 0.21), 6)


func _table(at: Vector2) -> void:
	var top := Geo.textured("wood", Color(0.82, 0.8, 0.74), 0.7)
	_box(top, Vector3(1.2, 0.03, 0.8), at.x, 0.735, at.y, 0.0, 0.01)
	_box(_dark, Vector3(1.206, 0.018, 0.806), at.x, 0.73, at.y, 0.0, 0.008)
	for x: float in [-0.52, 0.52]:
		for z: float in [-0.33, 0.33]:
			_geo.rod(_steel, 0.018, Vector3(at.x + x, FLOOR, at.y + z), Vector3(at.x + x, FLOOR + 0.72, at.y + z), 8)
	for x: float in [-0.3, 0.3]:
		for side: float in [-1.0, 1.0]:
			_chair(at + Vector2(x + _dice.randf_range(-0.05, 0.05), side * _dice.randf_range(0.52, 0.72)), (0.0 if side > 0.0 else 180.0) + _dice.randf_range(-14, 14))
	_solid(Vector3(1.2, 0.76, 1.5), Vector3(at.x, FLOOR + 0.38, at.y))
	# Was so stehen bleibt
	for i in 2:
		if _dice.randf() < 0.75:
			_cup(Vector3(at.x + _dice.randf_range(-0.45, 0.45), FLOOR + 0.752, at.y + _dice.randf_range(-0.25, 0.25)))
	if _dice.randf() < 0.6:
		_box(_paper, Vector3(0.21, 0.004, 0.29), at.x + _dice.randf_range(-0.3, 0.3), 0.753, at.y, _dice.randf_range(-40, 40))
	_geo.cylinder(Geo.material(Color(0.85, 0.86, 0.84), 0.2), 0.03, 0.09, Vector3(at.x, FLOOR + 0.795, at.y + 0.05), Vector3.ZERO, 0.022, 10)


func _cup(at: Vector3) -> void:
	var tones := [Color(0.93, 0.93, 0.9), Color(0.8, 0.12, 0.08), Color(0.08, 0.25, 0.6), Color(0.95, 0.65, 0.05)]
	_geo.cylinder(Geo.paint(tones[_dice.randi() % 4]), 0.034, 0.09, at + Vector3.UP * 0.045, Vector3.ZERO, 0.04, 14)
	_geo.cylinder(Geo.material(Color(0.12, 0.05, 0.02), 0.3), 0.033, 0.002, at + Vector3.UP * 0.088)


func _plant(at: Vector3, tall := 1.1) -> void:
	_geo.cylinder(Geo.material(Color(0.36, 0.34, 0.32), 0.8), 0.15, 0.32, at + Vector3.UP * 0.16, Vector3.ZERO, 0.19, 14)
	_geo.cylinder(Geo.material(Color(0.07, 0.045, 0.03), 1.0), 0.175, 0.01, at + Vector3.UP * 0.31)
	for i in 16:
		var angle := i * 2.4
		var lean := _dice.randf_range(0.16, 0.4)
		var high := _dice.randf_range(0.55, 1.0) * tall
		var tip := at + Vector3(cos(angle) * lean, high, sin(angle) * lean)
		_geo.rod(_leaf, 0.006, at + Vector3.UP * 0.3, tip, 4)
		_geo.box(_leaf, Vector3(0.1, 0.006, 0.34), tip, Vector3(_dice.randf_range(10, 45), rad_to_deg(-angle) + 90.0, 0), 0.002)


## Korkbrett mit Zetteln. out: von der Wand weg (Einheitsvektor längs x).
func _board(x: float, z: float, wide: float, out: float) -> void:
	_box(_wood, Vector3(0.03, 0.95, wide), x + out * 0.015, 1.5, z)
	_box(Geo.textured("concrete", Color(0.62, 0.43, 0.25), 1.4), Vector3(0.012, 0.87, wide - 0.08), x + out * 0.028, 1.5, z)
	for i in int(wide * 5.0):
		var at := Vector3(x + out * (0.036 + i * 0.0006), FLOOR + _dice.randf_range(1.22, 1.78), z + _dice.randf_range(-wide / 2 + 0.18, wide / 2 - 0.18))
		_geo.sheet(_paper, Vector2(0.21, 0.29) if _dice.randf() < 0.7 else Vector2(0.29, 0.21), at, Vector3(0, out * 90.0, _dice.randf_range(-6, 6)))
		_geo.sphere([_red, _leaf, _steel][i % 3], 0.012, at + Vector3(out * 0.006, 0.12, 0), Vector3.ONE, 8)


func _extinguisher(x: float, z: float, out: float) -> void:
	_geo.cylinder(_red, 0.075, 0.46, Vector3(x + out * 0.11, FLOOR + 0.75, z), Vector3.ZERO, -1.0, 16)
	_geo.sphere(_red, 0.075, Vector3(x + out * 0.11, FLOOR + 0.98, z), Vector3(1, 0.5, 1))
	_geo.cylinder(_dark, 0.022, 0.09, Vector3(x + out * 0.11, FLOOR + 1.04, z))
	_geo.rod(_dark, 0.012, Vector3(x + out * 0.11, FLOOR + 1.05, z), Vector3(x + out * 0.2, FLOOR + 0.8, z + 0.05), 6)
	_box(_red, Vector3(0.012, 0.2, 0.2), x + out * 0.008, 1.6, z)


func _bin(at: Vector2, tone: Color) -> void:
	_geo.cylinder(Geo.material(tone, 0.6), 0.16, 0.55, Vector3(at.x, FLOOR + 0.275, at.y), Vector3.ZERO, 0.19, 16)
	_geo.cylinder(_dark, 0.175, 0.012, Vector3(at.x, FLOOR + 0.55, at.y))


# --- Räume --------------------------------------------------------------------------------------


func _hallway() -> void:
	var west := Entrance.HALLWAY_WEST + 0.07
	var east := Entrance.HALLWAY_EAST - 0.07
	var board := Pinboard.new(_home.game())
	board.position = Vector3(east, FLOOR + 1.52, Entrance.PINBOARD.z)
	board.rotation.y = -PI / 2
	_home.inside().add_child(board)
	_extinguisher(west, 5.6, 1.0)
	_mat(Vector2(32.5, Entrance.FRONT_DOOR), Vector2(1.8, 1.5))
	# Von der Tür zur Stempeluhr, zur Kantine und ins Foyer: Wer vom Hof kommt, bringt ihn mit.
	_prints(Vector2(32.7, 14.3), Vector2(33.2, -2.2), 18)
	_prints(Vector2(33.3, 14.8), Vector2(35.6, 14.4), 5)
	_prints(Vector2(32.8, 15.9), Vector2(34.0, 19.6), 6)
	_prints(Vector2(31.2, -4.2), Vector2(26.4, -4.0), 7)
	# Sitzbank, Schirm und Stiefel vergessen
	_seat(Vector2(east - 0.24, 6.1), 1.7)
	_geo.rod(_dark, 0.02, Vector3(east - 0.05, FLOOR + 0.02, 7.12), Vector3(east - 0.03, FLOOR + 0.8, 7.08), 8)
	_notice(Vector3(west, 1.62, 6.9), 90.0, Vector2(0.42, 0.3), "FLUCHTPLAN", Color(0.02, 0.45, 0.24), true)
	_notice(Vector3(west, 1.6, 7.9), 90.0, Vector2(0.4, 0.52), "HAUSORDNUNG", Color(0.15, 0.2, 0.3))
	_notice(Vector3(west, 1.6, 8.8), 90.0, Vector2(0.4, 0.52), "ERSTE HILFE", Color(0.02, 0.45, 0.24))
	_notice(Vector3(west, 1.6, 1.0), 90.0, Vector2(0.42, 0.3), "SCHUHE AN?", Color(0.75, 0.4, 0.02))
	# Handlauf, blank gegriffen
	for part: Vector2 in [Vector2(4.3, 11.6), Vector2(-1.1, 2.6)]:
		_geo.rod(_wood, 0.025, Vector3(west + 0.07, FLOOR + 0.95, part.x), Vector3(west + 0.07, FLOOR + 0.95, part.y), 10)
		for i in 4:
			var z := lerpf(part.x + 0.2, part.y - 0.2, i / 3.0)
			_geo.rod(_steel, 0.009, Vector3(west, FLOOR + 0.9, z), Vector3(west + 0.07, FLOOR + 0.93, z), 6)
	# Ein Wagen hat die Ecke gestreift.
	for i in 4:
		_geo.box(_dark, Vector3(0.002, 0.012, _dice.randf_range(0.3, 0.9)), Vector3(east - 0.001, FLOOR + 0.3 + i * 0.05, 5.6 + _dice.randf_range(-0.2, 0.3)), Vector3(_dice.randf_range(-4, 4), 0, 0))
	_time_clock()


## Stempeluhr mit Kartenfächern und großer Uhr darüber, in der Halle neben der Öffnung.
## Gebaut ist sie um ihre Mitte an der Wand, mit Blick nach +Z.
func _time_clock() -> void:
	var wall := 0.0
	var x := 0.0
	var place := Node3D.new()
	place.name = "TimeClock"
	place.position = Vector3(Hall.EAST, 0, Entrance.CLOCK.z)
	place.rotation.y = -PI / 2
	_home.add_child(place)
	var walls := _geo
	_geo = Geo.new()
	_box(Geo.paint(Color(0.16, 0.2, 0.25)), Vector3(0.42, 0.52, 0.2), x, 1.3, wall + 0.1, 0.0, 0.03)
	_box(Geo.paint(Color(1.0, 0.7, 0.1)), Vector3(0.43, 0.06, 0.205), x, 1.53, wall + 0.1, 0.0, 0.01)
	_box(Geo.material(Color(0.3, 0.9, 0.5), 0.4, 0.0, 1.6), Vector3(0.24, 0.1, 0.006), x, 1.4, wall + 0.202)
	_box(_dark, Vector3(0.18, 0.02, 0.05), x, 1.21, wall + 0.2)
	_box(_steel, Vector3(0.24, 0.015, 0.1), x, 1.12, wall + 0.22, 0.0, 0.004)
	var card := Node3D.new()
	place.add_child(card)
	card.position = Vector3(x, FLOOR + 1.29, wall + 0.215)
	var geo := Geo.new()
	var slip := Node3D.new()
	card.add_child(slip)
	geo.box(Geo.material(Color(0.93, 0.88, 0.72), 0.8), Vector3(0.1, 0.17, 0.004), Vector3.ZERO)
	geo.box(_red, Vector3(0.1, 0.02, 0.005), Vector3(0, 0.06, 0))
	geo.instance(slip)
	_home.set_clock_hand(slip)
	# Kartenfächer
	for side: float in [-1.0, 1.0]:
		var middle := x + side * 0.62
		_box(_gray, Vector3(0.44, 0.78, 0.05), middle, 1.36, wall + 0.025, 0.0, 0.008)
		for column in 3:
			for line in 5:
				var at := Vector3(middle - 0.13 + column * 0.13, 1.07 + line * 0.14, wall + 0.055)
				_box(_dark, Vector3(0.11, 0.05, 0.03), at.x, at.y - 0.02, at.z)
				if _dice.randf() < 0.75:
					_box(Geo.material(Color(0.93, 0.88, 0.72), 0.8), Vector3(0.09, 0.09, 0.006), at.x, at.y + 0.025, at.z, _dice.randf_range(-4, 4))
	# Wanduhr
	_geo.cylinder(_dark, 0.21, 0.05, Vector3(x, FLOOR + 2.05, wall + 0.03), Vector3(90, 0, 0), -1.0, 28)
	_geo.cylinder(_white, 0.19, 0.052, Vector3(x, FLOOR + 2.05, wall + 0.032), Vector3(90, 0, 0), -1.0, 28)
	for i in 12:
		var way := Vector3(sin(i * TAU / 12), cos(i * TAU / 12), 0)
		_geo.box(_dark, Vector3(0.012, 0.035, 0.004), Vector3(x, FLOOR + 2.05, wall + 0.06) + way * 0.16, Vector3(0, 0, -i * 30))
	var hands: Array[Node3D] = []
	for long: float in [0.1, 0.15]:
		var pivot := Node3D.new()
		place.add_child(pivot)
		pivot.position = Vector3(x, FLOOR + 2.05, wall + 0.066 + hands.size() * 0.004)
		var needle := Geo.new()
		needle.box(_dark, Vector3(0.022 - hands.size() * 0.008, long, 0.003), Vector3(0, long / 2 - 0.015, 0))
		needle.instance(pivot)
		hands.append(pivot)
	var body := _geo.instance(place, "Clock")
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_geo = walls
	_home.set_wall_clock(hands[0], hands[1])


func _men() -> void:
	var south := Entrance.BLOCK_SOUTH - 0.1 - LOCKER.z / 2
	_lockers(Vector3(25.2, FLOOR, south), Vector3(0.4, 0, 0), 14, 180.0, 11)
	_lockers(Vector3(Entrance.WEST + 0.15 + LOCKER.z / 2, FLOOR, 5.4), Vector3(0, 0, 0.4), 17, 90.0)
	_bench(Vector2(27.0, 11.8), 2.6)
	_bench(Vector2(28.1, 8.0), 3.8, true, true)
	for i in 3:
		_sink(Vector3(27.4 + i * 1.0, FLOOR, Entrance.MEN_NORTH + 0.07), Vector3(0, 0, 1))
	_bin(Vector2(31.1, 5.0), Color(0.2, 0.22, 0.24))
	_box(_white, Vector3(0.07, 0.4, 0.3), 31.4, 1.4, 6.0, 0.0, 0.02)
	# Handtuch auf der Bank, Pfütze vor den Becken
	_box(Geo.material(Color(0.2, 0.42, 0.62), 1.0), Vector3(0.34, 0.03, 0.44), 26.4, 0.48, 11.8, 12.0, 0.012)
	_geo.sheet(stain(Color(0.05, 0.06, 0.07), 0.4), Vector2(1.6, 0.9), Vector3(28.4, FLOOR + 0.004, 5.4), Vector3(-90, 0, 0))
	_solid(Vector3(2.6, 0.9, 0.42), Vector3(28.4, FLOOR + 0.45, Entrance.MEN_NORTH + 0.25))


func _store() -> void:
	_shelf(Vector3(Entrance.WEST + 0.4, FLOOR, 1.7), 5.0, true)
	_shelf(Vector3(28.2, FLOOR, Entrance.STORE_NORTH + 0.3), 3.6, false)
	# Putzwagen, Eimer, Besen
	_box(Geo.paint(Color(0.1, 0.3, 0.55)), Vector3(0.9, 0.1, 0.5), 27.4, 0.18, 3.4, 14.0, 0.02)
	_box(Geo.material(Color(0.85, 0.72, 0.1), 0.6), Vector3(0.38, 0.55, 0.4), 27.2, 0.52, 3.45, 14.0, 0.04)
	_geo.cylinder(Geo.material(Color(0.7, 0.08, 0.06), 0.5), 0.12, 0.26, Vector3(27.65, FLOOR + 0.36, 3.3), Vector3.ZERO, 0.15, 14)
	_geo.rod(_wood, 0.013, Vector3(27.6, FLOOR + 0.3, 3.25), Vector3(27.9, FLOOR + 1.5, 3.0), 8)
	_solid(Vector3(1.0, 0.9, 0.6), Vector3(27.4, FLOOR + 0.45, 3.4))
	for i in 3:
		_box(_card, Vector3(0.5, 0.36, 0.4), 31.0, 0.18 + i * 0.36, -0.7, _dice.randf_range(-8, 8), 0.01)
	_solid(Vector3(0.55, 1.1, 0.5), Vector3(31.0, FLOOR + 0.55, -0.7))


func _women() -> void:
	var north := Entrance.NORTH + 0.11 + LOCKER.z / 2
	_lockers(Vector3(35.6, FLOOR, north), Vector3(0.4, 0, 0), 14, 0.0, 5)
	_bench(Vector2(38.4, -2.8), 3.2, false, true)
	for i in 2:
		_sink(Vector3(38.6 + i, FLOOR, Entrance.WOMEN_SOUTH - 0.07), Vector3(0, 0, -1))
	_solid(Vector3(1.6, 0.9, 0.42), Vector3(39.1, FLOOR + 0.45, Entrance.WOMEN_SOUTH - 0.27))
	_bin(Vector2(41.6, -0.3), Color(0.2, 0.22, 0.24))
	_plant(Vector3(41.55, FLOOR, -4.3), 0.8)


func _toilet() -> void:
	var board := Geo.material(Color(0.35, 0.5, 0.52), 0.5)
	for i in 2:
		var z := 0.92 + i * 1.44
		_box(board, Vector3(1.5, 1.95, 0.03), 41.15, 1.05, z + 0.72)
		_box(board, Vector3(0.03, 1.95, 0.7 if i else 1.36), 40.4, 1.05, z + (0.22 if i else 0.0), 0.0 if i == 0 else 0.0)
		_geo.cylinder(_white, 0.14, 0.4, Vector3(41.4, FLOOR + 0.2, z), Vector3.ZERO, 0.19, 18)
		_geo.cylinder(_white, 0.2, 0.03, Vector3(41.4, FLOOR + 0.415, z), Vector3.ZERO, -1.0, 20)
		_box(_white, Vector3(0.17, 0.36, 0.4), 41.82, 0.62, z, 0.0, 0.02)
	_solid(Vector3(1.6, 1.95, 2.9), Vector3(41.2, FLOOR + 1.0, 1.7))
	for i in 2:
		_sink(Vector3(36.4 + i, FLOOR, Entrance.TOILET_SOUTH - 0.07), Vector3(0, 0, -1))
	_solid(Vector3(1.6, 0.9, 0.42), Vector3(36.9, FLOOR + 0.45, Entrance.TOILET_SOUTH - 0.27))
	_box(_white, Vector3(0.26, 0.3, 0.2), 38.4, 1.3, Entrance.TOILET_SOUTH - 0.17, 0.0, 0.03)
	_bin(Vector2(38.4, 2.85), Color(0.6, 0.62, 0.63))


func _larder() -> void:
	_shelf(Vector3(Entrance.EAST - 0.35, FLOOR, 5.3), 3.4, true)
	_shelf(Vector3(38.2, FLOOR, Entrance.TOILET_SOUTH + 0.32), 4.2, false)
	# Getränkekisten
	for stack in 3:
		for i in 3 - stack:
			_box(Geo.paint([Color(0.1, 0.3, 0.16), Color(0.55, 0.08, 0.05), Color(0.12, 0.2, 0.45)][stack]), Vector3(0.4, 0.28, 0.3), 36.4 + stack * 0.5, 0.145 + i * 0.29, 6.85, _dice.randf_range(-3, 3), 0.02)
	_solid(Vector3(1.5, 0.8, 0.4), Vector3(36.9, FLOOR + 0.4, 6.85))


func _kitchen() -> void:
	var north := Entrance.LARDER_SOUTH + 0.06
	# Herdzeile mit Haube
	_box(_steel, Vector3(4.2, 0.86, 0.65), 38.0, 0.45, north + 0.33, 0.0, 0.01)
	_box(_dark, Vector3(4.2, 0.08, 0.6), 38.0, 0.05, north + 0.3)
	for i in 4:
		_box(_dark, Vector3(0.34, 0.02, 0.24), 36.9 + (i % 2) * 0.42, 0.89, north + 0.2 + (i / 2) * 0.28)
	_box(_dark, Vector3(0.8, 0.4, 0.01), 37.1, 0.48, north + 0.66)
	for i in 3:
		_geo.cylinder(_dark, 0.02, 0.02, Vector3(36.85 + i * 0.22, FLOOR + 0.79, north + 0.67), Vector3(90, 0, 0), -1.0, 10)
	_geo.cylinder(_steel, 0.17, 0.26, Vector3(36.9, FLOOR + 1.03, north + 0.2), Vector3.ZERO, -1.0, 20)
	_geo.cylinder(_steel, 0.13, 0.16, Vector3(37.32, FLOOR + 0.98, north + 0.46), Vector3.ZERO, -1.0, 20)
	_box(_steel, Vector3(1.5, 0.4, 0.8), 37.1, 2.1, north + 0.42, 0.0, 0.02)
	_box(_steel, Vector3(0.4, 0.4, 0.4), 37.1, 2.45, north + 0.25)
	_box(_wood, Vector3(0.45, 0.03, 0.3), 38.5, 0.9, north + 0.36, 8.0, 0.006)
	_geo.box(_steel, Vector3(0.24, 0.002, 0.035), Vector3(38.55, FLOOR + 0.92, north + 0.36), Vector3(0, 25, 0))
	# Kühlschrank
	_box(_white, Vector3(0.75, 1.9, 0.7), 41.3, 0.96, north + 0.37, 0.0, 0.02)
	_box(_dark, Vector3(0.76, 0.012, 0.71), 41.3, 1.3, north + 0.37)
	for y: float in [0.95, 1.5]:
		_box(_steel, Vector3(0.025, 0.3, 0.03), 41.0, y, north + 0.74, 0.0, 0.006)
	for i in 3:
		_box([_red, _leaf, _paper][i], Vector3(0.06 + i * 0.04, 0.06 + i * 0.05, 0.004), 41.2 + i * 0.1, 1.6 - i * 0.12, north + 0.722, 0.0)
	_solid(Vector3(5.0, 1.0, 0.72), Vector3(38.4, FLOOR + 0.5, north + 0.36))
	_solid(Vector3(0.8, 1.9, 0.72), Vector3(41.3, FLOOR + 0.95, north + 0.37))
	# Ausgabe: Stahltheke in der Wandöffnung, Warmhalter, Tabletts
	var counter := Entrance.COUNTER
	_box(_steel, Vector3(2.45, 0.04, 0.8), 39.27, 1.0, counter, 0.0, 0.01)
	for i in 3:
		_box(_dark, Vector3(0.44, 0.02, 0.34), 38.75 + i * 0.5, 1.025, counter - 0.12)
		_box(Geo.material([Color(0.55, 0.3, 0.06), Color(0.2, 0.36, 0.08), Color(0.75, 0.62, 0.35)][i], 0.6), Vector3(0.4, 0.03, 0.29), 38.75 + i * 0.5, 1.035, counter - 0.12, 0.0, 0.01)
	_geo.box(Entrance.clear_glass(), Vector3(1.5, 0.34, 0.01), Vector3(39.25, FLOOR + 1.25, counter + 0.16), Vector3(-18, 0, 0))
	for i in 9:
		_box(Geo.material(Color(0.5, 0.24, 0.12), 0.6), Vector3(0.44, 0.012, 0.32), 38.3, 1.03 + i * 0.016, counter + 0.05, _dice.randf_range(-2, 2), 0.004)
	for i in 7:
		_geo.cylinder(_white, 0.12, 0.012, Vector3(40.15, FLOOR + 1.03 + i * 0.014, counter - 0.1), Vector3.ZERO, -1.0, 18)
	for i in 4:
		_cup(Vector3(40.33 + (i % 2) * 0.1, FLOOR + 1.02, counter - 0.1 + (i / 2) * 0.1))
	for x: float in [38.6, 39.3, 40.0]:
		_geo.rod(_dark, 0.006, Vector3(x, FLOOR + 2.1, counter), Vector3(x, FLOOR + 1.85, counter), 5)
		_geo.cylinder(_red, 0.13, 0.12, Vector3(x, FLOOR + 1.8, counter), Vector3.ZERO, 0.04, 16)


## Automat an der Wand neben der Ausgabe, mit Flaschen oder Riegeln hinter der Scheibe.
func _machine(x: float, tone: Color, snacks: bool) -> void:
	var back := Entrance.COUNTER + 0.07
	var front := back + 0.7
	_box(Geo.paint(tone), Vector3(0.78, 1.85, 0.68), x, 0.93, back + 0.35, 0.0, 0.03)
	_box(Geo.material(Color(0.9, 0.92, 0.85), 0.3, 0.0, 0.55), Vector3(0.5, 1.16, 0.008), x - 0.09, 1.18, front - 0.008)
	var tones := [Color(0.7, 0.1, 0.05), Color(0.1, 0.35, 0.6), Color(0.85, 0.55, 0.05), Color(0.12, 0.45, 0.2)]
	for row in 5:
		_box(_steel, Vector3(0.5, 0.012, 0.03), x - 0.09, 0.68 + row * 0.22, front + 0.004)
		for i in 5:
			var tone_here := Geo.material(tones[(row * 2 + i / 2) % 4], 0.4)
			_box(tone_here, Vector3(0.075, 0.1, 0.02) if snacks else Vector3(0.055, 0.17, 0.02), x - 0.29 + i * 0.1, 0.735 + row * 0.22 + (0.0 if snacks else 0.03), front + 0.006, 0.0, 0.004)
	_box(_dark, Vector3(0.13, 0.32, 0.012), x + 0.28, 1.3, front, 0.0, 0.004)
	_box(Geo.material(Color(0.3, 0.9, 0.5), 0.4, 0.0, 1.2), Vector3(0.09, 0.04, 0.004), x + 0.28, 1.4, front + 0.008)
	_box(_dark, Vector3(0.5, 0.16, 0.02), x - 0.09, 0.42, front, 0.0, 0.006)
	_solid(Vector3(0.8, 1.85, 0.7), Vector3(x, FLOOR + 0.93, back + 0.35))


func _canteen() -> void:
	for x: float in [36.9, 39.6]:
		for z: float in [13.3, 15.1, 16.9]:
			_table(Vector2(x, z))
	var west := Entrance.HALLWAY_EAST + 0.07
	# Kaffeemaschine auf einem Schrank, daneben Automat
	_box(_wood, Vector3(0.5, 0.9, 1.1), west + 0.27, 0.45, 16.55, 0.0, 0.01)
	_box(_dark, Vector3(0.36, 0.4, 0.34), west + 0.26, 1.1, 16.35, 0.0, 0.03)
	_box(_steel, Vector3(0.12, 0.02, 0.24), west + 0.42, 0.95, 16.35)
	_box(Geo.material(Color(0.9, 0.3, 0.1), 0.4, 0.0, 1.5), Vector3(0.004, 0.02, 0.05), west + 0.442, 1.24, 16.40)
	for i in 3:
		_cup(Vector3(west + 0.2 + (i % 2) * 0.12, FLOOR + 0.9, 16.75 + i * 0.09))
	_geo.sheet(stain(Color(0.12, 0.06, 0.02), 0.55), Vector2(0.3, 0.24), Vector3(west + 0.35, FLOOR + 0.904, 16.65), Vector3(-90, 0, 0))
	_solid(Vector3(0.55, 0.95, 1.15), Vector3(west + 0.27, FLOOR + 0.47, 16.55))
	_machine(35.42, Color(0.12, 0.2, 0.32), false)
	_machine(36.24, Color(0.5, 0.08, 0.07), true)
	_board(west, 12.1, 1.4, 1.0)
	_bin(Vector2(41.6, 11.3), Color(0.15, 0.32, 0.2))
	_plant(Vector3(41.5, FLOOR, 17.5), 1.0)


func _passage() -> void:
	# Letzter Blick vor dem Lager: Hinweis auf Weste und Schuhe, Gummimatte
	_geo.box(Geo.material(Color(0.07, 0.07, 0.075), 1.0), Vector3(1.8, 0.012, 2.2), Vector3(25.7, 0.006, Entrance.HALL_DOOR))
	# Gelbe Kante an der Öffnung: Hier hören die Fahrwege auf, die Laibung ist angestoßen.
	var yellow := Wear.lacquer(Color(1.0, 0.72, 0.03), 0.6)
	var edge := Hall.EAST_OPENING.x / 2
	_geo.box(yellow, Vector3(0.12, 0.004, edge * 2), Vector3(Hall.EAST + 0.1, 0.003, Entrance.HALL_DOOR))
	for side: float in [-1.0, 1.0]:
		_geo.box(yellow, Vector3(0.46, 1.1, 0.02), Vector3(Hall.EAST + 0.22, 0.55, Entrance.HALL_DOOR + side * (edge - 0.01)))
		_geo.box(_white, Vector3(0.46, Hall.EAST_OPENING.y - 1.1, 0.016), Vector3(Hall.EAST + 0.22, (Hall.EAST_OPENING.y + 1.1) / 2, Entrance.HALL_DOOR + side * (edge - 0.008)))
	_geo.box(_white, Vector3(0.46, 0.02, edge * 2), Vector3(Hall.EAST + 0.22, Hall.EAST_OPENING.y - 0.01, Entrance.HALL_DOOR))
	var wall := Entrance.NORTH + 0.1
	_geo.box(Geo.paint(Color(0.03, 0.22, 0.6)), Vector3(0.5, 0.5, 0.012), Vector3(27.0, 1.75, wall + 0.008), Vector3.ZERO, 0.004)
	_geo.box(_white, Vector3(0.2, 0.26, 0.004), Vector3(27.0, 1.74, wall + 0.016))
	_geo.box(Geo.paint(Color(1.0, 0.4, 0.02)), Vector3(0.18, 0.24, 0.005), Vector3(27.0, 1.74, wall + 0.018))
	for x: float in [-0.045, 0.045]:
		_geo.box(_white, Vector3(0.022, 0.24, 0.006), Vector3(27.0 + x, 1.74, wall + 0.019))


## Schmutzfang mit Metallrand, in der Mitte grau getreten.
func _mat(at: Vector2, size: Vector2) -> void:
	_box(_steel, Vector3(size.x + 0.05, 0.008, size.y + 0.05), at.x, 0.004, at.y)
	_box(Geo.material(Color(0.05, 0.053, 0.057), 1.0), Vector3(size.x, 0.012, size.y), at.x, 0.006, at.y)
	for i in int(size.x / 0.12):
		_box(_dark, Vector3(0.05, 0.004, size.y - 0.04), at.x - size.x / 2 + 0.08 + i * 0.12, 0.013, at.y)
	_geo.sheet(stain(Color(0.3, 0.27, 0.22), 0.55), size * 0.95, Vector3(at.x, FLOOR + 0.017, at.y), Vector3(-90, 0, 0))


## Schuhspuren von einer Stelle zur anderen, die mit jedem Schritt schwächer werden.
func _prints(from: Vector2, to: Vector2, steps: int) -> void:
	var way := (to - from).normalized()
	var turn := rad_to_deg(atan2(-way.x, -way.y))
	for i in steps:
		var fade := ceili(3.0 * (1.0 - float(i) / steps)) / 3.0
		var at := from.lerp(to, float(i) / maxi(steps - 1, 1)) + way.orthogonal() * (0.09 if i % 2 else -0.09) + Vector2(_dice.randf_range(-0.04, 0.04), _dice.randf_range(-0.05, 0.05))
		_geo.sheet(sole(0.5 * fade), Vector2(0.11, 0.29), Vector3(at.x, FLOOR + 0.0045, at.y), Vector3(-90, turn + _dice.randf_range(-9, 9), 0))


## Abdruck einer Arbeitsschuhsohle: Ballen und Absatz mit Querrillen.
static func sole(strength: float) -> StandardMaterial3D:
	var key := ["sole", strength]
	if not _made.has(key):
		var image := Image.create(48, 128, false, Image.FORMAT_RGBA8)
		for y in 128:
			for x in 48:
				var ball := Vector2((x - 24.0) / 21.0, (y - 42.0) / 40.0).length()
				var heel := Vector2((x - 24.0) / 16.0, (y - 107.0) / 19.0).length()
				var inside := 1.0 - smoothstep(0.86, 1.0, minf(ball, heel))
				var groove := 0.25 if posmod(y + absi(x - 24) / 3, 11) < 4 else 1.0
				image.set_pixel(x, y, Color(1, 1, 1, inside * groove * strength))
		image.generate_mipmaps()
		var look := StandardMaterial3D.new()
		look.albedo_color = Color(0.1, 0.085, 0.065)
		look.albedo_texture = ImageTexture.create_from_image(image)
		look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		look.roughness = 1.0
		_made[key] = look
	return _made[key]


## Holzbank an der Wand, längs z.
func _seat(at: Vector2, length: float, turned := false) -> void:
	var turn := 90.0 if turned else 0.0
	var way := Vector3(1, 0, 0) if turned else Vector3(0, 0, 1)
	var center := Vector3(at.x, FLOOR, at.y)
	_geo.box(_wood, Vector3(0.4, 0.045, length), center + Vector3.UP * 0.45, Vector3(0, turn, 0), 0.012)
	for side: float in [-1.0, 1.0]:
		_geo.box(_dark, Vector3(0.34, 0.43, 0.045), center + way * side * (length / 2 - 0.2) + Vector3.UP * 0.215, Vector3(0, turn, 0))
	_solid(Vector3(length, 0.48, 0.42) if turned else Vector3(0.42, 0.48, length), center + Vector3.UP * 0.24)


## Aushang mit Überschrift und grauen Zeilen, leicht schief. plan: mit Grundriss statt Text.
func _notice(at: Vector3, yaw: float, size: Vector2, title: String, tone: Color, plan := false) -> void:
	var tilt := _dice.randf_range(-1.6, 1.6)
	var basis := Basis.from_euler(Vector3(0, deg_to_rad(yaw), 0)) * Basis(Vector3.BACK, deg_to_rad(tilt))
	var turn := Vector3(0, yaw, tilt)
	var put := func(x: float, y: float, z: float) -> Vector3: return Vector3(at.x, FLOOR + at.y, at.z) + basis * Vector3(x, y, z)
	_geo.box(_paper_white, Vector3(size.x, size.y, 0.004), put.call(0, 0, 0.003), turn)
	_geo.box(Geo.material(tone, 0.8), Vector3(size.x - 0.02, 0.068, 0.001), put.call(0, size.y / 2 - 0.042, 0.0055), turn)
	var label := Geo.sign_text(_home.inside(), title, put.call(0, size.y / 2 - 0.042, 0.0072), Lettering.NOTICE, Color.WHITE)
	label.basis = basis
	label.layers = Layers.INDOOR
	var ink := Geo.material(Color(0.32, 0.33, 0.35), 0.9)
	var low := size.y - 0.12
	if plan:
		var red := Geo.material(Color(0.75, 0.06, 0.04), 0.8)
		for line: Array in [[0, 0, 0.9, 0.012], [0, -0.45, 0.9, 0.012], [-0.45, -0.22, 0.012, 0.9], [0.45, -0.22, 0.012, 0.9], [-0.1, -0.22, 0.012, 0.9], [0.17, -0.3, 0.55, 0.012]]:
			var wide: float = line[2] * size.x if line[2] > 0.1 else 0.004
			var tall: float = line[3] * low / 2 if line[3] > 0.1 else 0.004
			_geo.box(ink, Vector3(wide, tall, 0.001), put.call(line[0] * size.x, line[1] * low + low / 2 - 0.035, 0.0055), turn)
		_geo.box(Geo.material(Color(0.02, 0.5, 0.26), 0.8), Vector3(size.x * 0.3, 0.007, 0.001), put.call(-size.x * 0.27, 0.0, 0.0056), turn)
		_geo.sphere(red, 0.008, put.call(-size.x * 0.1, 0.0, 0.0056), Vector3(1, 1, 0.2), 10)
	else:
		for i in int(low / 0.032):
			if i % 4 != 3:
				_geo.box(ink, Vector3(size.x * _dice.randf_range(0.5, 0.8), 0.007, 0.001), put.call(-size.x * 0.03, size.y / 2 - 0.105 - i * 0.032, 0.0052), turn)
	for side: float in [-1.0, 1.0]:
		_geo.box(_tape, Vector3(0.05, 0.018, 0.001), put.call(side * (size.x / 2 - 0.012), size.y / 2 - 0.01, 0.0062), turn + Vector3(0, 0, side * -40.0))


## Foyer: Schmutzfang, Bank, Wegweiser, Anmeldung und das große Schild. Links in den Flur, rechts in den Bürotrakt.
func _foyer() -> void:
	var area := Entrance.FOYER
	var west := area.position.x + 0.07
	var east := area.end.x - 0.06
	var navy := Color(0.1, 0.16, 0.26)
	Geo.sign_text(_home.inside(), "NORDHUB", Vector3(east - 0.012, FLOOR + 1.95, 19.9), Lettering.HALL, navy, -90.0).layers = Layers.INDOOR
	_box(Geo.paint(Site.color("wall")), Vector3(0.012, 0.07, 2.5), east - 0.006, 1.62, 19.9)
	_seat(Vector2(33.6, area.end.y - 0.36), 1.7, true)
	_reception(Vector2(36.0, 19.2))
	_plant(Vector3(area.position.x + 0.45, FLOOR, 21.3), 1.3)
	_plant(Vector3(37.0, FLOOR, 20.6), 0.9)
	# Wegweiser über den Durchgängen
	var blue := Geo.paint(Site.color("sign"))
	var middle := (Entrance.HALLWAY_WEST + Entrance.HALLWAY_EAST) / 2
	_box(blue, Vector3(1.5, 0.24, 0.014), middle, 2.6, Entrance.SOUTH + 0.08, 0.0, 0.003)
	Geo.sign_text(_home.inside(), "Kantine · Lager", Vector3(middle, FLOOR + 2.6, Entrance.SOUTH + 0.092), Lettering.RACK, Color.WHITE).layers = Layers.INDOOR
	_box(blue, Vector3(1.35, 0.24, 0.014), Entrance.OFFICE_DOOR, 2.3, area.end.y - 0.108, 0.0, 0.003)
	Geo.sign_text(_home.inside(), "VERWALTUNG", Vector3(Entrance.OFFICE_DOOR, FLOOR + 2.3, area.end.y - 0.12), Lettering.RACK, Color.WHITE, 180.0).layers = Layers.INDOOR
	_mat(Vector2(Entrance.OFFICE_DOOR, 21.2), Vector2(1.2, 0.8))
	_notice(Vector3(west, 1.6, 18.45), 90.0, Vector2(0.4, 0.52), "BESUCHER", Color(0.1, 0.25, 0.5))


## Anmeldung: Tresen mit Klingel, Besucherbuch und Bildschirm. Der Stuhl dahinter ist meistens leer.
func _reception(at: Vector2) -> void:
	var front := Wear.wood(Color(0.62, 0.47, 0.33), 0.8)
	_box(front, Vector3(0.09, 1.04, 1.5), at.x - 0.2, 0.52, at.y, 0.0, 0.006)
	_box(_white, Vector3(0.4, 0.035, 1.6), at.x - 0.12, 1.06, at.y, 0.0, 0.01)
	_box(_wood, Vector3(0.6, 0.035, 1.5), at.x + 0.2, 0.74, at.y, 0.0, 0.008)
	for side: float in [-0.73, 0.73]:
		_box(front, Vector3(0.62, 0.74, 0.04), at.x + 0.18, 0.37, at.y + side)
	_box(_dark, Vector3(0.09, 0.09, 1.5), at.x - 0.2, 0.045, at.y)
	_solid(Vector3(0.8, 1.08, 1.6), Vector3(at.x + 0.12, FLOOR + 0.54, at.y))
	_box(Geo.paint(Site.color("sign")), Vector3(0.01, 0.2, 1.2), at.x - 0.25, 0.82, at.y)
	Geo.sign_text(_home.inside(), "ANMELDUNG", Vector3(at.x - 0.257, FLOOR + 0.82, at.y), Lettering.RACK, Color.WHITE, -90.0).layers = Layers.INDOOR
	# Klingel, Buch mit Stift, Bildschirm, Becher
	_geo.cylinder(_dark, 0.045, 0.012, Vector3(at.x - 0.16, FLOOR + 1.084, at.y + 0.5), Vector3.ZERO, -1.0, 16)
	_geo.sphere(_steel, 0.038, Vector3(at.x - 0.16, FLOOR + 1.092, at.y + 0.5), Vector3(1, 0.7, 1), 16)
	_box(_paper, Vector3(0.24, 0.014, 0.34), at.x - 0.14, 1.085, at.y - 0.1, 6.0)
	_geo.rod(_dark, 0.004, Vector3(at.x - 0.2, FLOOR + 1.097, at.y - 0.12), Vector3(at.x - 0.08, FLOOR + 1.097, at.y - 0.05), 6)
	_box(_dark, Vector3(0.03, 0.32, 0.5), at.x + 0.12, 1.03, at.y - 0.45, 12.0, 0.006)
	_box(_dark, Vector3(0.14, 0.02, 0.2), at.x + 0.14, 0.765, at.y - 0.45, 12.0)
	_cup(Vector3(at.x + 0.3, FLOOR + 0.757, at.y + 0.3))
	_box(_paper, Vector3(0.21, 0.03, 0.29), at.x + 0.24, 0.77, at.y + 0.5, -14.0)
	_chair(Vector2(at.x + 0.78, at.y - 0.1), 70.0)


## Empfang und Schreibtische des Bürotrakts, nur durch die Glastür und die Fenster zu sehen.
func _wing() -> void:
	var area := Entrance.WING
	_box(_white, Vector3(1.9, 1.05, 0.7), 39.2, 0.53, area.position.y + 2.1, 0.0, 0.03)
	_box(_wood, Vector3(2.06, 0.05, 0.86), 39.2, 1.08, area.position.y + 2.1, 0.0, 0.012)
	_box(_dark, Vector3(0.54, 0.34, 0.03), 39.4, 1.36, area.position.y + 2.2, 6.0, 0.008)
	_plant(Vector3(38.6, FLOOR + 1.1, area.position.y + 2.1), 0.5)
	var screen := Geo.material(Color(0.2, 0.4, 0.55), 0.3, 0.0, 0.9)
	for x: float in [37.9, 39.7]:
		for z: float in [26.2, 27.9]:
			_box(_wood, Vector3(1.4, 0.04, 0.7), x, 0.73, z, 0.0, 0.01)
			for side: float in [-0.65, 0.65]:
				_box(_steel, Vector3(0.04, 0.72, 0.6), x + side, 0.36, z)
			_box(_dark, Vector3(0.56, 0.34, 0.03), x, 1.05, z + 0.2, 0.0, 0.006)
			_box(screen, Vector3(0.52, 0.3, 0.004), x, 1.05, z + 0.183)
			_box(_dark, Vector3(0.05, 0.16, 0.05), x, 0.83, z + 0.22)
			_box(_dark, Vector3(0.44, 0.07, 0.42), x + 0.1, 0.46, z - 0.62, 12.0, 0.02)
			_box(_dark, Vector3(0.42, 0.5, 0.06), x + 0.14, 0.82, z - 0.82, 12.0, 0.02)
			_box(_paper, Vector3(0.21, 0.01, 0.29), x + 0.45, 0.755, z, 14.0)
	_box(_wood, Vector3(0.95, 2.05, 0.05), 36.6, 1.02, area.end.y - 0.07)
	_plant(Vector3(35.9, FLOOR, area.end.y - 0.6), 1.5)
	_shelf(Vector3(41.75, FLOOR, 23.8), 1.4, true)


## Kleine Schilder über oder neben den Türen.
func _signs() -> void:
	var west := Entrance.HALLWAY_WEST + 0.075
	var east := Entrance.HALLWAY_EAST - 0.075
	for entry: Array in [["BÜRO", west, Office.DOOR], ["HERREN", west, Entrance.MEN_DOOR], ["LAGERRAUM", west, Entrance.STORE_DOOR], ["DAMEN", east, Entrance.WOMEN_DOOR],
			["WC", east, Entrance.TOILET_DOOR], ["VORRAT", east, Entrance.LARDER_DOOR], ["KÜCHE", east, Entrance.KITCHEN_DOOR], ["KANTINE", east, Entrance.CANTEEN_DOOR]]:
		var out := 1.0 if entry[1] == west else -1.0
		var wide: float = 0.24 + (entry[0] as String).length() * 0.088
		_box(Geo.paint(Site.color("sign")), Vector3(0.014, 0.2, wide), entry[1] + out * 0.007, 2.36, entry[2], 0.0, 0.003)
		Geo.sign_text(_home.inside(), entry[0], Vector3(entry[1] + out * 0.018, FLOOR + 2.36, entry[2]), Lettering.RACK, Color.WHITE, out * 90.0).layers = Layers.INDOOR
	# Wegweiser am Ende des Flurs: Links geht es ins Lager.
	_box(Geo.paint(Color(0.02, 0.45, 0.24)), Vector3(0.95, 0.22, 0.014), 32.6, 2.1, Entrance.NORTH + 0.108, 0.0, 0.003)
	Geo.sign_text(_home.inside(), "‹  LAGER", Vector3(32.6, FLOOR + 2.1, Entrance.NORTH + 0.12), Lettering.RACK, Color.WHITE).layers = Layers.INDOOR
