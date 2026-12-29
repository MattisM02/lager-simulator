class_name Office
extends RefCounted
## Das Büro des Chefs über Umkleide und Lagerraum: Treppe vom Flur hinauf, Fensterfront über die ganze Halle,
## Schreibtisch für die Planung, Tafel für die Ausbauten. Blendet von oben gesehen mit dem Dach aus.

const FLOOR := 3.95
const CEILING := 6.8
## Außen gehört es zur Halle: gleiche Höhe, gleiche Haut, gleiches Fensterband.
const ROOF := Hall.HEIGHT
const NORTH := Entrance.PASSAGE_SOUTH
const SOUTH := 9.0
const WEST := Entrance.WEST
const EAST := Entrance.HALLWAY_WEST
## Treppenauge an der Nordwand: Von der Tür im Flur geht es nach Westen hinauf.
const WELL := Entrance.STORE_NORTH
const DOOR := -1.9
const STAIR_FOOT := 31.1
const STAIR_TOP := 26.3
## Wo die Decke darunter offen ist, damit man sich nicht den Kopf stößt.
const HEADROOM := 30.9
const GLASS := Hall.OFFICE_GLASS
## Hier steht man am Schreibtisch, an der Tafel und oben an der Treppe.
const DESK := Vector3(26.5, FLOOR, 3.6)
const BOARD := Vector3(30.6, FLOOR, 3.4)
## Vor dem Funkgerät am linken Ende des Schreibtischs, und die Mitte des Sideboards mit den Andenken.
const RADIO := Vector3(26.3, FLOOR, 5.3)
const TROPHIES := Vector3(28.8, FLOOR, WELL + 0.36)
const LANDING := Vector3(25.4, FLOOR, -1.9)

var _home: Entrance
var _up: Node3D
var _geo := Geo.new()
var _dark := Geo.material(Color(0.07, 0.075, 0.085), 0.5)
var _steel := Geo.material(Color(0.62, 0.64, 0.66), 0.35, 0.8)
var _white := Geo.material(Color(0.88, 0.88, 0.86), 0.5)
var _wood := Geo.textured("wood", Color(0.75, 0.62, 0.47), 0.9)


func _init(home: Entrance) -> void:
	_home = home
	_up = home.upper


static func on_stairs(at: Vector3) -> bool:
	return at.x > STAIR_TOP and at.x < STAIR_FOOT and at.z > NORTH and at.z < WELL and at.y > Entrance.FLOOR + 0.1 and at.y < FLOOR


static func covers(at: Vector3) -> bool:
	return at.y > Entrance.ROOF and at.y < ROOF and at.x > WEST - 0.1 and at.x < EAST + 0.1 and at.z > NORTH - 0.1 and at.z < SOUTH + 0.1


func build() -> void:
	_shell()
	_stairs()
	_desk()
	_board()
	_corner()
	_sideboard()
	var things := _geo.instance(_up, "Things", true)
	_home._fade(things, Layers.INDOOR)
	_lamps()


func _shell() -> void:
	var plaster := Geo.textured("concrete", Color(0.92, 0.91, 0.87), 0.35, 1.0, 0.0, true)
	var dado := Geo.textured("concrete", Color(0.42, 0.53, 0.56), 0.35, 0.7, 0.0, true)
	var bands := [[FLOOR + 0.12, dado], [CEILING, plaster]]
	var inner := Entrance.Wall.new()
	var front := [[GLASS.position.x, GLASS.end.x, GLASS.position.y, GLASS.end.y]]
	const SILL := 4.72
	const LINTEL := 5.85
	var south := [[25.4, 30.6, SILL, LINTEL]]
	var east := [[4.6, 8.4, SILL, LINTEL]]
	inner.add(bands, false, Vector2(NORTH, SOUTH), WEST + 0.05, 0.12, Entrance.CEILING, front)
	inner.add(bands, true, Vector2(WEST, EAST), NORTH, 0.12, Entrance.CEILING)
	inner.add(bands, true, Vector2(WEST, EAST), SOUTH - 0.05, 0.1, FLOOR, south)
	inner.add(bands, false, Vector2(NORTH, SOUTH), EAST - 0.05, 0.1, Entrance.CEILING, east)
	_home._fade(inner.high.instance(_up, "Walls"), Layers.INDOOR)

	var skin := [[ROOF, Hall.facade(ROOF)]]
	var outer := Entrance.Wall.new()
	outer.add(skin, true, Vector2(WEST - 0.1, EAST + 0.1), NORTH - 0.07, 0.1, Entrance.ROOF - 0.1)
	outer.add(skin, true, Vector2(WEST - 0.1, EAST + 0.1), SOUTH + 0.05, 0.1, Entrance.ROOF - 0.1, south)
	outer.add(skin, false, Vector2(NORTH, SOUTH), EAST + 0.05, 0.1, Entrance.ROOF - 0.1, east)
	var frame := Geo.material(Color(0.16, 0.17, 0.18), 0.4, 0.6)
	for hole: Array in south:
		_home._window(outer, frame, _white, hole, true, SOUTH)
	for hole: Array in east:
		_home._window(outer, frame, _white, hole, false, EAST)
	outer.high.box(Geo.paint(Site.color("wall")), Vector3(EAST - WEST + 0.3, 0.24, 0.14), Vector3((EAST + WEST) / 2, ROOF - 0.1, SOUTH + 0.06))
	outer.high.box(Geo.paint(Site.color("wall")), Vector3(0.14, 0.24, SOUTH - NORTH + 0.2), Vector3(EAST + 0.06, ROOF - 0.1, (SOUTH + NORTH) / 2))
	outer.high.box(Geo.textured("concrete", Color(0.5, 0.49, 0.46), 1.4, 1.0, 0.0, true), Vector3(EAST - WEST, 0.08, SOUTH - NORTH), Vector3((EAST + WEST) / 2, ROOF - 0.04, (SOUTH + NORTH) / 2))
	outer.low.instance(_up, "SkinLow").layers = Layers.OUTDOOR
	_home._fade(outer.high.instance(_up, "Skin"), Layers.OUTDOOR)

	# Fensterfront: vier große Scheiben mit schmalen Stegen, unten ein Sims, auf den man sich stützt.
	var geo := Geo.new()
	var pane := Entrance.clear_glass().duplicate() as StandardMaterial3D
	# Hier zählt der Blick: fast ohne Schleier
	pane.albedo_color.a = 0.05
	pane.metallic_specular = 0.25
	var x := Hall.EAST + 0.15
	var middle := GLASS.get_center()
	geo.box(pane, Vector3(0.012, GLASS.size.y, GLASS.size.x), Vector3(x, middle.y, middle.x))
	for i in 5:
		geo.box(frame, Vector3(0.12, GLASS.size.y, 0.07), Vector3(x, middle.y, GLASS.position.x + 0.035 + i * (GLASS.size.x - 0.07) / 4))
	for y: float in [GLASS.position.y + 0.035, GLASS.end.y - 0.035]:
		geo.box(frame, Vector3(0.12, 0.07, GLASS.size.x), Vector3(x, y, middle.x))
	geo.box(_wood, Vector3(0.36, 0.04, GLASS.size.x), Vector3(WEST + 0.03, GLASS.position.y + 0.01, middle.x), Vector3.ZERO, 0.008)
	# Laibung in der Hallenwand
	for y: float in [GLASS.position.y - 0.01, GLASS.end.y + 0.01]:
		geo.box(_white, Vector3(0.5, 0.03, GLASS.size.x), Vector3(x + 0.05, y - 0.02, middle.x))
	for z: float in [GLASS.position.x, GLASS.end.x]:
		geo.box(_white, Vector3(0.5, GLASS.size.y, 0.03), Vector3(x + 0.05, middle.y, z))

	var carpet := Geo.textured("floor", Color(0.36, 0.4, 0.44), 0.8, 1.0, 0.0, true)
	var size := Vector3(EAST - WEST, 0.1, SOUTH - WELL)
	geo.box(carpet, size, Vector3((EAST + WEST) / 2, FLOOR - 0.05, (SOUTH + WELL) / 2))
	geo.box(carpet, Vector3(STAIR_TOP - WEST, 0.1, WELL - NORTH), Vector3((STAIR_TOP + WEST) / 2, FLOOR - 0.05, (WELL + NORTH) / 2))
	geo.sheet(Rooms.stain(Color(0.08, 0.08, 0.08), 0.35), Vector2(1.4, 4.0), Vector3(25.5, FLOOR + 0.003, 1.2), Vector3(-90, 0, 0))
	# Kante des Treppenauges
	geo.box(_white, Vector3(EAST - STAIR_TOP, FLOOR - Entrance.CEILING, 0.05), Vector3((EAST + STAIR_TOP) / 2, (FLOOR + Entrance.CEILING) / 2, WELL - 0.03))
	geo.box(_white, Vector3(0.05, FLOOR - Entrance.CEILING, WELL - NORTH), Vector3(STAIR_TOP + 0.02, (FLOOR + Entrance.CEILING) / 2 - 0.02, (WELL + NORTH) / 2))
	geo.box(Rooms.tiles(Color(0.86, 0.86, 0.83), 1.6), Vector3(EAST - WEST, 0.08, SOUTH - NORTH), Vector3((EAST + WEST) / 2, CEILING + 0.04, (SOUTH + NORTH) / 2))
	_home._fade(geo.instance(_up, "Front"), Layers.INDOOR)

	_home._solid(Vector3(EAST - WEST, FLOOR - Entrance.CEILING, SOUTH - WELL), Vector3((EAST + WEST) / 2, (FLOOR + Entrance.CEILING) / 2, (SOUTH + WELL) / 2))
	_home._solid(Vector3(STAIR_TOP - WEST, FLOOR - Entrance.CEILING, WELL - NORTH), Vector3((STAIR_TOP + WEST) / 2, (FLOOR + Entrance.CEILING) / 2, (WELL + NORTH) / 2))
	var tall := ROOF - Entrance.CEILING
	for z: float in [NORTH, SOUTH]:
		_home._solid(Vector3(EAST - WEST, tall, 0.16), Vector3((EAST + WEST) / 2, Entrance.CEILING + tall / 2, z))
	_home._solid(Vector3(0.16, tall, SOUTH - NORTH), Vector3(EAST, Entrance.CEILING + tall / 2, (SOUTH + NORTH) / 2))
	_home._solid(Vector3(EAST - WEST, 0.2, SOUTH - NORTH), Vector3((EAST + WEST) / 2, ROOF - 0.1, (SOUTH + NORTH) / 2))


func _stairs() -> void:
	const STEPS := 16
	var stone := Geo.textured("concrete", Color(0.66, 0.66, 0.64), 0.5, 1.0, 0.0, true)
	var yellow := Geo.paint(Color(1.0, 0.72, 0.03))
	var geo := Geo.new()
	var run := (STAIR_FOOT - STAIR_TOP) / STEPS
	var rise := (FLOOR - Entrance.FLOOR) / STEPS
	var middle := (NORTH + WELL) / 2
	var wide := WELL - NORTH - 0.14
	for i in STEPS:
		var top := Entrance.FLOOR + rise * (i + 1)
		var x := STAIR_FOOT - (i + 0.5) * run
		geo.box(stone, Vector3(run + 0.02, 0.05, wide), Vector3(x, top - 0.027, middle))
		geo.box(_dark, Vector3(0.015, rise, wide), Vector3(x + run / 2 - 0.01, top - rise / 2 - 0.02, middle))
		geo.box(yellow, Vector3(0.04, 0.004, wide), Vector3(x + run / 2 - 0.02, top, middle))
	_home._ramp(Vector3(STAIR_TOP, FLOOR, middle), Vector3(STAIR_FOOT, Entrance.FLOOR, middle), wide)
	# Handlauf an der Wand, oben ein Geländer um das Auge
	geo.rod(_steel, 0.022, Vector3(STAIR_FOOT, Entrance.FLOOR + 0.95, NORTH + 0.14), Vector3(STAIR_TOP, FLOOR + 0.95, NORTH + 0.14), 10)
	for y: float in [0.5, 1.0]:
		geo.rod(_steel, 0.022, Vector3(STAIR_TOP, FLOOR + y, WELL + 0.06), Vector3(EAST - 0.1, FLOOR + y, WELL + 0.06), 10)
	for i in 5:
		var x := lerpf(STAIR_TOP, EAST - 0.15, i / 4.0)
		geo.rod(_steel, 0.022, Vector3(x, FLOOR, WELL + 0.06), Vector3(x, FLOOR + 1.0, WELL + 0.06), 10)
	_home._solid(Vector3(EAST - STAIR_TOP, 1.1, 0.08), Vector3((EAST + STAIR_TOP) / 2, FLOOR + 0.55, WELL + 0.06))
	_home._fade(geo.instance(_up, "Stairs"), Layers.INDOOR)


func _box(mat: Material, size: Vector3, x: float, y: float, z: float, turn := 0.0, bevel := 0.0) -> void:
	_geo.box(mat, size, Vector3(x, FLOOR + y, z), Vector3(0, turn, 0), bevel)


## Großer Schreibtisch quer vor dem Fenster: Man sitzt mit Blick in die Halle.
func _desk() -> void:
	var x := DESK.x - 0.95
	var z := DESK.z
	_box(_wood, Vector3(0.95, 0.05, 2.6), x, 0.74, z, 0.0, 0.012)
	for side: float in [-1.0, 1.0]:
		_box(_dark, Vector3(0.8, 0.7, 0.05), x, 0.36, z + side * 1.2)
	_box(_dark, Vector3(0.03, 0.4, 2.3), x - 0.4, 0.5, z)
	var screen := Geo.material(Color(0.07, 0.13, 0.19), 0.3, 0.0, 0.8)
	var line := Geo.material(Color(0.95, 0.62, 0.08), 0.4, 0.0, 1.3)
	var green := Geo.material(Color(0.25, 0.75, 0.4), 0.4, 0.0, 1.1)
	# Zwei flache Bildschirme: Hallenplan und Zahlen. Niedrig genug, dass man darüber hinwegsieht.
	for side: float in [-1.0, 1.0]:
		var turn := side * 14.0
		var at := z + side * 0.42
		_box(_dark, Vector3(0.03, 0.36, 0.7), x - 0.22, 1.0, at, turn, 0.006)
		_box(screen, Vector3(0.004, 0.32, 0.66), x - 0.203, 1.0, at, turn)
		_box(_dark, Vector3(0.18, 0.015, 0.24), x - 0.24, 0.775, at)
		_box(_dark, Vector3(0.03, 0.1, 0.05), x - 0.24, 0.82, at)
		for i in 5:
			var tall := 0.05 + 0.04 * ((i * 7) % 5)
			if side > 0.0:
				_box(green if i % 2 else line, Vector3(0.003, tall, 0.06), x - 0.199, 0.87 + tall / 2, at + (i - 2) * 0.1, 0.0)
			else:
				_box(line if i == 2 else green, Vector3(0.003, 0.08, 0.05), x - 0.199, 0.95 + 0.11 * (i % 2), at + (i - 2) * 0.1, 0.0)
	_box(_dark, Vector3(0.15, 0.02, 0.44), x + 0.14, 0.775, z)
	_box(_dark, Vector3(0.11, 0.025, 0.06), x + 0.14, 0.777, z + 0.34, 0.0, 0.01)
	_box(_white, Vector3(0.21, 0.012, 0.3), x + 0.1, 0.772, z - 0.75, 12.0)
	_box(_white, Vector3(0.21, 0.012, 0.3), x + 0.06, 0.784, z - 0.78, -5.0)
	_geo.cylinder(Geo.paint(Color(0.75, 0.2, 0.1)), 0.04, 0.09, Vector3(x + 0.2, FLOOR + 0.81, z + 0.8), Vector3.ZERO, -1.0, 16)
	_geo.sheet(Rooms.stain(Color(0.12, 0.06, 0.02), 0.5), Vector2(0.14, 0.14), Vector3(x + 0.3, FLOOR + 0.767, z + 0.62), Vector3(-90, 0, 0))
	# Funkgerät in der Ladeschale
	_box(_dark, Vector3(0.09, 0.05, 0.09), x - 0.1, 0.79, z + 1.08, 0.0, 0.01)
	_box(_dark, Vector3(0.04, 0.16, 0.06), x - 0.1, 0.88, z + 1.08, 0.0, 0.008)
	_geo.rod(_dark, 0.006, Vector3(x - 0.1, FLOOR + 0.95, z + 1.1), Vector3(x - 0.1, FLOOR + 1.08, z + 1.1), 6)
	_home._solid(Vector3(0.95, 1.1, 2.6), Vector3(x, FLOOR + 0.55, z))
	# Drehstuhl, beiseitegeschoben
	var chair := Vector3(DESK.x + 0.35, FLOOR, z + 1.15)
	_geo.cylinder(_dark, 0.03, 0.4, chair + Vector3.UP * 0.26, Vector3.ZERO, -1.0, 10)
	for i in 5:
		var out := Vector3(0.28, 0, 0).rotated(Vector3.UP, i * TAU / 5)
		_geo.rod(_dark, 0.018, chair + Vector3.UP * 0.09, chair + out + Vector3.UP * 0.06, 8)
		_geo.sphere(_dark, 0.03, chair + out + Vector3.UP * 0.03, Vector3.ONE, 8)
	_box(_dark, Vector3(0.48, 0.08, 0.48), chair.x, 0.48, chair.z, 25.0, 0.03)
	_box(_dark, Vector3(0.07, 0.58, 0.44), chair.x + 0.25, 0.88, chair.z - 0.1, 25.0, 0.03)


## Tafel mit den Ausbauten an der Ostwand.
func _board() -> void:
	var x := EAST - 0.11
	var z := BOARD.z - 1.4
	_box(_steel, Vector3(0.03, 1.3, 2.8), x, 1.55, z, 0.0, 0.006)
	_box(_white, Vector3(0.012, 1.22, 2.72), x - 0.014, 1.55, z)
	_box(_steel, Vector3(0.09, 0.02, 1.2), x - 0.05, 0.9, z)
	var inks: Array[Material] = [Geo.material(Color(0.1, 0.25, 0.6), 0.9), Geo.material(Color(0.75, 0.12, 0.08), 0.9), Geo.material(Color(0.08, 0.45, 0.2), 0.9)]
	# Skizze der Halle mit Anbau, daneben eine steigende Kurve und Haftzettel
	for side: Array in [[0.0, -0.3, 0.012, 0.9], [0.0, 0.3, 0.012, 0.9], [-0.45, 0.0, 0.6, 0.012], [0.45, 0.0, 0.6, 0.012], [0.12, 0.0, 0.6, 0.012]]:
		_box(inks[0], Vector3(0.002, side[2], side[3]), x - 0.022, 1.65 + side[1], z - 0.75 + side[0])
	for i in 6:
		var from := Vector3(x - 0.022, FLOOR + 1.35 + i * i * 0.018, z + 0.2 + i * 0.16)
		var to := Vector3(x - 0.022, FLOOR + 1.35 + (i + 1) * (i + 1) * 0.018, z + 0.36 + i * 0.16)
		_geo.rod(inks[1], 0.007, from, to, 6)
	_box(inks[2], Vector3(0.002, 0.01, 1.05), x - 0.022, 1.3, z + 0.68)
	for i in 5:
		_box(Geo.material([Color(0.98, 0.86, 0.3), Color(0.98, 0.6, 0.35), Color(0.6, 0.85, 0.5)][i % 3], 0.95), Vector3(0.003, 0.13, 0.13), x - 0.024, 1.12 - 0.02 * (i % 2), z - 1.1 + i * 0.17, 0.0)
	for i in 3:
		_geo.rod(inks[i], 0.009, Vector3(x - 0.06, FLOOR + 0.92, z - 0.3 + i * 0.16), Vector3(x - 0.06, FLOOR + 0.92, z - 0.18 + i * 0.16), 8)


## Besprechungstisch, Aktenregal, Kaffeemaschine, Pflanzen, Sofa.
func _corner() -> void:
	var at := Vector3(28.7, FLOOR, 7.0)
	_box(_wood, Vector3(2.2, 0.05, 1.1), at.x, 0.74, at.z, 0.0, 0.02)
	for side: float in [-1.0, 1.0]:
		_box(_dark, Vector3(0.06, 0.72, 0.8), at.x + side * 0.8, 0.36, at.z)
	_home._solid(Vector3(2.2, 0.8, 1.1), at + Vector3.UP * 0.4)
	for i in 4:
		var out := -1.0 if i < 2 else 1.0
		var x := at.x + (-0.5 if i % 2 else 0.5)
		var z := at.z + out * 0.85
		_box(_dark, Vector3(0.44, 0.05, 0.42), x, 0.46, z, 0.0, 0.02)
		_box(_dark, Vector3(0.42, 0.44, 0.04), x, 0.78, z + out * 0.2, 0.0, 0.015)
		for leg in 4:
			_geo.rod(_steel, 0.011, Vector3(x + (0.18 if leg % 2 else -0.18), FLOOR, z + (0.17 if leg < 2 else -0.17)), Vector3(x + (0.18 if leg % 2 else -0.18), FLOOR + 0.46, z + (0.17 if leg < 2 else -0.17)), 6)
	_box(_white, Vector3(0.84, 0.004, 0.6), at.x - 0.2, 0.768, at.z, 6.0)
	# Aktenregal an der Ostwand
	var shelf := Vector3(EAST - 0.3, FLOOR, 0.0)
	for y: float in [0.05, 0.45, 0.85, 1.25, 1.65]:
		_box(_wood, Vector3(0.36, 0.03, 1.5), shelf.x, y, shelf.z)
	for side: float in [-0.75, 0.75]:
		_box(_wood, Vector3(0.36, 1.7, 0.03), shelf.x, 0.85, shelf.z + side)
	var tones := [Color(0.12, 0.2, 0.36), Color(0.45, 0.1, 0.08), Color(0.12, 0.3, 0.2), Color(0.2, 0.2, 0.22)]
	for row in 4:
		for i in 13:
			if (i * 5 + row * 3) % 7 != 0:
				_box(Geo.paint(tones[(i / 3 + row) % 4]), Vector3(0.26, 0.3, 0.07), shelf.x - 0.02, 0.22 + row * 0.4, shelf.z - 0.64 + i * 0.105, 0.0, 0.004)
	_home._solid(Vector3(0.4, 1.7, 1.5), shelf + Vector3.UP * 0.85)
	# Kaffeeecke
	_box(_wood, Vector3(1.0, 0.85, 0.45), 30.8, 0.43, SOUTH - 0.36, 0.0, 0.01)
	_box(_dark, Vector3(0.26, 0.36, 0.32), 30.6, 1.04, SOUTH - 0.36, 0.0, 0.03)
	_box(_steel, Vector3(0.16, 0.015, 0.14), 30.6, 0.88, SOUTH - 0.56)
	for i in 3:
		_geo.cylinder(_white, 0.035, 0.08, Vector3(30.95 + i * 0.11, FLOOR + 0.9, SOUTH - 0.36 + (i % 2) * 0.08), Vector3.ZERO, -1.0, 12)
	_home._solid(Vector3(1.0, 1.2, 0.45), Vector3(30.8, FLOOR + 0.6, SOUTH - 0.36))
	for spot: Vector3 in [Vector3(24.95, FLOOR, 8.5), Vector3(25.0, FLOOR, -0.75)]:
		_plant(spot)


## Sideboard vor dem Geländer, darauf die Andenken an die Meilensteine.
func _sideboard() -> void:
	var at := TROPHIES
	_box(_wood, Vector3(2.5, 0.05, 0.44), at.x, 0.86, at.z, 0.0, 0.01)
	_box(_dark, Vector3(2.42, 0.83, 0.38), at.x, 0.415, at.z, 0.0, 0.01)
	for i in 4:
		_box(_white, Vector3(0.57, 0.66, 0.012), at.x - 0.9 + i * 0.6, 0.47, at.z + 0.195, 0.0, 0.004)
		_box(_steel, Vector3(0.1, 0.012, 0.02), at.x - 0.9 + i * 0.6, 0.74, at.z + 0.208)
	_home._solid(Vector3(2.5, 0.9, 0.44), Vector3(at.x, FLOOR + 0.45, at.z))
	var shown := Trophies.new(_home._game.progress)
	shown.name = "Trophies"
	shown.position = at + Vector3.UP * 0.885
	_up.add_child(shown)


func _plant(at: Vector3) -> void:
	var leaf := Geo.material(Color(0.12, 0.3, 0.12), 0.7)
	_geo.cylinder(Geo.material(Color(0.32, 0.33, 0.35), 0.8), 0.17, 0.36, at + Vector3.UP * 0.18, Vector3.ZERO, 0.22, 18)
	for i in 11:
		var turn := i * 2.4
		var tip := Vector3(cos(turn) * 0.34, 0.75 + 0.09 * (i % 4), sin(turn) * 0.34)
		_geo.rod(leaf, 0.006, at + Vector3.UP * 0.34, at + tip, 5)
		_geo.box(leaf, Vector3(0.2, 0.006, 0.1), at + tip, Vector3(0, -rad_to_deg(turn), -28), 0.002)


func _lamps() -> void:
	var geo := Geo.new()
	var glow := Geo.material(Color(1.0, 0.97, 0.9), 0.5, 0.0, 2.4)
	for spot: Vector3 in [Vector3(27.8, 0.8, 2.2), Vector3(27.8, 0.8, 5.0), Vector3(28.4, 0.8, 7.7), Vector3(27.6, 0.6, -1.9)]:
		var at := Vector3(spot.x, CEILING, spot.z)
		geo.box(_white, Vector3(1.24, 0.04, 0.3), at, Vector3.ZERO, 0.01)
		geo.box(glow, Vector3(1.18, 0.012, 0.24), at + Vector3.DOWN * 0.022)
		_home._lamp(at + Vector3.DOWN * 0.7, 6.5, spot.y)
	_home._fade(geo.instance(_up, "Lamps"), Layers.INDOOR)
