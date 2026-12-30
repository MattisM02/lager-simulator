extends SceneTree
## Malt Kinderbilder, Listen und Zettel (DecoPrint.ITEMS) in ein Bild je Sprache:
##   godot --path . --audio-driver Dummy --screen 1 -s res://tools/deco_prints.gd
## Danach einmal --headless --import, damit Godot die neuen Bilder übernimmt.

const RoomSheet := preload("res://tools/room_prints.gd")


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	for language: String in DecoPrint.PRINTS:
		var view := SubViewport.new()
		view.size = Vector2i(1024, 1024)
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		view.transparent_bg = true
		view.msaa_2d = Viewport.MSAA_8X
		view.disable_3d = true
		var sheet := Notes.new()
		sheet.english = language == "en"
		view.add_child(sheet)
		root.add_child(view)
		for i in 4:
			await process_frame
		view.get_texture().get_image().save_png(ProjectSettings.globalize_path(DecoPrint.PRINTS[language]))
		view.free()
	quit()


class Notes extends RoomSheet.Sheet:
	const PEN := Color(0.1, 0.15, 0.5)
	const CRAYON: Array[Color] = [Color(0.86, 0.16, 0.12), Color(0.12, 0.35, 0.78), Color(0.16, 0.58, 0.22), Color(0.98, 0.72, 0.05), Color(0.95, 0.45, 0.08), Color(0.42, 0.24, 0.12)]
	var english := false

	func _draw() -> void:
		dice.seed = 5
		for item: String in DecoPrint.ITEMS:
			var area: Rect2 = DecoPrint.ITEMS[item]
			draw_set_transform(area.position)
			call("_" + item, area.size)

	func _say(german: String, other: String) -> String:
		return other if english else german

	func _left(text: String, at: Vector2, high: float, wide: float, color: Color, font := medium) -> void:
		var size := int(high)
		while size > 6 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > wide:
			size -= 1
		draw_string(font, at + Vector2(0, high * 0.75), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

	# --- Wachsmalstift ---

	## Krakeliger Strich durch die Punkte
	func _crayon(points: Array, color: Color, thick := 4.0) -> void:
		for pass_nr in 2:
			var line := PackedVector2Array()
			for i in points.size() - 1:
				var steps := maxi(2, int((points[i + 1] - points[i]).length() / 9.0))
				for k in steps:
					line.append((points[i] as Vector2).lerp(points[i + 1], float(k) / steps) + Vector2(dice.randf_range(-1.1, 1.1), dice.randf_range(-1.1, 1.1)))
			line.append(points[-1])
			draw_polyline(line, Color(color, 0.8), thick * (1.0 - pass_nr * 0.4), true)

	## Schraffur, wie Kinder ausmalen
	func _fill(area: Rect2, color: Color, gap := 5.0) -> void:
		var x := 0.0
		while x < area.size.x:
			draw_line(area.position + Vector2(x + dice.randf_range(-2, 2), dice.randf_range(-3, 2)), area.position + Vector2(minf(x + 9, area.size.x) + dice.randf_range(-3, 3), area.size.y + dice.randf_range(-3, 4)), Color(color, 0.55), 5.0, true)
			x += gap

	func _box(area: Rect2, color: Color) -> void:
		_fill(area, color)
		_crayon([area.position, Vector2(area.end.x, area.position.y), area.end, Vector2(area.position.x, area.end.y), area.position], color.darkened(0.15))

	func _round(at: Vector2, radius: float, color: Color, thick := 4.0) -> void:
		var points := []
		for i in 17:
			points.append(at + Vector2.UP.rotated(i * TAU / 16) * radius * dice.randf_range(0.94, 1.06))
		_crayon(points, color, thick)

	func _sun(at: Vector2) -> void:
		draw_circle(at, 17, Color(CRAYON[3], 0.7))
		_round(at, 18, CRAYON[3])
		for i in 9:
			var out := Vector2.UP.rotated(i * TAU / 9)
			_crayon([at + out * 25, at + out * dice.randf_range(34, 42)], CRAYON[3], 3.5)

	func _meadow(size: Vector2) -> void:
		for i in int(size.x / 7):
			var x := 4 + i * 7.0
			draw_line(Vector2(x, size.y - 5), Vector2(x + dice.randf_range(-4, 4), size.y - dice.randf_range(16, 25)), Color(CRAYON[2], 0.8), 3.5, true)

	func _child(at: Vector2, tone: Color) -> void:
		_round(at, 9, CRAYON[5], 3.0)
		_crayon([at + Vector2(0, 10), at + Vector2(0, 32)], tone, 5.0)
		_crayon([at + Vector2(-13, 14), at + Vector2(0, 19), at + Vector2(14, 11)], tone, 3.0)
		_crayon([at + Vector2(-9, 48), at + Vector2(0, 32), at + Vector2(9, 48)], tone, 3.0)
		draw_arc(at + Vector2(0, 1), 4, 0.3, PI - 0.3, 8, CRAYON[0], 1.8, true)

	func _kind_stapler(size: Vector2) -> void:
		_sheet(size, Color(0.97, 0.97, 0.94))
		_sun(Vector2(212, 36))
		_meadow(size)
		_box(Rect2(48, 86, 74, 46), CRAYON[4])
		_crayon([Vector2(56, 86), Vector2(60, 40), Vector2(108, 40), Vector2(114, 86)], CRAYON[1])
		_child(Vector2(84, 58), CRAYON[0])
		for x: float in [62, 110]:
			draw_circle(Vector2(x, 138), 13, Color(0.15, 0.15, 0.15, 0.8))
			_round(Vector2(x, 138), 13, INK)
		_crayon([Vector2(134, 28), Vector2(134, 142), Vector2(196, 143)], INK, 5.0)
		for row in 3:
			_box(Rect2(146, 114 - row * 26, 42, 22), CRAYON[[5, 0, 1][row]])

	func _kind_lkw(size: Vector2) -> void:
		_sheet(size, Color(0.95, 0.96, 0.98))
		_box(Rect2(20, 46, 138, 74), CRAYON[1])
		_box(Rect2(168, 70, 50, 50), CRAYON[0])
		_crayon([Vector2(196, 74), Vector2(196, 94), Vector2(216, 94)], INK, 3.0)
		for x: float in [44, 72, 142, 194]:
			draw_circle(Vector2(x, 130), 12, Color(0.15, 0.15, 0.15, 0.8))
			_round(Vector2(x, 130), 12, INK)
		_crayon([Vector2(6, 146), Vector2(242, 145)], INK, 3.0)
		# Herz auf dem Laster
		draw_colored_polygon(PackedVector2Array([Vector2(89, 98), Vector2(68, 76), Vector2(72, 64), Vector2(82, 62), Vector2(89, 70), Vector2(96, 62), Vector2(106, 64), Vector2(110, 76)]), Color(0.95, 0.9, 0.3))
		for i in 3:
			_round(Vector2(228 - i * 5, 56 - i * 17), 6 + i * 3, Color(0.5, 0.5, 0.52), 3.0)

	func _kind_katze(size: Vector2) -> void:
		_sheet(size, Color(0.98, 0.95, 0.88))
		for row in 2:
			_crayon([Vector2(34, 138 + row * 16), Vector2(214, 137 + row * 16)], CRAYON[5], 7.0)
		for x: float in [44, 122, 204]:
			_box(Rect2(x - 7, 141, 14, 10), CRAYON[5])
		_fill(Rect2(82, 86, 82, 44), Color(0.45, 0.45, 0.48), 4.0)
		_round(Vector2(122, 108), 29, INK)
		draw_circle(Vector2(82, 82), 22, Color(0.5, 0.5, 0.53, 0.7))
		_round(Vector2(82, 82), 23, INK)
		for side: float in [-1.0, 1.0]:
			_crayon([Vector2(82 + side * 20, 72), Vector2(82 + side * 18, 48), Vector2(82 + side * 6, 60)], INK)
			draw_circle(Vector2(82 + side * 8, 79), 3.5, CRAYON[2])
			for i in 3:
				_crayon([Vector2(82 + side * 9, 90 + i * 2), Vector2(82 + side * 36, 84 + i * 8)], INK, 1.8)
		draw_circle(Vector2(82, 88), 3, CRAYON[0])
		_crayon([Vector2(150, 118), Vector2(186, 112), Vector2(194, 84), Vector2(180, 68)], INK, 6.0)

	func _kind_haus(size: Vector2) -> void:
		_sheet(size, Color(0.96, 0.98, 0.95))
		_meadow(size)
		_sun(Vector2(34, 34))
		_box(Rect2(74, 64, 116, 88), Color(0.55, 0.56, 0.6))
		_crayon([Vector2(66, 64), Vector2(132, 32), Vector2(200, 64)], CRAYON[1], 6.0)
		_box(Rect2(112, 104, 34, 48), CRAYON[5])
		for x: float in [84, 158]:
			_box(Rect2(x, 78, 22, 18), CRAYON[3])
		for i in 3:
			_child(Vector2(206 + i * 15 - (i % 2) * 4, 106 + (i % 2) * 8), CRAYON[[0, 2, 4][i]])

	func _kind_banane(size: Vector2) -> void:
		_sheet(size, Color(0.99, 0.97, 0.9))
		for i in 5:
			var arc := []
			for k in 9:
				arc.append(Vector2(88, 108) + Vector2(cos(0.35 + k * 0.29), sin(0.35 + k * 0.29)) * Vector2(66 - i * 3, 76 - i * 8))
			_crayon(arc, CRAYON[3].darkened(i * 0.03), 9.0)
		for x: float in [66, 110]:
			draw_circle(Vector2(x, 160), 5, INK)
		draw_arc(Vector2(88, 166), 12, 0.3, PI - 0.3, 12, CRAYON[0], 3.5, true)
		_crayon([Vector2(70, 188), Vector2(62, 226), Vector2(50, 228)], INK)
		_crayon([Vector2(106, 188), Vector2(112, 226), Vector2(126, 226)], INK)

	# --- Listen und Zettel ---

	func _turnier(size: Vector2) -> void:
		_sheet(size, Color(0.96, 0.95, 0.9))
		draw_rect(Rect2(0, 0, size.x, 58), GREEN)
		_text(_say("KICKERTURNIER", "FOOSBALL CUP"), Rect2(14, 12, size.x - 28, 34), Color.WHITE)
		var teams: Array = ["Doppelmeise", "Kante & Co", "Folienriss", "Rampe 5"] if not english else ["Twin Forks", "Edge & Co", "Torn Wrap", "Dock 5"]
		for i in 4:
			var y := 84 + i * 58
			draw_rect(Rect2(12, y, 116, 34), Color.WHITE)
			draw_rect(Rect2(12, y, 116, 34), INK, false, 2.0)
			_left(teams[i], Vector2(20, y + 7), 21, 102, PEN)
		for pair in 2:
			var y := 101 + pair * 116
			draw_polyline(PackedVector2Array([Vector2(128, y), Vector2(144, y), Vector2(144, y + 58), Vector2(128, y + 58)]), INK, 2.0)
			draw_line(Vector2(144, y + 29), Vector2(156, y + 29), INK, 2.0)
			draw_rect(Rect2(156, y + 13, 82, 32), INK, false, 2.0)
			_left(teams[[0, 3][pair]], Vector2(161, y + 20), 17, 73, PEN)
		# Verlierer durchgestrichen, das Endspiel steht noch aus
		for i: int in [1, 2]:
			_crayon([Vector2(18, 102 + i * 58), Vector2(120, 98 + i * 58)], RED, 2.5)
		_left(_say("Finale: Freitag!", "Final: Friday!"), Vector2(16, 316), 26, size.x - 32, RED, bold)

	func _telefonliste(size: Vector2) -> void:
		_sheet(size)
		draw_rect(Rect2(0, 0, size.x, 34), BLUE)
		_text(_say("INTERN", "EXTENSIONS"), Rect2(10, 7, size.x - 20, 20), Color.WHITE)
		var rooms := [["Büro", "Office"], ["Annahme", "Goods in"], ["Versand", "Dispatch"], ["Kühle", "Cold room"], ["Werkstatt", "Workshop"], ["Küche", "Kitchen"]]
		for i in rooms.size():
			var y := 44 + i * 27
			_left(_say(rooms[i][0], rooms[i][1]), Vector2(12, y), 21, 104, INK)
			_left(["11", "20", "24", "31", "40", "52"][i], Vector2(136, y), 21, 30, INK, bold)
			draw_line(Vector2(10, y + 23), Vector2(size.x - 10, y + 23), Color(0.75, 0.75, 0.72), 1.0)
		# Eine Nummer hat sich geändert
		_crayon([Vector2(132, 164), Vector2(162, 160)], PEN, 2.5)
		_left("41", Vector2(116, 152), 20, 22, PEN, bold)
		_left(_say("Pizza  0 55 5", "Pizza  0 55 5"), Vector2(14, 214), 24, size.x - 28, PEN)

	## Schichtplan mit getauschten Tagen und einem Kaffeerand
	func _schichtplan(size: Vector2) -> void:
		_sheet(size)
		draw_rect(Rect2(0, 0, size.x, 34), BLUE)
		_text(_say("SCHICHTPLAN", "SHIFT PLAN"), Rect2(10, 7, size.x - 20, 20), Color.WHITE)
		var days: Array = [["Mo", "Di", "Mi", "Do", "Fr"], ["Mon", "Tue", "Wed", "Thu", "Fri"]][int(english)]
		for i in 5:
			_left(days[i], Vector2(104 + i * 49, 42), 18, 44, INK, bold)
		for row in 6:
			var y := 68 + row * 28
			draw_line(Vector2(8, y - 3), Vector2(size.x - 8, y - 3), Color(0.72, 0.72, 0.7), 1.0)
			_left(["Alma", "Bruno", "Cem", "Dana", "Edda", "Falk"][row], Vector2(12, y + 2), 20, 80, INK)
			for i in 5:
				var kind := (row + i / 2) % 3
				draw_rect(Rect2(102 + i * 49, y, 45, 22), [Color(0.99, 0.85, 0.45), Color(0.6, 0.8, 0.93), Color(0.9, 0.9, 0.87)][kind])
				if kind < 2:
					_left([_say("F", "E"), _say("S", "L")][kind], Vector2(118 + i * 49, y + 2), 18, 20, INK, bold)
		# Zwei haben getauscht, jemand hat frei
		_crayon([Vector2(154, 108), Vector2(192, 112)], PEN, 2.5)
		_crayon([Vector2(154, 164), Vector2(192, 168)], PEN, 2.5)
		_crayon([Vector2(196, 110), Vector2(208, 138), Vector2(196, 166)], PEN, 2.5)
		_round(Vector2(322, 219), 15, Color(0.86, 0.16, 0.12), 2.5)
		draw_arc(Vector2(262, 196), 32, 0.3, 5.6, 40, Color(0.42, 0.26, 0.12, 0.42), 4.0, true)
		draw_arc(Vector2(262, 196), 29, 1.0, 4.2, 30, Color(0.42, 0.26, 0.12, 0.2), 3.0, true)

	## Vorderseite der Glückwunschkarte
	func _geburtstag(size: Vector2) -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.99, 0.93, 0.8))
		for i in 24:
			draw_circle(Vector2(dice.randf_range(8, size.x - 8), dice.randf_range(8, 84)), 4, CRAYON[i % CRAYON.size()])
		draw_rect(Rect2(34, 146, 108, 52), Color(0.42, 0.24, 0.14))
		draw_rect(Rect2(34, 138, 108, 18), Color(0.98, 0.72, 0.78))
		for i in 5:
			draw_rect(Rect2(44 + i * 20, 108, 7, 30), CRAYON[i])
			draw_circle(Vector2(47.5 + i * 20, 101), 5, Color(1.0, 0.7, 0.1))
		draw_rect(Rect2(22, 198, 132, 6), Color(0.6, 0.62, 0.66))
		_text(_say("ALLES GUTE!", "ALL THE BEST!"), Rect2(12, 214, size.x - 24, 24), Color(0.75, 0.12, 0.15))

	func _mannschaft(size: Vector2) -> void:
		for i in 20:
			draw_rect(Rect2(0, i * 6.5, size.x, 7), Color(0.62, 0.78, 0.92).lerp(Color(0.88, 0.92, 0.93), i / 19.0))
		for i in 26:
			draw_circle(Vector2(20 + i * 14, 118 + sin(i * 1.7) * 6), 15, Color(0.16, 0.32, 0.16))
		draw_rect(Rect2(0, 126, size.x, size.y - 126), Color(0.26, 0.48, 0.2))
		for i in 6:
			draw_rect(Rect2(i * 66, 126, 33, size.y - 126), Color(1, 1, 1, 0.05))
		var skins := [Color(0.93, 0.76, 0.62), Color(0.55, 0.36, 0.24), Color(0.8, 0.6, 0.44), Color(0.36, 0.23, 0.16)]
		var hairs := [Color(0.12, 0.08, 0.05), Color(0.45, 0.28, 0.12), Color(0.75, 0.6, 0.3), Color(0.5, 0.5, 0.5)]
		for row in 2:
			for i in 6 - row:
				var at := Vector2(56 + i * 56 + row * 28, 96 + row * 44)
				var shirt := Color(0.95, 0.5, 0.05) if not (row == 1 and i == 2) else Color(0.15, 0.6, 0.4)
				draw_rect(Rect2(at.x - 17, at.y + 14, 34, 46), shirt)
				draw_circle(at + Vector2(-17, 24), 9, shirt)
				draw_circle(at + Vector2(17, 24), 9, shirt)
				draw_rect(Rect2(at.x - 16, at.y + 58, 32, 26 if row == 1 else 40), Color(0.08, 0.12, 0.25))
				draw_circle(at + Vector2(0, -2), 13.5, hairs[(i + row * 2) % 4])
				draw_circle(at + Vector2(0, 2), 12, skins[(i * 3 + row) % 4])
				draw_arc(at + Vector2(0, 4), 5, 0.3, PI - 0.3, 8, Color(0.35, 0.1, 0.08), 1.6, true)
				for side: float in [-4.0, 4.0]:
					draw_circle(at + Vector2(side, 0), 1.4, INK)
		draw_circle(Vector2(196, 230), 13, Color(0.95, 0.95, 0.95))
		for i in 5:
			draw_circle(Vector2(196, 230) + Vector2.UP.rotated(i * TAU / 5) * 9, 3, INK)
		draw_circle(Vector2(196, 230), 3.5, INK)

	## Kreuzworträtsel, halb gelöst
	func _raetsel(size: Vector2) -> void:
		_sheet(size, Color(0.88, 0.87, 0.83))
		_text(_say("LAGERBOTE", "THE DEPOT TIMES"), Rect2(12, 8, size.x - 24, 26), INK)
		draw_line(Vector2(10, 40), Vector2(size.x - 10, 40), INK, 2.0)
		for i in 15:
			draw_line(Vector2(12, 50 + i * 8), Vector2(12 + (84 if i % 5 != 4 else 50), 50 + i * 8), Color(0.45, 0.45, 0.45), 2.5)
		draw_rect(Rect2(12, 176, 84, 60), Color(0.6, 0.62, 0.62))
		draw_rect(Rect2(22, 200, 40, 24), Color(0.35, 0.37, 0.38))
		for x in 8:
			for y in 9:
				var spot := Rect2(108 + x * 15, 50 + y * 15, 15, 15)
				var black := (x * 3 + y * 5) % 7 == 0
				draw_rect(spot, INK if black else Color.WHITE)
				draw_rect(spot, INK, false, 1.0)
				if not black and y < 5 and (x + y) % 3 != 1:
					_left(["A", "R", "E", "S", "T", "N", "I", "L"][(x * 5 + y * 3) % 8], spot.position + Vector2(3, 1), 13, 12, PEN)
		for i in 5:
			draw_line(Vector2(108, 196 + i * 9), Vector2(224 - (i % 3) * 16, 196 + i * 9), Color(0.45, 0.45, 0.45), 2.5)

	func _spielkarte(size: Vector2) -> void:
		_sheet(size, Color.WHITE)
		_text("7", Rect2(5, 5, 14, 18), RED)
		for i in 7:
			var at := Vector2([20, 40][i % 2] if i < 6 else 30, 24 + (i / 2) * 18)
			for x: float in [-3.0, 3.0]:
				draw_circle(at + Vector2(x, 0), 4, RED)
			draw_colored_polygon(PackedVector2Array([at + Vector2(-7, 2), at + Vector2(7, 2), at + Vector2(0, 10)]), RED)

	func _kartenruecken(size: Vector2) -> void:
		_sheet(size, Color.WHITE)
		draw_rect(Rect2(4, 4, size.x - 8, size.y - 8), BLUE)
		for i in 5:
			draw_line(Vector2(6, 14 + i * 16), Vector2(size.x - 6, 6 + i * 16), Color(1, 1, 1, 0.5), 2.0)

	func _spiel_a(size: Vector2) -> void:
		_sheet(size, Color(0.75, 0.16, 0.12))
		_text(_say("KISTENKÖNIG", "CRATE KING"), Rect2(12, 10, size.x - 24, 26), YELLOW)

	func _spiel_b(size: Vector2) -> void:
		_sheet(size, Color(0.1, 0.35, 0.5))
		_text(_say("STAU IM HAFEN", "HARBOUR JAM"), Rect2(12, 10, size.x - 24, 26), Color.WHITE)

	func _spiel_c(size: Vector2) -> void:
		_sheet(size, Color(0.16, 0.42, 0.24))
		_text(_say("QUIZ 1000", "QUIZ 1000"), Rect2(12, 10, size.x - 24, 26), Color.WHITE)

	func _zettel(size: Vector2) -> void:
		_sheet(size, Color(1.0, 0.9, 0.35))
		_left(_say("Leiter", "Ladder"), Vector2(10, 14), 24, 70, PEN)
		_left(_say("steht bei", "is with"), Vector2(10, 38), 20, 70, PEN)
		_left("Bodo!", Vector2(10, 58), 24, 70, PEN)

	func _zettel_herz(size: Vector2) -> void:
		_sheet(size, Color(0.98, 0.65, 0.72))
		_left(_say("Kuchen", "Cake"), Vector2(10, 14), 24, 70, PEN)
		_left(_say("in der", "in the"), Vector2(10, 38), 20, 70, PEN)
		_left(_say("Küche", "kitchen"), Vector2(10, 58), 24, 70, PEN)

	## Fünf Striche, der letzte quer
	func _tally(at: Vector2, count: int, color: Color) -> void:
		for i in count:
			var x := at.x + (i / 5) * 24 + (i % 5) * 4.5
			if i % 5 == 4:
				draw_line(Vector2(x - 20, at.y + 13), Vector2(x + 1, at.y + 2), color, 1.8, true)
			else:
				draw_line(Vector2(x, at.y + dice.randf_range(-1, 1)), Vector2(x + dice.randf_range(-1, 1), at.y + 15), color, 1.8, true)

	func _strichliste(size: Vector2) -> void:
		_sheet(size)
		_text(_say("KAFFEEKASSE", "COFFEE FUND"), Rect2(8, 10, size.x - 16, 22), INK)
		for row in 7:
			var y := 44 + row * 28
			draw_line(Vector2(8, y + 22), Vector2(size.x - 8, y + 22), Color(0.72, 0.72, 0.7), 1.0)
			_left(["Alma", "Bruno", "Cem", "Dana", "Edda", "Falk", "Bodo"][row], Vector2(10, y + 1), 18, 52, INK)
			_tally(Vector2(68, y + 2), [7, 12, 4, 9, 2, 6, 20][row], PEN)

	func _kicker(size: Vector2) -> void:
		_sheet(size, Color(0.93, 0.9, 0.82))
		_left(_say("Früh", "Early"), Vector2(14, 14), 28, 90, CRAYON[0], bold)
		_left(_say("Spät", "Late"), Vector2(134, 14), 28, 90, CRAYON[1], bold)
		draw_line(Vector2(124, 10), Vector2(124, size.y - 10), INK, 2.0)
		for row in 3:
			_tally(Vector2(14, 52 + row * 24), [20, 20, 3][row], INK)
			_tally(Vector2(134, 52 + row * 24), [20, 20, 4][row], INK)

	func _handschuh(size: Vector2) -> void:
		_sheet(size, Color(1.0, 0.9, 0.35))
		_left(_say("Wem fehlt", "Whose is"), Vector2(10, 14), 24, 100, PEN)
		_left(_say("der linke?", "this one?"), Vector2(10, 44), 24, 100, PEN)

	func _messlatte(size: Vector2) -> void:
		_sheet(size, Color(0.98, 0.86, 0.4))
		for i in 31:
			var y := size.y - 2 - i * 10.0
			draw_line(Vector2(0, y), Vector2(14 if i % 5 == 0 else 7, y), INK, 1.4)
		for part: Array in [[96, 0], [131, 1], [158, 2], [214, 4]]:
			draw_line(Vector2(12, part[0]), Vector2(size.x - 2, part[0] + 1), CRAYON[part[1]], 3.0, true)

	func _faltblatt(size: Vector2) -> void:
		_sheet(size, Color(0.1, 0.42, 0.36))
		_text(_say("RÜCKEN", "BACK"), Rect2(10, 12, size.x - 20, 20), Color.WHITE)
		_text("FIT", Rect2(10, 36, size.x - 20, 30), YELLOW)
		draw_circle(Vector2(38, 94), 8, Color.WHITE)
		draw_polyline(PackedVector2Array([Vector2(38, 102), Vector2(32, 126), Vector2(52, 134), Vector2(46, 158)]), Color.WHITE, 6.0, true)
		draw_polyline(PackedVector2Array([Vector2(36, 110), Vector2(62, 116)]), Color.WHITE, 5.0, true)
		draw_rect(Rect2(56, 104, 22, 22), YELLOW)

	func _faltblatt_2(size: Vector2) -> void:
		_sheet(size, Color(0.93, 0.93, 0.9))
		draw_rect(Rect2(0, 0, size.x, 62), Color(0.85, 0.35, 0.1))
		_text(_say("RAD", "BIKE"), Rect2(10, 8, size.x - 20, 22), Color.WHITE)
		_text(_say("ZUR ARBEIT", "TO WORK"), Rect2(10, 36, size.x - 20, 15), Color.WHITE)
		for x: float in [25, 63]:
			draw_arc(Vector2(x, 124), 15, 0, TAU, 28, INK, 3.0, true)
		draw_polyline(PackedVector2Array([Vector2(25, 124), Vector2(36, 98), Vector2(58, 98), Vector2(46, 124), Vector2(36, 98)]), RED, 3.0, true)
		draw_polyline(PackedVector2Array([Vector2(25, 124), Vector2(46, 124)]), RED, 3.0, true)
		draw_polyline(PackedVector2Array([Vector2(63, 124), Vector2(56, 90), Vector2(64, 86)]), RED, 3.0, true)
