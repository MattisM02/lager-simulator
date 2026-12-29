class_name Office
extends RefCounted
## Das Büro des Chefs: ein aufgeständerter Raum in der Halle, links vom Durchgang an der Südwand. Eine Stahltreppe führt
## hinauf, die Fensterfront überblickt die ganze Halle, darunter bleibt es offen. Blendet von oben gesehen mit dem Dach aus.

## Lage und Maße stehen nur hier. Der Raum, die Treppe daneben und der Lagerraum füllen zusammen Hall.BOSS_OFFICE.
const AREA := Hall.BOSS_OFFICE
const WIDTH := 7.6
const FLOOR := 4.0
const CEILING := 6.9
const ROOF := 7.02
const NORTH := AREA.position.y + 0.1
## Vor der Hallenwand bleibt Platz für deren Gerüst.
const SOUTH := AREA.position.y + AREA.size.y - 0.2
const WEST := AREA.position.x + 0.1
const EAST := AREA.position.x + WIDTH
const MIDDLE := Vector3((WEST + EAST) / 2, FLOOR, (NORTH + SOUTH) / 2)
## Die Tür sitzt in der Ostwand, davor das Podest. Die Treppe läuft an der Wand entlang.
const DOOR := NORTH + 8.2
const STAIR_WIDTH := 1.5
const STAIR_MIDDLE := EAST + 0.1 + STAIR_WIDTH / 2
## Vor der untersten Stufe bleibt Platz, der noch zu Hall.BOSS_OFFICE gehört: Dort stellt niemand etwas hin.
const STAIR_FOOT := NORTH + 1.5
const STAIR_TOP := DOOR - 0.75
const DECK_END := DOOR + 0.75
## Fensterbänder: Unterkante, Oberkante.
const SILL := FLOOR + 0.78
const LINTEL := CEILING - 0.3
## Hier steht man am Schreibtisch und an der Tafel.
const DESK := Vector3(WEST + 2.08, FLOOR, NORTH + 4.0)
const BOARD := Vector3(EAST - 0.9, FLOOR, NORTH + 4.0)
## Vor dem Funkgerät am linken Ende des Schreibtischs, und die Mitte des Sideboards mit den Andenken.
const RADIO := Vector3(WEST + 1.88, FLOOR, NORTH + 5.7)
const TROPHIES := Vector3(WEST + 2.6, FLOOR, SOUTH - 0.36)
## Oben und unten an der Treppe
const LANDING := Vector3(STAIR_MIDDLE, FLOOR, DOOR)
const FOOT := Vector3(STAIR_MIDDLE, 0, STAIR_FOOT - 0.7)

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
	return at.x > EAST + 0.05 and at.x < STAIR_MIDDLE + STAIR_WIDTH / 2 + 0.1 and at.z > STAIR_FOOT - 0.1 and at.z < DECK_END + 0.1 and at.y > 0.08


## Im Büro oder auf seiner Treppe. Darunter ist Halle.
static func covers(at: Vector3) -> bool:
	return on_stairs(at) and (at.z < STAIR_TOP or at.y > FLOOR - 0.5) \
			or at.y > FLOOR - 0.3 and at.y < ROOF and at.x > WEST - 0.1 and at.x < EAST + 0.1 and at.z > NORTH - 0.1 and at.z < SOUTH + 0.1


func build() -> void:
	_shell()
	_frame()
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
	var door := [DOOR - 0.5, DOOR + 0.5, FLOOR, FLOOR + 2.08]
	# Je Seite: quer?, von/bis, wo sie steht, wohin draußen ist, Öffnungen
	var sides := [[false, Vector2(NORTH, SOUTH), WEST, -1.0, [[NORTH + 0.4, SOUTH - 0.4, SILL, LINTEL]]],
			[true, Vector2(WEST, EAST), NORTH, -1.0, [[WEST + 0.4, EAST - 0.4, SILL, LINTEL]]],
			[true, Vector2(WEST, EAST), SOUTH, 1.0, []],
			[false, Vector2(NORTH, SOUTH), EAST, 1.0, [door]]]
	var inner := Entrance.Wall.new()
	var outer := Entrance.Wall.new()
	var geo := Geo.new()
	var frame := Geo.material(Color(0.16, 0.17, 0.18), 0.4, 0.6)
	var pane := Entrance.clear_glass().duplicate() as StandardMaterial3D
	# Hier zählt der Blick: fast ohne Schleier
	pane.albedo_color.a = 0.05
	pane.metallic_specular = 0.25
	var panel := Wear.lacquer(Color(0.72, 0.74, 0.75), 0.35)
	var blue := Geo.paint(Site.color("wall"))
	for side: Array in sides:
		var turned: bool = side[0]
		var along: Vector2 = side[1]
		var holes: Array = side[4]
		inner.add([[FLOOR + 0.12, dado], [CEILING, plaster]], turned, along, side[2] - side[3] * 0.04, 0.08, FLOOR, holes)
		outer.add([[FLOOR + 0.45, blue], [ROOF, panel]], turned, along + Vector2(-0.08, 0.08), side[2] + side[3] * 0.04, 0.08, FLOOR - 0.25, holes)
		_walls(turned, along, side[2], holes)
		for hole: Array in holes:
			if hole != door:
				_window(geo, frame, pane, turned, hole, side[2])
	_home._fade(inner.high.instance(_up, "Walls"), Layers.INDOOR)
	outer.high.box(Wear.lacquer(Color(0.6, 0.62, 0.63), 0.5), Vector3(EAST - WEST + 0.2, 0.1, SOUTH - NORTH + 0.2), Vector3(MIDDLE.x, ROOF, MIDDLE.z))
	var skin := outer.high.instance(_up, "Skin")
	_home._fade(skin, 1)
	# Das Licht der Hallenleuchten darf nicht durchs Dach ins Büro und auf den Boden darunter fallen.
	skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

	var carpet := Geo.textured("floor", Color(0.75, 0.79, 0.84), 0.8, 1.0, 0.0, true)
	var size := Vector3(EAST - WEST, 0.05, SOUTH - NORTH)
	geo.box(carpet, size, MIDDLE + Vector3.DOWN * 0.025)
	geo.sheet(Rooms.stain(Color(0.08, 0.08, 0.08), 0.35), Vector2(4.4, 1.4), Vector3(EAST - 2.4, FLOOR + 0.003, DOOR), Vector3(-90, 0, 0))
	geo.box(Rooms.tiles(Color(0.86, 0.86, 0.83), 1.6), size, Vector3(MIDDLE.x, CEILING + 0.03, MIDDLE.z))
	_home._fade(geo.instance(_up, "Front"), Layers.INDOOR)
	_home._solid(Vector3(EAST - WEST, 0.25, SOUTH - NORTH), MIDDLE + Vector3.DOWN * 0.125)
	_home._solid(Vector3(EAST - WEST, 0.12, SOUTH - NORTH), Vector3(MIDDLE.x, CEILING + 0.06, MIDDLE.z))


## Wände zum Anstoßen. Durch Scheiben kommt man auch nicht, nur durch die Tür.
func _walls(turned: bool, along: Vector2, across: float, holes: Array) -> void:
	var gap := Vector2(along.y, along.y)
	for hole: Array in holes:
		if hole[2] == FLOOR:
			gap = Vector2(hole[0], hole[1])
	for part: Array in [[along.x, gap.x, FLOOR], [gap.x, gap.y, FLOOR + 2.08], [gap.y, along.y, FLOOR]]:
		var length: float = part[1] - part[0]
		if length > 0.01:
			var tall: float = CEILING - part[2]
			var at := Vector3(across, part[2] + tall / 2, (part[0] + part[1]) / 2)
			_home._solid(Vector3(length, tall, 0.16) if turned else Vector3(0.16, tall, length), Vector3(at.z, at.y, at.x) if turned else at)


## Große Scheiben mit schmalen Stegen, innen ein Sims, auf den man sich stützt.
func _window(geo: Geo, frame: Material, pane: Material, turned: bool, hole: Array, across: float) -> void:
	var length: float = hole[1] - hole[0]
	var tall: float = hole[3] - hole[2]
	var put := func(mat: Material, size: Vector3, along: float, y: float) -> void:
		geo.box(mat, Vector3(size.z, size.y, size.x) if turned else size, Vector3(along, y, across) if turned else Vector3(across, y, along))
	var middle: float = (hole[0] + hole[1]) / 2
	var height: float = (hole[2] + hole[3]) / 2
	put.call(pane, Vector3(0.012, tall, length), middle, height)
	var parts := maxi(roundi(length / 1.8), 1)
	for i in parts + 1:
		put.call(frame, Vector3(0.18, tall, 0.06), hole[0] + 0.03 + i * (length - 0.06) / parts, height)
	for y: float in [hole[2] + 0.03, hole[3] - 0.03]:
		put.call(frame, Vector3(0.18, 0.06, length), middle, y)
	put.call(_wood, Vector3(0.3, 0.035, length), middle, hole[2] - 0.005)


## Was den Raum trägt: Stützen mit Anfahrschutz an der Hallenseite, Träger unter dem Boden. Bleibt auch von oben stehen.
func _frame() -> void:
	var post := Wear.lacquer(Color(0.28, 0.31, 0.35), 0.4)
	var yellow := Wear.lacquer(Color(1.0, 0.72, 0.03), 0.6)
	var geo := Geo.new()
	var under := FLOOR - 0.25
	for z: float in [NORTH + 0.12, (NORTH + SOUTH) / 2, SOUTH - 0.12]:
		for x: float in [WEST + 0.12, EAST - 0.12]:
			var at := Vector3(x, 0, z)
			for flange: float in [-0.09, 0.09]:
				geo.box(post, Vector3(0.02, under, 0.2), at + Vector3(flange, under / 2, 0))
			geo.box(post, Vector3(0.18, under, 0.015), at + Vector3.UP * under / 2)
			geo.box(post, Vector3(0.36, 0.025, 0.36), at + Vector3.UP * 0.0125)
			# Anfahrschutz rundum
			for y: float in [0.16, 0.52]:
				geo.box(yellow, Vector3(0.46, 0.12, 0.46), at + Vector3.UP * y, Vector3.ZERO, 0.03)
			_home._solid(Vector3(0.46, 0.6, 0.46), at + Vector3.UP * 0.3)
			_home._solid(Vector3(0.22, under, 0.22), at + Vector3.UP * under / 2)
		geo.box(post, Vector3(EAST - WEST, 0.26, 0.12), Vector3(MIDDLE.x, under - 0.13, z))
	for x: float in [WEST + 0.12, EAST - 0.12]:
		geo.box(post, Vector3(0.12, 0.2, SOUTH - NORTH), Vector3(x, under - 0.1, MIDDLE.z))
	geo.instance(_home, "BossFrame", true)
	# Leuchten unter dem Boden: Dort kommt vom Hallenlicht wenig an.
	var lamps := Geo.new()
	var glow := Geo.material(Color(1.0, 0.97, 0.9), 0.5, 0.0, 2.4)
	for part: float in [0.2, 0.5, 0.8]:
		var at := Vector3(MIDDLE.x, under - 0.05, lerpf(NORTH, SOUTH, part))
		lamps.box(_white, Vector3(1.3, 0.06, 0.16), at, Vector3.ZERO, 0.01)
		lamps.box(glow, Vector3(1.24, 0.012, 0.1), at + Vector3.DOWN * 0.034)
		_home._lamp(at + Vector3.DOWN * 0.4, 6.0, 0.8, true)
	_home._fade(lamps.instance(_up, "LampsBelow"), 1)


## Stahltreppe längs am Raum: Gitterstufen zwischen zwei Wangen, Geländer auf beiden Seiten, oben ein Podest.
func _stairs() -> void:
	const STEPS := 21
	var yellow := Geo.paint(Color(1.0, 0.72, 0.03))
	var cheek := Wear.lacquer(Color(0.28, 0.31, 0.35), 0.4)
	var grate := Geo.material(Color(0.42, 0.44, 0.46), 0.5, 0.7)
	var geo := Geo.new()
	var run := (STAIR_TOP - STAIR_FOOT) / STEPS
	var rise := FLOOR / (STEPS + 1)
	var wide := STAIR_WIDTH - 0.3
	for i in STEPS:
		var at := Vector3(STAIR_MIDDLE, rise * (i + 1), STAIR_FOOT + (i + 0.5) * run)
		for bar in 5:
			geo.box(grate, Vector3(wide, 0.03, 0.03), at + Vector3(0, -0.015, (bar - 2) * run * 0.21))
		geo.box(yellow, Vector3(wide, 0.032, 0.035), at + Vector3(0, -0.015, -run / 2 + 0.01))
	var foot := Vector3(STAIR_MIDDLE, 0, STAIR_FOOT)
	var top := Vector3(STAIR_MIDDLE, FLOOR, STAIR_TOP)
	var slope := rad_to_deg(atan2(FLOOR, STAIR_TOP - STAIR_FOOT))
	for side: float in [-1.0, 1.0]:
		var edge := Vector3(side * (wide / 2 + 0.03), 0, 0)
		geo.box(cheek, Vector3(0.04, 0.24, foot.distance_to(top)), (foot + top) / 2 + edge + Vector3.UP * 0.02, Vector3(-slope, 0, 0))
		# Zum Raum hin braucht oben keiner ein Geländer, dort ist die Wand mit der Tür.
		_home._rail(geo, _steel, (Vector3(top.x, FLOOR, DECK_END - 0.05) if side > 0.0 else top) + edge, top + edge, foot + edge)
	var deck := Vector3(STAIR_MIDDLE, FLOOR, (STAIR_TOP + DECK_END) / 2)
	var long := DECK_END - STAIR_TOP
	geo.box(grate, Vector3(STAIR_WIDTH, 0.05, long), deck + Vector3.DOWN * 0.025)
	geo.box(cheek, Vector3(0.05, 0.2, long), deck + Vector3(STAIR_WIDTH / 2 - 0.03, -0.15, 0))
	geo.box(cheek, Vector3(STAIR_WIDTH, 0.2, 0.05), Vector3(deck.x, FLOOR - 0.15, DECK_END - 0.03))
	for z: float in [STAIR_TOP + 0.08, DECK_END - 0.08]:
		var at := Vector3(STAIR_MIDDLE + STAIR_WIDTH / 2 - 0.08, (FLOOR - 0.05) / 2, z)
		geo.box(cheek, Vector3(0.1, FLOOR - 0.05, 0.1), at)
		_home._solid(Vector3(0.12, FLOOR - 0.1, 0.12), at)
	_home._solid(Vector3(STAIR_WIDTH, 0.2, long), deck + Vector3.DOWN * 0.1)
	for y: float in [0.5, 0.95]:
		geo.rod(_steel, 0.022, Vector3(EAST + 0.08, FLOOR + y, DECK_END - 0.05), Vector3(deck.x + wide / 2 + 0.03, FLOOR + y, DECK_END - 0.05), 10)
	_home._solid(Vector3(STAIR_WIDTH, 1.1, 0.06), Vector3(deck.x, FLOOR + 0.55, DECK_END - 0.03))
	_home._ramp(top, foot, wide)
	geo.instance(_home, "BossStairs", true)
	# Außen am Sockel, vom Durchgang aus zu lesen
	_home._fade(Geo.sign_text(_up, "BÜRO", Vector3(EAST - 1.2, FLOOR + 0.1, NORTH - 0.09), Lettering.GATE, Color.WHITE, 180.0), 1)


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
	var z := BOARD.z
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
	var at := Vector3(WEST + 3.3, FLOOR, NORTH + 10.4)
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
	var shelf := Vector3(EAST - 0.3, FLOOR, NORTH + 10.4)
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
	_box(_wood, Vector3(1.0, 0.85, 0.45), EAST - 0.7, 0.43, SOUTH - 0.36, 0.0, 0.01)
	_box(_dark, Vector3(0.26, 0.36, 0.32), EAST - 0.9, 1.04, SOUTH - 0.36, 0.0, 0.03)
	_box(_steel, Vector3(0.16, 0.015, 0.14), EAST - 0.9, 0.88, SOUTH - 0.56)
	for i in 3:
		_geo.cylinder(_white, 0.035, 0.08, Vector3(EAST - 0.55 + i * 0.11, FLOOR + 0.9, SOUTH - 0.36 + (i % 2) * 0.08), Vector3.ZERO, -1.0, 12)
	_home._solid(Vector3(1.0, 1.2, 0.45), Vector3(EAST - 0.7, FLOOR + 0.6, SOUTH - 0.36))
	for spot: Vector3 in [Vector3(WEST + 0.55, FLOOR, SOUTH - 0.6), Vector3(EAST - 0.55, FLOOR, NORTH + 0.6)]:
		_plant(spot)


## Sideboard an der Rückwand, darauf die Andenken an die Meilensteine.
func _sideboard() -> void:
	var at := TROPHIES
	_box(_wood, Vector3(2.5, 0.05, 0.44), at.x, 0.86, at.z, 0.0, 0.01)
	_box(_dark, Vector3(2.42, 0.83, 0.38), at.x, 0.415, at.z, 0.0, 0.01)
	for i in 4:
		_box(_white, Vector3(0.57, 0.66, 0.012), at.x - 0.9 + i * 0.6, 0.47, at.z - 0.195, 0.0, 0.004)
		_box(_steel, Vector3(0.1, 0.012, 0.02), at.x - 0.9 + i * 0.6, 0.74, at.z - 0.208)
	_home._solid(Vector3(2.5, 0.9, 0.44), Vector3(at.x, FLOOR + 0.45, at.z))
	var shown := Trophies.new(_home._game.progress)
	shown.name = "Trophies"
	shown.position = at + Vector3.UP * 0.885
	shown.rotation.y = PI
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
	for spot: Vector3 in [Vector3(MIDDLE.x, 0.8, NORTH + 2.2), Vector3(MIDDLE.x, 0.8, NORTH + 6.0), Vector3(MIDDLE.x, 0.8, NORTH + 10.4), Vector3(MIDDLE.x, 0.6, SOUTH - 1.4)]:
		var at := Vector3(spot.x, CEILING, spot.z)
		geo.box(_white, Vector3(1.24, 0.04, 0.3), at, Vector3.ZERO, 0.01)
		geo.box(glow, Vector3(1.18, 0.012, 0.24), at + Vector3.DOWN * 0.022)
		_home._lamp(at + Vector3.DOWN * 0.7, 6.5, spot.y, true)
	_home._fade(geo.instance(_up, "Lamps"), Layers.INDOOR)
