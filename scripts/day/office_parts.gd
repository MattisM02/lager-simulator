class_name OfficeParts
## Möbel und Kleinteile für Chefbüro, Flur und Vorraum. Wie in RoomParts: Rückseite bei z = 0, vorn ist +Z, y ab Fußboden.
## Schreibtisch, Tische, Stühle und Pflanzen stehen um ihre Mitte.

const FOLDERS: Array[Color] = [Color(0.12, 0.2, 0.36), Color(0.45, 0.1, 0.08), Color(0.12, 0.3, 0.2), Color(0.2, 0.2, 0.22), Color(0.6, 0.6, 0.58)]


static func wood() -> Material:
	return Geo.textured("wood", Color(0.62, 0.45, 0.3), 0.8)


static func pale_wood() -> Material:
	return Geo.textured("wood", Color(0.82, 0.74, 0.6), 0.8)


static func leather(color: Color) -> Material:
	return Geo.material(color, 0.42)


## Aushang mit dünner Platte dahinter, frame: Rahmen darum. Mitte bei Höhe 0.
static func picture(item: String, high: float, frame := false) -> Geo:
	var geo := Geo.new()
	var wide := StaffPrint.wide(item, high)
	if frame:
		for side: float in [-1.0, 1.0]:
			geo.box(RoomParts.dark(), Vector3(0.025, high + 0.05, 0.026), Vector3(side * (wide / 2 + 0.0125), 0, 0.013), Vector3.ZERO, 0.004)
			geo.box(RoomParts.dark(), Vector3(wide, 0.025, 0.026), Vector3(0, side * (high / 2 + 0.0125), 0.013), Vector3.ZERO, 0.004)
	geo.box(RoomParts.white(), Vector3(wide, high, 0.008), Vector3(0, 0, 0.004), Vector3.ZERO, 0.001)
	StaffPrint.put(geo, item, high, RoomParts.at(0, 0, 0.0095))
	if not frame:
		for x: float in [-1.0, 1.0]:
			for y: float in [-1.0, 1.0]:
				geo.cylinder(RoomParts.steel(), 0.006, 0.004, Vector3(x * (wide / 2 - 0.018), y * (high / 2 - 0.018), 0.011), Vector3(90, 0, 0), -1.0, 8)
	return geo


# --- Schreibtisch -------------------------------------------------------------------------------


## Man sitzt bei +Z. Links am Ende bleibt der Platz für das Funkgerät frei.
static func desk() -> Geo:
	var geo := Geo.new()
	var top := wood()
	var dark := RoomParts.dark()
	var steel := RoomParts.steel()
	geo.box(top, Vector3(2.6, 0.045, 0.95), Vector3(0, 0.742, 0), Vector3.ZERO, 0.012)
	geo.box(top, Vector3(2.3, 0.42, 0.025), Vector3(0, 0.5, -0.38))
	for side: float in [-1.0, 1.0]:
		geo.box(top, Vector3(0.44, 0.7, 0.72), Vector3(side * 1.03, 0.37, -0.02), Vector3.ZERO, 0.006)
		geo.box(dark, Vector3(0.4, 0.03, 0.66), Vector3(side * 1.03, 0.012, -0.02))
		for i in 3:
			var y := 0.63 - i * 0.215
			geo.box(top, Vector3(0.42, 0.2, 0.018), Vector3(side * 1.03, y, 0.345 + (0.03 if i == 1 and side > 0.0 else 0.0)), Vector3.ZERO, 0.004)
			geo.box(steel, Vector3(0.14, 0.012, 0.018), Vector3(side * 1.03, y + 0.04, 0.365 + (0.03 if i == 1 and side > 0.0 else 0.0)), Vector3.ZERO, 0.004)
	# Zwei Bildschirme, niedrig genug, um darüber hinwegzusehen
	for side: float in [-1.0, 1.0]:
		var screen := RoomParts.at(side * -0.4, 0, -0.2, Vector3(0, side * 13.0, 0))
		var place := func(at: Vector3) -> Vector3: return screen * at
		var turn := Vector3(0, side * 13.0, 0)
		geo.box(dark, Vector3(0.66, 0.375, 0.022), place.call(Vector3(0, 1.035, 0)), turn, 0.006)
		geo.box(dark, Vector3(0.3, 0.2, 0.03), place.call(Vector3(0, 1.03, -0.02)), turn, 0.01)
		StaffPrint.put(geo, "plan_schirm" if side < 0.0 else "zahlen_schirm", 0.352, screen * RoomParts.at(0, 1.037, 0.0118), true)
		geo.box(steel, Vector3(0.05, 0.22, 0.02), place.call(Vector3(0, 0.88, -0.04)), turn, 0.006)
		geo.box(steel, Vector3(0.24, 0.01, 0.17), place.call(Vector3(0, 0.77, -0.02)), turn, 0.004)
		geo.hose(dark, 0.005, [place.call(Vector3(0, 0.95, -0.04)), place.call(Vector3(0.04, 0.8, -0.12)), Vector3(0.0, 0.772, -0.36)], 5)
		geo.cylinder(dark, 0.03, 0.004, Vector3(side * 0.62, 0.7665, -0.36), Vector3.ZERO, -1.0, 16)
	# Unterlage, Tastatur, Maus
	geo.box(leather(Color(0.1, 0.11, 0.12)), Vector3(0.9, 0.003, 0.4), Vector3(0, 0.766, 0.21), Vector3.ZERO, 0.001)
	geo.box(dark, Vector3(0.44, 0.014, 0.135), Vector3(-0.04, 0.775, 0.18), Vector3(3, 0, 0), 0.004)
	var key := Geo.material(Color(0.17, 0.175, 0.18), 0.7)
	for row in 5:
		var z := 0.13 + row * 0.024
		if row == 4:
			for part: Vector2 in [Vector2(-0.215, 0.06), Vector2(-0.09, 0.17), Vector2(0.06, 0.06)]:
				geo.box(key, Vector3(part.y, 0.005, 0.019), Vector3(part.x + 0.03, 0.783 - row * 0.0012, z))
		else:
			for i in 17:
				geo.box(key, Vector3(0.0195, 0.005, 0.019), Vector3(-0.232 + i * 0.024, 0.7845 - row * 0.0012, z))
	RoomParts.loft(geo, dark, [[0.0, 0.03, 0.05], [0.012, 0.031, 0.052], [0.026, 0.024, 0.04, -0.004], [0.032, 0.008, 0.014, -0.006], [0.033, 0.001, 0.001, -0.006]], RoomParts.at(0.29, 0.768, 0.19, Vector3(0, -8, 0)), 14)
	# Leuchte mit Gelenk
	geo.cylinder(dark, 0.085, 0.018, Vector3(0.9, 0.774, -0.3), Vector3.ZERO, 0.075, 20)
	geo.rod(steel, 0.007, Vector3(0.9, 0.78, -0.3), Vector3(0.98, 1.08, -0.34), 8)
	geo.rod(steel, 0.007, Vector3(0.98, 1.08, -0.34), Vector3(0.78, 1.26, -0.16), 8)
	geo.sphere(dark, 0.016, Vector3(0.98, 1.08, -0.34), Vector3.ONE, 10)
	geo.cylinder(dark, 0.07, 0.1, Vector3(0.76, 1.24, -0.13), Vector3(24, 0, 20), 0.025, 18)
	# Telefon, Ablage, Papier, Stifte, Tasse
	geo.box(dark, Vector3(0.19, 0.035, 0.2), Vector3(-0.72, 0.785, -0.1), Vector3(10, 12, 0), 0.008)
	geo.box(dark, Vector3(0.05, 0.03, 0.21), Vector3(-0.78, 0.822, -0.09), Vector3(10, 12, 0), 0.012)
	geo.box(Geo.material(Color(0.4, 0.55, 0.45), 0.3, 0.0, 0.5), Vector3(0.09, 0.003, 0.045), Vector3(-0.68, 0.816, -0.15), Vector3(10, 12, 0))
	geo.hose(dark, 0.004, [Vector3(-0.8, 0.8, 0.02), Vector3(-0.86, 0.775, 0.06), Vector3(-0.83, 0.77, 0.0), Vector3(-0.88, 0.775, -0.06)], 5)
	var paper := Geo.material(Color(0.93, 0.93, 0.9), 0.9)
	for i in 3:
		geo.box(dark, Vector3(0.26, 0.006, 0.34), Vector3(1.12, 0.775 + i * 0.065, -0.14), Vector3.ZERO, 0.002)
		geo.box(paper, Vector3(0.21, 0.012 + 0.01 * (i % 2), 0.297), Vector3(1.12, 0.787 + i * 0.065, -0.13 + 0.01 * i), Vector3(0, i * 3 - 2, 0))
		for x: float in [-0.125, 0.125]:
			geo.rod(dark, 0.004, Vector3(1.12 + x, 0.765, -0.3), Vector3(1.12 + x, 0.91, -0.3), 6)
			geo.rod(dark, 0.004, Vector3(1.12 + x, 0.765, 0.02), Vector3(1.12 + x, 0.91, 0.02), 6)
	for i in 4:
		geo.box(paper, Vector3(0.21, 0.0015, 0.297), Vector3(0.62 + i * 0.015, 0.767 + i * 0.0016, 0.22 - i * 0.01), Vector3(0, i * 9 - 16, 0))
	geo.rod(Geo.paint(Color(0.1, 0.2, 0.6)), 0.004, Vector3(0.58, 0.778, 0.2), Vector3(0.69, 0.778, 0.26), 8)
	geo.cylinder(dark, 0.038, 0.1, Vector3(0.52, 0.815, -0.16), Vector3.ZERO, 0.04, 16)
	for i in 5:
		var lean := Vector3(sin(i * 2.1) * 0.03, 0.0, cos(i * 2.1) * 0.03)
		geo.rod(Geo.paint([Color(0.7, 0.1, 0.08), Color(0.1, 0.2, 0.6), Color(0.9, 0.7, 0.1), Color(0.1, 0.1, 0.1), Color(0.1, 0.45, 0.2)][i]), 0.0038, Vector3(0.52, 0.78, -0.16) - lean * 0.3, Vector3(0.52, 0.91 + i * 0.006, -0.16) + lean, 6)
	mug(geo, Vector3(-0.56, 0.765, 0.24), Color(0.75, 0.2, 0.1))
	geo.sheet(Rooms.stain(Color(0.12, 0.06, 0.02), 0.5), Vector2(0.13, 0.13), Vector3(-0.5, 0.7662, 0.33), Vector3(-90, 0, 0))
	return geo


static func mug(geo: Geo, at: Vector3, color: Color, coffee := true) -> void:
	var clay := Geo.material(color, 0.2)
	RoomParts.loft(geo, clay, [[0.0, 0.03, 0.03], [0.004, 0.038, 0.038], [0.092, 0.04, 0.04], [0.095, 0.0385, 0.0385], [0.092, 0.036, 0.036], [0.075, 0.0355, 0.0355]], RoomParts.at(at.x, at.y, at.z), 18)
	geo.cylinder(Geo.material(Color(0.1, 0.05, 0.025), 0.15) if coffee else clay, 0.0358, 0.002, at + Vector3.UP * (0.076 if coffee else 0.008), Vector3.ZERO, -1.0, 18)
	geo.hose(clay, 0.0055, [at + Vector3(0.037, 0.075, 0), at + Vector3(0.066, 0.072, 0), at + Vector3(0.068, 0.035, 0), at + Vector3(0.037, 0.022, 0)], 4)


## Chefsessel auf Rollen, Lehne bei -Z.
static func armchair(color: Color) -> Geo:
	var geo := Geo.new()
	var dark := RoomParts.dark()
	var hide := leather(color)
	for i in 5:
		var out := Vector3(0.31, 0, 0).rotated(Vector3.UP, i * TAU / 5 + 0.3)
		geo.rod(dark, 0.02, Vector3(0, 0.12, 0), out + Vector3.UP * 0.075, 8)
		for side: float in [-0.012, 0.012]:
			geo.cylinder(dark, 0.028, 0.016, out + Vector3(0, 0.028, 0) + Vector3(0, 0, side), Vector3(90, 0, 0), -1.0, 12)
	geo.cylinder(dark, 0.034, 0.2, Vector3(0, 0.2, 0), Vector3.ZERO, -1.0, 14)
	geo.cylinder(RoomParts.steel(), 0.018, 0.14, Vector3(0, 0.34, 0), Vector3.ZERO, -1.0, 14)
	geo.box(dark, Vector3(0.26, 0.05, 0.24), Vector3(0, 0.415, 0), Vector3.ZERO, 0.01)
	RoomParts.loft(geo, hide, [[0.43, 0.2, 0.19], [0.44, 0.255, 0.245], [0.475, 0.27, 0.26], [0.515, 0.265, 0.255], [0.535, 0.235, 0.225], [0.53, 0.15, 0.14], [0.527, 0.001, 0.001]], RoomParts.at(0, 0, 0.02), 28, 4.0)
	# Lehne mit Schwung im Kreuz
	RoomParts.loft(geo, hide, [[0.5, 0.17, 0.02, -0.215], [0.53, 0.225, 0.04, -0.215], [0.7, 0.24, 0.05, -0.2], [0.85, 0.25, 0.052, -0.215], [1.02, 0.25, 0.05, -0.25], [1.15, 0.23, 0.045, -0.275], [1.22, 0.19, 0.03, -0.285], [1.235, 0.12, 0.012, -0.286], [1.236, 0.001, 0.001, -0.286]], Transform3D.IDENTITY, 28, 4.5)
	for y: float in [0.68, 0.86, 1.04]:
		geo.box(dark, Vector3(0.44, 0.004, 0.006), Vector3(0, y, -0.152 - maxf(y - 0.8, 0.0) * 0.17), Vector3.ZERO, 0.001)
	geo.box(dark, Vector3(0.09, 0.28, 0.02), Vector3(0, 0.54, -0.27), Vector3(6, 0, 0), 0.006)
	for side: float in [-1.0, 1.0]:
		geo.hose(dark, 0.014, [Vector3(side * 0.2, 0.42, 0.02), Vector3(side * 0.31, 0.46, 0.02), Vector3(side * 0.315, 0.66, 0.0)], 5)
		geo.box(dark, Vector3(0.065, 0.03, 0.26), Vector3(side * 0.315, 0.68, 0.02), Vector3.ZERO, 0.013)
	return geo


## Freischwinger am Besprechungstisch, Lehne bei -Z.
static func cantilever(color: Color) -> Geo:
	var geo := Geo.new()
	var tube := RoomParts.steel()
	var fabric := RoomParts.cloth(color)
	for side: float in [-1.0, 1.0]:
		var x := side * 0.24
		geo.bent(tube, 0.012, [Vector3(x, 0.9, -0.25), Vector3(x, 0.5, -0.2), Vector3(x, 0.455, -0.1), Vector3(x, 0.45, 0.17), Vector3(x, 0.4, 0.235), Vector3(x, 0.06, 0.225), Vector3(x, 0.013, 0.16), Vector3(x, 0.012, -0.24)], 0.05)
		geo.bent(tube, 0.01, [Vector3(x, 0.45, 0.12), Vector3(x * 1.12, 0.6, 0.13), Vector3(x * 1.12, 0.665, 0.08), Vector3(x * 1.12, 0.67, -0.12), Vector3(x, 0.66, -0.225)], 0.04)
		geo.box(RoomParts.dark(), Vector3(0.036, 0.018, 0.2), Vector3(x * 1.12, 0.68, 0.0), Vector3.ZERO, 0.007)
	geo.rod(tube, 0.012, Vector3(-0.24, 0.012, -0.24), Vector3(0.24, 0.012, -0.24), 8)
	RoomParts.loft(geo, fabric, [[0.455, 0.2, 0.2], [0.462, 0.225, 0.222], [0.49, 0.225, 0.222], [0.503, 0.2, 0.198], [0.504, 0.001, 0.001]], Transform3D.IDENTITY, 24, 5.0)
	RoomParts.loft(geo, fabric, [[0.6, 0.2, 0.008, -0.2], [0.62, 0.222, 0.022, -0.205], [0.75, 0.224, 0.024, -0.217], [0.9, 0.216, 0.022, -0.238], [0.925, 0.19, 0.008, -0.242], [0.926, 0.001, 0.001, -0.242]], Transform3D.IDENTITY, 24, 5.0)
	return geo


## Besprechungstisch in Bootsform, längs in X, mit Kabelklappe und dem, was vom letzten Gespräch liegen blieb.
static func meeting_table(length: float) -> Geo:
	var geo := Geo.new()
	var dark := RoomParts.dark()
	RoomParts.loft(geo, wood(), [[0.715, length / 2 - 0.03, 0.52], [0.72, length / 2, 0.55], [0.745, length / 2, 0.55], [0.75, length / 2 - 0.008, 0.542], [0.75, 0.001, 0.001]], Transform3D.IDENTITY, 48, 3.4)
	for side: float in [-1.0, 1.0]:
		geo.box(dark, Vector3(0.07, 0.68, 0.34), Vector3(side * length * 0.3, 0.37, 0), Vector3.ZERO, 0.01)
		geo.box(dark, Vector3(0.09, 0.03, 0.76), Vector3(side * length * 0.3, 0.016, 0), Vector3.ZERO, 0.01)
	geo.box(dark, Vector3(length * 0.6, 0.05, 0.04), Vector3(0, 0.5, 0))
	geo.box(RoomParts.steel(), Vector3(0.24, 0.004, 0.11), Vector3(0, 0.752, 0), Vector3.ZERO, 0.001)
	geo.box(dark, Vector3(0.22, 0.003, 0.004), Vector3(0, 0.7545, 0.02))
	# Pläne, Block, Tassen, Wasser
	StaffPrint.put(geo, "hallenplan", 0.42, RoomParts.at(-0.52, 0.7535, 0.02, Vector3(-90, 9, 0)))
	var paper := Geo.material(Color(0.93, 0.93, 0.9), 0.9)
	for i in 3:
		geo.box(paper, Vector3(0.21, 0.004, 0.297), Vector3(0.55 + i * 0.03, 0.753 + i * 0.004, 0.24 - i * 0.02), Vector3(0, 12 * i - 8, 0))
	mug(geo, Vector3(-0.82, 0.75, 0.34), Color(0.2, 0.3, 0.42))
	mug(geo, Vector3(0.86, 0.75, -0.22), Color(0.85, 0.85, 0.82), false)
	var glass := Entrance.clear_glass()
	RoomParts.loft(geo, glass, [[0.0, 0.045, 0.045], [0.15, 0.05, 0.05], [0.2, 0.035, 0.035], [0.23, 0.036, 0.036]], RoomParts.at(0.3, 0.751, -0.08), 18)
	geo.cylinder(KitchenParts.clear(Color(0.7, 0.82, 0.85, 0.5)), 0.042, 0.002, Vector3(0.3, 0.86, -0.08), Vector3.ZERO, -1.0, 18)
	return geo


# --- Schränke -----------------------------------------------------------------------------------


## Hängeregisterschrank mit vier Schüben. kind 1: einer steht offen, 2: eine Delle und ein Karton obenauf.
static func filing_cabinet(kind: int) -> Geo:
	var geo := Geo.new()
	var body := Geo.material(Color(0.5, 0.53, 0.54), 0.5)
	const WIDE := 0.46
	geo.box(body, Vector3(WIDE, 1.3, 0.58), Vector3(0, 0.69, 0.29), Vector3.ZERO, 0.006)
	geo.box(RoomParts.dark(), Vector3(WIDE - 0.03, 0.04, 0.54), Vector3(0, 0.02, 0.29))
	for i in 4:
		var y := 0.205 + i * 0.322
		var out := 0.24 if kind == 1 and i == 2 else 0.0
		var front := Geo.new()
		front.box(body, Vector3(WIDE - 0.02, 0.305, 0.02), Vector3(0, y, 0.592 + out), Vector3.ZERO, 0.004)
		if kind == 2 and i == 0:
			front.dent(Vector3(0.1, y + 0.02, 0.602), 0.14, Vector3(0, 0, -0.012))
		RoomParts.pour(geo, front, Transform3D.IDENTITY)
		geo.box(RoomParts.steel(), Vector3(0.13, 0.016, 0.022), Vector3(0, y + 0.02, 0.614 + out), Vector3.ZERO, 0.005)
		geo.box(RoomParts.steel(), Vector3(0.09, 0.045, 0.003), Vector3(0, y + 0.08, 0.6035 + out), Vector3.ZERO, 0.001)
		geo.box(Geo.material(Color(0.92, 0.91, 0.86), 0.9), Vector3(0.078, 0.033, 0.002), Vector3(0, y + 0.08, 0.6055 + out))
		if out > 0.0:
			geo.box(body, Vector3(WIDE - 0.05, 0.24, 0.02), Vector3(0, y - 0.02, 0.36 + out))
			for side: float in [-1.0, 1.0]:
				geo.box(body, Vector3(0.012, 0.22, 0.26), Vector3(side * (WIDE / 2 - 0.03), y - 0.03, 0.46 + out / 2))
			for k in 9:
				geo.box(Geo.material([Color(0.75, 0.55, 0.3), Color(0.35, 0.5, 0.35), Color(0.7, 0.3, 0.25)][k % 3], 0.95), Vector3(0.36, 0.2 + 0.01 * (k % 3), 0.006), Vector3(0, y - 0.02, 0.6 + k * 0.024), Vector3(-7 + k % 3 * 3, 0, 0))
	geo.cylinder(RoomParts.steel(), 0.01, 0.01, Vector3(0.17, 1.3, 0.584), Vector3(90, 0, 0), -1.0, 12)
	if kind == 2:
		RoomParts.pour(geo, RoomParts.carton(Vector3(0.36, 0.24, 0.3), 1, ""), RoomParts.at(-0.02, 1.34, 0.3, Vector3(0, 8, 0)))
	return geo


## Aktenregal mit Ordnern, einem Karton und ein paar Andenken aus dem Alltag.
static func binder_shelf(length: float) -> Geo:
	var geo := Geo.new()
	var board := pale_wood()
	const HIGH := 2.05
	for side: float in [-1.0, 1.0]:
		geo.box(board, Vector3(0.025, HIGH, 0.36), Vector3(side * (length / 2 - 0.0125), HIGH / 2, 0.18), Vector3.ZERO, 0.002)
	geo.box(board, Vector3(length - 0.04, HIGH - 0.06, 0.006), Vector3(0, HIGH / 2 + 0.02, 0.004))
	for i in 6:
		geo.box(board, Vector3(length - 0.05, 0.022, 0.35), Vector3(0, 0.07 + i * 0.393, 0.18), Vector3.ZERO, 0.002)
	var paper := Geo.material(Color(0.9, 0.9, 0.86), 0.9)
	for row in 5:
		var y := 0.081 + row * 0.393
		var x := -length / 2 + 0.07
		var i := 0
		while x < length / 2 - 0.07:
			var gap := (i * 7 + row * 5) % 11
			if gap == 0:
				x += 0.12
			elif row == 3 and i == 4:
				RoomParts.pour(geo, RoomParts.helmet(Color(0.95, 0.95, 0.93)), RoomParts.at(x + 0.12, y, 0.19))
				x += 0.3
			else:
				var lean := 9.0 if gap == 1 else 0.0
				var tone := Geo.material(FOLDERS[(i / 4 + row * 2) % 5], 0.6)
				var at := Vector3(x + (0.028 if lean > 0.0 else 0.0), y + 0.157, 0.2)
				geo.box(tone, Vector3(0.068, 0.312, 0.285), at, Vector3(0, 0, lean), 0.004)
				geo.box(paper, Vector3(0.05, 0.13, 0.002), at + Vector3(-0.004 if lean > 0.0 else 0.0, 0.05, 0.1435), Vector3(0, 0, lean))
				geo.cylinder(RoomParts.dark(), 0.012, 0.003, at + Vector3(0.012 if lean > 0.0 else 0.0, -0.09, 0.1435), Vector3(90, 0, 0), -1.0, 12)
				x += 0.13 if lean > 0.0 else 0.074
			i += 1
	RoomParts.pour(geo, RoomParts.carton(Vector3(0.4, 0.26, 0.3), 0, ""), RoomParts.at(length / 2 - 0.35, HIGH, 0.18))
	for k in 5:
		geo.cylinder(paper, 0.022, 0.8, Vector3(-length / 2 + 0.5 + (k % 3) * 0.02, HIGH + 0.03 + (k / 3) * 0.04, 0.12 + (k % 3) * 0.046), Vector3(0, 90, 90), -1.0, 12)
	return geo


static func safe() -> Geo:
	var geo := Geo.new()
	var body := Wear.lacquer(Color(0.16, 0.18, 0.2), 0.5)
	geo.box(body, Vector3(0.6, 0.72, 0.5), Vector3(0, 0.39, 0.25), Vector3.ZERO, 0.015)
	geo.box(body, Vector3(0.52, 0.63, 0.03), Vector3(0, 0.39, 0.51), Vector3.ZERO, 0.01)
	for x: float in [-0.24, 0.24]:
		for z: float in [0.06, 0.44]:
			geo.cylinder(RoomParts.dark(), 0.03, 0.035, Vector3(x, 0.017, z), Vector3.ZERO, -1.0, 12)
	geo.cylinder(RoomParts.steel(), 0.055, 0.03, Vector3(0.05, 0.47, 0.535), Vector3(90, 0, 0), 0.048, 24)
	geo.cylinder(RoomParts.dark(), 0.03, 0.02, Vector3(0.05, 0.47, 0.555), Vector3(90, 0, 0), -1.0, 20)
	for i in 3:
		geo.rod(RoomParts.steel(), 0.009, Vector3(0.05, 0.3, 0.55), Vector3(0.05, 0.3, 0.55) + Vector3.UP.rotated(Vector3.BACK, i * TAU / 3) * 0.085, 8)
	geo.cylinder(RoomParts.steel(), 0.02, 0.05, Vector3(0.05, 0.3, 0.54), Vector3(90, 0, 0), -1.0, 14)
	for y: float in [0.2, 0.58]:
		geo.cylinder(RoomParts.steel(), 0.014, 0.09, Vector3(-0.268, y, 0.515), Vector3.ZERO, -1.0, 10)
	return geo


static func printer() -> Geo:
	var geo := Geo.new()
	var shell := Geo.material(Color(0.8, 0.81, 0.8), 0.55)
	var dark := RoomParts.dark()
	geo.box(shell, Vector3(0.56, 0.62, 0.52), Vector3(0, 0.36, 0.29), Vector3.ZERO, 0.012)
	for i in 2:
		geo.box(shell, Vector3(0.54, 0.24, 0.02), Vector3(0, 0.2 + i * 0.255, 0.556), Vector3.ZERO, 0.006)
		geo.box(dark, Vector3(0.18, 0.025, 0.012), Vector3(0, 0.28 + i * 0.255, 0.565), Vector3.ZERO, 0.004)
	geo.box(dark, Vector3(0.52, 0.13, 0.46), Vector3(0, 0.735, 0.28))
	geo.box(shell, Vector3(0.56, 0.02, 0.52), Vector3(0, 0.68, 0.29), Vector3.ZERO, 0.006)
	geo.box(shell, Vector3(0.12, 0.14, 0.5), Vector3(-0.22, 0.75, 0.28), Vector3.ZERO, 0.008)
	geo.box(shell, Vector3(0.58, 0.16, 0.5), Vector3(0, 0.89, 0.27), Vector3.ZERO, 0.02)
	geo.box(shell, Vector3(0.5, 0.05, 0.4), Vector3(0.02, 0.99, 0.23), Vector3.ZERO, 0.015)
	geo.box(dark, Vector3(0.2, 0.012, 0.11), Vector3(-0.14, 0.955, 0.53), Vector3(28, 0, 0), 0.003)
	geo.box(Geo.material(Color(0.3, 0.55, 0.75), 0.3, 0.0, 1.0), Vector3(0.09, 0.004, 0.06), Vector3(-0.17, 0.963, 0.534), Vector3(28, 0, 0))
	var paper := Geo.material(Color(0.94, 0.94, 0.92), 0.9)
	for i in 3:
		geo.box(paper, Vector3(0.21, 0.003, 0.297), Vector3(0.05 + i * 0.006, 0.694 + i * 0.003, 0.36 + i * 0.01), Vector3(0, i * 4 - 3, 0))
	# Zwei Pakete Papier obenauf und eins daneben
	for i in 2:
		geo.box(Geo.material(Color(0.9, 0.92, 0.95), 0.4), Vector3(0.22, 0.05, 0.3), Vector3(0.12, 1.04 + i * 0.051, 0.22), Vector3(0, i * 7 - 2, 0), 0.004)
	geo.hose(dark, 0.007, [Vector3(0.2, 0.2, 0.03), Vector3(0.36, 0.02, 0.05), Vector3(0.42, 0.02, 0.02), Vector3(0.42, 0.28, 0.01)], 5)
	return geo


# --- Sitzen und Wohnen --------------------------------------------------------------------------


## Zweisitzer, etwas durchgesessen. Lehne bei z = 0.
static func sofa(color: Color) -> Geo:
	var geo := Geo.new()
	var hide := leather(color)
	const WIDE := 1.7
	geo.box(hide, Vector3(WIDE - 0.1, 0.2, 0.76), Vector3(0, 0.22, 0.43), Vector3.ZERO, 0.03)
	for x: float in [-0.75, 0.75]:
		for z: float in [0.1, 0.76]:
			geo.cylinder(RoomParts.steel(), 0.018, 0.12, Vector3(x, 0.06, z), Vector3.ZERO, -1.0, 10)
	for side: float in [-1.0, 1.0]:
		RoomParts.loft(geo, hide, [[0.16, 0.08, 0.38, 0.43], [0.18, 0.095, 0.4, 0.43], [0.5, 0.095, 0.4, 0.43], [0.58, 0.085, 0.38, 0.43], [0.6, 0.05, 0.34, 0.43], [0.602, 0.001, 0.001, 0.43]], RoomParts.at(side * (WIDE / 2 - 0.095), 0, 0), 24, 5.0)
		# Sitzkissen mit Kuhle, Rückenkissen
		RoomParts.loft(geo, hide, [[0.32, 0.33, 0.29], [0.34, 0.352, 0.31], [0.43, 0.352, 0.312], [0.465, 0.33, 0.29], [0.462, 0.22, 0.18], [0.445, 0.1, 0.08], [0.442, 0.001, 0.001]], RoomParts.at(side * 0.355, 0, 0.52), 32, 5.0)
		RoomParts.loft(geo, hide, [[0.44, 0.31, 0.06, 0.25], [0.47, 0.345, 0.09, 0.24], [0.66, 0.35, 0.1, 0.2], [0.8, 0.335, 0.08, 0.17], [0.845, 0.29, 0.045, 0.16], [0.85, 0.001, 0.001, 0.16]], RoomParts.at(side * 0.355, 0, 0), 32, 5.0)
	geo.box(hide, Vector3(WIDE - 0.1, 0.62, 0.12), Vector3(0, 0.46, 0.075), Vector3(-4, 0, 0), 0.03)
	RoomParts.loft(geo, RoomParts.cloth(Color(0.7, 0.42, 0.1)), [[-0.05, 0.1, 0.1], [-0.045, 0.16, 0.16], [0.0, 0.19, 0.19], [0.045, 0.16, 0.16], [0.05, 0.1, 0.1], [0.05, 0.001, 0.001]], RoomParts.at(0.5, 0.62, 0.36, Vector3(68, -18, 12)), 24, 5.0)
	return geo


static func side_table() -> Geo:
	var geo := Geo.new()
	RoomParts.loft(geo, pale_wood(), [[0.4, 0.27, 0.27], [0.405, 0.285, 0.285], [0.425, 0.285, 0.285], [0.43, 0.27, 0.27], [0.43, 0.001, 0.001]], Transform3D.IDENTITY, 32)
	for i in 3:
		var out := Vector3(0.2, 0, 0).rotated(Vector3.UP, i * TAU / 3)
		geo.rod(RoomParts.dark(), 0.011, out * 0.7 + Vector3.UP * 0.4, out * 1.15 + Vector3.UP * 0.01, 8)
	for i in 3:
		geo.box(Geo.material([Color(0.7, 0.2, 0.15), Color(0.2, 0.4, 0.55), Color(0.85, 0.8, 0.7)][i], 0.4), Vector3(0.21, 0.005, 0.28), Vector3(0.05, 0.433 + i * 0.005, 0.02), Vector3(0, i * 14 - 20, 0))
	mug(geo, Vector3(-0.15, 0.43, -0.06), Color(0.88, 0.87, 0.82))
	return geo


## Topfpflanze. kind 0: Gummibaum, 1: Bogenhanf. Ein paar Blätter hängen, sie wird zu selten gegossen.
static func plant(kind: int, high := 1.5) -> Geo:
	var geo := Geo.new()
	var pot := Geo.material([Color(0.3, 0.31, 0.33), Color(0.78, 0.76, 0.7)][kind], 0.6)
	RoomParts.loft(geo, pot, [[0.0, 0.14, 0.14], [0.01, 0.15, 0.15], [0.33, 0.2, 0.2], [0.35, 0.2, 0.2], [0.35, 0.182, 0.182], [0.3, 0.178, 0.178]], Transform3D.IDENTITY, 28)
	geo.cylinder(Geo.material(Color(0.1, 0.07, 0.05), 1.0), 0.179, 0.01, Vector3(0, 0.305, 0), Vector3.ZERO, -1.0, 24)
	var green := _foliage(Color(0.08, 0.24, 0.08))
	var pale := _foliage(Color(0.34, 0.38, 0.1))
	if kind == 1:
		for i in 13:
			var turn := i * 137.5
			var out := 0.03 + 0.008 * i
			leaf(geo, pale if i % 6 == 5 else green, RoomParts.at(sin(deg_to_rad(turn)) * out, 0.3, cos(deg_to_rad(turn)) * out, Vector3(0, turn, 0)) * RoomParts.at(0, 0, 0, Vector3(6 + i % 4 * 3, 0, 0)), (high - 0.35) * (0.6 + 0.4 * ((i * 5) % 7) / 6.0), 0.05, 0.12)
		return geo
	var bark := Geo.material(Color(0.25, 0.18, 0.12), 0.9)
	for stem in 3:
		var lean := Vector3(sin(stem * 2.2) * 0.13, 0, cos(stem * 2.2) * 0.13)
		var tall := high - 0.45 - stem * 0.16
		var foot := lean * 0.3 + Vector3.UP * 0.3
		geo.hose(bark, 0.013, [foot, foot + lean * 0.4 + Vector3.UP * tall * 0.5, foot + lean + Vector3.UP * tall], 5)
		for i in 13:
			var part := 0.22 + 0.78 * i / 12.0
			var at := foot + lean * part * part + Vector3.UP * tall * part
			var turn := stem * 50.0 + i * 137.5
			var droop := 118.0 if (i + stem * 3) % 11 == 0 else 78.0 - 45.0 * part
			leaf(geo, pale if (i + stem * 3) % 11 == 0 else green, RoomParts.at(at.x, at.y, at.z, Vector3(0, turn, 0)) * RoomParts.at(0, 0, 0, Vector3(droop, 0, 0)), 0.34 - 0.08 * part, 0.085, 0.35)
	return geo


static var _leaves := {}


## Blätter sieht man von beiden Seiten.
static func _foliage(color: Color) -> StandardMaterial3D:
	if not _leaves.has(color):
		var look := Geo.material(color, 0.4).duplicate() as StandardMaterial3D
		look.cull_mode = BaseMaterial3D.CULL_DISABLED
		# Nicht in den gemeinsamen Stoff der übrigen Teile mischen.
		look.set_meta(Geo.FLAT, true)
		_leaves[color] = look
	return _leaves[color]


## Ein Blatt, wächst entlang +Y und biegt sich nach +Z.
static func leaf(geo: Geo, mat: Material, place: Transform3D, length: float, half: float, curl: float) -> void:
	const STEPS := 6
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for i in STEPS + 1:
		var part := float(i) / STEPS
		var wide := half * sin(PI * pow(part, 0.7) * 0.97 + 0.08)
		var bend := curl * part * part * length
		for side in 3:
			points.append(Vector3((side - 1) * wide, part * length, bend + (0.0 if side == 1 else wide * 0.35)))
			normals.append(Vector3((side - 1) * -0.35, -curl * part * 2.0, 1.0).normalized())
			uvs.append(Vector2(side / 2.0, part))
		if i < STEPS:
			for side in 2:
				var a := i * 3 + side
				indices.append_array([a, a + 3, a + 1, a + 1, a + 3, a + 4])
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	geo.append(mat, arrays, place, place.basis)


static func coat_stand() -> Geo:
	var geo := Geo.new()
	var dark := RoomParts.dark()
	geo.cylinder(dark, 0.17, 0.025, Vector3(0, 0.0125, 0), Vector3.ZERO, 0.16, 28)
	geo.cylinder(RoomParts.steel(), 0.016, 1.72, Vector3(0, 0.88, 0), Vector3.ZERO, -1.0, 14)
	for i in 6:
		var out := Vector3(0.12, 0, 0).rotated(Vector3.UP, i * TAU / 6)
		geo.hose(dark, 0.008, [Vector3(0, 1.62, 0), out * 0.8 + Vector3.UP * 1.62, out * 1.25 + Vector3.UP * 1.72], 4)
		geo.sphere(dark, 0.015, out * 1.25 + Vector3.UP * 1.72, Vector3.ONE, 10)
	RoomParts.pour(geo, RoomParts.jacket(Color(0.12, 0.14, 0.18)), RoomParts.at(0.0, 1.62, 0.12))
	RoomParts.pour(geo, RoomParts.jacket(RoomParts.VEST, true), RoomParts.at(-0.1, 1.62, -0.07, Vector3(0, 235, 0)))
	RoomParts.pour(geo, RoomParts.helmet(Color(0.95, 0.95, 0.93)), RoomParts.at(0, 1.74, 0))
	return geo


## Rollo über einem Fenster, high: so weit hängt es herunter. Hängt ab der Oberkante (y = 0) an der Wand.
static func blind(length: float, high: float) -> Geo:
	var geo := Geo.new()
	var fabric := RoomParts.cloth(Color(0.72, 0.71, 0.66))
	geo.cylinder(fabric, 0.032, length, Vector3(0, -0.02, 0.05), Vector3(0, 0, 90), -1.0, 16)
	for side: float in [-1.0, 1.0]:
		geo.box(RoomParts.white(), Vector3(0.018, 0.09, 0.09), Vector3(side * (length / 2 + 0.009), -0.02, 0.045), Vector3.ZERO, 0.006)
	geo.box(fabric, Vector3(length - 0.02, high, 0.002), Vector3(0, -0.02 - high / 2, 0.08))
	geo.box(RoomParts.steel(), Vector3(length - 0.01, 0.022, 0.012), Vector3(0, -0.02 - high, 0.08), Vector3.ZERO, 0.004)
	geo.hose(RoomParts.white(), 0.003, [Vector3(length / 2 - 0.02, 0, 0.088), Vector3(length / 2 - 0.015, -0.7, 0.09), Vector3(length / 2 - 0.025, -0.72, 0.09), Vector3(length / 2 - 0.03, 0, 0.088)], 3)
	return geo


## Schlüsselkasten mit offener Tür, Mitte bei Höhe 0.
static func key_box() -> Geo:
	var geo := Geo.new()
	var body := Wear.lacquer(Color(0.62, 0.64, 0.65), 0.3)
	geo.box(body, Vector3(0.36, 0.46, 0.06), Vector3(0, 0, 0.03), Vector3.ZERO, 0.004)
	geo.box(RoomParts.dark(), Vector3(0.32, 0.42, 0.003), Vector3(0, 0, 0.0615))
	# Tür steht offen
	geo.box(body, Vector3(0.012, 0.46, 0.35), Vector3(-0.185, 0, 0.23), Vector3(0, -12, 0), 0.004)
	for row in 4:
		geo.box(RoomParts.steel(), Vector3(0.3, 0.008, 0.012), Vector3(0, 0.17 - row * 0.1, 0.068))
		for i in 7:
			if (i * 3 + row) % 5 == 0:
				continue
			var at := Vector3(-0.128 + i * 0.043, 0.165 - row * 0.1, 0.076)
			geo.ring(RoomParts.steel(), 0.008, 0.0015, at + Vector3.DOWN * 0.008, Vector3(90, 0, 0))
			geo.box(Geo.paint(FOLDERS[(i + row * 2) % 5].lightened(0.25)), Vector3(0.017, 0.028, 0.004), at + Vector3(0, -0.032, 0.001), Vector3(0, 0, 4 - (i % 3) * 4), 0.002)
			geo.box(RoomParts.steel(), Vector3(0.005, 0.034, 0.002), at + Vector3(0.004, -0.056, -0.002), Vector3(0, 0, 8))
	return geo


# --- Flur und Vorraum ---------------------------------------------------------------------------


## Schirmständer mit zwei Schirmen.
static func umbrella_stand() -> Geo:
	var geo := Geo.new()
	var steel := RoomParts.steel()
	for y: float in [0.02, 0.28, 0.52]:
		geo.ring(steel, 0.12, 0.006, Vector3(0, y, 0))
	geo.cylinder(RoomParts.dark(), 0.12, 0.012, Vector3(0, 0.012, 0), Vector3.ZERO, -1.0, 24)
	for i in 10:
		var out := Vector3(0.12, 0, 0).rotated(Vector3.UP, i * TAU / 10)
		geo.rod(steel, 0.004, out + Vector3.UP * 0.02, out + Vector3.UP * 0.52, 6)
	for i in 2:
		var lean := Vector3(0.07 - i * 0.15, 0, 0.03 - i * 0.05)
		var foot := -lean * 0.5 + Vector3.UP * 0.03
		var tip := lean + Vector3.UP * (0.82 + i * 0.05)
		var tilt := Basis(Quaternion(Vector3.UP, (tip - foot).normalized()))
		RoomParts.loft(geo, RoomParts.cloth([Color(0.1, 0.12, 0.2), Color(0.45, 0.08, 0.08)][i]), [[0.05, 0.008, 0.008], [0.2, 0.026, 0.026], [0.55, 0.034, 0.034], [0.66, 0.018, 0.018], [0.68, 0.008, 0.008]], Transform3D(tilt, foot), 20, 2.0, 0.12)
		geo.rod(RoomParts.dark(), 0.007, foot, tip, 8)
		geo.hose(RoomParts.dark(), 0.011, [tip, tip + Vector3(0, 0.05, 0), tip + Vector3(0.03, 0.08, 0), tip + Vector3(0.06, 0.05, 0), tip + Vector3(0.06, 0.02, 0)], 4)
	return geo


## Verbandkasten an der Wand, Mitte bei Höhe 0.
static func first_aid() -> Geo:
	var geo := Geo.new()
	geo.box(Wear.lacquer(Color(0.85, 0.86, 0.85), 0.2), Vector3(0.4, 0.3, 0.13), Vector3(0, 0, 0.065), Vector3.ZERO, 0.01)
	geo.box(RoomParts.dark(), Vector3(0.402, 0.004, 0.132), Vector3(0, 0.05, 0.0655))
	geo.box(RoomParts.steel(), Vector3(0.04, 0.05, 0.012), Vector3(0, 0.045, 0.133), Vector3.ZERO, 0.004)
	StaffPrint.put(geo, "erste_hilfe", 0.13, RoomParts.at(0, -0.06, 0.1312))
	return geo


## Feuerlöscher am Halter, darüber sein Schild.
static func extinguisher() -> Geo:
	var geo := Geo.new()
	var red := Wear.lacquer(Color(0.75, 0.04, 0.03), 0.25)
	RoomParts.loft(geo, red, [[0.42, 0.06, 0.06], [0.43, 0.082, 0.082], [0.86, 0.082, 0.082], [0.93, 0.06, 0.06], [0.955, 0.028, 0.028], [0.96, 0.001, 0.001]], RoomParts.at(0, 0, 0.12), 24)
	geo.cylinder(RoomParts.dark(), 0.083, 0.02, Vector3(0, 0.43, 0.12), Vector3.ZERO, -1.0, 24)
	geo.cylinder(RoomParts.steel(), 0.022, 0.05, Vector3(0, 0.975, 0.12), Vector3.ZERO, -1.0, 14)
	geo.box(RoomParts.dark(), Vector3(0.03, 0.014, 0.15), Vector3(0, 1.02, 0.15), Vector3(-14, 0, 0), 0.004)
	geo.box(RoomParts.dark(), Vector3(0.03, 0.012, 0.13), Vector3(0, 0.992, 0.15), Vector3(4, 0, 0), 0.004)
	geo.hose(RoomParts.dark(), 0.011, [Vector3(0.02, 0.98, 0.12), Vector3(0.09, 0.95, 0.13), Vector3(0.11, 0.75, 0.14), Vector3(0.1, 0.55, 0.15)], 5)
	geo.cylinder(RoomParts.dark(), 0.016, 0.1, Vector3(0.1, 0.5, 0.15), Vector3.ZERO, 0.011, 12)
	geo.box(Geo.material(Color(0.92, 0.91, 0.86), 0.6), Vector3(0.1, 0.16, 0.001), Vector3(0, 0.68, 0.2035))
	for i in 5:
		geo.box(RoomParts.dark(), Vector3(0.07, 0.006, 0.0005), Vector3(0, 0.73 - i * 0.022, 0.2045))
	geo.box(RoomParts.steel(), Vector3(0.05, 0.4, 0.02), Vector3(0, 0.72, 0.012))
	geo.ring(RoomParts.steel(), 0.084, 0.003, Vector3(0, 0.62, 0.12))
	RoomParts.pour(geo, picture("loescher", 0.2), RoomParts.at(0, 1.62, 0))
	return geo


## Bank mit Lattensitz an der Wand.
static func slat_bench(length: float) -> Geo:
	var geo := Geo.new()
	var iron := RoomParts.dark()
	for x: float in [-length / 2 + 0.2, length / 2 - 0.2]:
		# Vorderbein, Träger unter den Latten und Lehnenstütze sind ein Rohr, das Hinterbein stößt von unten an den Träger.
		geo.bent(iron, 0.016, [Vector3(x, 0.004, 0.45), Vector3(x, 0.425, 0.43), Vector3(x, 0.425, 0.086), Vector3(x, 0.86, 0.024)], 0.05)
		geo.rod(iron, 0.016, Vector3(x, 0.004, 0.06), Vector3(x, 0.425, 0.13), 10)
		for foot: float in [0.45, 0.06]:
			geo.cylinder(iron, 0.026, 0.01, Vector3(x, 0.005, foot))
	geo.rod(iron, 0.011, Vector3(-length / 2 + 0.2, 0.17, 0.088), Vector3(length / 2 - 0.2, 0.17, 0.088), 8)
	for i in 4:
		geo.box(pale_wood(), Vector3(length, 0.028, 0.085), Vector3(0, 0.455, 0.15 + i * 0.094), Vector3.ZERO, 0.008)
	for i in 2:
		geo.box(pale_wood(), Vector3(length, 0.09, 0.024), Vector3(0, 0.66 + i * 0.125, 0.081 - i * 0.018), Vector3(-8, 0, 0), 0.008)
	return geo


## Rost mit Bürstenstreifen vor der Tür.
static func door_grate(wide: float, deep: float) -> Geo:
	var geo := Geo.new()
	geo.box(RoomParts.steel(), Vector3(wide, 0.012, deep), Vector3(0, 0.002, 0), Vector3.ZERO, 0.003)
	var bristle := Geo.material(Color(0.09, 0.085, 0.08), 1.0)
	var count := int(deep / 0.05)
	for i in count:
		geo.box(bristle, Vector3(wide - 0.05, 0.012, 0.032), Vector3(0, 0.004, (i - (count - 1) / 2.0) * 0.048))
	return geo
