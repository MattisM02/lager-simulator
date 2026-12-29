extends SceneTree
## Malt die Aufdrucke der Fahrzeuge (VehiclePrint.ITEMS) in ein gemeinsames Bild:
##   godot --path . --audio-driver Dummy --screen 1 -s res://tools/vehicle_prints.gd
## Danach einmal --headless --import, damit Godot das neue Bild übernimmt.


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var view := SubViewport.new()
	view.size = Vector2i.ONE * int(VehiclePrint.SHEET)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.transparent_bg = true
	view.msaa_2d = Viewport.MSAA_8X
	view.disable_3d = true
	view.add_child(Sheet.new())
	root.add_child(view)
	for i in 4:
		await process_frame
	view.get_texture().get_image().save_png(ProjectSettings.globalize_path(VehiclePrint.PRINTS))
	quit()


class Sheet extends Node2D:
	const INK := Color(0.05, 0.05, 0.05)
	const LIGHT := Color(0.88, 0.89, 0.9)
	const YELLOW := Color(1.0, 0.78, 0.04)
	const RED := Color(0.8, 0.06, 0.05)
	var bold: Font = load("res://assets/fonts/Barlow-Bold.ttf")
	var medium: Font = load("res://assets/fonts/Barlow-Medium.ttf")

	func _draw() -> void:
		for item: String in VehiclePrint.ITEMS:
			var area: Rect2 = VehiclePrint.ITEMS[item]
			draw_set_transform(area.position)
			if item.is_valid_int():
				_text(item, Rect2(Vector2.ZERO, area.size), INK, bold)
			else:
				call("_" + item, area.size)

	## Größter Text, der ganz in das Feld passt, mittig.
	func _text(text: String, area: Rect2, color: Color, font := bold) -> void:
		var size := int(area.size.y)
		while size > 6 and (font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > area.size.x or font.get_ascent(size) * 0.8 > area.size.y):
			size -= 1
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		draw_string(font, area.get_center() + Vector2(-width / 2, font.get_ascent(size) * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

	func _plate(size: Vector2, color: Color, rim := INK) -> void:
		draw_rect(Rect2(Vector2(3, 3), size - Vector2(6, 6)), color)
		draw_rect(Rect2(Vector2(6, 6), size - Vector2(12, 12)), rim, false, 2.0)

	func _nordhub_dunkel(size: Vector2) -> void:
		_text("NORDHUB", Rect2(4, 4, size.x - 8, size.y - 8), INK)

	func _nordhub_hell(size: Vector2) -> void:
		_text("NORDHUB", Rect2(4, 4, size.x - 8, size.y - 8), LIGHT)

	func _max_2000(size: Vector2) -> void:
		_text("max. 2.000 kg", Rect2(4, 4, size.x - 8, size.y - 8), LIGHT)

	func _max_1600(size: Vector2) -> void:
		_text("max. 1.600 kg", Rect2(4, 4, size.x - 8, size.y - 8), INK)

	func _liion(size: Vector2) -> void:
		draw_circle(size / 2, size.x * 0.48, LIGHT)
		draw_arc(size / 2, size.x * 0.43, 0, TAU, 64, Color(0.15, 0.5, 0.25), 5.0, true)
		_text("Li-Ion", Rect2(28, 52, size.x - 56, 40), INK)
		_text("51 V · 230 Ah", Rect2(36, 96, size.x - 72, 16), INK, medium)

	func _pruefung(size: Vector2) -> void:
		draw_circle(size / 2, size.x * 0.48, Color(0.1, 0.42, 0.2))
		draw_circle(size / 2, size.x * 0.3, LIGHT)
		for month in 12:
			var way := Vector2.UP.rotated(TAU * month / 12)
			draw_string(bold, size / 2 + way * size.x * 0.39 + Vector2(-5, 6), str(month + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, LIGHT)
		_text("UVV", Rect2(34, 36, size.x - 68, 22), INK)
		_text("geprüft", Rect2(34, 62, size.x - 68, 18), INK, medium)

	func _verbot_mitfahren(size: Vector2) -> void:
		draw_circle(size / 2, size.x * 0.48, Color(0.95, 0.95, 0.93))
		_man(size / 2 + Vector2(0, 2), 0.75)
		draw_arc(size / 2, size.x * 0.42, 0, TAU, 64, RED, 11.0, true)
		draw_line(size / 2 - Vector2(38, 38), size / 2 + Vector2(38, 38), RED, 10.0, true)

	func _man(at: Vector2, scale_by: float) -> void:
		draw_circle(at + Vector2(0, -30) * scale_by, 9 * scale_by, INK)
		draw_colored_polygon([at + Vector2(-16, -18) * scale_by, at + Vector2(16, -18) * scale_by, at + Vector2(10, 38) * scale_by, at + Vector2(-10, 38) * scale_by], INK)

	func _triangle(size: Vector2) -> void:
		var points := PackedVector2Array([Vector2(size.x / 2, 4), Vector2(size.x - 4, size.y - 5), Vector2(4, size.y - 5)])
		draw_colored_polygon(points, INK)
		var middle := (points[0] + points[1] + points[2]) / 3
		var inner := PackedVector2Array()
		for point in points:
			inner.append(middle + (point - middle) * 0.84)
		draw_colored_polygon(inner, YELLOW)

	func _warnung_fuss(size: Vector2) -> void:
		_triangle(size)
		draw_colored_polygon([Vector2(58, 62), Vector2(70, 62), Vector2(72, 86), Vector2(98, 96), Vector2(98, 106), Vector2(56, 106)], INK)
		draw_colored_polygon([Vector2(86, 84), Vector2(78, 68), Vector2(94, 68)], INK)

	func _warnung_hand(size: Vector2) -> void:
		_triangle(size)
		for i in 4:
			draw_line(Vector2(60 + i * 8, 84), Vector2(57 + i * 10, 58 + absi(i - 1) * 4), INK, 6.0, true)
		draw_circle(Vector2(72, 88), 14, INK)
		draw_line(Vector2(80, 92), Vector2(94, 78), INK, 6.0, true)
		draw_line(Vector2(44, 107), Vector2(100, 107), INK, 6.0)

	func _warnung_strom(size: Vector2) -> void:
		_triangle(size)
		draw_colored_polygon([Vector2(78, 38), Vector2(58, 78), Vector2(70, 76), Vector2(62, 108), Vector2(88, 66), Vector2(75, 68)], INK)

	## Traglast über Hubhöhe und Lastschwerpunkt
	func _traglast(size: Vector2) -> void:
		_plate(size, Color(0.93, 0.93, 0.9))
		_text("TRAGLAST  kg", Rect2(16, 12, size.x - 32, 24), INK)
		var area := Rect2(58, 46, size.x - 78, size.y - 82)
		for i in 6:
			draw_line(area.position + Vector2(area.size.x * i / 5, 0), area.position + Vector2(area.size.x * i / 5, area.size.y), Color(0.55, 0.57, 0.6), 1.0)
			draw_line(area.position + Vector2(0, area.size.y * i / 5), area.position + Vector2(area.size.x, area.size.y * i / 5), Color(0.55, 0.57, 0.6), 1.0)
			draw_string(medium, Vector2(14, area.position.y + area.size.y * i / 5 + 5), str(1600 - i * 200), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, INK)
			draw_string(medium, Vector2(area.position.x - 10 + area.size.x * i / 5, size.y - 16), str(500 + i * 100), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, INK)
		for curve in 3:
			var line := PackedVector2Array()
			for i in 21:
				var part := i / 20.0
				line.append(area.position + Vector2(part, clampf(0.1 + curve * 0.2 + maxf(part - 0.2, 0.0) * 0.7, 0.0, 1.0)) * area.size)
			draw_polyline(line, [Color(0.1, 0.45, 0.2), Color(0.1, 0.25, 0.6), RED][curve], 4.0, true)

	func _typenschild(size: Vector2) -> void:
		_plate(size, Color(0.68, 0.69, 0.7))
		_text("NORDHUB", Rect2(16, 12, size.x * 0.5, 28), INK)
		var rows := ["Typ", "Fabr.-Nr.", "Baujahr", "Gewicht", "Leistung"]
		var values := ["NH 20", "204 771", "2019", "890 kg", "2,6 kW"]
		for i in rows.size():
			var y := 60 + i * 20
			draw_string(medium, Vector2(18, y), rows[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, INK)
			draw_rect(Rect2(120, y - 15, size.x - 140, 18), Color(0.86, 0.87, 0.88))
			draw_string(bold, Vector2(126, y), values[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, INK)

	func _anleitung(size: Vector2) -> void:
		_plate(size, Color(0.95, 0.95, 0.93))
		draw_rect(Rect2(6, 6, size.x - 12, 34), Color(0.05, 0.2, 0.5))
		_text("VOR DEM START", Rect2(12, 10, size.x - 24, 24), LIGHT)
		for i in 5:
			draw_rect(Rect2(16, 54 + i * 32, 20, 20), INK, false, 2.0)
			if i != 3:
				draw_polyline([Vector2(19, 64 + i * 32), Vector2(25, 71 + i * 32), Vector2(38, 52 + i * 32)], Color(0.05, 0.2, 0.6), 3.0, true)
			draw_string(medium, Vector2(46, 70 + i * 32), ["Bremse", "Hupe", "Gabel", "Akku", "Räder"][i], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, INK)

	const PANEL := Color(0.43, 0.435, 0.42)

	func _panel(size: Vector2) -> void:
		var rim := StyleBoxFlat.new()
		rim.bg_color = PANEL
		rim.border_color = Color(0.7, 0.7, 0.68)
		rim.set_border_width_all(5)
		rim.set_corner_radius_all(22)
		draw_style_box(rim, Rect2(Vector2(2, 2), size - Vector2(4, 4)))

	## Folientaste mit einem schlichten Zeichen; worn = abgegriffen
	func _foil(at: Vector2, sign: int, color := Color(0.34, 0.345, 0.345), worn := 0.0) -> void:
		draw_rect(Rect2(at, Vector2(36, 30)), color)
		draw_rect(Rect2(at, Vector2(36, 30)), Color(0.3, 0.31, 0.32), false, 1.5)
		var ink := INK.lerp(color, worn)
		var middle := at + Vector2(18, 15)
		match sign:
			0:
				for i in 3:
					draw_line(middle + Vector2(-8 + i * 8, -6), middle + Vector2(-11 + i * 8, 7), ink, 2.5, true)
			1:
				draw_arc(middle, 8, 0.4, TAU - 0.4, 20, ink, 2.5, true)
			2:
				draw_line(middle - Vector2(9, 0), middle + Vector2(9, 0), ink, 3.0, true)
			3:
				draw_line(middle - Vector2(9, 0), middle + Vector2(9, 0), ink, 3.0, true)
				draw_line(middle - Vector2(0, 9), middle + Vector2(0, 9), ink, 3.0, true)
			4:
				draw_colored_polygon([middle + Vector2(0, -10), middle + Vector2(7, 3), middle + Vector2(0, 9), middle + Vector2(-7, 3)], ink)

	func _pult_links(size: Vector2) -> void:
		_panel(size)
		_text("NORDHUB  Modell 7", Rect2(24, 18, 200, 24), INK)
		# Fenster der roten Anzeige und der grünen Lämpchen
		draw_rect(Rect2(176, 58, 78, 34), Color(0.08, 0.01, 0.01))
		for i in 3:
			draw_circle(Vector2(272 + i * 14, 75), 5, Color(0.05, 0.2, 0.07))
		draw_string(medium, Vector2(24, 82), "Tank %", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, INK)
		for i in 5:
			_foil(Vector2(20 + i * 45, 122), [0, 2, 1, 3, 4][i], Color(0.34, 0.345, 0.345), [0.0, 0.3, 0.1, 0.55, 0.0][i])
		_foil(Vector2(258, 122), 1, Color(0.1, 0.62, 0.36))
		for i in 6:
			draw_line(Vector2(24 + i * 45, 164), Vector2(48 + i * 45, 164), Color(0.32, 0.33, 0.34), 2.0)

	func _pult_rechts(size: Vector2) -> void:
		_panel(size)
		for i in 3:
			_foil(Vector2(22 + i * 45, 40), [4, 1, 0][i])
			_foil(Vector2(22 + i * 45, 104), [2, 3, 1][i], Color(0.34, 0.345, 0.345), 0.3 * i)
		draw_circle(Vector2(192, 62), 25, Color(0.36, 0.37, 0.38))
		draw_circle(Vector2(192, 62), 19, Color(0.66, 0.67, 0.68))
		draw_line(Vector2(192, 50), Vector2(192, 74), INK, 5.0)
		draw_string(medium, Vector2(168, 112), "0    I", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, INK)

	func _reinigung(size: Vector2) -> void:
		_text("REINIGUNG", Rect2(4, 4, size.x - 8, size.y - 8), LIGHT)

	func _schmutzwasser(size: Vector2) -> void:
		_plate(size, YELLOW)
		_text("SCHMUTZWASSER", Rect2(14, 12, size.x - 28, size.y - 24), INK)

	func _frischwasser(size: Vector2) -> void:
		_plate(size, Color(0.1, 0.35, 0.7), LIGHT)
		_text("FRISCHWASSER", Rect2(14, 12, size.x - 28, size.y - 24), LIGHT)

	func _rutschgefahr(size: Vector2) -> void:
		_plate(size, YELLOW)
		_text("ACHTUNG RUTSCHGEFAHR", Rect2(16, 10, size.x - 32, size.y - 20), INK)

	func _key(area: Rect2, color: Color) -> void:
		draw_rect(area, Color(0.02, 0.02, 0.025))
		draw_rect(area.grow(-3), color)

	func _tasten(size: Vector2) -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.07, 0.08, 0.09))
		for i in 8:
			var area := Rect2(8 + (i % 4) * 53, 8 + i / 4 * 42, 48, 37)
			_key(area, [Color(0.16, 0.17, 0.19), Color(0.0, 0.32, 0.34)][int(i == 0 or i == 5)])
			var c := area.get_center()
			match i:
				0: draw_colored_polygon([c + Vector2(0, -10), c + Vector2(11, 8), c + Vector2(-11, 8)], LIGHT)
				1: draw_circle(c, 8, YELLOW)
				2:
					for ray in 3:
						draw_line(c + Vector2(0, -8 + ray * 8), c + Vector2(13, -8 + ray * 8), LIGHT, 2.5)
					draw_circle(c + Vector2(-5, 0), 7, LIGHT)
				3: _text("P", area.grow(-7), LIGHT)
				4: draw_arc(c, 9, 0.6, 5.6, 20, LIGHT, 3.0, true)
				5: draw_colored_polygon([c + Vector2(0, 10), c + Vector2(11, -8), c + Vector2(-11, -8)], LIGHT)
				6: _text("OK", area.grow(-7), LIGHT)
				7: draw_circle(c, 6, RED)

	func _tasten_lenker(size: Vector2) -> void:
		for i in 3:
			var area := Rect2(4 + i * 74, 6, 68, size.y - 12)
			_key(area, [Color(0.0, 0.34, 0.36), Color(0.75, 0.5, 0.02), Color(0.0, 0.34, 0.36)][i])
			var c := area.get_center()
			if i == 1:
				draw_colored_polygon([c + Vector2(-13, -5), c + Vector2(-3, -5), c + Vector2(11, -14), c + Vector2(11, 14), c + Vector2(-3, 5), c + Vector2(-13, 5)], INK)
			else:
				var up := -1.0 if i == 0 else 1.0
				draw_colored_polygon([c + Vector2(0, 13 * up), c + Vector2(14, -9 * up), c + Vector2(-14, -9 * up)], LIGHT)

	func _quetschgefahr(size: Vector2) -> void:
		_plate(size, YELLOW)
		_text("! Quetschgefahr !", Rect2(16, 10, size.x - 32, size.y - 20), INK)

	func _warnstreifen(size: Vector2) -> void:
		draw_rect(Rect2(Vector2.ZERO, size), YELLOW)
		for i in 9:
			var x := i * 64.0 - 24
			var points := PackedVector2Array([Vector2(x, size.y), Vector2(x + 32, size.y), Vector2(x + 32 + size.y, 0), Vector2(x + size.y, 0)])
			for k in 4:
				points[k].x = clampf(points[k].x, 0, size.x)
			draw_colored_polygon(points, INK)

	func _inventar(size: Vector2) -> void:
		_plate(size, Color(0.92, 0.92, 0.9), Color(0.05, 0.2, 0.5))
		var dice := RandomNumberGenerator.new()
		dice.seed = 12
		var x := 14.0
		while x < size.x - 18:
			var width := dice.randi_range(1, 4)
			draw_rect(Rect2(x, 12, width, 38), INK)
			x += width + dice.randi_range(2, 4)
		draw_string(medium, Vector2(16, 70), "INV 004 218", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, INK)
