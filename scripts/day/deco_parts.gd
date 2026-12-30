class_name DecoParts
## Kleinteile, die den Räumen Leben geben. Wie in RoomParts: Die Wand liegt bei z = 0 dahinter, vorn ist +Z.
## Aufgestellt werden sie in Deco.

const GLOW := Color(0.75, 0.02, 0.02)


## Blatt an der Wand, an zwei Ecken mit Klebeband. Mitte bei Höhe 0.
static func taped(item: String, high: float) -> Geo:
	var geo := Geo.new()
	var wide := DecoPrint.wide(item, high)
	geo.box(Geo.material(Color(0.9, 0.89, 0.85), 0.9), Vector3(wide, high, 0.002), Vector3(0, 0, 0.002))
	DecoPrint.put(geo, item, high, RoomParts.at(0, 0, 0.0036))
	var tape := Geo.material(Color(0.8, 0.75, 0.55), 0.5)
	for side: float in [-1.0, 1.0]:
		geo.box(tape, Vector3(0.05, 0.018, 0.001), Vector3(side * (wide / 2 - 0.006), high / 2 - 0.006, 0.0046), Vector3(0, 0, side * -40.0))
	return geo


## Bild im schmalen Rahmen, Mitte bei Höhe 0.
static func framed(item: String, high: float) -> Geo:
	var geo := Geo.new()
	var wide := DecoPrint.wide(item, high)
	for side: float in [-1.0, 1.0]:
		geo.box(RoomParts.dark(), Vector3(0.02, high + 0.04, 0.024), Vector3(side * (wide / 2 + 0.01), 0, 0.012), Vector3.ZERO, 0.004)
		geo.box(RoomParts.dark(), Vector3(wide, 0.02, 0.024), Vector3(0, side * (high / 2 + 0.01), 0.012), Vector3.ZERO, 0.004)
	geo.box(RoomParts.white(), Vector3(wide, high, 0.008), Vector3(0, 0, 0.004))
	DecoPrint.put(geo, item, high, RoomParts.at(0, 0, 0.0095))
	return geo


const SAFES := Vector3(1.24, 1.5, 0.3)


## Wertfächer auf einem Sockel: 4 x 5 kleine Türen, ein paar mit Schlüssel, eine steht offen.
static func safes() -> Geo:
	var geo := Geo.new()
	var body := Wear.lacquer(Color(0.62, 0.64, 0.65), 0.3)
	geo.box(RoomParts.dark(), Vector3(SAFES.x - 0.06, 0.3, SAFES.z - 0.05), Vector3(0, 0.15, SAFES.z / 2 - 0.02))
	geo.box(body, Vector3(SAFES.x, SAFES.y - 0.3, SAFES.z - 0.018), Vector3(0, 0.3 + (SAFES.y - 0.3) / 2, SAFES.z / 2 - 0.009))
	var step := Vector2((SAFES.x - 0.04) / 4, (SAFES.y - 0.34) / 5)
	var front := SAFES.z - 0.018
	for column in 4:
		for row in 5:
			var at := Vector3(-SAFES.x / 2 + 0.02 + (column + 0.5) * step.x, 0.32 + (row + 0.5) * step.y, front)
			var tone := Wear.lacquer([Color(0.36, 0.46, 0.54), Color(0.33, 0.43, 0.51)][(column + row) % 2], 0.3)
			var size := Vector3(step.x - 0.014, step.y - 0.014, 0.012)
			if column == 2 and row == 3:
				geo.box(RoomParts.dark(), Vector3(size.x, size.y, 0.002), at)
				geo.box(tone, Vector3(0.012, size.y, size.x), at + Vector3(-size.x / 2 + 0.05, 0, size.x / 2), Vector3(0, 18, 0), 0.003)
				continue
			geo.box(tone, size, at + Vector3(0, 0, 0.006), Vector3.ZERO, 0.003)
			var hole := at + Vector3(size.x / 2 - 0.035, 0, 0.013)
			geo.cylinder(RoomParts.steel(), 0.011, 0.004, hole, Vector3(90, 0, 0), -1.0, 12)
			if (column * 3 + row * 2) % 5 == 0:
				geo.box(RoomParts.steel(), Vector3(0.004, 0.02, 0.022), hole + Vector3(0, 0, 0.012), Vector3(0, 0, 6))
				geo.box(Geo.paint(RoomParts.VEST), Vector3(0.024, 0.04, 0.003), hole + Vector3(0, -0.035, 0.022), Vector3(0, 0, 5), 0.002)
			RoomPrint.number(geo, "%d" % (column + 1 + (4 - row) * 4), 0.024, RoomParts.at(at.x - size.x / 2 + 0.04, at.y + size.y / 2 - 0.035, at.z + 0.0128))
	return geo


const PIGEONS := Vector3(1.28, 1.25, 0.32)


## Postfächer aus Holz, unten eine breite Ablage, in den Fächern liegt Post. Unterkante bei Höhe 0.
static func pigeonholes() -> Geo:
	var geo := Geo.new()
	var wood := OfficeParts.pale_wood()
	geo.box(wood, Vector3(PIGEONS.x, PIGEONS.y, 0.012), Vector3(0, PIGEONS.y / 2, 0.006))
	var step := Vector2(PIGEONS.x / 4, PIGEONS.y / 5)
	for i in 5:
		geo.box(wood, Vector3(0.018, PIGEONS.y, PIGEONS.z), Vector3(-PIGEONS.x / 2 + 0.009 + i * (PIGEONS.x - 0.018) / 4, PIGEONS.y / 2, PIGEONS.z / 2), Vector3.ZERO, 0.003)
	for i in 6:
		geo.box(wood, Vector3(PIGEONS.x - 0.004, 0.018, PIGEONS.z - 0.004), Vector3(0, 0.009 + i * (PIGEONS.y - 0.018) / 5, PIGEONS.z / 2), Vector3.ZERO, 0.003)
	var papers: Array[Color] = [Color(0.92, 0.91, 0.86), Color(0.8, 0.68, 0.45), Color(0.9, 0.9, 0.92)]
	for column in 4:
		for row in 5:
			var at := Vector3(-PIGEONS.x / 2 + (column + 0.5) * step.x, row * step.y + 0.02, 0)
			geo.box(RoomParts.white(), Vector3(0.12, 0.014, 0.002), Vector3(at.x, at.y - 0.011, PIGEONS.z + 0.001))
			# Ein Fach quillt über, manche sind leer.
			var full := column == 1 and row == 2
			for i in 11 if full else [0, 2, 1, 4, 0, 3][(column * 5 + row * 2) % 6]:
				var tone := papers[(i + column + row) % 3]
				geo.box(Geo.material(tone, 0.9), Vector3(0.22, 0.006, 0.16 if i % 2 else 0.24), Vector3(at.x + (i % 3 - 1) * 0.008, at.y + 0.003 + i * 0.0085, 0.17 + (i % 4) * 0.012), Vector3(0, (i * 7) % 11 - 5, 0))
	return geo


## Wandtelefon mit Kringelkabel, Mitte bei Höhe 0.
static func phone() -> Geo:
	var geo := Geo.new()
	var shell := Geo.material(Color(0.12, 0.13, 0.14), 0.4)
	geo.box(shell, Vector3(0.18, 0.23, 0.055), Vector3(0, 0, 0.0275), Vector3.ZERO, 0.012)
	geo.box(RoomParts.steel(), Vector3(0.085, 0.024, 0.003), Vector3(0.035, 0.075, 0.056))
	for i in 12:
		geo.box(RoomParts.white(), Vector3(0.018, 0.014, 0.006), Vector3(0.008 + (i % 3) * 0.027, 0.035 - (i / 3) * 0.025, 0.057), Vector3.ZERO, 0.002)
	# Hörer in der Gabel, Ohr und Mund dicker
	geo.box(shell, Vector3(0.036, 0.2, 0.026), Vector3(-0.056, 0, 0.082), Vector3.ZERO, 0.01)
	for y: float in [-0.085, 0.085]:
		geo.box(shell, Vector3(0.048, 0.05, 0.04), Vector3(-0.056, y, 0.072), Vector3.ZERO, 0.012)
	var cord: Array[Vector3] = []
	for i in 57:
		var part := i / 56.0
		cord.append(Vector3(lerpf(-0.056, 0.03, part) + sin(i * PI / 2) * 0.007, -0.11 - sin(part * PI) * 0.26, 0.045 + cos(i * PI / 2) * 0.007))
	geo.hose(shell, 0.0025, cord, 1, 5)
	return geo


## Ecke der Betriebsmannschaft: Wandbord mit Pokal, Ball und Wimpel. Bordfläche bei Höhe 0.
static func team_shelf() -> Geo:
	var geo := Geo.new()
	geo.box(OfficeParts.pale_wood(), Vector3(0.8, 0.026, 0.2), Vector3(0, -0.013, 0.1), Vector3.ZERO, 0.005)
	for x: float in [-0.3, 0.3]:
		geo.box(RoomParts.steel(), Vector3(0.02, 0.12, 0.012), Vector3(x, -0.086, 0.006))
		geo.rod(RoomParts.steel(), 0.006, Vector3(x, -0.14, 0.012), Vector3(x, -0.027, 0.16), 6)
	var gold := Geo.material(Color(0.85, 0.62, 0.2), 0.28, 0.85)
	geo.box(RoomParts.dark(), Vector3(0.09, 0.045, 0.09), Vector3(-0.27, 0.0225, 0.1), Vector3(0, 12, 0), 0.004)
	RoomParts.loft(geo, gold, [[0.045, 0.03, 0.03], [0.06, 0.012, 0.012], [0.11, 0.01, 0.01], [0.13, 0.035, 0.035], [0.18, 0.055, 0.055], [0.235, 0.06, 0.06], [0.235, 0.053, 0.053], [0.15, 0.03, 0.03], [0.149, 0.001, 0.001]], RoomParts.at(-0.27, 0, 0.1), 22)
	for side: float in [-1.0, 1.0]:
		geo.hose(gold, 0.004, [Vector3(-0.27 + side * 0.055, 0.215, 0.1), Vector3(-0.27 + side * 0.09, 0.2, 0.1), Vector3(-0.27 + side * 0.08, 0.16, 0.1), Vector3(-0.27 + side * 0.045, 0.155, 0.1)], 4)
	# Abgewetzter Ball in einem Ring, damit er nicht rollt
	geo.ring(RoomParts.dark(), 0.05, 0.007, Vector3(0.0, 0.006, 0.105))
	geo.sphere(Geo.material(Color(0.82, 0.8, 0.74), 0.7), 0.1, Vector3(0.0, 0.092, 0.105), Vector3.ONE, 22)
	for spot: Vector3 in [Vector3(0.1, 0.5, 0.86), Vector3(-0.75, 0.15, 0.64), Vector3(0.72, -0.25, 0.64), Vector3(-0.2, -0.6, 0.77), Vector3(0.6, 0.75, 0.25), Vector3(-0.45, 0.85, 0.2)]:
		var out := spot.normalized()
		geo.sphere(RoomParts.dark(), 0.03, Vector3(0.0, 0.092, 0.105) + out * 0.0725, Vector3.ONE, 10)
	return geo


## Wimpel an der Schnur, hängt ab Höhe 0.
static func pennant(color: Color) -> Geo:
	var geo := Geo.new()
	var cloth := RoomParts.cloth(color)
	geo.rod(RoomParts.steel(), 0.004, Vector3(-0.1, 0, 0.012), Vector3(0.1, 0, 0.012), 6)
	geo.hose(RoomParts.white(), 0.0015, [Vector3(-0.095, 0, 0.012), Vector3(0, 0.07, 0.008), Vector3(0.095, 0, 0.012)], 2)
	_flag(geo, cloth, Vector2(0.18, 0.26), Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.01)))
	_flag(geo, RoomParts.cloth(Color(0.95, 0.7, 0.1)), Vector2(0.1, 0.145), Transform3D(Basis.IDENTITY, Vector3(0, -0.035, 0.0108)))
	return geo


## Dreieckiges Fähnchen, hängt mit der Oberkante am Ursprung von `place`, Spitze nach unten.
static func _flag(geo: Geo, mat: Material, size: Vector2, place: Transform3D) -> void:
	var turned := place.basis * Basis(Vector3.BACK, PI)
	var where := Transform3D(turned * Basis.from_scale(Vector3(size.x, size.y, 0.0015)), place * Vector3(0, -size.y / 2, 0))
	geo.append(mat, PrismMesh.new().get_mesh_arrays(), where, turned)


## Faltblätter im Wandständer, Unterkante bei Höhe 0. Ein Fach ist fast leer.
static func leaflets() -> Geo:
	var geo := Geo.new()
	var clear := Geo.material(Color(0.7, 0.74, 0.76), 0.2)
	geo.box(clear, Vector3(0.36, 0.62, 0.006), Vector3(0, 0.31, 0.003), Vector3.ZERO, 0.002)
	for row in 2:
		for column in 2:
			var at := Vector3(-0.09 + column * 0.18, 0.02 + row * 0.3, 0)
			geo.box(clear, Vector3(0.14, 0.09, 0.004), at + Vector3(0, 0.045, 0.052), Vector3.ZERO, 0.001)
			geo.box(clear, Vector3(0.14, 0.004, 0.05), at + Vector3(0, 0.002, 0.028))
			for i in 1 if row == 0 and column == 1 else 5:
				var lean := RoomParts.at(at.x + (i % 2) * 0.004, at.y + 0.115, 0.014 + i * 0.006, Vector3(-3, 0, (i % 3 - 1) * 1.2))
				geo.box(Geo.material(Color(0.88, 0.87, 0.82), 0.6), Vector3(0.11, 0.22, 0.002), lean.origin, Vector3(-3, 0, (i % 3 - 1) * 1.2))
				DecoPrint.put(geo, ["faltblatt", "faltblatt_2"][(row + column) % 2], 0.22, lean * RoomParts.at(0, 0, 0.0014))
	return geo


## Rauchmelder unter der Decke (y = 0) mit rotem Lämpchen.
static func smoke_alarm() -> Geo:
	var geo := Geo.new()
	geo.cylinder(RoomParts.white(), 0.052, 0.028, Vector3(0, -0.014, 0), Vector3.ZERO, 0.058, 22)
	geo.cylinder(RoomParts.dark(), 0.04, 0.004, Vector3(0, -0.03, 0), Vector3.ZERO, -1.0, 18)
	geo.cylinder(RoomParts.white(), 0.038, 0.012, Vector3(0, -0.037, 0), Vector3.ZERO, 0.042, 18)
	geo.sphere(Geo.material(GLOW, 0.4), 0.004, Vector3(0.03, -0.043, 0), Vector3.ONE, 8)
	return geo


## Eimer mit etwas Wasser, fängt Tropfen auf.
static func drip_bucket() -> Geo:
	var geo := Geo.new()
	RoomParts.pour(geo, RoomParts.bucket(Color(0.55, 0.1, 0.08)), Transform3D.IDENTITY)
	geo.cylinder(Geo.material(Color(0.2, 0.25, 0.27), 0.05), 0.112, 0.002, Vector3(0, 0.12, 0), Vector3.ZERO, -1.0, 20)
	return geo


# --- Kantine und Küche --------------------------------------------------------------------------


const KICKER := Vector3(1.32, 0.88, 0.74)


## Tischkicker, Mitte im Ursprung, die Längsseite zeigt nach vorn. Die Stangen sind verdreht, wie nach einem Spiel.
static func kicker() -> Geo:
	var geo := Geo.new()
	var wood := Wear.wood(Color(0.34, 0.2, 0.12), 0.8)
	var field := Geo.material(Color(0.07, 0.34, 0.14), 0.7)
	var line := Geo.material(Color(0.8, 0.82, 0.78), 0.8)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			geo.box(RoomParts.dark(), Vector3(0.075, 0.62, 0.075), Vector3(x * 0.56, 0.31, z * 0.28), Vector3.ZERO, 0.006)
		geo.box(wood, Vector3(0.035, 0.27, KICKER.z), Vector3(x * (KICKER.x / 2 - 0.0175), 0.745, 0), Vector3.ZERO, 0.006)
		geo.box(wood, Vector3(KICKER.x - 0.07, 0.27, 0.03), Vector3(0, 0.745, x * (KICKER.z / 2 - 0.015)), Vector3.ZERO, 0.006)
		# Tor und Zähler
		geo.box(RoomParts.dark(), Vector3(0.003, 0.09, 0.2), Vector3(x * (KICKER.x / 2 - 0.0365), 0.79, 0))
		geo.rod(RoomParts.steel(), 0.003, Vector3(x * 0.62, 0.92, -0.2), Vector3(x * 0.62, 0.92, 0.2), 6)
		for i in 10:
			var spot := -0.17 + i * 0.024 + (0.1 if i > (6 if x > 0.0 else 3) else 0.0)
			geo.sphere(Geo.paint(Color(0.75, 0.08, 0.05) if x > 0.0 else Color(0.08, 0.2, 0.6)), 0.011, Vector3(x * 0.62, 0.92, spot), Vector3.ONE, 8)
		for z: float in [-0.2, 0.2]:
			geo.rod(RoomParts.steel(), 0.003, Vector3(x * 0.62, 0.88, z), Vector3(x * 0.62, 0.922, z), 6)
	geo.box(wood, Vector3(KICKER.x - 0.07, 0.03, KICKER.z - 0.06), Vector3(0, 0.63, 0))
	geo.box(field, Vector3(KICKER.x - 0.07, 0.006, KICKER.z - 0.06), Vector3(0, 0.735, 0))
	geo.box(line, Vector3(0.008, 0.001, KICKER.z - 0.06), Vector3(0, 0.7385, 0))
	geo.ring(line, 0.1, 0.0025, Vector3(0, 0.737, 0))
	# Acht Stangen: Zahl der Figuren, Seite
	var men := [1, 2, 3, 5, 5, 3, 2, 1]
	for i in 8:
		var red: bool = i in [0, 1, 3, 5]
		var tone := Geo.paint(Color(0.75, 0.08, 0.05) if red else Color(0.08, 0.2, 0.6))
		var x := -0.525 + i * 0.15
		var side := 1.0 if red else -1.0
		var push := ((i * 37) % 9 - 4) * 0.008
		geo.rod(RoomParts.steel(), 0.007, Vector3(x, 0.82, -side * (KICKER.z / 2 + 0.05 - push)), Vector3(x, 0.82, side * (KICKER.z / 2 + 0.09 + push)), 8)
		geo.rod(RoomParts.dark(), 0.016, Vector3(x, 0.82, side * (KICKER.z / 2 + 0.07 + push)), Vector3(x, 0.82, side * (KICKER.z / 2 + 0.17 + push)), 10)
		var lean := Vector3(0, 0, [0, 18, -35, 8, 80, -12, 25, -5][i])
		for k: int in men[i]:
			var spot := RoomParts.at(x, 0.82, (k - (men[i] - 1) / 2.0) * [0.0, 0.0, 0.26, 0.19, 0.0, 0.115][men[i]] + push, lean)
			geo.box(tone, Vector3(0.022, 0.066, 0.032), spot * Vector3(0, -0.012, 0), lean, 0.006)
			geo.box(tone, Vector3(0.03, 0.02, 0.02), spot * Vector3(0.004, -0.058, 0), lean, 0.004)
			geo.sphere(Geo.material(Color(0.82, 0.62, 0.48), 0.5), 0.013, spot * Vector3(0, 0.034, 0), Vector3.ONE, 8)
	geo.sphere(RoomParts.white(), 0.017, Vector3(0.21, 0.755, 0.13), Vector3.ONE, 10)
	return geo


## Serviettenspender, steht im Ursprung.
static func napkins() -> Geo:
	var geo := Geo.new()
	geo.box(RoomParts.steel(), Vector3(0.13, 0.004, 0.1), Vector3(0, 0.002, 0))
	for z: float in [-1.0, 1.0]:
		geo.box(RoomParts.steel(), Vector3(0.12, 0.09, 0.003), Vector3(0, 0.049, z * 0.036), Vector3(z * 6.0, 0, 0), 0.001)
	for i in 5:
		geo.box(Geo.material(Color(0.93, 0.92, 0.88), 0.95), Vector3(0.105, 0.1, 0.007), Vector3((i % 2) * 0.004, 0.055, -0.022 + i * 0.011), Vector3((i - 2) * 2.0, 0, 0))
	return geo


## Aufgeschlagene Zeitung mit halb gelöstem Rätsel und Stift.
static func newspaper() -> Geo:
	var geo := Geo.new()
	geo.box(Geo.material(Color(0.86, 0.85, 0.81), 0.95), Vector3(0.302, 0.005, 0.307), Vector3(0, 0.0025, 0))
	DecoPrint.put(geo, "raetsel", 0.305, RoomParts.at(0, 0.0056, 0, Vector3(-90, 0, 0)))
	geo.rod(Geo.paint(Color(0.08, 0.2, 0.6)), 0.004, Vector3(0.02, 0.0098, 0.03), Vector3(0.13, 0.0098, -0.05), 8)
	return geo


## Brotdose, Deckel daneben, ein angebissenes Brot und ein Apfel.
static func lunchbox(color: Color) -> Geo:
	var geo := Geo.new()
	var shell := Geo.material(color, 0.45)
	geo.box(shell, Vector3(0.18, 0.006, 0.13), Vector3(0, 0.003, 0), Vector3.ZERO, 0.002)
	for side: float in [-1.0, 1.0]:
		geo.box(shell, Vector3(0.005, 0.055, 0.13), Vector3(side * 0.0875, 0.0275, 0), Vector3.ZERO, 0.002)
		geo.box(shell, Vector3(0.18, 0.055, 0.005), Vector3(0, 0.0275, side * 0.0625), Vector3.ZERO, 0.002)
	geo.box(shell, Vector3(0.186, 0.012, 0.136), Vector3(0.05, 0.0075, 0.17), Vector3(0, 24, 0), 0.004)
	var crust := Geo.material(Color(0.5, 0.28, 0.12), 0.9)
	for i in 2:
		geo.box(crust, Vector3(0.09, 0.014, 0.085), Vector3(-0.035, 0.016 + i * 0.024, -0.005), Vector3(0, 6, 0), 0.005)
	geo.box(Geo.material(Color(0.9, 0.72, 0.25), 0.6), Vector3(0.094, 0.009, 0.09), Vector3(-0.035, 0.028, -0.005), Vector3(0, 9, 0), 0.002)
	geo.sphere(Geo.material(Color(0.62, 0.1, 0.06), 0.35), 0.033, Vector3(0.05, 0.038, 0.01), Vector3(1, 0.92, 1), 14)
	geo.rod(crust, 0.002, Vector3(0.05, 0.066, 0.01), Vector3(0.054, 0.082, 0.012), 5)
	return geo


## Thermoskanne, der Becher steht daneben.
static func thermos(color: Color) -> Geo:
	var geo := Geo.new()
	RoomParts.loft(geo, Geo.paint(color), [[0.0, 0.038, 0.038], [0.004, 0.041, 0.041], [0.2, 0.041, 0.041], [0.225, 0.03, 0.03]], Transform3D.IDENTITY, 22)
	RoomParts.loft(geo, RoomParts.dark(), [[0.225, 0.028, 0.028], [0.25, 0.028, 0.028], [0.253, 0.022, 0.022], [0.253, 0.001, 0.001]], Transform3D.IDENTITY, 18)
	RoomParts.loft(geo, RoomParts.steel(), [[0.0, 0.03, 0.03], [0.058, 0.037, 0.037], [0.058, 0.034, 0.034], [0.034, 0.031, 0.031], [0.034, 0.001, 0.001]], RoomParts.at(0.105, 0, 0.03), 20)
	geo.cylinder(Geo.material(Color(0.1, 0.045, 0.02), 0.15), 0.031, 0.002, Vector3(0.105, 0.037, 0.03), Vector3.ZERO, -1.0, 18)
	return geo


## Unterbrochenes Kartenspiel: Stapel, offene Reihe, zwei Hände verdeckt.
static func card_game() -> Geo:
	var geo := Geo.new()
	var card := func(item: String, x: float, y: float, z: float, turn: float) -> void:
		DecoPrint.put(geo, item, 0.088, RoomParts.at(x, y, z, Vector3(-90, turn, 0)))
	geo.box(RoomParts.white(), Vector3(0.058, 0.012, 0.087), Vector3(-0.1, 0.006, 0), Vector3(0, 8, 0))
	card.call("kartenruecken", -0.1, 0.0126, 0.0, 8.0)
	for i in 3:
		card.call("spielkarte", 0.0 + i * 0.045, 0.0012 + i * 0.0006, i * 0.006, -6.0 + i * 9.0)
	for side: float in [-1.0, 1.0]:
		for i in 4:
			card.call("kartenruecken", side * 0.03 + i * 0.016, 0.0012 + i * 0.0006, side * 0.24, (0.0 if side > 0.0 else 180.0) + 14.0 - i * 9.0)
	return geo


## Angeschnittener Geburtstagskuchen auf der Platte, mit Messer. gone: so viele der zwölf Stücke fehlen.
static func cake(gone: int) -> Geo:
	var geo := Geo.new()
	var place := Transform3D.IDENTITY
	RoomParts.loft(geo, KitchenParts.plate_white(), [[0.0, 0.1, 0.1], [0.006, 0.155, 0.155], [0.012, 0.17, 0.17], [0.009, 0.15, 0.15], [0.008, 0.001, 0.001]], place, 30)
	var dough := Geo.material(Color(0.5, 0.28, 0.13), 0.95)
	var cream := Geo.material(Color(0.93, 0.86, 0.76), 0.5)
	var icing := Geo.material(Color(0.3, 0.13, 0.06), 0.3)
	for i in range(gone, 12):
		var turn := i * 30.0
		# Je Stück ein Keil aus drei Lagen
		for layer: Array in [[0.012, 0.032, dough, 0.0], [0.032, 0.04, cream, 0.001], [0.04, 0.06, dough, 0.0], [0.06, 0.07, icing, 0.002]]:
			_wedge(geo, layer[2], 0.128 + layer[3], layer[0], layer[1], turn)
		geo.sphere(Geo.paint(Color(0.7, 0.05, 0.06)), 0.009, Vector3(cos(deg_to_rad(turn)) * 0.1, 0.077, -sin(deg_to_rad(turn)) * 0.1), Vector3.ONE, 8)
	geo.box(RoomParts.steel(), Vector3(0.16, 0.0025, 0.022), Vector3(0.02, 0.014, 0.225), Vector3(0, 12, 0), 0.001)
	geo.box(RoomParts.dark(), Vector3(0.1, 0.014, 0.02), Vector3(0.147, 0.012, 0.198), Vector3(0, 12, 0), 0.004)
	return geo


## Keil von 30 Grad um turn, von low bis high.
static func _wedge(geo: Geo, mat: Material, radius: float, low: float, high: float, turn: float) -> void:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var face := func(corners: Array[Vector3]) -> void:
		var from := points.size()
		var out := (corners[2] - corners[0]).cross(corners[1] - corners[0]).normalized()
		for i in corners.size():
			points.append(corners[i])
			normals.append(out)
			if i > 1:
				indices.append_array([from, from + i - 1, from + i])
	var rim: Array[Vector3] = []
	for i in 4:
		var angle := deg_to_rad(turn - 15.0 + i * 10.0)
		rim.append(Vector3(cos(angle) * radius, 0, -sin(angle) * radius))
	var up := Vector3.UP * high
	var down := Vector3.UP * low
	face.call([up, rim[3] + up, rim[2] + up, rim[1] + up, rim[0] + up] as Array[Vector3])
	face.call([down, down + rim[0], rim[0] + up, up] as Array[Vector3])
	face.call([down, up, rim[3] + up, rim[3] + down] as Array[Vector3])
	for i in 3:
		face.call([rim[i] + down, rim[i + 1] + down, rim[i + 1] + up, rim[i] + up] as Array[Vector3])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	geo.append(mat, arrays, Transform3D.IDENTITY, Basis.IDENTITY)


## Aufgeklappte Glückwunschkarte, steht von selbst, Bild nach +Z.
static func birthday_card() -> Geo:
	var geo := Geo.new()
	var paper := Geo.material(Color(0.93, 0.92, 0.88), 0.95)
	const HIGH := 0.17
	var wide := DecoPrint.wide("geburtstag", HIGH)
	for side: float in [1.0, -1.0]:
		var lean := RoomParts.at(0, HIGH / 2 * cos(deg_to_rad(14.0)) + 0.0005, side * HIGH / 2 * sin(deg_to_rad(14.0)), Vector3(-14.0 * side, 0, 0))
		geo.box(paper, Vector3(wide, HIGH, 0.0012), lean.origin, Vector3(-14.0 * side, 0, 0))
		if side > 0.0:
			DecoPrint.put(geo, "geburtstag", HIGH, lean * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.0012)))
	return geo


## Teller mit Krümeln und Gabel.
static func used_plate() -> Geo:
	var geo := Geo.new()
	RoomParts.loft(geo, KitchenParts.plate_white(), [[0.0, 0.05, 0.05], [0.006, 0.085, 0.085], [0.011, 0.095, 0.095], [0.008, 0.08, 0.08], [0.005, 0.001, 0.001]], Transform3D.IDENTITY, 24)
	for i in 9:
		var out := Vector2.RIGHT.rotated(i * 2.4) * (0.012 + i * 0.006)
		geo.box(Geo.material(Color(0.36, 0.18, 0.08), 0.9), Vector3.ONE * (0.004 + (i % 3) * 0.002), Vector3(out.x, 0.009, out.y), Vector3(i * 20, i * 50, 0))
	geo.box(RoomParts.steel(), Vector3(0.011, 0.002, 0.15), Vector3(0.05, 0.0135, 0.02), Vector3(0, 32, 0))
	return geo


## Girlande aus Papierwimpeln von -length/2 bis length/2, hängt durch.
static func garland(length: float, sag: float) -> Geo:
	var geo := Geo.new()
	var line: Array[Vector3] = []
	for i in 13:
		var x := i / 12.0 * 2.0 - 1.0
		line.append(Vector3(x * length / 2, -sag * (1.0 - x * x), 0.02))
	geo.hose(RoomParts.white(), 0.002, line, 2, 5)
	var tones: Array[Color] = [Color(0.8, 0.12, 0.1), Color(0.95, 0.7, 0.08), Color(0.1, 0.4, 0.68), Color(0.15, 0.5, 0.25)]
	var count := int(length / 0.2)
	for i in count:
		var x := ((i + 0.5) / count) * 2.0 - 1.0
		var at := Vector3(x * length / 2, -sag * (1.0 - x * x), 0.02)
		var tilt := rad_to_deg(atan(sag * 2.0 * x / (length / 2)))
		_flag(geo, Geo.material(tones[i % 4], 0.9), Vector2(0.13, 0.15), RoomParts.at(at.x, at.y, at.z, Vector3(0, 0, tilt)))
	return geo


## Wandregal mit Brettspielen, Büchern und Heften, Unterkante bei Höhe 0.
static func game_shelf() -> Geo:
	var geo := Geo.new()
	var wood := OfficeParts.pale_wood()
	for y: float in [0.0, 0.32, 0.608]:
		geo.box(wood, Vector3(1.0, 0.024, 0.26), Vector3(0, y + 0.012, 0.13), Vector3.ZERO, 0.004)
	for x: float in [-0.5, 0.5]:
		geo.box(wood, Vector3(0.024, 0.62, 0.26), Vector3(x, 0.31, 0.13), Vector3.ZERO, 0.004)
	for i in 3:
		var item: String = ["spiel_a", "spiel_b", "spiel_c"][i]
		var color: Color = [Color(0.75, 0.16, 0.12), Color(0.1, 0.35, 0.5), Color(0.16, 0.42, 0.24)][i]
		var spot := RoomParts.at(-0.29 + (i % 2) * 0.012, 0.054 + i * 0.061, 0.12, Vector3(0, (i - 1) * 2.5, 0))
		geo.box(Geo.material(color, 0.6), Vector3(0.33, 0.059, 0.22), spot.origin, Vector3(0, (i - 1) * 2.5, 0), 0.002)
		DecoPrint.put(geo, item, 0.056, spot * RoomParts.at(0, 0, 0.1108))
	var spines: Array[Color] = [Color(0.45, 0.12, 0.1), Color(0.12, 0.2, 0.35), Color(0.75, 0.68, 0.5), Color(0.2, 0.32, 0.2), Color(0.12, 0.12, 0.13)]
	var x := -0.05
	for i in 11:
		var thick := 0.022 + (i * 7 % 4) * 0.007
		var tall := 0.19 + (i * 5 % 4) * 0.018
		geo.box(Geo.material(spines[(i * 3) % 5], 0.75), Vector3(thick, tall, 0.15), Vector3(x + thick / 2, 0.024 + tall / 2, 0.13 + (i % 3) * 0.006), Vector3.ZERO, 0.003)
		x += thick + 0.001
	# Das letzte Buch ist umgekippt.
	geo.box(Geo.material(spines[1], 0.75), Vector3(0.026, 0.2, 0.15), Vector3(x + 0.052, 0.024 + 0.097, 0.13), Vector3(0, 0, 21), 0.003)
	for i in 6:
		geo.box(Geo.material([Color(0.8, 0.78, 0.72), Color(0.65, 0.2, 0.15), Color(0.2, 0.4, 0.55)][i % 3], 0.5), Vector3(0.21, 0.005, 0.2), Vector3(-0.3, 0.347 + i * 0.0052, 0.13), Vector3(0, (i * 13) % 17 - 8, 0))
	return geo


## Kaktus im Topf.
static func cactus() -> Geo:
	var geo := Geo.new()
	RoomParts.loft(geo, Geo.material(Color(0.55, 0.25, 0.14), 0.9), [[0.0, 0.035, 0.035], [0.055, 0.046, 0.046], [0.056, 0.052, 0.052], [0.075, 0.052, 0.052], [0.075, 0.044, 0.044], [0.066, 0.001, 0.001]], Transform3D.IDENTITY, 18)
	var green := Geo.material(Color(0.12, 0.3, 0.14), 0.8)
	RoomParts.loft(geo, green, [[0.06, 0.024, 0.024], [0.1, 0.031, 0.031], [0.16, 0.029, 0.029], [0.185, 0.017, 0.017], [0.19, 0.001, 0.001]], Transform3D.IDENTITY, 28, 2.0, 0.09)
	RoomParts.loft(geo, green, [[0.0, 0.012, 0.012], [0.04, 0.016, 0.016], [0.056, 0.008, 0.008], [0.058, 0.001, 0.001]], RoomParts.at(0.028, 0.115, 0, Vector3(0, 0, -38)), 20, 2.0, 0.09)
	geo.sphere(Geo.paint(Color(0.85, 0.25, 0.45)), 0.011, Vector3(0, 0.193, 0), Vector3(1, 0.7, 1), 8)
	return geo


## Kofferradio, Antenne halb ausgezogen.
static func radio() -> Geo:
	var geo := Geo.new()
	# Gleicher Stoff wie das Eisen der Werkbank, spart eine Fläche
	var chrome := Geo.material(RoomParts.STEEL, 0.5, 0.75)
	geo.box(Geo.material(Color(0.42, 0.1, 0.08), 0.5), Vector3(0.27, 0.15, 0.07), Vector3(0, 0.075, 0), Vector3.ZERO, 0.012)
	geo.cylinder(RoomParts.dark(), 0.052, 0.004, Vector3(-0.07, 0.07, 0.0365), Vector3(90, 0, 0), -1.0, 24)
	for i in 4:
		geo.ring(chrome, 0.012 + i * 0.012, 0.001, Vector3(-0.07, 0.07, 0.0385), Vector3(90, 0, 0))
	geo.box(Geo.material(Color(0.85, 0.8, 0.62), 0.3), Vector3(0.11, 0.035, 0.003), Vector3(0.065, 0.105, 0.036))
	geo.box(Geo.material(Color(0.75, 0.08, 0.05), 0.5), Vector3(0.002, 0.035, 0.002), Vector3(0.082, 0.105, 0.0375))
	for i in 2:
		geo.cylinder(chrome, 0.013, 0.012, Vector3(0.04 + i * 0.05, 0.05, 0.039), Vector3(90, 0, 0), -1.0, 14)
	geo.rod(chrome, 0.002, Vector3(0.12, 0.15, -0.02), Vector3(0.21, 0.4, -0.02), 6)
	geo.hose(RoomParts.dark(), 0.006, [Vector3(-0.11, 0.148, 0), Vector3(-0.1, 0.18, 0), Vector3(0.09, 0.18, 0), Vector3(0.1, 0.148, 0)], 4)
	return geo


# --- Chefbüro -----------------------------------------------------------------------------------


## Fernglas, steht auf den Objektiven.
static func binoculars() -> Geo:
	var geo := Geo.new()
	var skin := Geo.material(Color(0.05, 0.055, 0.05), 0.7)
	for x: float in [-0.034, 0.034]:
		RoomParts.loft(geo, skin, [[0.0, 0.029, 0.029], [0.045, 0.029, 0.029], [0.075, 0.021, 0.021], [0.12, 0.018, 0.018], [0.125, 0.021, 0.021], [0.14, 0.021, 0.021], [0.14, 0.001, 0.001]], RoomParts.at(x, 0, 0), 18)
	geo.box(skin, Vector3(0.05, 0.05, 0.014), Vector3(0, 0.08, 0), Vector3.ZERO, 0.004)
	geo.cylinder(RoomParts.steel(), 0.008, 0.022, Vector3(0, 0.112, 0), Vector3.ZERO, -1.0, 12)
	return geo


## Puttmatte mit Loch, einem Ball knapp daneben und zweien davor. Liegt längs +Z, der Schläger lehnt woanders.
static func putting_mat() -> Geo:
	var geo := Geo.new()
	var green := RoomParts.cloth(Color(0.06, 0.27, 0.1))
	geo.box(green, Vector3(0.36, 0.008, 2.5), Vector3(0, 0.004, 0), Vector3.ZERO, 0.002)
	geo.box(green, Vector3(0.36, 0.008, 0.34), Vector3(0, 0.022, 1.09), Vector3(-6, 0, 0), 0.002)
	geo.cylinder(RoomParts.dark(), 0.054, 0.002, Vector3(0, 0.0315, 1.12), Vector3(-6, 0, 0), -1.0, 22)
	geo.ring(RoomParts.white(), 0.055, 0.0025, Vector3(0, 0.0315, 1.12), Vector3(-6, 0, 0))
	for spot: Vector2 in [Vector2(0.1, 0.95), Vector2(-0.03, -0.95), Vector2(0.06, -1.02)]:
		geo.sphere(RoomParts.white(), 0.0213, Vector3(spot.x, 0.0293 if spot.y < 0.9 else 0.038, spot.y), Vector3.ONE, 12)
	return geo


## Putter, an die Wand gelehnt: Kopf auf dem Boden, Griff oben an der Wand.
static func putter() -> Geo:
	var geo := Geo.new()
	var foot := Vector3(0, 0.03, 0.24)
	var top := Vector3(0.03, 0.86, 0.016)
	geo.rod(RoomParts.steel(), 0.005, foot, top, 8)
	geo.rod(RoomParts.dark(), 0.012, foot.lerp(top, 0.72), top, 10)
	geo.box(RoomParts.steel(), Vector3(0.11, 0.026, 0.026), Vector3(0.035, 0.014, 0.245), Vector3.ZERO, 0.006)
	return geo


## Modell-Lkw für den Sims, Länge etwa 24 cm, Front nach +X.
static func toy_truck(color: Color) -> Geo:
	var geo := Geo.new()
	var paint := Geo.paint(color)
	geo.box(RoomParts.white(), Vector3(0.16, 0.055, 0.046), Vector3(-0.03, 0.05, 0), Vector3.ZERO, 0.002)
	geo.box(paint, Vector3(0.16, 0.012, 0.0465), Vector3(-0.03, 0.036, 0), Vector3.ZERO, 0.002)
	geo.box(paint, Vector3(0.042, 0.052, 0.045), Vector3(0.082, 0.043, 0), Vector3.ZERO, 0.006)
	geo.box(RoomParts.dark(), Vector3(0.003, 0.018, 0.038), Vector3(0.1025, 0.052, 0))
	geo.box(RoomParts.dark(), Vector3(0.21, 0.008, 0.03), Vector3(-0.005, 0.018, 0))
	for x: float in [-0.092, -0.07, 0.03, 0.082]:
		geo.cylinder(RoomParts.dark(), 0.012, 0.046, Vector3(x, 0.012, 0), Vector3(90, 0, 0), -1.0, 14)
	return geo


## Läufer mit Kante.
static func rug(size: Vector2, color: Color) -> Geo:
	var geo := Geo.new()
	geo.box(RoomParts.cloth(color), Vector3(size.x, 0.01, size.y), Vector3(0, 0.005, 0), Vector3.ZERO, 0.004)
	for inset: float in [0.09, 0.14]:
		for side: float in [-1.0, 1.0]:
			geo.box(RoomParts.cloth(Color(0.62, 0.55, 0.4)), Vector3(size.x - inset * 2.0, 0.001, 0.014), Vector3(0, 0.0102, side * (size.y / 2 - inset)))
			geo.box(RoomParts.cloth(Color(0.62, 0.55, 0.4)), Vector3(0.014, 0.001, size.y - inset * 2.0), Vector3(side * (size.x / 2 - inset), 0.0102, 0))
	return geo


## Archivkartons, zwei nebeneinander und einer obenauf.
static func archive_boxes() -> Geo:
	var geo := Geo.new()
	for i in 3:
		var turn := Vector3(0, [2.0, -5.0, 8.0][i], 0)
		var at := Vector3([-0.21, 0.21, -0.12][i], 0.13 + (0.262 if i == 2 else 0.0), 0.2)
		geo.box(RoomParts.card(i), Vector3(0.38, 0.26, 0.3), at, turn, 0.004)
		var place := RoomParts.at(at.x, at.y, at.z, turn)
		geo.box(RoomParts.card(i + 1), Vector3(0.392, 0.05, 0.312), place * Vector3(0, 0.106, 0), turn, 0.003)
		geo.box(RoomParts.dark(), Vector3(0.09, 0.026, 0.002), place * Vector3(0, 0.03, 0.1505), turn, 0.001)
		geo.box(RoomParts.white(), Vector3(0.14, 0.06, 0.002), place * Vector3(0, -0.05, 0.1505), turn)
	return geo


# --- Umkleiden und WC ---------------------------------------------------------------------------


## Gummimatte aus Stegen, Mitte im Ursprung.
static func rubber_mat(size: Vector2) -> Geo:
	var geo := Geo.new()
	var rubber := Geo.material(Color(0.13, 0.17, 0.2), 0.95)
	var bars := int(size.y / 0.06)
	for i in bars:
		geo.box(rubber, Vector3(size.x, 0.008, 0.042), Vector3(0, 0.007, (i - (bars - 1) / 2.0) * 0.06))
	for i in int(size.x / 0.3) + 1:
		geo.box(rubber, Vector3(0.03, 0.006, size.y), Vector3(-size.x / 2 + 0.02 + i * (size.x - 0.04) / int(size.x / 0.3), 0.003, 0))
	return geo


## Kleiner Basketballkorb über den Wäschewagen, ein Handtuch blieb hängen. Ring bei Höhe 0.
static func hoop() -> Geo:
	var geo := Geo.new()
	geo.box(RoomParts.white(), Vector3(0.5, 0.36, 0.014), Vector3(0, 0.13, 0.007), Vector3.ZERO, 0.004)
	var red := Geo.paint(Color(0.85, 0.2, 0.04))
	for y: float in [0.02, 0.17]:
		geo.box(red, Vector3(0.2, 0.012, 0.002), Vector3(0, y, 0.015))
	for x: float in [-0.094, 0.094]:
		geo.box(red, Vector3(0.012, 0.15, 0.002), Vector3(x, 0.095, 0.015))
	geo.ring(red, 0.13, 0.006, Vector3(0, 0, 0.16))
	geo.box(red, Vector3(0.07, 0.05, 0.03), Vector3(0, 0, 0.022), Vector3.ZERO, 0.004)
	var net := RoomParts.white()
	for i in 12:
		for way: float in [-1.0, 1.0]:
			var from := Vector3(0.13, 0, 0).rotated(Vector3.UP, i * TAU / 12)
			var to := Vector3(0.082, -0.2, 0).rotated(Vector3.UP, (i + way * 1.5) * TAU / 12)
			geo.rod(net, 0.0022, from + Vector3(0, 0, 0.16), to + Vector3(0, 0, 0.16), 4)
	RoomParts.pour(geo, RoomParts.towel(RoomParts.TOWELS[0], 0.15), RoomParts.at(0.095, 0.008, 0.249, Vector3(0, 47, 3)))
	return geo


## Personenwaage.
static func scales() -> Geo:
	var geo := Geo.new()
	geo.box(Geo.material(Color(0.82, 0.83, 0.82), 0.4), Vector3(0.3, 0.035, 0.3), Vector3(0, 0.026, 0), Vector3.ZERO, 0.012)
	geo.box(RoomParts.dark(), Vector3(0.25, 0.003, 0.18), Vector3(0, 0.0445, 0.04))
	geo.cylinder(RoomParts.white(), 0.034, 0.004, Vector3(0, 0.0455, -0.095), Vector3.ZERO, -1.0, 20)
	geo.box(Geo.paint(Color(0.8, 0.05, 0.04)), Vector3(0.003, 0.001, 0.028), Vector3(0.006, 0.048, -0.1), Vector3(0, -24, 0))
	for x: float in [-0.11, 0.11]:
		for z: float in [-0.11, 0.11]:
			geo.cylinder(RoomParts.dark(), 0.014, 0.01, Vector3(x, 0.005, z), Vector3.ZERO, -1.0, 10)
	return geo


## Eine einzelne Socke.
static func sock(color: Color) -> Geo:
	var geo := Geo.new()
	geo.box(RoomParts.cloth(color), Vector3(0.075, 0.018, 0.16), Vector3(0, 0.009, 0), Vector3.ZERO, 0.008)
	geo.box(RoomParts.cloth(color), Vector3(0.075, 0.02, 0.12), Vector3(0.035, 0.012, 0.1), Vector3(0, 52, 0), 0.008)
	geo.box(RoomParts.white(), Vector3(0.077, 0.019, 0.02), Vector3(0, 0.01, -0.055), Vector3.ZERO, 0.006)
	return geo


## Klobürste im Halter und Ersatzrollen gehören in jede Kabine: hier zwei Rollen übereinander.
static func spare_rolls() -> Geo:
	var geo := Geo.new()
	for i in 2:
		geo.cylinder(Geo.material(Color(0.9, 0.9, 0.88), 1.0), 0.054, 0.098, Vector3(i * 0.006, 0.049 + i * 0.099, 0), Vector3.ZERO, -1.0, 20)
		geo.cylinder(Geo.material(Color(0.5, 0.4, 0.3), 1.0), 0.02, 0.0995, Vector3(i * 0.006, 0.049 + i * 0.099, 0), Vector3.ZERO, -1.0, 14)
	return geo


## Klobürste im Halter.
static func brush() -> Geo:
	var geo := Geo.new()
	RoomParts.loft(geo, RoomParts.white(), [[0.0, 0.05, 0.05], [0.01, 0.055, 0.055], [0.13, 0.048, 0.048], [0.13, 0.042, 0.042], [0.05, 0.04, 0.04], [0.05, 0.001, 0.001]], Transform3D.IDENTITY, 18)
	geo.rod(RoomParts.white(), 0.007, Vector3(0, 0.06, 0), Vector3(0.012, 0.36, 0), 8)
	geo.sphere(RoomParts.white(), 0.012, Vector3(0.012, 0.365, 0), Vector3.ONE, 8)
	return geo


# --- Draußen am Eingang -------------------------------------------------------------------------


## Briefkasten, aus dem Schlitz schaut Post. Mitte bei Höhe 0.
static func letterbox() -> Geo:
	var geo := Geo.new()
	geo.box(Wear.lacquer(Color(0.12, 0.2, 0.34), 0.4), Vector3(0.36, 0.34, 0.11), Vector3(0, 0, 0.055), Vector3.ZERO, 0.008)
	geo.box(Wear.lacquer(Color(0.12, 0.2, 0.34), 0.4), Vector3(0.38, 0.012, 0.15), Vector3(0, 0.175, 0.07), Vector3(9, 0, 0), 0.004)
	geo.box(RoomParts.dark(), Vector3(0.27, 0.022, 0.002), Vector3(0, 0.1, 0.111))
	geo.box(Geo.material(Color(0.9, 0.89, 0.85), 0.9), Vector3(0.21, 0.004, 0.12), Vector3(-0.01, 0.1, 0.14), Vector3(14, 3, 2))
	geo.cylinder(RoomParts.steel(), 0.01, 0.006, Vector3(0.12, -0.06, 0.112), Vector3(90, 0, 0), -1.0, 12)
	geo.box(RoomParts.white(), Vector3(0.1, 0.035, 0.002), Vector3(-0.06, -0.03, 0.111))
	return geo


## Streugutkiste mit schrägem Deckel, daneben lehnt die Schaufel.
static func grit_box() -> Geo:
	var geo := Geo.new()
	var yellow := Wear.plastic(Color(0.92, 0.66, 0.06), 0.6)
	geo.hull(yellow, PackedVector2Array([Vector2(0.04, 0.0), Vector2(0.0, 0.56), Vector2(0.6, 0.44), Vector2(0.56, 0.0)]), 0.88, Vector3.ZERO, 0.03, 0.02)
	geo.box(yellow, Vector3(0.96, 0.045, 0.68), Vector3(0, 0.53, 0.3), Vector3(11.5, 0, 0), 0.015)
	geo.box(RoomParts.dark(), Vector3(0.16, 0.03, 0.03), Vector3(0, 0.44, 0.62), Vector3.ZERO, 0.008)
	return geo


## Fahrrad am Bügel, Vorderrad nach -Z, lehnt leicht. Länge 1,7 m.
static func bicycle(color: Color, basket: bool) -> Geo:
	var geo := Geo.new()
	var frame := Geo.paint(color)
	var dark := RoomParts.dark()
	var steel := RoomParts.steel()
	const R := 0.33
	var back := Vector3(0, R, 0.52)
	var front := Vector3(0, R, -0.53)
	for hub: Vector3 in [back, front]:
		geo.ring(dark, R, 0.018, hub, Vector3(0, 0, 90))
		geo.ring(steel, R - 0.022, 0.007, hub, Vector3(0, 0, 90))
		geo.cylinder(steel, 0.02, 0.09, hub, Vector3(0, 0, 90), -1.0, 10)
		for i in 14:
			var out := Vector3(0, R - 0.02, 0).rotated(Vector3.RIGHT, i * TAU / 14)
			geo.rod(steel, 0.0014, hub, hub + out, 3)
	var crank := Vector3(0, 0.29, 0.09)
	var seat := Vector3(0, 0.79, 0.27)
	var head := Vector3(0, 0.78, -0.33)
	var neck := Vector3(0, 0.64, -0.37)
	for tube: Array in [[crank, seat, 0.015], [seat.lerp(crank, 0.08), head, 0.015], [crank, neck, 0.018], [seat.lerp(crank, 0.06), back, 0.009], [crank, back, 0.01], [head + Vector3(0, 0.05, 0.015), neck, 0.019]]:
		geo.rod(frame, tube[2], tube[0], tube[1], 10)
	for x: float in [-0.045, 0.045]:
		geo.rod(frame, 0.009, neck + Vector3(x, 0, 0), front + Vector3(x, 0, 0), 8)
	geo.rod(steel, 0.012, seat, seat + Vector3(0, 0.12, 0.045), 10)
	RoomParts.loft(geo, dark, [[0.0, 0.05, 0.1, 0.02], [0.025, 0.085, 0.135, 0.03], [0.05, 0.075, 0.13, 0.03], [0.055, 0.001, 0.001, 0.03]], RoomParts.at(0, seat.y + 0.11, seat.z + 0.03), 18)
	var bar := head + Vector3(0, 0.17, 0.05)
	geo.rod(steel, 0.012, head, bar, 10)
	geo.hose(steel, 0.011, [bar + Vector3(-0.28, 0.02, 0.17), bar + Vector3(-0.2, 0.03, 0.03), bar, bar + Vector3(0.2, 0.03, 0.03), bar + Vector3(0.28, 0.02, 0.17)], 5)
	for x: float in [-1.0, 1.0]:
		geo.rod(dark, 0.017, bar + Vector3(x * 0.262, 0.022, 0.11), bar + Vector3(x * 0.285, 0.02, 0.2), 10)
		geo.rod(steel, 0.008, crank + Vector3(x * 0.06, 0, 0), crank + Vector3(x * 0.07, -x * 0.12, x * 0.12), 8)
		geo.box(dark, Vector3(0.09, 0.02, 0.07), crank + Vector3(x * 0.12, -x * 0.12, x * 0.12), Vector3.ZERO, 0.005)
	geo.ring(steel, 0.09, 0.005, crank + Vector3(0.05, 0, 0), Vector3(0, 0, 90))
	# Schutzbleche, Rücklicht, Gepäckträger
	for hub: Vector3 in [back, front]:
		var arc: Array[Vector3] = []
		for i in 7:
			arc.append(hub + Vector3(0, R + 0.035, 0).rotated(Vector3.RIGHT, deg_to_rad(-55.0 + i * 25.0)))
		geo.hose(dark, 0.014, arc, 2, 6)
	geo.box(Geo.paint(Color(0.7, 0.02, 0.02)), Vector3(0.05, 0.03, 0.02), back + Vector3(0, 0.3, 0.33), Vector3.ZERO, 0.004)
	for x: float in [-0.06, 0.06]:
		geo.rod(dark, 0.006, Vector3(x, 0.76, 0.36), Vector3(x, 0.76, 0.76), 6)
		geo.rod(dark, 0.005, Vector3(x, 0.76, 0.66), back + Vector3(x * 0.8, 0, 0), 6)
	if basket:
		var wire := RoomParts.steel()
		var middle := head + Vector3(0, 0.05, -0.2)
		for y: float in [-0.1, 0.0, 0.1]:
			for side: float in [-1.0, 1.0]:
				geo.rod(wire, 0.004, middle + Vector3(-0.17, y, side * 0.12), middle + Vector3(0.17, y, side * 0.12), 5)
				geo.rod(wire, 0.004, middle + Vector3(side * 0.17, y, -0.12), middle + Vector3(side * 0.17, y, 0.12), 5)
		for i in 7:
			var x := -0.17 + i * 0.34 / 6
			for side: float in [-1.0, 1.0]:
				geo.rod(wire, 0.0025, middle + Vector3(x, -0.1, side * 0.12), middle + Vector3(x, 0.1, side * 0.12), 4)
			geo.rod(wire, 0.0025, middle + Vector3(x, -0.1, -0.12), middle + Vector3(x, -0.1, 0.12), 4)
	return geo


## Fahrradständer: Bügel nebeneinander, Abstand 0,75 m, Mitte im Ursprung.
static func bike_rack(count: int) -> Geo:
	var geo := Geo.new()
	var pipe := Geo.material(Color(0.5, 0.52, 0.54), 0.45, 0.7)
	for i in count:
		var x := (i - (count - 1) / 2.0) * 0.75
		geo.hose(pipe, 0.02, [Vector3(x, 0, -0.3), Vector3(x, 0.7, -0.3), Vector3(x, 0.78, -0.22), Vector3(x, 0.78, 0.22), Vector3(x, 0.7, 0.3), Vector3(x, 0, 0.3)], 4)
		for z: float in [-0.3, 0.3]:
			geo.cylinder(pipe, 0.045, 0.008, Vector3(x, 0.004, z), Vector3.ZERO, -1.0, 14)
	return geo


# --- Werkstatt ----------------------------------------------------------------------------------


## Lange Bohlen und Leisten auf Wandkonsolen, Unterkante der Konsolen bei Höhe 0.
static func wall_timber(length: float) -> Geo:
	var geo := Geo.new()
	var iron := RoomParts.dark()
	for x: float in [-length * 0.36, 0.0, length * 0.36]:
		geo.box(iron, Vector3(0.05, 0.75, 0.03), Vector3(x, 0.36, 0.015))
		for y: float in [0.1, 0.5]:
			geo.box(iron, Vector3(0.04, 0.035, 0.46), Vector3(x, y, 0.25), Vector3(-2, 0, 0))
			geo.rod(iron, 0.01, Vector3(x, y - 0.13, 0.03), Vector3(x, y, 0.3), 6)
	var woods := [WorkshopParts.fresh(), WorkshopParts.used(), WorkshopParts.old()]
	for part: Array in [[0.0, 0.1, 0.15, 0, 0.02], [0.0, 0.26, 0.15, 0, -0.12], [0.0, 0.4, 0.09, 1, 0.1], [0.042, 0.14, 0.15, 0, 0.16], [0.042, 0.31, 0.12, 2, -0.2],
			[0.4, 0.12, 0.2, 1, -0.05], [0.4, 0.33, 0.14, 0, 0.14], [0.442, 0.14, 0.17, 2, 0.08], [0.442, 0.34, 0.09, 0, -0.1], [0.484, 0.2, 0.12, 0, 0.2]]:
		geo.box(woods[part[3]], Vector3(length - absf(part[4]) * 3.0, 0.036, part[2]), Vector3(part[4], 0.145 + part[0] + part[1] * 0.035, part[1] + 0.03), Vector3(-2, 0, 0), 0.003)
	return geo


## Hakenleiste der Werkstatt: ein Rest vom Regalbrett mit krummen Nägeln, Höhe wie RoomParts.hook_rail.
static func nail_rail(length: float) -> Geo:
	var geo := Geo.new()
	geo.box(WorkshopParts.used(), Vector3(length, 0.1, 0.022), Vector3(0, 1.7, 0.011), Vector3(0, 0, 0.6), 0.003)
	for i in int((length - 0.1) / 0.22) + 1:
		geo.rod(RoomParts.dark(), 0.004, Vector3(-length / 2 + 0.1 + i * 0.22, 1.69, 0.02), Vector3(-length / 2 + 0.1 + i * 0.22, 1.715, 0.095), 6)
	return geo


## Schlichtes Wandbrett, Oberkante bei 0,012.
static func small_shelf(length: float) -> Geo:
	var geo := Geo.new()
	geo.box(WorkshopParts.used(), Vector3(length, 0.022, 0.2), Vector3(0, 0.001, 0.1), Vector3.ZERO, 0.003)
	for x: float in [-length * 0.36, length * 0.36]:
		geo.box(RoomParts.dark(), Vector3(0.02, 0.14, 0.012), Vector3(x, -0.08, 0.006))
		geo.rod(RoomParts.dark(), 0.006, Vector3(x, -0.13, 0.01), Vector3(x, -0.01, 0.16), 6)
	return geo


## Mit der Schablone gesprühtes Zeichen: eine Palette von vorn, gut zwei Meter breit.
static func pallet_sign() -> Geo:
	var geo := Geo.new()
	var paint := Geo.material(Color(0.9, 0.62, 0.08), 0.85)
	geo.box(paint, Vector3(2.1, 0.16, 0.003), Vector3(0, 0.3, 0.0015))
	geo.box(paint, Vector3(2.1, 0.12, 0.003), Vector3(0, -0.3, 0.0015))
	for x: float in [-0.87, 0.0, 0.87]:
		geo.box(paint, Vector3(0.36, 0.36, 0.003), Vector3(x, -0.01, 0.0015))
	return geo


## Unterstand aus Stahlrohr und Glas, Rückwand bei z = 0, offen nach +Z, 3,2 m breit. Leuchtröhre unter dem Dach.
static func shelter() -> Geo:
	var geo := Geo.new()
	var pipe := Wear.lacquer(Color(0.16, 0.24, 0.36), 0.4)
	const WIDE := 3.2
	const DEEP := 1.5
	for x: float in [-WIDE / 2, 0.0, WIDE / 2]:
		geo.box(pipe, Vector3(0.06, 2.3, 0.06), Vector3(x, 1.15, 0.03))
	for side: float in [-1.0, 1.0]:
		geo.box(pipe, Vector3(0.06, 2.42, 0.06), Vector3(side * WIDE / 2, 1.21, DEEP))
		for y: float in [0.22, 2.05]:
			geo.box(pipe, Vector3(0.04, 0.04, DEEP), Vector3(side * WIDE / 2, y, DEEP / 2))
		geo.box(Entrance.clear_glass(), Vector3(0.01, 1.78, DEEP - 0.1), Vector3(side * WIDE / 2, 1.135, DEEP / 2))
		geo.box(Geo.material(Color(0.9, 0.93, 0.95), 0.9), Vector3(0.014, 0.04, DEEP - 0.1), Vector3(side * WIDE / 2, 1.4, DEEP / 2))
	for y: float in [0.22, 2.05]:
		geo.box(pipe, Vector3(WIDE, 0.04, 0.04), Vector3(0, y, 0.03))
	geo.box(Entrance.clear_glass(), Vector3(WIDE - 0.1, 1.78, 0.01), Vector3(0, 1.135, 0.03))
	geo.box(pipe, Vector3(WIDE + 0.3, 0.07, DEEP + 0.45), Vector3(0, 2.42, DEEP / 2 + 0.05), Vector3(-4, 0, 0), 0.01)
	geo.box(Geo.material(Color(1.0, 0.88, 0.68), 0.5, 0.0, 2.2), Vector3(1.3, 0.03, 0.07), Vector3(0, 2.355, DEEP / 2))
	return geo


## Oberkante der Palette auf den Böcken
const JOB_HIGH := 0.9

## Kaputte Palette auf zwei Böcken, längs in x: ein Brett fehlt, das neue liegt schräg bereit.
static func trestle_job() -> Geo:
	var geo := Geo.new()
	var wood := WorkshopParts.used()
	const TOP := JOB_HIGH - 0.145
	for x: float in [-0.36, 0.36]:
		geo.box(wood, Vector3(0.09, 0.07, 1.0), Vector3(x, TOP - 0.035, 0))
		for z: float in [-0.4, 0.4]:
			for side: float in [-1.0, 1.0]:
				geo.box(wood, Vector3(0.05, TOP, 0.07), Vector3(x + side * 0.11, (TOP - 0.03) / 2, z), Vector3(0, 0, side * 11.0))
			geo.box(wood, Vector3(0.3, 0.05, 0.02), Vector3(x, 0.24, z))
	RoomParts.merge(geo, WorkshopParts.pallet(WorkshopParts.old(), [3], [], [1]), RoomParts.at(0, TOP, 0))
	geo.box(WorkshopParts.fresh(), Vector3(1.2, 0.022, 0.1), Vector3(0.06, JOB_HIGH + 0.012, 0.13), Vector3(0, 9, 0))
	return geo


## Schlauchtrommel an der Wand, Rückseite bei z = 0, Mitte im Ursprung.
static func hose_reel() -> Geo:
	var geo := Geo.new()
	geo.box(WorkshopParts.iron(), Vector3(0.16, 0.3, 0.012), Vector3(0, 0, 0.006))
	for z: float in [0.03, 0.15]:
		geo.cylinder(WorkshopParts.machine_paint(), 0.17, 0.008, Vector3(0, 0, z), Vector3(90, 0, 0), -1.0, 20)
	geo.cylinder(Workshop.hose_look(), 0.145, 0.11, Vector3(0, 0, 0.09), Vector3(90, 0, 0), -1.0, 20)
	return geo


## Niedriger Ledersessel, Lehne bei -Z, 0,82 m breit.
static func lounge_chair(color: Color) -> Geo:
	var geo := Geo.new()
	var hide := OfficeParts.leather(color)
	geo.box(hide, Vector3(0.8, 0.24, 0.74), Vector3(0, 0.24, 0), Vector3.ZERO, 0.03)
	geo.box(hide, Vector3(0.5, 0.13, 0.58), Vector3(0, 0.4, 0.07), Vector3.ZERO, 0.045)
	geo.box(hide, Vector3(0.52, 0.44, 0.15), Vector3(0, 0.57, -0.25), Vector3(-10, 0, 0), 0.05)
	for side: float in [-1.0, 1.0]:
		geo.box(hide, Vector3(0.14, 0.36, 0.74), Vector3(side * 0.34, 0.42, 0), Vector3.ZERO, 0.045)
		for z: float in [-0.3, 0.3]:
			geo.cylinder(RoomParts.dark(), 0.018, 0.13, Vector3(side * 0.33, 0.065, z), Vector3.ZERO, -1.0, 10)
	return geo


## Couchtisch 1,1 x 0,55 m mit Ablage, darauf Becher und ein Stapel Pläne.
static func coffee_table() -> Geo:
	var geo := Geo.new()
	var wood := OfficeParts.wood()
	geo.box(wood, Vector3(1.1, 0.035, 0.55), Vector3(0, 0.4, 0), Vector3.ZERO, 0.008)
	geo.box(wood, Vector3(0.98, 0.02, 0.43), Vector3(0, 0.15, 0))
	for x: float in [-0.5, 0.5]:
		for z: float in [-0.225, 0.225]:
			geo.box(RoomParts.dark(), Vector3(0.035, 0.385, 0.035), Vector3(x, 0.1925, z))
	OfficeParts.mug(geo, Vector3(-0.3, 0.418, 0.1), Color(0.75, 0.3, 0.12))
	OfficeParts.mug(geo, Vector3(0.34, 0.418, -0.12), Color(0.85, 0.84, 0.8))
	for i in 3:
		geo.box(Geo.material(Color(0.88, 0.87, 0.83), 0.9), Vector3(0.3, 0.003, 0.21), Vector3(0.02, 0.419 + i * 0.003, 0.0), Vector3(0, -8 + i * 7, 0))
	return geo


## Einzelner Arbeitshandschuh an einem Nagel, Finger nach unten, Rückseite bei z = 0.
static func lost_glove() -> Geo:
	var geo := Geo.new()
	var cloth := RoomParts.cloth(Color(0.55, 0.42, 0.15))
	var dark := RoomParts.cloth(Color(0.18, 0.2, 0.22))
	geo.cylinder(RoomParts.steel(), 0.003, 0.03, Vector3(0, 0, 0.015), Vector3(90, 0, 0), -1.0, 6)
	geo.box(dark, Vector3(0.095, 0.06, 0.024), Vector3(0, -0.02, 0.016), Vector3.ZERO, 0.01)
	geo.box(cloth, Vector3(0.1, 0.11, 0.026), Vector3(0, -0.095, 0.017), Vector3.ZERO, 0.012)
	for i in 4:
		var long: float = [0.066, 0.08, 0.076, 0.056][i]
		geo.box(cloth, Vector3(0.021, long, 0.02), Vector3(-0.037 + i * 0.0245, -0.143 - long / 2, 0.018), Vector3(4 + i, 0, -3 + i * 2), 0.009)
	geo.box(cloth, Vector3(0.022, 0.075, 0.02), Vector3(0.062, -0.125, 0.018), Vector3(0, 0, 28), 0.009)
	return geo


## Plastiktanne vom letzten Fest, halb in Stretchfolie, der Stern sitzt schief. Daneben ein offener Karton mit Kugeln.
static func fir_tree() -> Geo:
	var geo := Geo.new()
	var needles := Geo.material(Color(0.1, 0.27, 0.13), 0.95)
	var balls: Array[Color] = [Color(0.62, 0.08, 0.06), Color(0.8, 0.58, 0.18), Color(0.12, 0.25, 0.5)]
	geo.cylinder(Geo.material(Color(0.25, 0.15, 0.08), 0.9), 0.03, 0.5, Vector3(0, 0.25, 0), Vector3.ZERO, -1.0, 10)
	for i in 3:
		geo.box(RoomParts.dark(), Vector3(0.5, 0.02, 0.04), Vector3(0, 0.02, 0), Vector3(0, i * 60, 0), 0.005)
	for level in 6:
		var low := 0.26 + level * 0.23
		var wide := 0.46 - level * 0.068
		# Unten ist sie eingewickelt und deshalb schmaler.
		if level < 3:
			wide *= 0.66
		for ring in 11:
			var turn := TAU * (ring + 0.5 * (level % 2)) / 11.0
			var out := Vector3(sin(turn), 0, cos(turn))
			var tip := Vector3(0, low, 0) + out * wide
			var root := Vector3(0, low + 0.24, 0)
			geo.rod(needles, 0.009, root, tip, 5)
			# Seitentriebe, sonst sieht der Zweig wie ein Brett aus.
			for twig in 4:
				var from := root.lerp(tip, 0.3 + twig * 0.2)
				for side: float in [-1.0, 1.0]:
					geo.rod(needles, 0.008, from, from + out.rotated(Vector3.UP, side * 0.75) * (0.13 - twig * 0.018) * (wide + 0.45) + Vector3(0, -0.035, 0), 4)
			if level > 2 and (ring + level) % 4 == 0:
				RoomParts.loft(geo, Geo.material(balls[(ring + level) % 3], 0.15, 0.3), [[-0.03, 0.002, 0.002], [-0.018, 0.026, 0.026], [0.0, 0.032, 0.032], [0.018, 0.026, 0.026], [0.03, 0.002, 0.002]],
						Transform3D(Basis.IDENTITY, Vector3(0, low - 0.04, 0) + out * wide), 12)
	# Folie: straff und fast klar, zu sehen sind vor allem die schrägen Wickelkanten.
	var film := KitchenParts.clear(Color(0.8, 0.86, 0.9, 0.07), 0.12)
	RoomParts.loft(geo, film, [[0.24, 0.29, 0.29], [0.45, 0.3, 0.3], [0.7, 0.25, 0.25], [0.96, 0.18, 0.18]], Transform3D.IDENTITY, 20)
	var fold := KitchenParts.clear(Color(0.9, 0.94, 0.97, 0.3), 0.15)
	for turn in 4:
		var path: Array[Vector3] = []
		for i in 13:
			var around := TAU * i / 12.0 + turn * 0.9
			var high := 0.3 + turn * 0.17 + 0.02 * sin(around)
			var wide := remap(high, 0.3, 0.96, 0.3, 0.18) + 0.004
			path.append(Vector3(sin(around) * wide, high, cos(around) * wide))
		geo.hose(fold, 0.003, path, 2)
	# Stern mit fünf Zacken, etwas schief; er schaut zur Tür, also quer zur Tanne.
	var gold := Geo.material(Color(0.62, 0.45, 0.14), 0.35, 0.6)
	var top := Transform3D(Basis(Vector3.UP, deg_to_rad(75)) * Basis(Vector3.BACK, 0.2), Vector3(0.0, 1.78, 0))
	for i in 5:
		var spike := top * Transform3D(Basis(Vector3.BACK, TAU * i / 5.0), Vector3.ZERO)
		RoomParts.loft(geo, gold, [[0.0, 0.04, 0.024], [0.045, 0.026, 0.016], [0.12, 0.001, 0.001]], spike, 4)
	geo.rod(gold, 0.008, Vector3(0, 1.6, 0), Vector3(0.012, 1.74, 0), 6)
	return geo


## Karton mit Christbaumkugeln, eine ist herausgerollt.
static func bauble_box() -> Geo:
	var geo := Geo.new()
	var card := Geo.material(Color(0.5, 0.33, 0.17), 0.9)
	geo.box(card, Vector3(0.42, 0.012, 0.32), Vector3(0, 0.006, 0))
	for side: float in [-1.0, 1.0]:
		geo.box(card, Vector3(0.012, 0.22, 0.32), Vector3(side * 0.21, 0.11, 0))
		geo.box(card, Vector3(0.42, 0.22, 0.012), Vector3(0, 0.11, side * 0.16))
		geo.box(card, Vector3(0.15, 0.01, 0.32), Vector3(side * 0.275, 0.2, 0), Vector3(0, 0, side * -28.0))
	var tones: Array[Color] = [Color(0.62, 0.08, 0.06), Color(0.8, 0.58, 0.18), Color(0.12, 0.25, 0.5), Color(0.7, 0.7, 0.72)]
	for i in 13:
		var at := Vector3(-0.15 + (i % 4) * 0.1, 0.17 + (i % 3) * 0.018, -0.1 + (i / 4) * 0.068)
		if i == 12:
			at = Vector3(0.36, 0.039, 0.27)
		RoomParts.loft(geo, Geo.material(tones[i % 4], 0.15, 0.3), [[-0.039, 0.002, 0.002], [-0.026, 0.03, 0.03], [0.0, 0.04, 0.04], [0.026, 0.03, 0.03], [0.039, 0.002, 0.002]], Transform3D(Basis.IDENTITY, at), 14)
	return geo


## Wandbrett mit Eingemachtem: Gurken, Tomaten, Rote Bete, Pfirsiche.
static func preserves(length: float) -> Geo:
	var geo := Geo.new()
	geo.box(OfficeParts.pale_wood(), Vector3(length, 0.026, 0.2), Vector3(0, 0, 0.1), Vector3.ZERO, 0.004)
	for side: float in [-1.0, 1.0]:
		geo.box(RoomParts.dark(), Vector3(0.022, 0.16, 0.012), Vector3(side * (length / 2 - 0.18), -0.09, 0.006))
		geo.box(RoomParts.dark(), Vector3(0.022, 0.012, 0.16), Vector3(side * (length / 2 - 0.18), -0.019, 0.09))
	var tones: Array[Color] = [Color(0.3, 0.4, 0.1), Color(0.6, 0.12, 0.05), Color(0.32, 0.03, 0.1), Color(0.8, 0.45, 0.1)]
	var count := int(length / 0.125)
	for i in count:
		# Eins fehlt, das hat schon jemand gegessen.
		if i == count / 2 + 2:
			continue
		var tall := 0.14 + (i * 7 % 3) * 0.02
		var at := Vector3(-length / 2 + 0.07 + i * 0.125, 0.013, 0.1 + 0.012 * sin(i * 2.0))
		geo.cylinder(Geo.material(tones[(i / 2 + i % 3) % 4], 0.12), 0.046, tall, at + Vector3(0, tall / 2, 0), Vector3.ZERO, -1.0, 16)
		geo.cylinder(Geo.material([Color(0.75, 0.6, 0.25), Color(0.7, 0.72, 0.72)][i % 2], 0.3, 0.6), 0.044, 0.018, at + Vector3(0, tall + 0.009, 0), Vector3.ZERO, -1.0, 16)
		geo.box(Geo.material(Color(0.9, 0.88, 0.8), 0.9), Vector3(0.045, 0.04, 0.003), at + Vector3(0, tall * 0.5, 0.046))
	return geo


## Mauseloch in der Fußleiste, davor ein Stück Käse. Jemand meint es gut.
static func mouse_hole() -> Geo:
	var geo := Geo.new()
	var night := Geo.material(Color(0.01, 0.01, 0.01), 1.0)
	geo.box(night, Vector3(0.075, 0.05, 0.004), Vector3(0, 0.026, 0.014))
	geo.cylinder(night, 0.0375, 0.004, Vector3(0, 0.05, 0.014), Vector3(90, 0, 0), -1.0, 20)
	var cheese := Geo.material(Color(0.88, 0.62, 0.12), 0.5)
	geo.box(cheese, Vector3(0.05, 0.026, 0.032), Vector3(0.07, 0.014, 0.11), Vector3(0, 32, 0), 0.004)
	for i in 3:
		geo.box(cheese, Vector3.ONE * 0.007, Vector3(0.02 + i * 0.012, 0.004, 0.13 - i * 0.02), Vector3(0, i * 30, 0))
	return geo


## Vogelhäuschen aus Palettenresten. tone ohne Deckkraft: noch roh, das Dach fehlt auf einer Seite.
static func birdhouse(tone: Color) -> Geo:
	var geo := Geo.new()
	var raw := tone.a == 0.0
	var wall := WorkshopParts.fresh() if raw else Geo.material(tone, 0.85)
	var roof := WorkshopParts.used()
	geo.box(wall, Vector3(0.13, 0.15, 0.12), Vector3(0, 0.085, 0))
	geo.box(roof, Vector3(0.17, 0.012, 0.17), Vector3(0, 0.006, 0.01))
	# Giebel: ein auf die Spitze gestellter Balken, das Dach liegt darauf.
	geo.box(wall, Vector3(0.092, 0.092, 0.118), Vector3(0, 0.16, 0), Vector3(0, 0, 45))
	for side: float in [-1.0, 1.0]:
		if raw and side > 0.0:
			continue
		geo.box(roof, Vector3(0.13, 0.012, 0.17), Vector3(side * 0.042, 0.187, 0.01), Vector3(0, 0, side * -45.0))
	geo.cylinder(Geo.material(Color(0.02, 0.015, 0.01), 1.0), 0.02, 0.003, Vector3(0, 0.105, 0.061), Vector3(90, 0, 0), -1.0, 18)
	geo.rod(roof, 0.004, Vector3(0, 0.065, 0.06), Vector3(0, 0.065, 0.1), 6)
	return geo


## Platz für den Hund, der öfter mitkommt: karierte Decke, eine Ecke umgeschlagen, darauf ein Knoten zum Zerren.
static func dog_blanket() -> Geo:
	var geo := Geo.new()
	var plain := RoomParts.cloth(Color(0.33, 0.11, 0.09))
	var dark := RoomParts.cloth(Color(0.13, 0.1, 0.1))
	geo.box(plain, Vector3(0.78, 0.016, 0.44), Vector3(0, 0.008, 0), Vector3.ZERO, 0.006)
	for i in 5:
		geo.box(dark, Vector3(0.035, 0.003, 0.436), Vector3(-0.3 + i * 0.15, 0.0165, 0))
	for i in 3:
		geo.box(dark, Vector3(0.776, 0.003, 0.03), Vector3(0, 0.0172, -0.14 + i * 0.14))
	geo.box(plain, Vector3(0.24, 0.014, 0.15), Vector3(0.26, 0.026, 0.13), Vector3(0, 24, 3), 0.006)
	var rope := RoomParts.cloth(Color(0.72, 0.66, 0.52))
	geo.hose(rope, 0.013, [Vector3(-0.22, 0.032, -0.05), Vector3(-0.12, 0.032, 0.0), Vector3(-0.02, 0.032, -0.02), Vector3(0.05, 0.032, 0.03)], 4)
	for at: Vector3 in [Vector3(-0.2, 0.036, -0.04), Vector3(0.03, 0.036, 0.02)]:
		RoomParts.loft(geo, rope, [[-0.018, 0.008, 0.008], [-0.009, 0.022, 0.022], [0.009, 0.022, 0.022], [0.018, 0.008, 0.008]], Transform3D(Basis.IDENTITY, at), 10)
	return geo


## Wassernapf aus Blech, halb voll
static func dog_bowl() -> Geo:
	var geo := Geo.new()
	RoomParts.loft(geo, RoomParts.steel(), [[0.0, 0.1, 0.1], [0.05, 0.078, 0.078], [0.056, 0.076, 0.076], [0.052, 0.07, 0.07], [0.02, 0.062, 0.062]], Transform3D.IDENTITY, 24)
	geo.cylinder(Geo.material(Color(0.16, 0.2, 0.22), 0.04), 0.068, 0.002, Vector3(0, 0.036, 0), Vector3.ZERO, -1.0, 24)
	return geo


## Hundeleine an einem Hakenbrett: rotes Gurtband in Schlaufen, unten hängt der Karabiner. Ursprung: Haken an der Wand
static func dog_lead() -> Geo:
	var geo := Geo.new()
	var strap := RoomParts.cloth(Color(0.5, 0.08, 0.06))
	var steel := RoomParts.steel()
	geo.box(OfficeParts.pale_wood(), Vector3(0.24, 0.09, 0.018), Vector3(0, 0.0, 0.009), Vector3.ZERO, 0.004)
	for x: float in [-0.07, 0.07]:
		geo.rod(steel, 0.007, Vector3(x, 0, 0.018), Vector3(x, -0.012, 0.06), 8)
		geo.rod(steel, 0.007, Vector3(x, -0.012, 0.06), Vector3(x, 0.025, 0.072), 8)
	for i in 3:
		var low := -0.34 - i * 0.05
		var wide := 0.045 + i * 0.012
		geo.hose(strap, 0.009, [Vector3(-0.07, 0.004, 0.034 + i * 0.008), Vector3(-0.07 - wide, low * 0.5, 0.026 + i * 0.006), Vector3(-0.07, low, 0.026 + i * 0.006),
				Vector3(-0.07 + wide, low * 0.5, 0.026 + i * 0.006), Vector3(-0.07, 0.004, 0.036 + i * 0.008)], 8)
	# Freies Ende mit Karabiner
	geo.hose(strap, 0.009, [Vector3(-0.07, 0.006, 0.05), Vector3(-0.035, -0.12, 0.045), Vector3(-0.005, -0.4, 0.03), Vector3(-0.005, -0.56, 0.024)], 6)
	geo.rod(steel, 0.011, Vector3(-0.005, -0.555, 0.024), Vector3(-0.005, -0.585, 0.024), 10)
	for side: float in [-1.0, 1.0]:
		geo.rod(steel, 0.005, Vector3(-0.005, -0.585, 0.024), Vector3(-0.005 + side * 0.018, -0.605, 0.024), 8)
		geo.rod(steel, 0.005, Vector3(-0.005 + side * 0.018, -0.605, 0.024), Vector3(-0.005 + side * 0.016, -0.645, 0.024), 8)
		geo.rod(steel, 0.005, Vector3(-0.005 + side * 0.016, -0.645, 0.024), Vector3(-0.005, -0.66, 0.024), 8)
	return geo


## Pfannkuchen, der an der Decke klebt. Ursprung: Decke, hängt nach unten
static func stuck_pancake() -> Geo:
	var geo := Geo.new()
	var dough := Geo.material(Color(0.74, 0.5, 0.2), 0.7)
	RoomParts.loft(geo, dough, [[-0.012, 0.06, 0.05], [-0.01, 0.115, 0.108], [-0.001, 0.122, 0.112]], Transform3D.IDENTITY, 20)
	RoomParts.loft(geo, Geo.material(Color(0.46, 0.25, 0.08), 0.75), [[-0.0135, 0.002, 0.002], [-0.013, 0.075, 0.066], [-0.0105, 0.09, 0.08]], Transform3D.IDENTITY, 18)
	# Ein Lappen hat sich schon gelöst.
	geo.box(dough, Vector3(0.09, 0.006, 0.1), Vector3(0.1, -0.026, 0.02), Vector3(0, 12, -38), 0.003)
	return geo


## Zwei Schürzen an einem kurzen Hakenbrett, eine mit Tomatenfleck. Ursprung: Brett an der Wand
static func aprons() -> Geo:
	var geo := Geo.new()
	geo.box(OfficeParts.pale_wood(), Vector3(0.52, 0.08, 0.02), Vector3(0, 0, 0.01), Vector3.ZERO, 0.004)
	for i in 2:
		var x := -0.13 + i * 0.26
		var cloth := RoomParts.cloth([Color(0.72, 0.7, 0.64), Color(0.16, 0.24, 0.3)][i])
		geo.rod(RoomParts.steel(), 0.006, Vector3(x, -0.01, 0.02), Vector3(x, 0.01, 0.07), 8)
		geo.hose(cloth, 0.005, [Vector3(x - 0.05, -0.17, 0.035), Vector3(x - 0.03, -0.06, 0.045), Vector3(x, 0.004, 0.05), Vector3(x + 0.03, -0.06, 0.045), Vector3(x + 0.05, -0.17, 0.035)], 6)
		# Latz und Schoß hängen in Falten.
		for fold in 5:
			var side := (fold - 2) * 0.042
			var low := 0.74 - 0.03 * absf(sin(fold * 2.1 + i))
			geo.box(cloth, Vector3(0.05, low - 0.3, 0.014), Vector3(x + side, -0.17 - 0.24 - (low - 0.3) / 2, 0.036 + 0.008 * (fold % 2)), Vector3(0, 14 if fold % 2 else -14, 0), 0.004)
		geo.box(cloth, Vector3(0.13, 0.26, 0.012), Vector3(x, -0.29, 0.034), Vector3.ZERO, 0.004)
		geo.box(cloth, Vector3(0.2, 0.05, 0.016), Vector3(x, -0.425, 0.038), Vector3.ZERO, 0.004)
	geo.box(Geo.material(Color(0.5, 0.1, 0.05), 0.9), Vector3(0.05, 0.035, 0.002), Vector3(-0.12, -0.3, 0.041), Vector3(0, 0, 20), 0.0)
	return geo


## Wandbrett mit Gewürzdosen, eine ist umgefallen.
static func spices(length: float) -> Geo:
	var geo := small_shelf(length)
	var tones: Array[Color] = [Color(0.5, 0.14, 0.05), Color(0.62, 0.42, 0.08), Color(0.2, 0.26, 0.1), Color(0.24, 0.13, 0.07), Color(0.66, 0.62, 0.52)]
	var lid := Geo.material(Color(0.08, 0.08, 0.09), 0.5)
	var count := int(length / 0.075)
	for i in count:
		var at := Vector3(-length / 2 + 0.05 + i * 0.075, 0.012, 0.1 + 0.02 * sin(i * 2.7))
		if i == count - 3:
			geo.cylinder(Geo.material(tones[i % 5], 0.35), 0.024, 0.08, at + Vector3(0.02, 0.024, 0), Vector3(0, 0, 90), -1.0, 14)
			geo.cylinder(lid, 0.025, 0.018, at + Vector3(0.069, 0.025, 0), Vector3(0, 0, 90), -1.0, 14)
			continue
		if i == count - 2:
			continue
		geo.cylinder(Geo.material(tones[i % 5], 0.35), 0.024, 0.08, at + Vector3(0, 0.04, 0), Vector3.ZERO, -1.0, 14)
		geo.cylinder(lid, 0.025, 0.018, at + Vector3(0, 0.089, 0), Vector3.ZERO, -1.0, 14)
	return geo


## Papierflieger, Nase nach +Z
static func paper_plane() -> Geo:
	var geo := Geo.new()
	var sheet := Geo.material(Color(0.86, 0.86, 0.83), 0.95)
	for side: float in [-1.0, 1.0]:
		for part in 4:
			# Der Flügel läuft zur Nase hin spitz zu.
			var wide := 0.085 - part * 0.02
			geo.box(sheet, Vector3(wide, 0.0018, 0.062), Vector3(side * wide * 0.5, 0.03 + wide * 0.09, -0.09 + part * 0.06), Vector3(0, side * -14, side * 10))
		geo.box(sheet, Vector3(0.0018, 0.032, 0.22), Vector3(side * 0.003, 0.016, -0.01), Vector3(5, 0, side * 6))
	return geo


## Kugelglas mit zwei Goldfischen, Kies und einer Wasserpflanze
static func fish_bowl() -> Geo:
	var geo := Geo.new()
	var glass := KitchenParts.clear(Color(0.8, 0.9, 0.92, 0.14))
	RoomParts.loft(geo, glass, [[0.0, 0.055, 0.055], [0.03, 0.09, 0.09], [0.08, 0.11, 0.11], [0.13, 0.098, 0.098], [0.165, 0.07, 0.07], [0.175, 0.076, 0.076]], Transform3D.IDENTITY, 24)
	RoomParts.loft(geo, KitchenParts.clear(Color(0.35, 0.6, 0.66, 0.3)), [[0.022, 0.078, 0.078], [0.08, 0.105, 0.105], [0.125, 0.097, 0.097], [0.126, 0.002, 0.002]], Transform3D.IDENTITY, 24)
	RoomParts.loft(geo, Geo.material(Color(0.5, 0.44, 0.34), 0.95), [[0.004, 0.056, 0.056], [0.026, 0.08, 0.08], [0.034, 0.002, 0.002]], Transform3D.IDENTITY, 16)
	for i in 5:
		geo.rod(Geo.material(Color(0.12, 0.3, 0.1), 0.8), 0.003, Vector3(0.04, 0.03, -0.02), Vector3(0.03 + 0.02 * sin(i * 2.0), 0.1 + i * 0.004, -0.02 + 0.02 * cos(i * 2.0)), 5)
	var gold := Geo.material(Color(0.85, 0.32, 0.05), 0.35)
	for fish: Array in [[Vector3(-0.03, 0.075, 0.03), 30.0], [Vector3(0.01, 0.1, -0.035), 200.0]]:
		var place := Transform3D(Basis(Vector3.UP, deg_to_rad(fish[1])), fish[0])
		RoomParts.loft(geo, gold, [[-0.022, 0.003, 0.002], [-0.008, 0.01, 0.006], [0.008, 0.011, 0.007], [0.022, 0.002, 0.002]], place * Transform3D(Basis(Vector3.BACK, PI / 2), Vector3.ZERO), 10)
		geo.box(gold, Vector3(0.018, 0.02, 0.0015), place * Vector3(0.029, 0, 0), Vector3(0, fish[1], 0))
	return geo


## Zopf aus Zwiebeln oder Knoblauch, hängt vom Nagel bei y = 0 herab.
static func braid(count: int, bulb: Color, size: float) -> Geo:
	var geo := Geo.new()
	var skin := Geo.material(bulb, 0.45)
	var straw := Geo.material(Color(0.62, 0.5, 0.28), 0.95)
	var long := 0.12 + count * size * 0.62
	geo.cylinder(RoomParts.dark(), 0.004, 0.03, Vector3(0, 0, 0.015), Vector3(90, 0, 0), -1.0, 8)
	geo.rod(straw, 0.009, Vector3(0, 0, 0.022), Vector3(0, -long, 0.03), 7)
	for i in count:
		var turn := i * 2.2
		var at := Vector3(sin(turn) * size * 0.75, -0.12 - i * size * 0.62, 0.012 + size + absf(cos(turn)) * size * 0.5)
		RoomParts.loft(geo, skin, [[-size * 0.85, 0.003, 0.003], [-size * 0.6, size * 0.75, size * 0.75], [0.0, size, size], [size * 0.55, size * 0.7, size * 0.7], [size * 1.1, 0.005, 0.005]], Transform3D(Basis(Vector3.BACK, sin(turn) * 0.7), at), 12)
	return geo


## Zerknülltes Blatt.
static func paper_ball() -> Geo:
	var geo := Geo.new()
	var paper := Geo.material(Color(0.9, 0.89, 0.85), 0.95)
	for i in 3:
		geo.box(paper, Vector3(0.046, 0.05, 0.042), Vector3(0, 0.03, 0), Vector3(i * 38, i * 61, i * 27), 0.008)
	return geo


## Badeente, Schnabel nach +Z.
static func duck() -> Geo:
	var geo := Geo.new()
	var yellow := Geo.material(Color(0.95, 0.72, 0.05), 0.35)
	RoomParts.loft(geo, yellow, [[0.0, 0.022, 0.03], [0.012, 0.033, 0.045], [0.03, 0.034, 0.046], [0.042, 0.022, 0.032], [0.046, 0.002, 0.002]], Transform3D.IDENTITY, 14)
	RoomParts.loft(geo, yellow, [[0.036, 0.008, 0.008, 0.018], [0.046, 0.021, 0.021, 0.02], [0.062, 0.023, 0.023, 0.021], [0.076, 0.013, 0.013, 0.02], [0.08, 0.001, 0.001, 0.02]], Transform3D.IDENTITY, 14)
	geo.box(Geo.material(Color(0.85, 0.3, 0.04), 0.4), Vector3(0.018, 0.006, 0.016), Vector3(0, 0.056, 0.048), Vector3.ZERO, 0.002)
	for side: float in [-1.0, 1.0]:
		geo.box(RoomParts.dark(), Vector3(0.005, 0.005, 0.004), Vector3(side * 0.011, 0.066, 0.04))
	return geo


## Abgerolltes Klopapier, liegt in +Z auf dem Boden, am Ende die Rolle.
static func paper_trail() -> Geo:
	var geo := Geo.new()
	var paper := Geo.material(Color(0.93, 0.93, 0.91), 0.95)
	for i in 6:
		geo.box(paper, Vector3(0.1, 0.0016, 0.17), Vector3(sin(i * 0.9) * 0.012, 0.0012 + (i % 2) * 0.0012, 0.08 + i * 0.16), Vector3(0, sin(i * 1.7) * 5.0, 0))
	geo.cylinder(paper, 0.036, 0.1, Vector3(0.005, 0.04, 0.965), Vector3(0, 0, 90), -1.0, 16)
	geo.cylinder(Geo.material(Color(0.5, 0.38, 0.25), 0.95), 0.019, 0.101, Vector3(0.005, 0.04, 0.965), Vector3(0, 0, 90), -1.0, 12)
	return geo


static var _glow: StandardMaterial3D


## Lichterkette an der Wand von -length/2 bis length/2, in Bögen von Nagel zu Nagel.
static func light_chain(length: float, bows: int) -> Geo:
	var geo := Geo.new()
	var glow := Geo.material(Color(1.0, 0.72, 0.34), 0.4, 0.0, 9.0)
	var shine := _shine(Color(1.0, 0.6, 0.22))
	var wide := length / bows
	for bow in bows:
		var before := Vector3.INF
		for i in 7:
			var t := i / 6.0
			var at := Vector3(-length / 2 + (bow + t) * wide, -0.16 * 4.0 * t * (1.0 - t), 0.012)
			if before.is_finite():
				geo.rod(RoomParts.dark(), 0.005, before, at, 5)
			before = at
			if i % 6:
				geo.box(glow, Vector3(0.03, 0.045, 0.03), at + Vector3(0, -0.028, 0.008), Vector3.ZERO, 0.012)
				geo.sheet(shine, Vector2(0.5, 0.5), Vector3(at.x, at.y - 0.028, 0.004 + (i % 2) * 0.001))
	return geo


## Warmer Schein um ein Lämpchen, legt sich hell auf die Wand dahinter.
static func _shine(color: Color) -> StandardMaterial3D:
	if _glow == null:
		var fade := Gradient.new()
		fade.set_color(0, color)
		fade.set_color(1, Color.BLACK)
		fade.add_point(0.25, color * 0.42)
		fade.add_point(0.6, color * 0.09)
		var round := GradientTexture2D.new()
		round.gradient = fade
		round.fill = GradientTexture2D.FILL_RADIAL
		round.fill_from = Vector2(0.5, 0.5)
		round.fill_to = Vector2(0.5, 0.0)
		round.width = 64
		round.height = 64
		_glow = StandardMaterial3D.new()
		_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_glow.albedo_texture = round
		# Heller als Weiß, sonst geht der Schein auf der beleuchteten Wand unter.
		_glow.albedo_color = Color(3.5, 3.5, 3.5)
	return _glow


## Kaffeebecher, der irgendwo stehen blieb.
static func lone_mug(color: Color) -> Geo:
	var geo := Geo.new()
	OfficeParts.mug(geo, Vector3.ZERO, color)
	return geo


## Schmale Polsterbank an der Wand, Rückseite bei z = 0, nur 36 cm tief.
static func wall_bench(length: float, color: Color) -> Geo:
	var geo := Geo.new()
	var cloth := RoomParts.cloth(color)
	var parts := roundi(length / 0.8)
	var wide := length / parts
	geo.box(OfficeParts.wood(), Vector3(length, 0.05, 0.33), Vector3(0, 0.36, 0.185), Vector3.ZERO, 0.006)
	for i in parts:
		var x := -length / 2 + (i + 0.5) * wide
		geo.box(cloth, Vector3(wide - 0.012, 0.1, 0.34), Vector3(x, 0.43, 0.19), Vector3.ZERO, 0.03)
		geo.box(cloth, Vector3(wide - 0.012, 0.42, 0.08), Vector3(x, 0.73, 0.05), Vector3.ZERO, 0.03)
	for side: float in [-1.0, 1.0]:
		for z: float in [0.06, 0.31]:
			geo.box(RoomParts.dark(), Vector3(0.035, 0.34, 0.035), Vector3(side * (length / 2 - 0.18), 0.17, z))
	geo.box(RoomParts.cloth(Color(0.85, 0.42, 0.08)), Vector3(0.36, 0.34, 0.11), Vector3(-length / 2 + 0.34, 0.645, 0.15), Vector3(-14, 0, 5), 0.05)
	return geo


# --- Leuchten -----------------------------------------------------------------------------------


## Emaillierte Pendelleuchte, hängt bei Höhe 0 an der Decke. Leuchtet selbst, wirft aber kein eigenes Licht.
static func pendant(drop: float, color: Color) -> Geo:
	var geo := Geo.new()
	geo.cylinder(RoomParts.dark(), 0.045, 0.03, Vector3(0, -0.015, 0), Vector3.ZERO, -1.0, 14)
	geo.rod(RoomParts.dark(), 0.004, Vector3.ZERO, Vector3(0, -drop, 0), 6)
	RoomParts.loft(geo, Geo.material(color, 0.3), [[0.0, 0.21, 0.21], [0.015, 0.215, 0.215], [0.05, 0.19, 0.19], [0.13, 0.09, 0.09], [0.2, 0.05, 0.05], [0.26, 0.04, 0.04], [0.262, 0.001, 0.001]], RoomParts.at(0, -drop - 0.26, 0), 24)
	geo.cylinder(Geo.material(Color(1.0, 0.84, 0.6), 0.5, 0.0, 1.6), 0.195, 0.006, Vector3(0, -drop - 0.25, 0), Vector3.ZERO, -1.0, 24)
	return geo


## Stehlampe mit Stoffschirm, 1,65 m hoch.
static func floor_lamp() -> Geo:
	var geo := Geo.new()
	geo.cylinder(RoomParts.dark(), 0.15, 0.025, Vector3(0, 0.0125, 0), Vector3.ZERO, -1.0, 24)
	geo.rod(RoomParts.dark(), 0.011, Vector3(0, 0.02, 0), Vector3(0, 1.4, 0), 10)
	geo.cylinder(Geo.material(Color(1.0, 0.78, 0.5), 0.95, 0.0, 0.9), 0.21, 0.27, Vector3(0, 1.49, 0), Vector3.ZERO, 0.15, 24)
	return geo
