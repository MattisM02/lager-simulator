extends SceneTree
## Malt die Aufdrucke aller Handelsverpackungen (PackModels.LOOKS) in ein gemeinsames Bild:
##   godot --path . --audio-driver Dummy --screen 1 -s res://tools/pack_prints.gd
## Danach einmal --headless --import, damit Godot das neue Bild übernimmt.

const STAMP := "res://assets/textures/packs.key"


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var view := SubViewport.new()
	view.size = Vector2i(PackModels.COLUMNS, PackModels.rows()) * PackModels.CELL
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.msaa_2d = Viewport.MSAA_8X
	view.disable_3d = true
	view.add_child(Sheet.new())
	root.add_child(view)
	for i in 4:
		await process_frame
	var image := view.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	image.save_png(ProjectSettings.globalize_path(PackModels.PRINTS))
	FileAccess.open(STAMP, FileAccess.WRITE).store_string(PackModels.print_key())
	quit()


class Sheet extends Node2D:
	var bold: Font = load("res://assets/fonts/Barlow-Bold.ttf")
	var medium: Font = load("res://assets/fonts/Barlow-Medium.ttf")
	## Papier-, Akzent- und Schriftfarbe des Feldes, das gerade gemalt wird
	var paper: Color
	var accent: Color
	var ink: Color
	var _place: Transform2D

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(PackModels.COLUMNS, PackModels.rows()) * PackModels.CELL), Color.WHITE)
		var i := 0
		for id: StringName in PackModels.LOOKS:
			var look: Dictionary = PackModels.LOOKS[id]
			var model := PackModels.new()
			model.build(id, Packs.CATALOG[id].size)
			var corner := Vector2(i % PackModels.COLUMNS, i / PackModels.COLUMNS) * PackModels.CELL
			for region: String in model.panels:
				var area: Rect2 = PackModels.REGIONS[region]
				area.position += corner
				var size: Vector2 = model.panels[region]
				# Gemalt wird unverzerrt in Millimetern; das Modell zieht den Bereich wieder zurecht.
				_place = Transform2D(0.0, area.size / (size * 1000.0), 0.0, area.position)
				draw_set_transform_matrix(_place)
				_panel(region, size * 1000.0, look, Packs.CATALOG[id].title)
			i += 1

	func _panel(region: String, size: Vector2, look: Dictionary, title: String) -> void:
		var label := region == "label"
		paper = look.paper if label or region == "top" or not look.has("board") else look.board
		accent = look.accent
		ink = Color(0.1, 0.09, 0.09) if paper.get_luminance() > 0.38 else Color(0.97, 0.96, 0.93)
		draw_rect(Rect2(Vector2.ZERO, size), paper)
		if look.get("item") == "rolle" and label:
			return
		if region == "top":
			draw_rect(Rect2(0, size.y * 0.36, size.x, size.y * 0.28), accent.lerp(paper, 0.35))
			draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.5), false, minf(size.x, size.y) * 0.05)
			return
		if region == "side":
			_side(size, look, title)
			return
		# Farbfläche hinter dem Bild, damit jede Sorte von weitem anders wirkt
		var tall := size.y > size.x * (0.72 if label else 1.05)
		var unit := minf(size.x, size.y)
		if label or look.form in ["sechser", "sack", "karton"]:
			if tall:
				draw_rect(Rect2(0, size.y * 0.62, size.x, size.y * 0.38), accent)
				draw_rect(Rect2(0, size.y * 0.6, size.x, size.y * 0.008), accent)
			else:
				var x := unit * 0.66
				draw_colored_polygon([Vector2(0, 0), Vector2(x * 0.95, 0), Vector2(x * 1.15, size.y), Vector2(0, size.y)], accent)
		else:
			draw_rect(Rect2(0, size.y * 0.9, size.x, size.y * 0.1), accent)
		var on_accent := Color(0.1, 0.09, 0.09) if accent.get_luminance() > 0.38 else Color(0.97, 0.96, 0.93)
		if look.form == "weinkarton":
			# Oben ist der Ausschnitt, der Aufdruck sitzt darunter.
			_motif(look.motif, Vector2(size.x * 0.5, size.y * 0.55), unit * 0.13)
			_text(look.brand, Rect2(size.x * 0.1, size.y * 0.68, size.x * 0.8, size.y * 0.11), accent, bold)
			_text(title + "  ·  " + look.note, Rect2(size.x * 0.1, size.y * 0.8, size.x * 0.8, size.y * 0.055), ink, medium)
		elif tall:
			_text(look.brand, Rect2(size.x * 0.1, size.y * (0.09 if look.form == "sack" else 0.05), size.x * 0.8, size.y * 0.14), accent if absf(accent.get_luminance() - paper.get_luminance()) > 0.2 else ink, bold)
			_motif(look.motif, Vector2(size.x * 0.5, size.y * 0.4), minf(size.x * 0.34, size.y * 0.19))
			_text(title, Rect2(size.x * 0.07, size.y * 0.67, size.x * 0.86, size.y * 0.15), on_accent, bold)
			_text(look.note, Rect2(size.x * 0.25, size.y * 0.86, size.x * 0.5, size.y * 0.07), on_accent, medium)
		else:
			_motif(look.motif, Vector2(unit * 0.44, size.y * 0.48), unit * (0.27 if not look.form in ["regalkarton", "tablett"] or label else 0.34))
			var x := unit * (0.84 if look.form == "karton" else 0.8)
			var wide := size.x - x - unit * 0.08
			_text(look.brand, Rect2(x, size.y * 0.12, wide, size.y * 0.32), ink, bold)
			_text(title, Rect2(x, size.y * 0.47, wide, size.y * 0.2), ink, medium)
			_text(look.note, Rect2(x, size.y * 0.71, wide * 0.7, size.y * 0.12), ink, medium)
		if label:
			# Fuge zwischen den Produkten
			draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.45), false, unit * 0.022)

	## Schmalseite: Transportzeichen, Sorte und Strichcode
	func _side(size: Vector2, look: Dictionary, title: String) -> void:
		if look.form == "sechser":
			_motif(look.motif, size / 2.0, minf(size.x, size.y) * 0.32)
			return
		if look.form == "kasten" or look.form == "tablett" and size.y < 60.0:
			_text(look.brand, Rect2(size.x * 0.1, size.y * 0.25, size.x * 0.8, size.y * 0.5), ink, bold)
			return
		var tall := size.y * (0.4 if look.form == "regalkarton" else 0.0)
		var room := Rect2(size.x * 0.08, tall + (size.y - tall) * 0.08, size.x * 0.84, (size.y - tall) * 0.84)
		_text(look.brand, Rect2(room.position, room.size * Vector2(1, 0.26)), ink, bold)
		_text(title + "  " + look.note, Rect2(room.position + room.size * Vector2(0, 0.29), room.size * Vector2(1, 0.15)), ink, medium)
		var mark := minf(room.size.y * 0.4, room.size.x * 0.22)
		var foot := room.end.y
		# Oben, zerbrechlich
		for i in 2:
			var x := room.position.x + mark * (0.25 + i * 0.45)
			draw_line(Vector2(x, foot), Vector2(x, foot - mark * 0.7), ink, mark * 0.09)
			draw_colored_polygon([Vector2(x - mark * 0.18, foot - mark * 0.62), Vector2(x, foot - mark), Vector2(x + mark * 0.18, foot - mark * 0.62)], ink)
		draw_line(Vector2(room.position.x, foot), Vector2(room.position.x + mark, foot), ink, mark * 0.08)
		var glass := room.position.x + mark * 1.6
		draw_colored_polygon([Vector2(glass - mark * 0.26, foot - mark), Vector2(glass + mark * 0.26, foot - mark), Vector2(glass + mark * 0.14, foot - mark * 0.5), Vector2(glass - mark * 0.14, foot - mark * 0.5)], ink)
		draw_line(Vector2(glass, foot - mark * 0.5), Vector2(glass, foot), ink, mark * 0.07)
		draw_line(Vector2(glass - mark * 0.22, foot), Vector2(glass + mark * 0.22, foot), ink, mark * 0.08)
		# Strichcode auf Weiß
		var code := Rect2(room.end.x - room.size.x * 0.42, foot - mark, room.size.x * 0.42, mark)
		draw_rect(code, Color.WHITE)
		var dice := RandomNumberGenerator.new()
		dice.seed = hash(title)
		var x := code.position.x + code.size.x * 0.07
		while x < code.end.x - code.size.x * 0.1:
			var bar := code.size.x * dice.randf_range(0.01, 0.035)
			draw_rect(Rect2(x, code.position.y + code.size.y * 0.1, bar, code.size.y * 0.8), Color(0.08, 0.08, 0.08))
			x += bar + code.size.x * dice.randf_range(0.012, 0.035)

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
				_shape(c, r, [0.15, -0.9, -0.5, 0.12, -0.08, 0.12, -0.2, 0.9, 0.5, -0.18, 0.06, -0.18], accent)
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
			_:
				push_error("Kein Bild für %s" % motif)
