extends SceneTree
## Malt Pläne, Schilder und Bildschirme (StaffPrint.ITEMS) in ein gemeinsames Bild:
##   godot --path . --audio-driver Dummy --screen 1 -s res://tools/staff_prints.gd
## Danach einmal --headless --import, damit Godot das neue Bild übernimmt.

const RoomSheet := preload("res://tools/room_prints.gd")


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var view := SubViewport.new()
	view.size = Vector2i(1024, 1024)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.transparent_bg = true
	view.msaa_2d = Viewport.MSAA_8X
	view.disable_3d = true
	view.add_child(Boards.new())
	root.add_child(view)
	for i in 4:
		await process_frame
	view.get_texture().get_image().save_png(ProjectSettings.globalize_path(StaffPrint.PRINTS))
	quit()


class Boards extends RoomSheet.Sheet:
	const NIGHT := Color(0.05, 0.08, 0.12)
	const ORANGE := Color(0.95, 0.55, 0.08)

	func _draw() -> void:
		dice.seed = 11
		for item: String in StaffPrint.ITEMS:
			var area: Rect2 = StaffPrint.ITEMS[item]
			draw_set_transform(area.position)
			call("_" + item, area.size)

	## Text am linken Rand statt in der Mitte
	func _left(text: String, at: Vector2, high: float, wide: float, color: Color, font := medium) -> void:
		var size := int(high)
		while size > 6 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > wide:
			size -= 1
		draw_string(font, at + Vector2(0, high * 0.75), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

	func _head(title: String, size: Vector2, high: float, color: Color) -> void:
		_sheet(size)
		draw_rect(Rect2(0, 0, size.x, high), color)
		_text(title, Rect2(12, high * 0.18, size.x - 24, high * 0.64), Color.WHITE)

	func _speiseplan(size: Vector2) -> void:
		_head("SPEISEPLAN", size, 54, Color(0.55, 0.13, 0.08))
		var meals := ["Linseneintopf", "Nudelauflauf", "Frikadelle, Kartoffeln", "Gemüsecurry", "Fischfilet, Reis"]
		for i in 5:
			var y := 64 + i * 58
			draw_rect(Rect2(10, y, 44, 48), Color(0.55, 0.13, 0.08) if i == 2 else Color(0.3, 0.3, 0.3))
			_text(["MO", "DI", "MI", "DO", "FR"][i], Rect2(14, y + 10, 36, 28), Color.WHITE)
			_left(meals[i], Vector2(64, y + 4), 25, size.x - 74, INK)
			_left(["mit Brot", "vegetarisch", "", "scharf", "mit Salat"][i], Vector2(64, y + 28), 18, 150, Color(0.4, 0.4, 0.4))
		draw_line(Vector2(64, 196), Vector2(246, 193), Color(0.1, 0.15, 0.5), 3.0, true)
		_left("aus! Eintopf", Vector2(66, 206), 24, 180, Color(0.1, 0.15, 0.5))

	func _hausordnung(size: Vector2) -> void:
		_head("HAUSORDNUNG", size, 46, Color(0.15, 0.2, 0.3))
		var rules := ["Warnweste tragen", "Wege freihalten", "Schuhe geschlossen", "Rauchen nur draußen", "Müll trennen", "Tore zu bei Regen", "Schäden melden"]
		for i in rules.size():
			var y := 60 + i * 36
			draw_circle(Vector2(24, y + 13), 12, Color(0.15, 0.2, 0.3))
			_text(str(i + 1), Rect2(15, y + 4, 18, 18), Color.WHITE)
			_left(rules[i], Vector2(44, y + 1), 23, size.x - 54, INK)

	func _jahresplan(size: Vector2) -> void:
		_sheet(size, Color(0.96, 0.96, 0.94))
		draw_rect(Rect2(0, 0, size.x, 30), GREEN)
		_text("JAHRESPLANER", Rect2(10, 5, size.x - 20, 20), Color.WHITE)
		var step := (size.x - 12) / 12
		for month in 12:
			var x := 6 + month * step
			_text(["JAN", "FEB", "MÄR", "APR", "MAI", "JUN", "JUL", "AUG", "SEP", "OKT", "NOV", "DEZ"][month], Rect2(x + 3, 34, step - 8, 13), INK)
			for day in 31:
				var tone := Color(0.86, 0.87, 0.86) if (day + month * 2) % 7 < 2 else Color.WHITE
				draw_rect(Rect2(x, 52 + day * 6.6, step - 3, 5.8), tone)
			# Urlaub, Inventur und Termine
			for i in 2:
				var from := dice.randi_range(0, 22)
				draw_rect(Rect2(x + 3 + i * 12, 52 + from * 6.6, 9, dice.randi_range(2, 8) * 6.6), [BLUE, ORANGE, RED, Color(0.3, 0.6, 0.35)][(month + i * 3) % 4])

	func _floor_plan(area: Rect2, wall: Color, fill: Color, racks: Color) -> void:
		draw_rect(area, fill)
		var hall := Rect2(area.position, Vector2(area.size.x * 0.7, area.size.y))
		for row in 5:
			for side in 2:
				draw_rect(Rect2(hall.position + Vector2(hall.size.x * (0.08 + side * 0.46), hall.size.y * (0.1 + row * 0.16)), Vector2(hall.size.x * 0.36, hall.size.y * 0.07)), racks)
		draw_rect(hall, wall, false, 4.0)
		var left := hall.position.x + hall.size.x * 1.14
		var rooms := Rect2(left, area.position.y, area.end.x - left, area.size.y)
		for i in 5:
			draw_rect(Rect2(rooms.position + Vector2(0, rooms.size.y * i / 5), Vector2(rooms.size.x, rooms.size.y / 5)), wall, false, 2.5)
		draw_rect(area, wall, false, 4.0)

	func _hallenplan(size: Vector2) -> void:
		_sheet(size, Color(0.12, 0.27, 0.45))
		var line := Color(0.8, 0.9, 1.0)
		for i in 19:
			draw_line(Vector2(i * 20, 0), Vector2(i * 20, size.y), Color(1, 1, 1, 0.06), 1.0)
		for i in 13:
			draw_line(Vector2(0, i * 20), Vector2(size.x, i * 20), Color(1, 1, 1, 0.06), 1.0)
		_floor_plan(Rect2(20, 20, size.x - 40, size.y - 74), line, Color(1, 1, 1, 0.04), Color(0.8, 0.9, 1.0, 0.45))
		draw_rect(Rect2(size.x - 150, size.y - 46, 134, 34), line, false, 2.0)
		_left("HALLE 1  1:200", Vector2(size.x - 142, size.y - 40), 20, 120, line)

	func _erste_hilfe(size: Vector2) -> void:
		draw_rect(Rect2(Vector2.ZERO, size), GREEN)
		draw_rect(Rect2(5, 5, size.x - 10, size.y - 10), Color.WHITE, false, 2.5)
		draw_rect(Rect2(size.x / 2 - 12, 22, 24, size.y - 44), Color.WHITE)
		draw_rect(Rect2(22, size.y / 2 - 12, size.x - 44, 24), Color.WHITE)

	func _loescher(size: Vector2) -> void:
		draw_rect(Rect2(Vector2.ZERO, size), RED)
		draw_rect(Rect2(5, 5, size.x - 10, size.y - 10), Color.WHITE, false, 2.5)
		draw_rect(Rect2(30, 38, 26, 54), Color.WHITE)
		draw_circle(Vector2(43, 38), 13, Color.WHITE)
		draw_rect(Rect2(38, 16, 10, 14), Color.WHITE)
		draw_line(Vector2(43, 20), Vector2(64, 26), Color.WHITE, 5.0, true)
		draw_line(Vector2(64, 26), Vector2(66, 58), Color.WHITE, 5.0, true)
		draw_colored_polygon(PackedVector2Array([Vector2(72, 88), Vector2(76, 62), Vector2(84, 40), Vector2(92, 64), Vector2(96, 88)]), Color.WHITE)

	func _unfallfrei(size: Vector2) -> void:
		_head("SICHER ARBEITEN", size, 40, GREEN)
		_text("Unfallfrei seit", Rect2(16, 48, size.x - 32, 26), INK, medium)
		for i in 3:
			draw_rect(Rect2(60 + i * 50, 80, 44, 60), INK)
			_text("127"[i], Rect2(66 + i * 50, 88, 32, 44), YELLOW)
		_text("TAGEN", Rect2(16, 146, size.x - 32, 22), INK)

	func _urkunde(size: Vector2) -> void:
		_sheet(size, Color(0.97, 0.95, 0.86))
		draw_rect(Rect2(8, 8, size.x - 16, size.y - 16), Color(0.6, 0.45, 0.15), false, 3.0)
		_text("URKUNDE", Rect2(22, 24, size.x - 44, 28), Color(0.45, 0.32, 0.1))
		_text("Beste Halle", Rect2(26, 66, size.x - 52, 22), INK, medium)
		_text("der Region", Rect2(30, 92, size.x - 60, 20), INK, medium)
		draw_circle(Vector2(size.x / 2, 150), 24, Color(0.8, 0.6, 0.15))
		draw_circle(Vector2(size.x / 2, 150), 17, Color(0.95, 0.78, 0.3))
		_text("1", Rect2(size.x / 2 - 10, 139, 20, 22), Color(0.45, 0.32, 0.1))
		_scrawl(Vector2(30, 202), 50)
		_scrawl(Vector2(100, 202), 48)

	func _fluchtplan(size: Vector2) -> void:
		_head("FLUCHT- UND RETTUNGSPLAN", size, 32, GREEN)
		_floor_plan(Rect2(14, 42, size.x - 28, size.y - 72), INK, Color.WHITE, Color(0.8, 0.8, 0.8))
		for spot: Vector2 in [Vector2(94, 74), Vector2(94, 152), Vector2(150, 112)]:
			draw_line(spot, spot + Vector2(26, 0), GREEN, 5.0)
			draw_colored_polygon(PackedVector2Array([spot + Vector2(24, -8), spot + Vector2(38, 0), spot + Vector2(24, 8)]), GREEN)
		draw_circle(Vector2(214, 140), 6, RED)
		_left("Ruhe bewahren   Brand melden   Sammelplatz Hof", Vector2(14, size.y - 25), 18, size.x - 28, INK)

	func _sky(size: Vector2, top: Color, low: Color) -> void:
		for i in 26:
			draw_rect(Rect2(0, i * size.y / 26, size.x, size.y / 26), top.lerp(low, i / 25.0))

	func _berge(size: Vector2) -> void:
		_sky(size, Color(0.2, 0.3, 0.55), Color(0.98, 0.65, 0.35))
		draw_circle(Vector2(size.x * 0.7, 74), 14, Color(1.0, 0.9, 0.65))
		for layer in 3:
			var points := PackedVector2Array([Vector2(0, size.y)])
			for i in 23:
				points.append(Vector2(i * size.x / 22, 84 + layer * 22 + sin(i * 0.9 + layer * 2.0) * (16 - layer * 4) + sin(i * 2.3 + layer) * 6))
			points.append(size)
			draw_colored_polygon(points, Color(0.42, 0.33, 0.45).lerp(Color(0.08, 0.14, 0.14), layer / 2.0))

	func _see(size: Vector2) -> void:
		_sky(size, Color(0.55, 0.75, 0.88), Color(0.9, 0.93, 0.9))
		draw_rect(Rect2(0, 92, size.x, size.y - 92), Color(0.16, 0.4, 0.48))
		for i in 26:
			var from := dice.randf_range(0, 170)
			draw_line(Vector2(from, 96 + i * 2.2), Vector2(minf(from + dice.randf_range(10, 60), size.x), 96 + i * 2.2), Color(0.6, 0.8, 0.85, 0.35), 1.2)
		draw_colored_polygon(PackedVector2Array([Vector2(118, 40), Vector2(118, 98), Vector2(78, 98)]), Color(0.95, 0.94, 0.9))
		draw_colored_polygon(PackedVector2Array([Vector2(123, 52), Vector2(123, 98), Vector2(150, 98)]), Color(0.85, 0.3, 0.2))
		draw_colored_polygon(PackedVector2Array([Vector2(76, 102), Vector2(154, 102), Vector2(142, 114), Vector2(90, 114)]), Color(0.3, 0.17, 0.1))

	func _eingang(size: Vector2) -> void:
		draw_rect(Rect2(Vector2.ZERO, size), BLUE)
		draw_rect(Rect2(6, 6, size.x - 12, size.y - 12), Color.WHITE, false, 3.0)
		_text("EINGANG", Rect2(26, 18, 300, 42), Color.WHITE)
		_text("Personal und Besucher", Rect2(26, 66, 300, 26), Color.WHITE, medium)
		draw_colored_polygon(PackedVector2Array([Vector2(346, 42), Vector2(384, 42), Vector2(384, 24), Vector2(422, 54), Vector2(384, 84), Vector2(384, 66), Vector2(346, 66)]), Color.WHITE)

	func _besucher(size: Vector2) -> void:
		_sheet(size, Color(0.95, 0.95, 0.93))
		draw_rect(Rect2(0, 0, 12, size.y), ORANGE)
		_text("BESUCHER", Rect2(26, 16, size.x - 40, 34), INK)
		_text("bitte im Büro anmelden", Rect2(26, 64, size.x - 40, 30), INK, medium)

	func _durst(size: Vector2) -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.08, 0.35, 0.62))
		for i in 9:
			draw_circle(Vector2(dice.randf_range(8, size.x - 8), dice.randf_range(8, size.y - 8)), dice.randf_range(3, 8), Color(1, 1, 1, 0.18))
		_text("KALT & FRISCH", Rect2(14, 18, size.x - 28, 36), Color.WHITE)

	func _hunger(size: Vector2) -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.78, 0.22, 0.06))
		for i in 6:
			draw_line(Vector2(i * 44 + 4, size.y), Vector2(i * 44 + 36, 0), Color(1.0, 0.75, 0.1, 0.35), 7.0)
		_text("KLEINER HUNGER", Rect2(14, 18, size.x - 28, 36), Color.WHITE)

	func _sign(title: String, size: Vector2, color: Color) -> void:
		draw_rect(Rect2(Vector2.ZERO, size), color)
		draw_rect(Rect2(5, 5, size.x - 10, size.y - 10), Color.WHITE, false, 2.5)
		_text(title, Rect2(20, 20, size.x - 40, size.y - 40), Color.WHITE)

	func _ladeplatz(size: Vector2) -> void:
		_sign("LADEPLATZ", size, BLUE)

	func _leergut(size: Vector2) -> void:
		_sign("LEERGUT", size, GREEN)

	func _presse(size: Vector2) -> void:
		_sheet(size, YELLOW)
		_triangle(Vector2(size.x / 2, 62), 100)
		draw_rect(Rect2(size.x / 2 - 5, 34, 10, 40), INK)
		draw_circle(Vector2(size.x / 2, 86), 6, INK)
		_text("QUETSCHGEFAHR", Rect2(12, 122, size.x - 24, 32), INK)

	func _plan_schirm(size: Vector2) -> void:
		draw_rect(Rect2(Vector2.ZERO, size), NIGHT)
		_floor_plan(Rect2(12, 26, size.x - 24, size.y - 38), Color(0.5, 0.65, 0.78), Color(0.08, 0.13, 0.19), Color(0.2, 0.32, 0.42))
		_left("HALLE", Vector2(12, 5), 17, 120, Color.WHITE)
		for i in 7:
			draw_circle(Vector2(dice.randf_range(24, 158), dice.randf_range(36, 120)), 4, [ORANGE, Color(0.3, 0.85, 0.5)][i % 2])

	func _zahlen_schirm(size: Vector2) -> void:
		draw_rect(Rect2(Vector2.ZERO, size), NIGHT)
		_left("PALETTEN", Vector2(12, 7), 18, 120, Color.WHITE)
		_left("heute", Vector2(204, 8), 16, 50, Color(0.6, 0.7, 0.8))
		var points := PackedVector2Array()
		for i in 9:
			var tall := 18 + ((i * 13) % 31) + i * 4
			draw_rect(Rect2(16 + i * 18, 128 - tall, 12, tall), Color(0.2, 0.55, 0.75))
			points.append(Vector2(22 + i * 18, 112 - i * 6 - (i * 5) % 9))
		draw_polyline(points, ORANGE, 2.5, true)
		for i in 4:
			draw_rect(Rect2(192, 40 + i * 22, 54, 14), Color(0.12, 0.18, 0.25))
			draw_rect(Rect2(192, 40 + i * 22, 14 + (i * 23) % 40, 14), [Color(0.3, 0.8, 0.45), ORANGE][i % 2])

	func _kaffee_schirm(size: Vector2) -> void:
		draw_rect(Rect2(Vector2.ZERO, size), NIGHT)
		for i in 3:
			var x := 8 + i * 30
			draw_rect(Rect2(x, 24, 18, 18), Color(0.95, 0.93, 0.88))
			draw_rect(Rect2(x + 2, 26, 14, 4 + i * 4), Color(0.45, 0.25, 0.12))
			draw_arc(Vector2(x + 19, 32), 5, -PI / 2, PI / 2, 10, Color(0.95, 0.93, 0.88), 2.0, true)

	func _tablett(size: Vector2) -> void:
		_sheet(size)
		_text("Tabletts bitte", Rect2(10, 8, size.x - 20, 22), INK, medium)
		_text("hier zurück", Rect2(10, 32, size.x - 20, 22), INK, medium)
