class_name WorkshopParts
## Teile der Palettenwerkstatt unter dem Chefbüro. Ursprung am Boden, die Rückseite liegt bei z = 0, vorn ist +z.

const BOARD := Vector3(1.2, 0.022, 0.13)
const BLOCK := Vector3(0.14, 0.078, 0.1)
const BENCH := Vector3(3.0, 0.88, 0.95)


static func fresh() -> Material:
	return Wear.wood(Color(1.0, 0.87, 0.64), 0.5)


static func used() -> Material:
	return Wear.wood(Color(0.72, 0.57, 0.41), 1.1)


static func old() -> Material:
	return Wear.wood(Color(0.46, 0.41, 0.37), 1.6)


## Lack für Gestelle und, dunkelblau, für Maschinen: zwei Stoffe für alles.
static func frame_paint() -> Material:
	return Wear.lacquer(Color(0.24, 0.29, 0.34), 0.3)


static func machine_paint() -> Material:
	return Wear.lacquer(Color(0.12, 0.31, 0.38), 0.3)


static func iron() -> Material:
	return Geo.material(Color(0.42, 0.43, 0.45), 0.5, 0.75)


static func grip(color := Color(0.09, 0.09, 0.1)) -> Material:
	return Geo.material(color, 0.75)


## Palette, längs in x. missing: fehlende Deckbretter, broken: gebrochene, new: ausgetauschte helle.
static func pallet(wood: Material, missing: Array = [], broken: Array = [], renewed: Array = [], bare_blocks := 0) -> Geo:
	var geo := Geo.new()
	for z: float in [-0.35, 0.0, 0.35]:
		geo.box(wood, Vector3(1.2, 0.022, 0.1), Vector3(0, 0.011, z))
		for x: float in [-0.53, 0.0, 0.53]:
			if bare_blocks > 0 and z > 0.0 and x > 0.0:
				continue
			geo.box(fresh() if renewed.size() > 1 and x < 0.0 and z > 0.0 else wood, BLOCK, Vector3(x, 0.061, z))
	for x: float in [-0.53, 0.0, 0.53]:
		geo.box(wood, Vector3(0.14, 0.022, 0.8), Vector3(x, 0.111, 0))
	for i in 5:
		var z := -0.33 + i * 0.165
		if i in broken:
			RoomParts.merge(geo, broken_board(wood, 0.44 + i * 0.05), RoomParts.at(-0.6, 0.133, z))
			RoomParts.merge(geo, broken_board(wood, 0.3), RoomParts.at(0.6, 0.131, z, Vector3(0, 176, 3)))
		elif i not in missing:
			geo.box(fresh() if i in renewed else wood, BOARD, Vector3(0, 0.133, z))
			for x: float in [-0.53, 0.0, 0.53]:
				for off: float in [-0.03, 0.03]:
					geo.box(iron(), Vector3(0.009, 0.002, 0.009), Vector3(x + off * 0.6, 0.145, z + off))
	return geo


## Brettstück ab x = 0 nach rechts mit splittrigem Ende.
static func broken_board(wood: Material, length: float) -> Geo:
	var geo := Geo.new()
	geo.box(wood, Vector3(length, BOARD.y, BOARD.z), Vector3(length / 2, 0, 0))
	for i in 5:
		var out: float = [0.09, 0.03, 0.14, 0.05, 0.11][i]
		geo.box(fresh(), Vector3(out, BOARD.y * (0.5 + 0.1 * (i % 3)), 0.021), Vector3(length + out / 2 - 0.004, (i % 2) * 0.004 - 0.003, -0.05 + i * 0.025), Vector3(0, (i - 2) * 3.0, (i % 3 - 1) * 4.0))
	return geo


## Stapel Paletten, je Lage etwas verrutscht. Kaputte: grau und lückig, reparierte: mit hellen neuen Brettern.
static func stack(count: int, damaged: bool) -> Geo:
	var geo := Geo.new()
	for i in count:
		var piece: Geo
		if damaged:
			piece = pallet(old() if i % 2 else used(), [[3], [], [0, 1], [2]][i % 4], [[1], [2, 4], [], [0]][i % 4], [], i % 3)
		else:
			piece = pallet(used(), [], [], [[1], [0, 3], [4], [2, 3]][i % 4])
		var slip := 0.045 if damaged else 0.012
		RoomParts.merge(geo, piece, RoomParts.at(slip * [0, 1, -1, 0.5, -0.6][i % 5], i * 0.145, 0.42 + slip * [0, -0.6, 0.7, 0.3][i % 4], Vector3(0, (6.0 if damaged else 1.0) * [0, 0.7, -0.6, 0.3, -1][i % 5], 0)))
	return geo


## Werkbank aus Kanthölzern mit dicker Platte, Ablage unten und Schraubstock.
static func bench() -> Geo:
	var geo := Geo.new()
	var top := Wear.wood(Color(0.6, 0.44, 0.28), 1.5)
	var beam := used()
	for i in 4:
		geo.box(top, Vector3(BENCH.x, 0.07, 0.232), Vector3(0, BENCH.y - 0.035, 0.12 + i * 0.236), Vector3.ZERO, 0.006)
	for x: float in [-1.36, 0.0, 1.36]:
		for z: float in [0.1, 0.85]:
			geo.box(beam, Vector3(0.1, BENCH.y - 0.07, 0.1), Vector3(x, (BENCH.y - 0.07) / 2, z), Vector3.ZERO, 0.005)
		geo.box(beam, Vector3(0.06, 0.1, 0.65), Vector3(x, 0.74, 0.475))
	for z: float in [0.09, 0.86]:
		geo.box(beam, Vector3(2.62, 0.1, 0.05), Vector3(0, 0.74, z))
	geo.box(top, Vector3(2.8, 0.03, 0.72), Vector3(0, 0.2, 0.475))
	var vice := machine_paint()
	geo.box(vice, Vector3(0.16, 0.05, 0.2), Vector3(-1.2, BENCH.y + 0.025, 0.78), Vector3.ZERO, 0.008)
	geo.box(vice, Vector3(0.2, 0.12, 0.05), Vector3(-1.2, BENCH.y + 0.1, 0.8), Vector3.ZERO, 0.008)
	geo.box(vice, Vector3(0.2, 0.12, 0.05), Vector3(-1.2, BENCH.y + 0.1, 0.92), Vector3.ZERO, 0.008)
	geo.rod(iron(), 0.014, Vector3(-1.2, BENCH.y + 0.06, 0.8), Vector3(-1.2, BENCH.y + 0.06, 1.04))
	geo.rod(iron(), 0.007, Vector3(-1.29, BENCH.y + 0.06, 1.03), Vector3(-1.11, BENCH.y + 0.06, 1.03), 6)
	return geo


## Die halb zerlegte Palette, gelöste Bretter, Nägel und lose Klötze auf der Platte.
static func job() -> Geo:
	var geo := Geo.new()
	RoomParts.merge(geo, pallet(used(), [3, 4], [1], [], 1), RoomParts.at(-0.1, 0, 0.47, Vector3(0, -3, 0)))
	RoomParts.merge(geo, broken_board(old(), 0.62), RoomParts.at(0.66, 0.012, 0.3, Vector3(0, 12, 0)))
	RoomParts.merge(geo, broken_board(old(), 0.5), RoomParts.at(0.74, 0.034, 0.36, Vector3(0, -9, 0)))
	geo.box(fresh(), BOARD, Vector3(0.1, 0.158, 0.77), Vector3(2, 7, 0))
	geo.box(fresh(), BLOCK, Vector3(0.62, 0.04, 0.62), Vector3(0, 24, 0))
	geo.box(fresh(), BLOCK, Vector3(0.78, 0.04, 0.75), Vector3(0, -15, 0))
	for i in 16:
		var a := i * 2.4
		geo.rod(iron(), 0.002, Vector3(-0.92 + sin(a) * 0.1, 0.003, 0.4 + cos(a * 1.7) * 0.1), Vector3(-0.92 + sin(a) * 0.1 + cos(a) * 0.055, 0.004, 0.4 + cos(a * 1.7) * 0.1 + sin(a) * 0.055), 4)
	return geo


## Druckluftnagler, liegt auf der Seite des Griffs. Der Schlauch beginnt bei nailer_end().
static func nailer() -> Geo:
	var geo := Geo.new()
	var body := Geo.material(Color(0.62, 0.66, 0.66), 0.4, 0.5)
	var rubber := grip()
	geo.cylinder(body, 0.045, 0.17, Vector3(0, 0.23, 0), Vector3.ZERO, 0.045, 16)
	geo.cylinder(rubber, 0.049, 0.03, Vector3(0, 0.325, 0), Vector3.ZERO, 0.049, 16)
	geo.rod(iron(), 0.012, Vector3(0, 0.15, 0), Vector3(0, 0.03, 0))
	geo.box(rubber, Vector3(0.03, 0.035, 0.03), Vector3(0, 0.02, 0), Vector3.ZERO, 0.004)
	geo.rod(rubber, 0.021, Vector3(0.03, 0.25, 0), Vector3(0.22, 0.24, 0), 12)
	geo.box(body, Vector3(0.24, 0.035, 0.024), Vector3(0.12, 0.09, 0), Vector3(0, 0, 14), 0.004)
	geo.rod(iron(), 0.008, Vector3(0.22, 0.24, 0), Vector3(0.262, 0.24, 0), 8)
	return geo


## Lochwand mit Hämmern, Kuhfuß, Sägen, Winkel und Zangen. Die Umrisse zeigen, was wohin gehört.
static func tool_wall() -> Geo:
	var geo := Geo.new()
	geo.box(fresh(), Vector3(2.9, 1.05, 0.02), Vector3(0, 1.72, 0.012))
	var mark := Geo.material(Color(0.36, 0.28, 0.2), 0.9)
	for i in 3:
		var x := -1.25 + i * 0.2
		var long := 0.3 + i * 0.03
		geo.rod(used(), 0.013, Vector3(x, 2.08 - long, 0.05), Vector3(x, 2.08, 0.05), 8)
		geo.box(iron(), Vector3(0.12, 0.032, 0.032), Vector3(x, 2.08, 0.05), Vector3.ZERO, 0.005)
		geo.box(iron(), Vector3(0.02, 0.012, 0.03), Vector3(x - 0.065, 2.075, 0.05), Vector3(0, 0, 20))
	# Kuhfuß, lang und kurz
	for i in 2:
		var x := -0.6 + i * 0.13
		var low := 1.3 + i * 0.22
		var steel := machine_paint()
		geo.rod(steel, 0.011, Vector3(x, low, 0.045), Vector3(x, 2.1, 0.045), 8)
		geo.hose(steel, 0.011, [Vector3(x, 2.1, 0.045), Vector3(x + 0.012, 2.15, 0.045), Vector3(x + 0.045, 2.155, 0.045), Vector3(x + 0.065, 2.11, 0.045)], 3)
		geo.box(steel, Vector3(0.026, 0.05, 0.008), Vector3(x, low - 0.02, 0.05), Vector3(14, 0, 0))
	# Fuchsschwanz und Bügelsäge
	for i in 6:
		var tall := 0.13 - i * 0.017
		geo.box(iron(), Vector3(0.081, tall, 0.003), Vector3(-0.06 + i * 0.08, 1.9 + tall / 2, 0.04), Vector3(0, 0, -0.5))
	geo.box(used(), Vector3(0.03, 0.15, 0.028), Vector3(-0.21, 1.965, 0.045), Vector3(0, 0, 12), 0.008)
	for y: float in [0.0, 0.13]:
		geo.box(used(), Vector3(0.13, 0.03, 0.026), Vector3(-0.155, 1.9 + y, 0.045), Vector3.ZERO, 0.008)
	geo.bent(Geo.paint(Color(0.85, 0.42, 0.06)), 0.009, [Vector3(-0.2, 1.5, 0.045), Vector3(-0.2, 1.62, 0.045), Vector3(0.3, 1.62, 0.045), Vector3(0.38, 1.5, 0.045)], 0.03)
	geo.box(iron(), Vector3(0.58, 0.016, 0.002), Vector3(0.09, 1.49, 0.045))
	# Anschlagwinkel und Zangen
	geo.box(iron(), Vector3(0.035, 0.36, 0.003), Vector3(0.62, 1.92, 0.035))
	geo.box(used(), Vector3(0.24, 0.04, 0.02), Vector3(0.72, 1.74, 0.035))
	for i in 3:
		var x := 0.98 + i * 0.16
		for side: float in [-1.0, 1.0]:
			geo.hose(grip([Color(0.12, 0.3, 0.5), Color(0.5, 0.36, 0.05), Color(0.1, 0.1, 0.1)][i]), 0.009, [Vector3(x + side * 0.03, 1.78, 0.04), Vector3(x + side * 0.032, 1.88, 0.04), Vector3(x, 1.97, 0.04)], 3)
			geo.rod(iron(), 0.009, Vector3(x, 1.97, 0.04), Vector3(x + side * 0.014, 2.05, 0.04), 6)
	# Leerer Umriss: Der Nagler liegt auf der Bank.
	for edge: Array in [[0.6, 1.58, 0.26, 0.006], [0.6, 1.36, 0.26, 0.006]]:
		geo.box(mark, Vector3(edge[2], edge[3], 0.001), Vector3(edge[0] + 0.13, edge[1], 0.0235))
	for x: float in [0.6, 0.86]:
		geo.box(mark, Vector3(0.006, 0.22, 0.001), Vector3(x, 1.47, 0.0235))
	# Nageldosen auf einer schmalen Leiste
	geo.box(used(), Vector3(0.62, 0.018, 0.12), Vector3(1.14, 1.34, 0.075))
	for i in 4:
		geo.cylinder(Geo.material([Color(0.55, 0.57, 0.58), Color(0.2, 0.36, 0.5), Color(0.6, 0.55, 0.4), Color(0.35, 0.4, 0.36)][i], 0.45, 0.4), 0.045, 0.1, Vector3(0.92 + i * 0.145, 1.4, 0.08), Vector3.ZERO, -1.0, 14)
	return geo


## Regal für neues Holz: unten Klötze, darüber Bretter in Bündeln.
static func timber_rack() -> Geo:
	var geo := Geo.new()
	var frame := frame_paint()
	const WIDE := 2.5
	for x: float in [-WIDE / 2, 0.0, WIDE / 2]:
		for z: float in [0.05, 0.6]:
			geo.box(frame, Vector3(0.05, 2.0, 0.05), Vector3(x, 1.0, z))
		for y: float in [0.16, 0.78, 1.3, 1.78]:
			geo.box(frame, Vector3(0.04, 0.05, 0.55), Vector3(x, y, 0.325))
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	for shelf: Array in [[0.82, 4, 13], [1.34, 4, 9], [1.82, 3, 6]]:
		for half: float in [-0.62, 0.62]:
			var high: int = shelf[2] - (4 if half > 0.0 else 0)
			for row in high:
				for i: int in shelf[1]:
					if row == high - 1 and dice.randf() < 0.35:
						continue
					geo.box(fresh(), BOARD - Vector3(0.0, 0.002, 0.004), Vector3(half + dice.randf_range(-0.03, 0.03), shelf[0] + row * 0.0225, 0.12 + i * 0.136), Vector3(0, dice.randf_range(-0.7, 0.7), 0))
	# Klötze liegen lose in zwei flachen Kisten
	for half: float in [-0.62, 0.62]:
		for z: float in [0.07, 0.58]:
			geo.box(used(), Vector3(1.12, 0.26, 0.018), Vector3(half, 0.32, z))
		for x: float in [-0.55, 0.55]:
			geo.box(used(), Vector3(0.018, 0.26, 0.5), Vector3(half + x, 0.32, 0.325))
		geo.box(used(), Vector3(1.1, 0.02, 0.5), Vector3(half, 0.2, 0.325))
		for i in 30:
			var layer := i / 12
			geo.box(fresh() if half < 0.0 else used(), BLOCK, Vector3(half - 0.45 + (i % 6) * 0.17 + dice.randf_range(-0.01, 0.01), 0.25 + layer * 0.08, 0.19 + (i % 12) / 6 * 0.24),
					Vector3(0, dice.randf_range(-14, 14), 0))
	return geo


## Kappsäge auf einem Bock mit Anschlag und angelegtem Brett.
static func saw_stand() -> Geo:
	var geo := Geo.new()
	var frame := frame_paint()
	var shell := machine_paint()
	for x: float in [-0.6, 0.6]:
		for z: float in [0.12, 0.62]:
			geo.rod(frame, 0.018, Vector3(x * 1.1, 0, z), Vector3(x, 0.76, z))
	geo.box(used(), Vector3(1.6, 0.04, 0.6), Vector3(0, 0.78, 0.37), Vector3.ZERO, 0.004)
	geo.cylinder(iron(), 0.2, 0.05, Vector3(0, 0.825, 0.38), Vector3.ZERO, -1.0, 24)
	geo.box(iron(), Vector3(0.62, 0.07, 0.02), Vector3(0, 0.88, 0.27))
	geo.box(fresh(), BOARD, Vector3(0.18, 0.862, 0.345))
	geo.box(iron(), Vector3(0.06, 0.3, 0.07), Vector3(0, 0.98, 0.16), Vector3(-14, 0, 0), 0.01)
	geo.cylinder(iron(), 0.15, 0.003, Vector3(0, 1.12, 0.37), Vector3(0, 0, 90), -1.0, 32)
	geo.cylinder(shell, 0.165, 0.045, Vector3(0, 1.15, 0.36), Vector3(0, 0, 90), -1.0, 28)
	geo.cylinder(grip(), 0.06, 0.16, Vector3(0.1, 1.15, 0.33), Vector3(0, 0, 90), -1.0, 18)
	geo.hose(grip(), 0.014, [Vector3(-0.01, 1.27, 0.42), Vector3(0.0, 1.33, 0.5), Vector3(0.0, 1.27, 0.58), Vector3(0.0, 1.2, 0.52)], 4)
	return geo


## Liegender Druckluftkessel auf Rädern.
static func compressor() -> Geo:
	var geo := Geo.new()
	var paint := machine_paint()
	geo.cylinder(paint, 0.17, 0.62, Vector3(0, 0.28, 0.3), Vector3(0, 0, 90), -1.0, 24)
	for side: float in [-1.0, 1.0]:
		geo.sphere(paint, 0.17, Vector3(side * 0.31, 0.28, 0.3), Vector3(0.4, 1, 1), 20)
		geo.cylinder(grip(), 0.08, 0.04, Vector3(-0.22, 0.08, 0.3 + side * 0.17), Vector3(90, 0, 0), -1.0, 18)
	geo.box(grip(), Vector3(0.05, 0.12, 0.05), Vector3(0.24, 0.06, 0.3))
	geo.box(iron(), Vector3(0.22, 0.16, 0.18), Vector3(-0.1, 0.53, 0.3), Vector3.ZERO, 0.02)
	for i in 5:
		geo.box(iron(), Vector3(0.24, 0.008, 0.2), Vector3(-0.1, 0.48 + i * 0.03, 0.3))
	geo.cylinder(grip(), 0.075, 0.17, Vector3(0.12, 0.53, 0.3), Vector3(0, 0, 90), -1.0, 18)
	geo.cylinder(RoomParts.white(), 0.028, 0.012, Vector3(0.24, 0.49, 0.41), Vector3(90, 0, 0), -1.0, 16)
	geo.hose(iron(), 0.011, [Vector3(-0.38, 0.42, 0.3), Vector3(-0.48, 0.55, 0.3), Vector3(-0.48, 0.66, 0.3), Vector3(-0.38, 0.72, 0.3), Vector3(-0.3, 0.66, 0.3)], 4)
	return geo


## Gitterbox für Bruch: Bretter ragen kreuz und quer heraus.
static func scrap_box() -> Geo:
	var geo := Geo.new()
	var frame := frame_paint()
	for x: float in [-0.5, 0.5]:
		for z: float in [0.06, 0.74]:
			geo.box(frame, Vector3(0.05, 0.85, 0.05), Vector3(x, 0.425, z))
	for y: float in [0.12, 0.46, 0.82]:
		for z: float in [0.06, 0.74]:
			geo.box(frame, Vector3(1.0, 0.035, 0.02), Vector3(0, y, z))
		for x: float in [-0.5, 0.5]:
			geo.box(frame, Vector3(0.02, 0.035, 0.68), Vector3(x, y, 0.4))
	for i in 13:
		for z: float in [0.06, 0.74]:
			geo.box(frame, Vector3(0.006, 0.7, 0.006), Vector3(-0.42 + i * 0.07, 0.47, z))
	geo.box(frame, Vector3(1.0, 0.02, 0.68), Vector3(0, 0.11, 0.4))
	var dice := RandomNumberGenerator.new()
	dice.seed = 11
	for i in 16:
		RoomParts.merge(geo, broken_board([old(), used(), old()][i % 3], dice.randf_range(0.4, 0.75)),
				RoomParts.at(dice.randf_range(-0.38, -0.12), 0.2 + i * 0.045, dice.randf_range(0.2, 0.6), Vector3(dice.randf_range(-8, 8), dice.randf_range(-16, 16), dice.randf_range(-6, 14) if i < 11 else dice.randf_range(18, 48))))
	return geo


## Hängelampe mit Blechschirm. Hängt von oben herab, Ursprung ist die Birne.
static func lamp(cable: float) -> Geo:
	var geo := Geo.new()
	var tin := machine_paint()
	RoomParts.loft(geo, tin, [[0.0, 0.2, 0.2], [0.05, 0.185, 0.185], [0.12, 0.09, 0.09], [0.2, 0.05, 0.05], [0.22, 0.001, 0.001]], RoomParts.at(0, -0.03, 0), 24)
	geo.sphere(Geo.material(Color(1.0, 0.8, 0.5), 0.4, 0.0, 3.5), 0.055, Vector3(0, -0.025, 0))
	geo.rod(grip(), 0.006, Vector3(0, 0.18, 0), Vector3(0, cable, 0), 6)
	return geo


## Späne und Sägemehl: Fleck am Boden und krause Streifen darauf.
static func shavings(size: Vector2, count: int, seed_of: int) -> Geo:
	var geo := Geo.new()
	var dice := RandomNumberGenerator.new()
	dice.seed = seed_of
	var dust := Rooms.stain(Color(0.72, 0.62, 0.46), 0.4)
	for i in 5:
		var spot := Vector2(dice.randfn(0.0, 0.2) * size.x, dice.randfn(0.0, 0.2) * size.y)
		geo.sheet(dust, size * dice.randf_range(0.35, 0.8), Vector3(spot.x, 0.004 + i * 0.0006, spot.y), Vector3(-90, dice.randf_range(0, 180), 0))
	var tints: Array[Material] = [Geo.material(Color(0.86, 0.68, 0.42), 0.9), Geo.material(Color(0.74, 0.55, 0.32), 0.9)]
	for i in count:
		var at := Vector3(clampf(dice.randfn(0.0, 0.24), -0.5, 0.5) * size.x, 0.008, clampf(dice.randfn(0.0, 0.24), -0.5, 0.5) * size.y)
		geo.box(tints[i % 2], Vector3(dice.randf_range(0.02, 0.06), 0.003, 0.012), at, Vector3(dice.randf_range(-25, 25), dice.randf_range(0, 360), dice.randf_range(-20, 20)))
	return geo
