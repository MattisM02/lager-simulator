extends Control
## Zeichenwerkzeug für die Aufdrucke: Text in einen Kasten, Grundformen und die kleinen Bilder (Motive) der Waren.
## Neues Motiv: ein Fall in _motif(). c ist die Mitte, r der Halbmesser; alles bleibt innerhalb der hellen Scheibe.

var bold: Font = load("res://assets/fonts/Barlow-Bold.ttf")
var medium: Font = load("res://assets/fonts/Barlow-Medium.ttf")
## Papier-, Akzent- und Schriftfarbe der Fläche, die gerade gemalt wird
var paper: Color
var accent: Color
var ink: Color
## Von Millimetern in Bildpunkte
var _place: Transform2D


## Text so groß wie möglich in den Kasten, mittig
func _text(text: String, box: Rect2, color: Color, font: Font) -> void:
	if text == "":
		return
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 100).x / 100.0
	const HIGH := 1.0
	var points := minf(box.size.x / wide, box.size.y / HIGH)
	var at := box.position + (box.size - Vector2(wide, HIGH) * points) * 0.5
	# Schrift in der Größe zeichnen, in der sie im Bild landet, sonst franst sie aus.
	var sharp := maxi(roundi(points * _place.y.y), 6)
	draw_set_transform_matrix(_place * Transform2D(0.0, Vector2.ONE * points / sharp, 0.0, at))
	draw_string(font, Vector2(0, sharp * 0.85), text, HORIZONTAL_ALIGNMENT_LEFT, -1, sharp, color)
	draw_set_transform_matrix(_place)


func _oval(at: Vector2, size: Vector2, turn: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 28:
		points.append(at + (Vector2.from_angle(i * TAU / 28) * size).rotated(turn))
	draw_colored_polygon(points, color)


func _shape(at: Vector2, r: float, points: Array, color: Color) -> void:
	var result := PackedVector2Array()
	for i in range(0, points.size(), 2):
		result.append(at + Vector2(points[i], points[i + 1]) * r)
	draw_colored_polygon(result, color)


func _star(at: Vector2, r: float, tips: int, inner: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in tips * 2:
		points.append(at + Vector2.from_angle(i * PI / tips - PI / 2) * r * (1.0 if i % 2 == 0 else inner))
	draw_colored_polygon(points, color)


func _drop(at: Vector2, r: float, color: Color) -> void:
	draw_circle(at + Vector2(0, r * 0.3), r * 0.62, color)
	_shape(at, r, [-0.56, 0.05, 0, -1, 0.56, 0.05], color)


## Kleine Bilder aus Grundformen auf einer hellen Scheibe, r ist deren Halbmesser.
func _motif(motif: String, c: Vector2, r: float) -> void:
	if motif == "":
		return
	const CREAM := Color(0.98, 0.95, 0.86)
	const LEAF := Color(0.2, 0.5, 0.16)
	const CORN := Color(0.86, 0.62, 0.2)
	const RED := Color(0.82, 0.12, 0.08)
	const DARK := Color(0.14, 0.12, 0.12)
	draw_circle(c, r * 1.12, CREAM)
	draw_arc(c, r * 1.12, 0, TAU, 48, Color(0, 0, 0, 0.18), r * 0.04, true)
	var tone := accent if accent.get_luminance() < 0.6 else paper if paper.get_luminance() < 0.6 else DARK
	match motif:
		"spaghetti":
			for i in 9:
				draw_line(c + Vector2((i - 4) * 0.05, 0.75) * r, c + Vector2((i - 4) * 0.17, -0.8) * r, CORN.darkened(i % 2 * 0.15), r * 0.07, true)
			_oval(c + Vector2(0, 0.15) * r, Vector2(0.34, 0.12) * r, 0.0, RED)
		"penne":
			for spot: Vector2 in [Vector2(-0.35, -0.3), Vector2(0.3, 0.0), Vector2(-0.2, 0.45)]:
				var way := Vector2(0.42, -0.24) * r
				draw_line(c + spot * r - way, c + spot * r + way, CORN, r * 0.28)
				draw_line(c + spot * r - way * 0.8, c + spot * r + way * 0.8, CORN.darkened(0.25), r * 0.04)
				_oval(c + spot * r + way, Vector2(0.09, 0.15) * r, way.angle(), CORN.darkened(0.5))
		"spirale":
			for i in 7:
				_oval(c + Vector2(-0.6 + i * 0.2, 0.42 - i * 0.14) * r, Vector2(0.12, 0.36) * r, 0.15, CORN.darkened(i % 2 * 0.22))
		"reis", "kristall":
			for i in 13:
				var at := c + Vector2.from_angle(i * 2.4) * r * sqrt(i / 13.0) * 0.8
				if motif == "reis":
					_oval(at, Vector2(0.2, 0.07) * r, i * 1.3, Color(0.78, 0.7, 0.5).darkened(i % 3 * 0.12))
				else:
					draw_rect(Rect2(at - Vector2.ONE * r * 0.09, Vector2.ONE * r * 0.18), tone.lightened(i % 3 * 0.25))
		"aehre":
			draw_line(c + Vector2(0, 0.85) * r, c + Vector2(0, -0.6) * r, CORN.darkened(0.2), r * 0.06, true)
			for i in 5:
				for side: float in [-1.0, 1.0]:
					_oval(c + Vector2(side * 0.18, 0.25 - i * 0.22) * r, Vector2(0.21, 0.09) * r, -side * 0.9, CORN)
			_oval(c + Vector2(0, -0.78) * r, Vector2(0.09, 0.2) * r, 0, CORN)
		"wuerfel":
			for spot: Vector2 in [Vector2(-0.4, 0.25), Vector2(0.4, 0.25), Vector2(0, -0.4)]:
				_shape(c + spot * r, r * 0.42, [-0.8, -0.4, 0, -0.8, 0.8, -0.4, 0, 0], Color(1, 1, 1))
				_shape(c + spot * r, r * 0.42, [-0.8, -0.4, 0, 0, 0, 0.9, -0.8, 0.5], tone.lightened(0.6))
				_shape(c + spot * r, r * 0.42, [0.8, -0.4, 0, 0, 0, 0.9, 0.8, 0.5], tone.lightened(0.35))
		"schale", "tasse":
			if motif == "schale":
				for i in 9:
					_oval(c + Vector2(-0.6 + i * 0.15, -0.08 - (i % 3) * 0.13) * r, Vector2(0.16, 0.12) * r, i, CORN.darkened(i % 2 * 0.2))
				_shape(c, r, [-0.82, 0, 0.82, 0, 0.6, 0.55, 0.25, 0.75, -0.25, 0.75, -0.6, 0.55], tone)
			else:
				draw_arc(c + Vector2(0.5, 0.2) * r, r * 0.24, -PI / 2, PI / 2, 16, tone, r * 0.1, true)
				_shape(c, r, [-0.55, -0.1, 0.55, -0.1, 0.42, 0.6, -0.42, 0.6], tone)
				for i in 3:
					draw_arc(c + Vector2(-0.3 + i * 0.3, -0.42) * r, r * 0.16, -1.2, 1.2, 10, LEAF, r * 0.06, true)
		"beere", "traube", "erbsen", "blasen":
			var color: Color = {"beere": RED, "traube": tone, "erbsen": Color(0.4, 0.62, 0.14), "blasen": tone}[motif]
			if motif == "blasen":
				for i in 8:
					var at := c + Vector2.from_angle(i * 2.4) * r * sqrt((i + 0.5) / 8.0) * 0.8
					draw_circle(at, r * (0.1 + i % 3 * 0.08), color.lightened(i % 3 * 0.2))
					draw_circle(at - Vector2(0.04, 0.05) * r, r * 0.04, Color.WHITE)
			else:
				for row in 4:
					for i in 4 - row:
						var at := c + Vector2((i - (3 - row) / 2.0) * 0.36, -0.25 + row * 0.31) * r
						draw_circle(at, r * 0.2, color.lightened((i + row) % 2 * 0.16))
						draw_circle(at - Vector2(0.06, 0.07) * r, r * 0.045, Color(1, 1, 1, 0.7))
				_oval(c + Vector2(0.2, -0.62) * r, Vector2(0.28, 0.12) * r, -0.4, LEAF if motif != "erbsen" else Color(0.92, 0.42, 0.08))
		"nuss":
			for spot: Vector2 in [Vector2(-0.32, 0.15), Vector2(0.35, 0.2)]:
				_drop(c + spot * r, r * 0.55, Color(0.55, 0.3, 0.12))
				_oval(c + (spot + Vector2(0, 0.34)) * r, Vector2(0.3, 0.12) * r, 0, Color(0.8, 0.6, 0.36))
			_oval(c + Vector2(0, -0.55) * r, Vector2(0.34, 0.14) * r, -0.3, LEAF)
		"tomate", "apfel", "orange":
			var color: Color = {"tomate": RED, "apfel": Color(0.72, 0.16, 0.1), "orange": Color(0.96, 0.54, 0.06)}[motif]
			if motif == "orange":
				draw_circle(c, r * 0.78, color)
				draw_circle(c, r * 0.68, CREAM)
				for i in 8:
					var way := i * TAU / 8
					draw_colored_polygon([c + Vector2.from_angle(way) * r * 0.1, c + Vector2.from_angle(way - 0.32) * r * 0.62, c + Vector2.from_angle(way + 0.32) * r * 0.62], color.lightened(0.12))
			else:
				_oval(c + Vector2(-0.2, 0.12) * r, Vector2(0.55, 0.6) * r, 0, color)
				_oval(c + Vector2(0.2, 0.12) * r, Vector2(0.55, 0.6) * r, 0, color)
				_oval(c + Vector2(-0.36, -0.1) * r, Vector2(0.1, 0.17) * r, 0.5, color.lightened(0.5))
				if motif == "tomate":
					_star(c + Vector2(0, -0.42) * r, r * 0.4, 5, 0.32, LEAF)
				else:
					draw_line(c + Vector2(0, -0.4) * r, c + Vector2(0.1, -0.85) * r, Color(0.35, 0.2, 0.1), r * 0.08)
					_oval(c + Vector2(0.32, -0.68) * r, Vector2(0.24, 0.1) * r, -0.4, LEAF)
		"mais":
			_oval(c, Vector2(0.3, 0.82) * r, 0, Color(0.98, 0.78, 0.12))
			for row in 8:
				for i in 3:
					draw_circle(c + Vector2((i - 1) * 0.17, -0.55 + row * 0.16) * r, r * 0.065, Color(0.88, 0.6, 0.05))
			_oval(c + Vector2(-0.32, 0.35) * r, Vector2(0.2, 0.58) * r, -0.3, LEAF)
			_oval(c + Vector2(0.32, 0.35) * r, Vector2(0.2, 0.58) * r, 0.3, LEAF)
		"ravioli", "keks", "schokolade":
			var color: Color = {"ravioli": Color(0.93, 0.74, 0.4), "keks": Color(0.86, 0.6, 0.28), "schokolade": Color(0.34, 0.16, 0.07)}[motif]
			if motif == "schokolade":
				for i in 9:
					draw_rect(Rect2(c + Vector2(-0.62 + i % 3 * 0.43, -0.62 + i / 3 * 0.43) * r, Vector2.ONE * r * 0.38), color.lightened((i * 5 % 3) * 0.07))
			else:
				var side := 0.62 if motif == "keks" else 0.5
				for i in 28:
					var along := i % 7 / 3.5 - 1.0
					draw_circle(c + Vector2(along, -1).rotated(i / 7 * PI / 2) * r * side, r * 0.11, color.darkened(0.12))
				draw_rect(Rect2(c - Vector2.ONE * r * side, Vector2.ONE * r * side * 2), color)
				if motif == "keks":
					for i in 16:
						draw_circle(c + Vector2(i % 4 - 1.5, i / 4 - 1.5) * r * 0.3, r * 0.04, color.darkened(0.4))
				else:
					draw_circle(c, r * 0.32, color.lightened(0.25))
		"fisch":
			_oval(c + Vector2(-0.08, 0) * r, Vector2(0.62, 0.32) * r, 0, tone)
			_shape(c, r, [0.42, 0, 0.85, -0.36, 0.85, 0.36], tone)
			draw_circle(c + Vector2(-0.42, -0.07) * r, r * 0.07, CREAM)
		"gurke":
			for i in 3:
				_oval(c + Vector2(-0.3 + i * 0.3, 0.05 * i) * r, Vector2(0.17, 0.68) * r, 0.25, Color(0.24, 0.46, 0.13).lightened(i % 2 * 0.12))
		"sonnenblume", "blume":
			var color := Color(0.98, 0.76, 0.08) if motif == "sonnenblume" else accent
			var leaves := 14 if motif == "sonnenblume" else 6
			for i in leaves:
				var way := i * TAU / leaves
				_oval(c + Vector2.from_angle(way) * r * 0.5, Vector2(0.32, 0.12 if leaves > 6 else 0.24) * r, way, color.darkened(i % 2 * 0.1))
			draw_circle(c, r * 0.3, Color(0.35, 0.18, 0.06) if leaves > 6 else Color(0.98, 0.84, 0.3))
		"tropfen":
			_drop(c, r * 0.8, tone.lightened(0.1))
			draw_arc(c + Vector2(0, 0.24) * r, r * 0.3, 0.4, 1.8, 12, CREAM, r * 0.07, true)
		"blitz":
			draw_circle(c, r * 1.02, DARK)
			_shape(c, r, [0.15, -0.9, -0.5, 0.12, -0.08, 0.12, -0.2, 0.9, 0.5, -0.18, 0.06, -0.18], Color(1.0, 0.82, 0.2))
		"kuh":
			for side: float in [-1.0, 1.0]:
				_oval(c + Vector2(side * 0.6, -0.3) * r, Vector2(0.27, 0.13) * r, side * 0.4, DARK)
			_oval(c + Vector2(0, -0.1) * r, Vector2(0.46, 0.58) * r, 0, Color.WHITE)
			_oval(c + Vector2(-0.2, -0.32) * r, Vector2(0.22, 0.27) * r, 0.3, DARK)
			_oval(c + Vector2(0, 0.42) * r, Vector2(0.45, 0.27) * r, 0, Color(0.95, 0.68, 0.66))
			for side: float in [-1.0, 1.0]:
				draw_circle(c + Vector2(side * 0.18, -0.18) * r, r * 0.07, DARK if side > 0 else CREAM)
				draw_circle(c + Vector2(side * 0.16, 0.42) * r, r * 0.05, DARK)
		"ei":
			for side: float in [-1.0, 1.0]:
				_oval(c + Vector2(side * 0.33, 0.2) * r, Vector2(0.32, 0.43) * r, side * 0.15, Color(0.82, 0.55, 0.36))
			_oval(c + Vector2(0, -0.12) * r, Vector2(0.34, 0.46) * r, 0, Color(0.95, 0.84, 0.72))
		"hopfen":
			for row in 4:
				for i in 3:
					_oval(c + Vector2((i - 1) * (0.32 - row * 0.05), -0.25 + row * 0.26) * r, Vector2(0.2, 0.24) * r, 0, LEAF.lightened((i + row) % 2 * 0.18))
			_oval(c + Vector2(-0.35, -0.55) * r, Vector2(0.32, 0.15) * r, 0.4, LEAF.darkened(0.2))
			_oval(c + Vector2(0.35, -0.55) * r, Vector2(0.32, 0.15) * r, -0.4, LEAF.darkened(0.2))
		"bohne":
			for spot: Vector3 in [Vector3(-0.32, 0.18, 0.5), Vector3(0.34, -0.2, -0.6)]:
				var at := c + Vector2(spot.x, spot.y) * r
				_oval(at, Vector2(0.32, 0.47) * r, spot.z, Color(0.3, 0.14, 0.06))
				draw_line(at + Vector2(0, -0.4).rotated(spot.z) * r, at + Vector2(0, 0.4).rotated(spot.z) * r, Color(0.7, 0.45, 0.25), r * 0.06, true)
		"stern":
			for i in 3:
				_star(c + Vector2(-0.38 + i * 0.38, 0.32 - i % 2 * 0.62) * r, r * 0.42, 5, 0.5, [RED, Color(0.95, 0.66, 0.05), LEAF][i])
		"chips":
			for i in 4:
				var at := c + Vector2(-0.3 + i % 2 * 0.55, -0.32 + i / 2 * 0.6 + i % 2 * 0.1) * r
				_oval(at, Vector2(0.4, 0.29) * r, i * 0.9, Color(0.95, 0.74, 0.24).darkened(i % 2 * 0.1))
				draw_arc(at, r * 0.17, 0.5, 2.5, 10, Color(0.8, 0.5, 0.1), r * 0.04, true)
		"stangen":
			for i in 5:
				draw_line(c + Vector2(-0.4 + i * 0.12, 0.8 - i * 0.06) * r, c + Vector2(-0.5 + i * 0.27, -0.75) * r, Color(0.6, 0.33, 0.12), r * 0.1, true)
				for j in 4:
					draw_circle(c + Vector2(-0.45 + i * 0.2, -0.5 + j * 0.3) * r, r * 0.035, Color.WHITE)
		"brot":
			_shape(c, r, [-0.6, 0.65, -0.6, -0.15, -0.78, -0.35, -0.6, -0.65, 0.6, -0.65, 0.78, -0.35, 0.6, -0.15, 0.6, 0.65], Color(0.66, 0.38, 0.14))
			_shape(c, r * 0.84, [-0.6, 0.65, -0.6, -0.15, -0.78, -0.35, -0.6, -0.65, 0.6, -0.65, 0.78, -0.35, 0.6, -0.15, 0.6, 0.65], Color(0.97, 0.86, 0.64))
		"schaf":
			for x: float in [-0.35, -0.12, 0.2, 0.4]:
				draw_line(c + Vector2(x, 0.3) * r, c + Vector2(x, 0.8) * r, DARK, r * 0.09)
			for spot: Vector3 in [Vector3(-0.38, 0.12, 0.32), Vector3(0, -0.12, 0.4), Vector3(0.4, 0.1, 0.32), Vector3(0.05, 0.22, 0.34)]:
				draw_circle(c + Vector2(spot.x, spot.y) * r, spot.z * r, tone.lightened(0.55))
			_oval(c + Vector2(-0.62, -0.12) * r, Vector2(0.18, 0.26) * r, 0.3, DARK)
			_oval(c + Vector2(-0.45, -0.28) * r, Vector2(0.15, 0.06) * r, 0.4, DARK)
			draw_circle(c + Vector2(-0.66, -0.18) * r, r * 0.045, CREAM)
		"tonne":
			_shape(c, r, [-0.48, -0.35, 0.48, -0.35, 0.38, 0.8, -0.38, 0.8], DARK.lightened(0.2))
			draw_rect(Rect2(c + Vector2(-0.58, -0.55) * r, Vector2(1.16, 0.15) * r), DARK.lightened(0.2))
			draw_rect(Rect2(c + Vector2(-0.18, -0.7) * r, Vector2(0.36, 0.12) * r), DARK.lightened(0.2))
			for i in 3:
				draw_line(c + Vector2(-0.22 + i * 0.22, -0.2) * r, c + Vector2(-0.18 + i * 0.18, 0.65) * r, accent, r * 0.07)
		"ente":
			_oval(c + Vector2(-0.08, 0.3) * r, Vector2(0.62, 0.38) * r, 0, Color(0.98, 0.8, 0.14))
			draw_circle(c + Vector2(0.32, -0.32) * r, r * 0.34, Color(0.98, 0.8, 0.14))
			_shape(c, r, [0.6, -0.42, 0.95, -0.25, 0.6, -0.16], Color(0.95, 0.42, 0.06))
			draw_circle(c + Vector2(0.4, -0.4) * r, r * 0.06, DARK)
			_oval(c + Vector2(-0.2, 0.25) * r, Vector2(0.3, 0.17) * r, -0.3, Color(0.92, 0.66, 0.06))
		"pfote":
			_oval(c + Vector2(0, 0.32) * r, Vector2(0.42, 0.34) * r, 0, tone)
			for spot: Vector2 in [Vector2(-0.56, -0.05), Vector2(-0.22, -0.45), Vector2(0.22, -0.45), Vector2(0.56, -0.05)]:
				_oval(c + spot * r, Vector2(0.17, 0.23) * r, spot.x * 0.6, tone)
		"schrauber":
			_shape(c, r, [-0.7, -0.5, 0.35, -0.5, 0.35, -0.05, 0.02, -0.05, 0.12, 0.5, -0.32, 0.5, -0.38, -0.05, -0.7, -0.05], accent)
			_shape(c, r, [-0.42, 0.5, 0.26, 0.5, 0.26, 0.76, -0.42, 0.76], DARK)
			_shape(c, r, [0.35, -0.42, 0.58, -0.34, 0.58, -0.2, 0.35, -0.12], DARK)
			draw_line(c + Vector2(0.58, -0.27) * r, c + Vector2(0.92, -0.27) * r, Color(0.5, 0.5, 0.52), r * 0.07)
		"pfanne":
			draw_line(c, c + Vector2(0.92, -0.62) * r, DARK, r * 0.15)
			draw_circle(c + Vector2(-0.15, 0.12) * r, r * 0.62, DARK)
			draw_circle(c + Vector2(-0.15, 0.12) * r, r * 0.5, DARK.lightened(0.16))
			_oval(c + Vector2(-0.18, 0.15) * r, Vector2(0.36, 0.28) * r, 0.4, Color.WHITE)
			draw_circle(c + Vector2(-0.15, 0.12) * r, r * 0.13, Color(0.98, 0.7, 0.08))
		"stiefel":
			for side in 2:
				var at := c + Vector2(-0.22 + side * 0.36, -0.08 + side * 0.12) * r
				_shape(at, r * 0.9, [-0.3, -0.75, 0.12, -0.75, 0.12, 0.2, 0.52, 0.42, 0.52, 0.65, -0.3, 0.65], tone.lightened(side * 0.15))
				draw_line(at + Vector2(-0.27, -0.58) * r, at + Vector2(0.11, -0.58) * r, CREAM, r * 0.06)
		"butter":
			_shape(c, r, [-0.85, -0.1, -0.5, -0.45, 0.9, -0.45, 0.55, -0.1], Color(1.0, 0.95, 0.66))
			_shape(c, r, [-0.85, -0.1, 0.55, -0.1, 0.55, 0.5, -0.85, 0.5], Color(0.98, 0.84, 0.32))
			_shape(c, r, [0.55, -0.1, 0.9, -0.45, 0.9, 0.15, 0.55, 0.5], Color(0.88, 0.68, 0.16))
			_oval(c + Vector2(0, 0.62) * r, Vector2(0.95, 0.1) * r, 0.0, CREAM)
		"kaese":
			_shape(c, r, [-0.9, 0.0, 0.5, -0.7, 0.9, 0.0], Color(1.0, 0.92, 0.56))
			_shape(c, r, [-0.9, 0.0, 0.9, 0.0, 0.9, 0.62, -0.9, 0.62], Color(0.98, 0.78, 0.22))
			for hole: Vector3 in [Vector3(-0.5, 0.3, 0.15), Vector3(0.05, 0.2, 0.11), Vector3(0.3, 0.45, 0.13), Vector3(0.66, 0.2, 0.12)]:
				draw_circle(c + Vector2(hole.x, hole.y) * r, r * hole.z, Color(0.82, 0.56, 0.08))
		"pizza":
			draw_circle(c, r * 0.95, Color(0.8, 0.5, 0.2))
			draw_circle(c, r * 0.8, Color(0.98, 0.8, 0.36))
			for i in 6:
				var at := c + Vector2.from_angle(i * TAU / 6 + 0.3) * r * 0.5
				draw_circle(at, r * 0.17, RED)
				_oval(c + Vector2.from_angle(i * TAU / 6 + 0.85) * r * (0.3 + i % 2 * 0.3), Vector2(0.12, 0.06) * r, i, LEAF)
		"eis":
			_shape(c, r, [-0.4, 0.05, 0.4, 0.05, 0.0, 1.0], Color(0.86, 0.6, 0.28))
			draw_circle(c + Vector2(-0.27, -0.16) * r, r * 0.34, Color(0.45, 0.24, 0.12))
			draw_circle(c + Vector2(0.27, -0.16) * r, r * 0.34, Color(0.98, 0.93, 0.72))
			draw_circle(c + Vector2(0, -0.56) * r, r * 0.36, Color(0.95, 0.42, 0.56))
		"biene":
			for side: float in [-1.0, 1.0]:
				_oval(c + Vector2(side * 0.42, -0.38) * r, Vector2(0.4, 0.22) * r, side * -0.5, Color(0.72, 0.86, 0.95))
			_oval(c + Vector2(0, 0.14) * r, Vector2(0.4, 0.62) * r, 0, Color(0.98, 0.76, 0.1))
			for i in 3:
				_oval(c + Vector2(0, -0.08 + i * 0.26) * r, Vector2([0.38, 0.4, 0.32][i], 0.075) * r, 0, DARK)
			draw_circle(c + Vector2(0, -0.56) * r, r * 0.24, DARK)
			for side: float in [-1.0, 1.0]:
				draw_line(c + Vector2(side * 0.1, -0.72) * r, c + Vector2(side * 0.28, -0.95) * r, DARK, r * 0.05, true)
		"lasagne":
			for i in 4:
				var y := 0.5 - i * 0.3
				_shape(c + Vector2(0, y) * r, r, [-0.8, 0, -0.3, -0.24, 0.8, -0.24, 0.3, 0], CORN.lightened(0.25))
				_shape(c + Vector2(0, y) * r, r, [-0.8, 0, 0.3, 0, 0.3, 0.12, -0.8, 0.12], CORN if i % 2 == 0 else RED)
				_shape(c + Vector2(0, y) * r, r, [0.3, 0, 0.8, -0.24, 0.8, -0.12, 0.3, 0.12], CORN.darkened(0.2) if i % 2 == 0 else RED.darkened(0.2))
		"kokos":
			draw_circle(c + Vector2(-0.22, -0.12) * r, r * 0.6, Color(0.36, 0.22, 0.12))
			for i in 3:
				draw_circle(c + Vector2(-0.42 + i * 0.17, -0.32 + i % 2 * 0.16) * r, r * 0.07, DARK)
			_oval(c + Vector2(0.28, 0.34) * r, Vector2(0.58, 0.46) * r, -0.3, Color(0.36, 0.22, 0.12))
			_oval(c + Vector2(0.28, 0.31) * r, Vector2(0.5, 0.38) * r, -0.3, Color.WHITE)
			_oval(c + Vector2(0.28, 0.33) * r, Vector2(0.32, 0.22) * r, -0.3, Color(0.84, 0.88, 0.88))
		"kohl":
			# Kohlkopf mit umgeschlagenen Blättern
			for side: float in [-1.0, 1.0]:
				_oval(c + Vector2(side * 0.45, 0.2) * r, Vector2(0.46, 0.62) * r, side * 0.5, Color(0.36, 0.58, 0.24))
				draw_line(c + Vector2(side * 0.3, 0.7) * r, c + Vector2(side * 0.74, -0.12) * r, Color(0.62, 0.78, 0.44), r * 0.05, true)
			_oval(c + Vector2(0, -0.05) * r, Vector2(0.66, 0.7) * r, 0, Color(0.68, 0.82, 0.48))
			for side: float in [-1.0, 1.0]:
				draw_line(c + Vector2(0, 0.2) * r, c + Vector2(side * 0.42, -0.14) * r, Color(0.88, 0.94, 0.72), r * 0.05, true)
				draw_line(c + Vector2(0, -0.14) * r, c + Vector2(side * 0.32, -0.42) * r, Color(0.88, 0.94, 0.72), r * 0.045, true)
			draw_line(c + Vector2(0, 0.62) * r, c + Vector2(0, -0.5) * r, Color(0.88, 0.94, 0.72), r * 0.08, true)
		"ananas":
			for i in 5:
				var lean := (i - 2) * 0.34
				_oval(c + Vector2(lean * 0.55, -0.62 - 0.08 * (2 - absi(i - 2))) * r, Vector2(0.09, 0.32) * r, lean, LEAF.lightened(i % 2 * 0.15))
			_oval(c + Vector2(0, 0.24) * r, Vector2(0.46, 0.62) * r, 0, Color(0.95, 0.68, 0.12))
			for i in 4:
				for side: float in [-1.0, 1.0]:
					var y := -0.12 + i * 0.24
					draw_line(c + Vector2(-0.3 * side, y - 0.16) * r, c + Vector2(0.3 * side, y + 0.16) * r, Color(0.68, 0.42, 0.06), r * 0.035, true)
		"olive":
			draw_line(c + Vector2(-0.7, -0.55) * r, c + Vector2(0.6, -0.35) * r, Color(0.4, 0.3, 0.14), r * 0.07, true)
			for i in 3:
				_oval(c + Vector2(-0.45 + i * 0.45, -0.68 + i * 0.07) * r, Vector2(0.28, 0.09) * r, -0.5, LEAF.lightened(i % 2 * 0.15))
			for spot: Vector3 in [Vector3(-0.34, 0.1, 0.0), Vector3(0.36, 0.26, 0.3)]:
				_oval(c + Vector2(spot.x, spot.y) * r, Vector2(0.3, 0.42) * r, spot.z, Color(0.44, 0.5, 0.14))
				_oval(c + Vector2(spot.x - 0.1, spot.y - 0.16) * r, Vector2(0.07, 0.13) * r, spot.z, Color(0.72, 0.77, 0.4))
		"zitrone":
			_oval(c, Vector2(0.78, 0.54) * r, -0.4, Color(0.98, 0.84, 0.12))
			for side: float in [-1.0, 1.0]:
				draw_circle(c + Vector2(side * 0.72, side * -0.3) * r, r * 0.13, Color(0.93, 0.76, 0.08))
			_oval(c + Vector2(-0.2, -0.16) * r, Vector2(0.24, 0.09) * r, -0.4, Color(1.0, 0.95, 0.6))
			_oval(c + Vector2(0.48, -0.66) * r, Vector2(0.28, 0.12) * r, 0.5, LEAF)
		"fischstab":
			for i in 3:
				var at := c + Vector2(-0.08 + i * 0.08, 0.42 - i * 0.4) * r
				_shape(at, r, [-0.7, -0.14, 0.6, -0.22, 0.64, 0.08, -0.66, 0.16], Color(0.9, 0.58, 0.16).darkened(i % 2 * 0.08))
				for j in 7:
					draw_circle(at + Vector2(-0.55 + j * 0.18, -0.03 + j % 2 * 0.08) * r, r * 0.03, Color(0.68, 0.36, 0.08))
				_shape(at, r, [0.6, -0.22, 0.76, -0.18, 0.78, 0.05, 0.64, 0.08], Color(1, 1, 0.96))
		"kapsel":
			for spot: Vector3 in [Vector3(-0.36, 0.24, 1.0), Vector3(0.38, 0.24, 1.0), Vector3(0.0, -0.4, 1.0)]:
				var at := c + Vector2(spot.x, spot.y) * r
				_shape(at, r, [-0.32, 0.22, 0.32, 0.22, 0.22, -0.26, -0.22, -0.26], tone)
				_oval(at + Vector2(0, 0.24) * r, Vector2(0.38, 0.08) * r, 0, tone.lightened(0.45))
				_oval(at + Vector2(0, -0.26) * r, Vector2(0.22, 0.05) * r, 0, tone.lightened(0.25))
		"popcorn":
			for i in 11:
				var at := c + Vector2(-0.48 + i % 5 * 0.24, -0.28 - i / 5 * 0.2 + i % 2 * 0.08) * r
				for j in 3:
					draw_circle(at + Vector2.from_angle(j * TAU / 3 + i) * r * 0.09, r * 0.12, Color(1.0, 0.95, 0.76).darkened((i + j) % 3 * 0.05))
			for i in 5:
				var a := -0.58 + i * 0.232
				_shape(c, r, [a, -0.1, a + 0.232, -0.1, (a + 0.232) * 0.74, 0.8, a * 0.74, 0.8], RED if i % 2 == 0 else Color.WHITE)
		"bonbon":
			for spot: Vector3 in [Vector3(-0.12, -0.36, 0.3), Vector3(0.1, 0.4, -0.35)]:
				var at := c + Vector2(spot.x, spot.y) * r
				var tint := RED if spot.y < 0 else Color(0.2, 0.55, 0.75)
				var way := Vector2.from_angle(spot.z)
				for side: float in [-1.0, 1.0]:
					var tip := at + way * side * r * 0.3
					draw_colored_polygon([tip, tip + way.rotated(0.55) * side * r * 0.42, tip + way.rotated(-0.55) * side * r * 0.42], tint.lightened(0.35))
				draw_circle(at, r * 0.32, tint)
				draw_arc(at, r * 0.18, 0.4, 3.6, 14, Color.WHITE, r * 0.07, true)
		"serviette":
			_shape(c, r, [0.0, -0.85, 0.75, -0.1, 0.0, 0.65, -0.75, -0.1], tone.lightened(0.25))
			_shape(c, r, [0.0, -0.1, 0.75, -0.1, 0.0, 0.65, -0.75, -0.1], tone)
			for i in 5:
				draw_circle(c + Vector2(-0.4 + i * 0.2, -0.22 - 0.16 * (2 - absi(i - 2))) * r, r * 0.055, CREAM)
		"blatt":
			for i in 4:
				var at := c + Vector2(0.18 - i * 0.12, -0.16 + i * 0.1) * r
				draw_rect(Rect2(at - Vector2(0.46, 0.62) * r, Vector2(0.92, 1.24) * r), Color(0.7, 0.74, 0.78).lightened(i * 0.25))
			for i in 5:
				draw_line(c + Vector2(-0.5, -0.24 + i * 0.2) * r, c + Vector2(0.1 - i % 2 * 0.2, -0.24 + i * 0.2) * r, tone, r * 0.05)
		"schwamm":
			_shape(c, r, [-0.75, -0.2, -0.45, -0.5, 0.8, -0.5, 0.5, -0.2], Color(1.0, 0.86, 0.3))
			_shape(c, r, [-0.75, -0.2, 0.5, -0.2, 0.5, 0.22, -0.75, 0.22], Color(0.97, 0.78, 0.16))
			_shape(c, r, [0.5, -0.2, 0.8, -0.5, 0.8, -0.08, 0.5, 0.22], Color(0.86, 0.66, 0.1))
			_shape(c, r, [-0.75, 0.22, 0.5, 0.22, 0.5, 0.48, -0.75, 0.48], LEAF)
			_shape(c, r, [0.5, 0.22, 0.8, -0.08, 0.8, 0.18, 0.5, 0.48], LEAF.darkened(0.25))
			for i in 8:
				_oval(c + Vector2(-0.6 + i * 0.14, -0.08 + i % 3 * 0.1) * r, Vector2(0.05, 0.035) * r, 0, Color(0.8, 0.58, 0.08))
		"besen":
			draw_line(c + Vector2(0.52, -0.9) * r, c + Vector2(-0.1, 0.2) * r, Color(0.72, 0.5, 0.26), r * 0.1, true)
			_shape(c, r, [-0.42, 0.02, 0.18, 0.34, 0.1, 0.48, -0.5, 0.16], tone)
			for i in 7:
				var a := Vector2(-0.48 + i * 0.09, 0.18 + i * 0.05)
				draw_line(c + a * r, c + (a + Vector2(-0.24 + i * 0.03, 0.46)) * r, Color(0.86, 0.68, 0.3).darkened(i % 2 * 0.15), r * 0.08, true)
		"eimer":
			draw_arc(c + Vector2(0, -0.3) * r, r * 0.5, PI, TAU, 20, DARK, r * 0.05, true)
			_shape(c, r, [-0.56, -0.3, 0.56, -0.3, 0.42, 0.72, -0.42, 0.72], tone)
			_oval(c + Vector2(0, -0.3) * r, Vector2(0.56, 0.15) * r, 0, tone.darkened(0.35))
			_shape(c, r, [-0.5, 0.12, 0.5, 0.12, 0.47, 0.34, -0.47, 0.34], tone.lightened(0.4))
		"seife":
			_shape(c, r, [-0.66, 0.0, -0.5, -0.18, 0.5, -0.18, 0.66, 0.0, 0.66, 0.36, 0.5, 0.52, -0.5, 0.52, -0.66, 0.36], tone.lightened(0.45))
			_oval(c + Vector2(0, 0.16) * r, Vector2(0.44, 0.2) * r, 0, tone.lightened(0.2))
			for spot: Vector3 in [Vector3(-0.35, -0.42, 0.17), Vector3(0.05, -0.62, 0.22), Vector3(0.45, -0.42, 0.13)]:
				draw_circle(c + Vector2(spot.x, spot.y) * r, r * spot.z, Color(0.62, 0.84, 0.94))
				draw_circle(c + Vector2(spot.x - 0.05, spot.y - 0.05) * r, r * spot.z * 0.3, Color.WHITE)
		"sonne":
			_star(c, r * 0.92, 12, 0.66, Color(0.98, 0.62, 0.08))
			draw_circle(c, r * 0.54, Color(1.0, 0.82, 0.2))
			for side: float in [-1.0, 1.0]:
				draw_circle(c + Vector2(side * 0.19, -0.08) * r, r * 0.06, DARK)
			draw_arc(c + Vector2(0, 0.06) * r, r * 0.22, 0.4, PI - 0.4, 12, DARK, r * 0.05, true)
		"erdnuss":
			# Zwei Schalen mit Einschnürung und Maschen, davor zwei Kerne
			for part: Array in [[Vector2(-0.2, -0.25), -0.5], [Vector2(0.28, 0.12), 0.45]]:
				var along := Vector2.from_angle(part[1] + PI / 2)
				var mid: Vector2 = c + part[0] * r
				var husk := Color(0.86, 0.66, 0.38)
				_oval(mid, Vector2(0.17, 0.34) * r, part[1], husk.darkened(0.12))
				_oval(mid - along * r * 0.3, Vector2(0.25, 0.3) * r, part[1], husk)
				_oval(mid + along * r * 0.32, Vector2(0.29, 0.34) * r, part[1], husk)
				for k in 5:
					var spot := mid + along * r * (k - 2) * 0.23
					var wide: float = [0.16, 0.18, 0.1, 0.2, 0.2][k]
					draw_line(spot - along.orthogonal() * r * wide, spot + along.orthogonal() * r * wide, husk.darkened(0.32), r * 0.03, true)
				draw_line(mid - along * r * 0.5, mid + along * r * 0.56, husk.darkened(0.32), r * 0.03, true)
			for spot: Vector2 in [Vector2(-0.52, 0.6), Vector2(-0.18, 0.72)]:
				_oval(c + spot * r, Vector2(0.18, 0.13) * r, 0.4, Color(0.72, 0.32, 0.18))
		"schote":
			# Offene Erbsenschote
			_oval(c, Vector2(0.92, 0.36) * r, -0.4, LEAF)
			_oval(c + Vector2(0.02, 0.05) * r, Vector2(0.8, 0.24) * r, -0.4, LEAF.lightened(0.35))
			for k in 5:
				draw_circle(c + Vector2.from_angle(-0.4) * r * (k - 2) * 0.3, r * (0.21 if k in [1, 2, 3] else 0.16), Color(0.45, 0.72, 0.2))
				draw_circle(c + Vector2.from_angle(-0.4) * r * (k - 2) * 0.3 + Vector2(-0.05, -0.07) * r, r * 0.05, CREAM)
			draw_line(c + Vector2(0.82, -0.36) * r, c + Vector2(0.95, -0.55) * r, LEAF, r * 0.08, true)
		"huhn":
			_shape(c, r, [-0.5, 0.1, -0.95, -0.4, -0.55, -0.35, -0.2, 0.0], Color(0.6, 0.3, 0.14))
			_oval(c + Vector2(-0.08, 0.18) * r, Vector2(0.58, 0.42) * r, -0.15, Color(0.75, 0.42, 0.2))
			_oval(c + Vector2(0.4, -0.14) * r, Vector2(0.2, 0.4) * r, 0.3, Color(0.75, 0.42, 0.2))
			_oval(c + Vector2(-0.14, 0.16) * r, Vector2(0.32, 0.2) * r, -0.2, Color(0.6, 0.3, 0.14))
			for spot: Vector2 in [Vector2(0.36, -0.62), Vector2(0.48, -0.66), Vector2(0.6, -0.6)]:
				draw_circle(c + spot * r, r * 0.1, RED)
			draw_circle(c + Vector2(0.5, -0.42) * r, r * 0.2, Color(0.75, 0.42, 0.2))
			_shape(c, r, [0.66, -0.5, 0.92, -0.38, 0.66, -0.3], Color(0.95, 0.65, 0.1))
			_oval(c + Vector2(0.64, -0.2) * r, Vector2(0.07, 0.12) * r, 0, RED)
			draw_circle(c + Vector2(0.54, -0.46) * r, r * 0.045, DARK)
			for x: float in [-0.14, 0.12]:
				draw_line(c + Vector2(x, 0.56) * r, c + Vector2(x, 0.86) * r, Color(0.95, 0.65, 0.1), r * 0.06)
		"senf":
			# Bratwurst mit Senfstreifen
			var way := Vector2.from_angle(-0.45)
			var sausage := Color(0.66, 0.32, 0.16)
			draw_line(c - way * r * 0.55, c + way * r * 0.55, sausage, r * 0.5)
			for end: float in [-1.0, 1.0]:
				draw_circle(c + way * end * r * 0.55, r * 0.25, sausage)
				draw_line(c + way * end * r * 0.78, c + way * end * r * 0.94, sausage.darkened(0.3), r * 0.08, true)
			var stripe := PackedVector2Array()
			for k in 9:
				stripe.append(c + way * r * (k - 4) * 0.15 + way.orthogonal() * r * (0.13 if k % 2 else -0.13))
			draw_polyline(stripe, Color(0.97, 0.8, 0.16), r * 0.12, true)
			for spot in stripe:
				draw_circle(spot, r * 0.06, Color(0.97, 0.8, 0.16))
		"zahn":
			for layer: Array in [[0.06, Color(0.55, 0.72, 0.8)], [0.0, Color.WHITE]]:
				for side: float in [-1.0, 1.0]:
					_oval(c + Vector2(side * 0.27, -0.28) * r, Vector2(0.34 + layer[0], 0.34 + layer[0]) * r, 0, layer[1])
					_oval(c + Vector2(side * 0.27, 0.26) * r, Vector2(0.17 + layer[0], 0.5 + layer[0]) * r, side * -0.14, layer[1])
			draw_rect(Rect2(c + Vector2(-0.3, -0.42) * r, Vector2(0.6, 0.5) * r), Color.WHITE)
			_star(c + Vector2(0.62, -0.6) * r, r * 0.26, 4, 0.3, Color(0.2, 0.62, 0.85))
		"vogel":
			_shape(c, r, [-0.5, 0.1, -0.95, 0.42, -0.4, 0.4], tone.darkened(0.25))
			_oval(c + Vector2(-0.05, 0.16) * r, Vector2(0.56, 0.42) * r, -0.2, tone)
			_oval(c + Vector2(0.08, 0.28) * r, Vector2(0.38, 0.26) * r, -0.2, Color(0.96, 0.72, 0.3))
			draw_circle(c + Vector2(0.4, -0.28) * r, r * 0.28, tone)
			_shape(c, r, [0.64, -0.36, 0.94, -0.24, 0.62, -0.14], Color(0.95, 0.6, 0.08))
			draw_circle(c + Vector2(0.46, -0.34) * r, r * 0.055, CREAM)
			for x: float in [-0.1, 0.12]:
				draw_line(c + Vector2(x, 0.54) * r, c + Vector2(x, 0.82) * r, DARK, r * 0.05)
		"kuerbis":
			for side: float in [-0.5, 0.5, -0.26, 0.26, 0.0]:
				_oval(c + Vector2(side, 0.12) * r, Vector2(0.36, 0.62) * r, 0, Color(0.92, 0.45, 0.08).darkened(0.28 * absf(side)))
			_oval(c + Vector2(0.05, -0.62) * r, Vector2(0.09, 0.22) * r, 0.3, Color(0.2, 0.36, 0.12))
		"muschel":
			for i in 7:
				var angle := (i - 3) * 0.3
				_oval(c + Vector2(sin(angle), -cos(angle)) * 0.3 * r + Vector2(0, 0.35) * r, Vector2(0.13, 0.62) * r, angle, tone.lightened(0.18 * (i % 2)))
			_oval(c + Vector2(0, 0.68) * r, Vector2(0.24, 0.12) * r, 0, tone.darkened(0.2))
		"reifen":
			draw_circle(c, r * 0.8, DARK)
			draw_circle(c, r * 0.46, Color(0.72, 0.73, 0.75))
			draw_circle(c, r * 0.14, DARK)
			for i in 5:
				draw_line(c, c + Vector2.from_angle(TAU * i / 5.0 - PI / 2) * r * 0.44, DARK, r * 0.07)
		"kissen":
			_shape(c, r, [-0.8, -0.5, 0, -0.4, 0.8, -0.5, 0.7, 0, 0.8, 0.5, 0, 0.42, -0.8, 0.5, -0.7, 0], tone)
			_oval(c, Vector2(0.58, 0.32) * r, 0, tone.lightened(0.3))
		"stein":
			for i in 3:
				_shape(c + Vector2(0, 0.42 - 0.4 * i) * r, r, [-0.72, -0.16, 0.72, -0.16, 0.78, 0.0, 0.72, 0.16, -0.72, 0.16, -0.78, 0.0], Color(0.6, 0.58, 0.54).darkened(0.14 * i))
		"teppich":
			_shape(c, r, [-0.74, 0.0, 0.6, 0.0, 0.6, 0.56, -0.74, 0.56], Color(0.56, 0.2, 0.22))
			_shape(c, r, [-0.74, 0.2, 0.6, 0.2, 0.6, 0.32, -0.74, 0.32], Color(0.88, 0.76, 0.56))
			for i in 5:
				draw_circle(c + Vector2(0.44, -0.04) * r, r * (0.46 - 0.09 * i), Color(0.56, 0.2, 0.22) if i % 2 == 0 else Color(0.88, 0.76, 0.56))
		"holz":
			for spot: Vector2 in [Vector2(-0.38, 0.32), Vector2(0.38, 0.32), Vector2(0, -0.32)]:
				draw_circle(c + spot * r, r * 0.38, Color(0.4, 0.27, 0.17))
				draw_circle(c + spot * r, r * 0.31, Color(0.86, 0.68, 0.44))
				draw_arc(c + spot * r, r * 0.17, 0, TAU, 24, Color(0.66, 0.46, 0.26), r * 0.04)
		"globus":
			draw_arc(c + Vector2(0, -0.14) * r, r * 0.66, -PI / 2, PI / 2, 24, tone, r * 0.08)
			draw_line(c + Vector2(0, 0.5) * r, c + Vector2(0, 0.76) * r, tone, r * 0.1)
			_oval(c + Vector2(0, 0.78) * r, Vector2(0.42, 0.09) * r, 0, tone)
			draw_circle(c + Vector2(0, -0.14) * r, r * 0.54, Color(0.24, 0.5, 0.72))
			_oval(c + Vector2(-0.2, -0.3) * r, Vector2(0.24, 0.16) * r, 0.5, Color(0.5, 0.66, 0.3))
			_oval(c + Vector2(0.18, 0.06) * r, Vector2(0.16, 0.26) * r, 0.3, Color(0.5, 0.66, 0.3))
		"gugelhupf":
			_shape(c, r, [-0.56, -0.4, 0.56, -0.4, 0.8, 0.5, -0.8, 0.5], Color(0.7, 0.42, 0.18))
			for i in 4:
				draw_line(c + Vector2(-0.33 + 0.22 * i, -0.1) * r, c + Vector2(-0.45 + 0.3 * i, 0.48) * r, Color(0.5, 0.28, 0.1), r * 0.05)
			_oval(c + Vector2(0, -0.36) * r, Vector2(0.6, 0.22) * r, 0, CREAM.darkened(0.08))
			for i in 4:
				_oval(c + Vector2(-0.42 + 0.28 * i, -0.2) * r, Vector2(0.11, 0.2 + 0.07 * (i % 2)) * r, 0, CREAM.darkened(0.08))
			_oval(c + Vector2(0, -0.4) * r, Vector2(0.2, 0.08) * r, 0, Color(0.5, 0.28, 0.1))
		"knochen":
			_shape(c, r, [-0.5, -0.15, 0.5, -0.15, 0.5, 0.15, -0.5, 0.15], tone)
			for side: float in [-1.0, 1.0]:
				for flank: float in [-1.0, 1.0]:
					draw_circle(c + Vector2(side * 0.56, flank * 0.17) * r, r * 0.22, tone)
		"waffel":
			_shape(c, r, [-0.44, -0.34, 0.44, -0.34, 0, 0.82], Color(0.86, 0.6, 0.3))
			for i in 3:
				draw_line(c + Vector2(-0.28 + 0.28 * i, -0.32) * r, c + Vector2(0.02 + 0.09 * i, 0.5 - 0.2 * i) * r, Color(0.62, 0.38, 0.14), r * 0.04)
				draw_line(c + Vector2(0.28 - 0.28 * i, -0.32) * r, c + Vector2(-0.02 - 0.09 * i, 0.5 - 0.2 * i) * r, Color(0.62, 0.38, 0.14), r * 0.04)
			_shape(c, r, [-0.52, -0.52, 0.52, -0.52, 0.46, -0.3, -0.46, -0.3], Color(0.74, 0.48, 0.2))
		"hase":
			for side: float in [-1.0, 1.0]:
				_oval(c + Vector2(side * 0.22, -0.52) * r, Vector2(0.14, 0.42) * r, side * 0.14, tone)
				_oval(c + Vector2(side * 0.22, -0.5) * r, Vector2(0.065, 0.3) * r, side * 0.14, Color(0.95, 0.72, 0.7))
			_oval(c + Vector2(0, 0.26) * r, Vector2(0.52, 0.46) * r, 0, tone)
			for side: float in [-1.0, 1.0]:
				draw_circle(c + Vector2(side * 0.2, 0.16) * r, r * 0.07, CREAM)
				draw_circle(c + Vector2(side * 0.2, 0.17) * r, r * 0.04, DARK)
				_oval(c + Vector2(side * 0.13, 0.46) * r, Vector2(0.16, 0.12) * r, 0, CREAM)
			_oval(c + Vector2(0, 0.35) * r, Vector2(0.07, 0.05) * r, 0, Color(0.9, 0.45, 0.5))
		"flamme":
			_drop(c + Vector2(0, 0.0) * r, r * 0.92, Color(0.9, 0.26, 0.06))
			_drop(c + Vector2(0.04, 0.16) * r, r * 0.66, Color(0.98, 0.58, 0.08))
			_drop(c + Vector2(-0.02, 0.32) * r, r * 0.4, Color(1.0, 0.88, 0.36))
		"keimling":
			_oval(c + Vector2(0, 0.62) * r, Vector2(0.72, 0.24) * r, 0, Color(0.32, 0.2, 0.1))
			draw_line(c + Vector2(0, 0.55) * r, c + Vector2(0, -0.2) * r, LEAF, r * 0.09, true)
			_oval(c + Vector2(-0.3, -0.3) * r, Vector2(0.38, 0.2) * r, 0.5, LEAF.lightened(0.18))
			_oval(c + Vector2(0.3, -0.42) * r, Vector2(0.4, 0.21) * r, -0.5, LEAF)
		"ball":
			draw_circle(c, r * 0.84, Color.WHITE)
			_star(c, r * 0.34, 5, 0.81, DARK)
			for i in 5:
				var way := Vector2.from_angle(i * TAU / 5 - PI / 2)
				draw_line(c + way * r * 0.32, c + way * r * 0.62, DARK, r * 0.05, true)
				draw_colored_polygon([c + way.rotated(-0.24) * r * 0.82, c + way * r * 0.58, c + way.rotated(0.24) * r * 0.82], DARK)
			draw_arc(c, r * 0.84, 0, TAU, 40, DARK, r * 0.05, true)
		"schirm":
			var dome := PackedVector2Array()
			for i in 17:
				dome.append(c + Vector2(0, 0.05) * r + Vector2.from_angle(PI + i * PI / 16) * r * 0.84)
			draw_colored_polygon(dome, tone)
			for i in 3:
				draw_circle(c + Vector2(-0.56 + i * 0.56, 0.12) * r, r * 0.28, CREAM)
			draw_line(c + Vector2(0, -0.85) * r, c + Vector2(0, 0.66) * r, DARK, r * 0.06)
			draw_arc(c + Vector2(-0.13, 0.66) * r, r * 0.13, 0, PI, 10, DARK, r * 0.06, true)
		"birne":
			draw_circle(c + Vector2(0, -0.2) * r, r * 0.52, Color(1.0, 0.88, 0.36))
			_shape(c, r, [-0.36, 0.1, 0.36, 0.1, 0.22, 0.44, -0.22, 0.44], Color(1.0, 0.88, 0.36))
			for i in 3:
				draw_line(c + Vector2(-0.22, 0.52 + i * 0.13) * r, c + Vector2(0.22, 0.49 + i * 0.13) * r, Color(0.45, 0.46, 0.5), r * 0.09)
			for i in 5:
				var way := Vector2.from_angle(PI + i * PI / 4)
				draw_line(c + Vector2(0, -0.2) * r + way * r * 0.62, c + Vector2(0, -0.2) * r + way * r * 0.78, Color(0.95, 0.65, 0.1), r * 0.06, true)
		"stuhl":
			for side: float in [-1.0, 1.0]:
				draw_line(c + Vector2(side * 0.5, 0.75) * r, c + Vector2(-side * 0.42, 0.05) * r, DARK, r * 0.07, true)
			_shape(c, r, [-0.55, 0.0, 0.5, 0.0, 0.56, 0.18, -0.5, 0.18], tone)
			_shape(c, r, [-0.6, -0.8, -0.42, -0.84, -0.38, 0.08, -0.56, 0.08], tone.lightened(0.15))
			draw_line(c + Vector2(-0.2, -0.24) * r, c + Vector2(0.6, -0.24) * r, DARK, r * 0.07, true)
			draw_line(c + Vector2(0.54, -0.24) * r, c + Vector2(0.52, 0.1) * r, DARK, r * 0.06, true)
		"kerze":
			_shape(c, r, [-0.26, -0.2, 0.26, -0.2, 0.26, 0.8, -0.26, 0.8], tone)
			_oval(c + Vector2(0, -0.2) * r, Vector2(0.26, 0.08) * r, 0, tone.lightened(0.35))
			_drop(c + Vector2(0, -0.56) * r, r * 0.3, Color(0.98, 0.66, 0.1))
			_drop(c + Vector2(0, -0.5) * r, r * 0.16, Color(1.0, 0.92, 0.5))
		"fass":
			_oval(c, Vector2(0.56, 0.78) * r, 0, tone)
			for y: float in [-0.46, 0.46]:
				draw_line(c + Vector2(-0.44, y) * r, c + Vector2(0.44, y) * r, tone.darkened(0.4), r * 0.1)
			draw_circle(c + Vector2(0, 0.08) * r, r * 0.24, CREAM)
			_drop(c + Vector2(0, 0.06) * r, r * 0.15, CORN)
		"staebchen":
			for k in 4:
				var way := Vector2.from_angle(PI / 2 + (k - 1.5) * 0.28)
				var mid := c + Vector2((1.5 - k) * 0.26, 0) * r
				draw_line(mid - way * r * 0.6, mid + way * r * 0.6, Color(0.3, 0.58, 0.8), r * 0.07, true)
				for end: float in [-1.0, 1.0]:
					_oval(mid + way * end * r * 0.62, Vector2(0.115, 0.2) * r, way.angle() + PI / 2, Color(0.6, 0.66, 0.72))
					_oval(mid + way * end * r * 0.62, Vector2(0.085, 0.17) * r, way.angle() + PI / 2, Color.WHITE)
		_:
			push_error("Kein Bild für %s" % motif)
