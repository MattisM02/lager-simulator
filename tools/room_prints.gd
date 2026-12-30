extends SceneTree
## Malt Etiketten, Aufkleber und Aushänge der Räume (RoomPrint.items) in ein Bild je Sprache:
##   godot --path . --audio-driver Dummy --screen 1 -s res://tools/room_prints.gd
## Danach einmal --headless --import, damit Godot das neue Bild übernimmt.


func _initialize() -> void:
	_run()


func _run() -> void:
	await paint(self, RoomPrint.PRINTS, Sheet)
	quit()


## Malt das Blatt einmal je Sprache.
static func paint(tree: SceneTree, prints: Dictionary, kind: GDScript) -> void:
	await tree.process_frame
	for language: String in prints:
		var view := SubViewport.new()
		view.size = Vector2i(1024, 1024)
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		view.transparent_bg = true
		view.msaa_2d = Viewport.MSAA_8X
		view.disable_3d = true
		var sheet: Sheet = kind.new()
		sheet.english = language == "en"
		view.add_child(sheet)
		tree.root.add_child(view)
		for i in 4:
			await tree.process_frame
		view.get_texture().get_image().save_png(ProjectSettings.globalize_path(prints[language]))
		view.free()


class Sheet extends Node2D:
	const INK := Color(0.07, 0.07, 0.08)
	const PAPER := Color(0.93, 0.92, 0.88)
	const YELLOW := Color(1.0, 0.8, 0.05)
	const BLUE := Color(0.08, 0.28, 0.6)
	const RED := Color(0.78, 0.07, 0.06)
	const GREEN := Color(0.08, 0.5, 0.25)
	## Deutsche Aufschrift -> englische. Was hier fehlt, heißt in beiden Sprachen gleich.
	const ENGLISH := {
		"%d ST": "%d PCS", "KLEBEBAND": "PACKING TAPE", "ETIKETTEN": "LABELS", "HANDSCHUHE": "GLOVES", "WARNWESTEN": "HI-VIS VESTS",
		"KANTENSCHUTZ": "EDGE GUARDS", "BATTERIEN": "BATTERIES", "PUTZTÜCHER": "WIPES", "STRETCHFOLIE": "STRETCH WRAP", "KAFFEE": "COFFEE",
		"SERVIETTEN": "NAPKINS", "BECHER": "CUPS", "NUDELN": "PASTA", "ZUCKER": "SUGAR", "MEHL": "FLOUR", "TOMATEN": "TOMATOES",
		"TEE": "TEA", "PUTZPLAN": "CLEANING ROTA", "DI": "TU", "MI": "WE", "DO": "TH", "HÄNDE WASCHEN": "WASH YOUR HANDS",
		"Bitte sauber": "Please leave", "hinterlassen!": "it clean!", "ACHTUNG": "CAUTION", "NASS": "WET", "REINIGER": "CLEANER",
		"SEIFE": "SOAP", "WASSER": "WATER", "LEITER 3": "LADDER 3", "SPEISEPLAN": "MENU", "Linseneintopf": "Lentil stew",
		"Nudelauflauf": "Pasta bake", "Frikadelle, Kartoffeln": "Meatballs, potatoes", "Gemüsecurry": "Vegetable curry",
		"Fischfilet, Reis": "Fish fillet, rice", "mit Brot": "with bread", "vegetarisch": "vegetarian", "scharf": "spicy",
		"mit Salat": "with salad", "aus! Eintopf": "sold out! Stew", "HAUSORDNUNG": "HOUSE RULES", "Warnweste tragen": "Wear your vest",
		"Wege freihalten": "Keep paths clear", "Schuhe geschlossen": "Closed shoes only", "Rauchen nur draußen": "Smoke outside only",
		"Müll trennen": "Sort your waste", "Tore zu bei Regen": "Shut doors in rain", "Schäden melden": "Report damage",
		"JAHRESPLANER": "YEAR PLANNER", "MÄR": "MAR", "MAI": "MAY", "OKT": "OCT", "DEZ": "DEC", "HALLE 1  1:200": "HALL 1  1:200",
		"SICHER ARBEITEN": "WORK SAFELY", "Unfallfrei seit": "Accident-free for", "TAGEN": "DAYS", "URKUNDE": "AWARD",
		"Beste Halle": "Best warehouse", "der Region": "in the region", "FLUCHT- UND RETTUNGSPLAN": "EMERGENCY ESCAPE PLAN",
		"Ruhe bewahren   Brand melden   Sammelplatz Hof": "Stay calm   Report fire   Meet in the yard", "EINGANG": "ENTRANCE",
		"Personal und Besucher": "Staff and visitors", "BESUCHER": "VISITORS", "bitte im Büro anmelden": "please sign in at the office",
		"KALT & FRISCH": "COLD & FRESH", "KLEINER HUNGER": "QUICK BITE", "LADEPLATZ": "CHARGING", "LEERGUT": "EMPTIES",
		"QUETSCHGEFAHR": "CRUSH HAZARD", "HALLE": "HALL", "PALETTEN": "PALLETS", "heute": "today", "Tabletts bitte": "Trays back",
		"hier zurück": "here, please",
	}
	var english := false
	var bold: Font = load("res://assets/fonts/Barlow-Bold.ttf")
	var medium: Font = load("res://assets/fonts/Barlow-Medium.ttf")
	var dice := RandomNumberGenerator.new()

	func _draw() -> void:
		dice.seed = 7
		for item: String in RoomPrint.items():
			var area: Rect2 = RoomPrint.items()[item]
			draw_set_transform(area.position)
			if item.is_valid_int():
				_text(item, Rect2(Vector2.ZERO, area.size), INK)
			elif item in RoomPrint.STORE_GOODS or item in RoomPrint.LARDER_GOODS:
				_carton(item, area.size)
			else:
				call("_" + item, area.size)

	func _text(text: String, area: Rect2, color: Color, font := bold) -> void:
		text = _word(text)
		var size := int(area.size.y)
		while size > 6 and (font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > area.size.x or font.get_ascent(size) * 0.8 > area.size.y):
			size -= 1
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		draw_string(font, area.get_center() + Vector2(-width / 2, font.get_ascent(size) * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

	## Text am linken Rand statt in der Mitte
	func _left(text: String, at: Vector2, high: float, wide: float, color: Color, font := medium) -> void:
		text = _word(text)
		var size := int(high)
		while size > 6 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > wide:
			size -= 1
		draw_string(font, at + Vector2(0, high * 0.75), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

	func _word(german: String) -> String:
		return ENGLISH.get(german, german) if english else german

	func _sheet(size: Vector2, color := PAPER) -> void:
		draw_rect(Rect2(Vector2.ZERO, size), color)

	func _carton(title: String, size: Vector2) -> void:
		_sheet(size)
		var tone: Color = [BLUE, GREEN, RED, Color(0.85, 0.45, 0.05)][title.length() % 4]
		draw_rect(Rect2(0, 0, 10, size.y), tone)
		_text(title, Rect2(20, 8, size.x - 28, 42), INK)
		var x := 20.0
		while x < 150:
			var wide := float(dice.randi_range(1, 4))
			draw_rect(Rect2(x, 58, wide, 36), INK)
			x += wide + dice.randi_range(1, 4)
		_text(_word("%d ST") % [6, 12, 24, 36, 48][title.length() % 5], Rect2(162, 60, 78, 32), INK, medium)

	func _badge(size: Vector2, color: Color) -> void:
		draw_circle(size / 2, size.x * 0.49, Color(0.95, 0.95, 0.93))
		draw_circle(size / 2, size.x * 0.44, color)

	func _stern(size: Vector2) -> void:
		_badge(size, BLUE)
		var points := PackedVector2Array()
		for i in 10:
			points.append(size / 2 + Vector2.UP.rotated(i * PI / 5) * size.x * (0.36 if i % 2 == 0 else 0.15))
		draw_colored_polygon(points, YELLOW)

	func _blitz(size: Vector2) -> void:
		_badge(size, INK)
		draw_colored_polygon(PackedVector2Array([Vector2(60, 14), Vector2(32, 56), Vector2(50, 56), Vector2(42, 90), Vector2(74, 44), Vector2(55, 44)]), YELLOW)

	func _lachen(size: Vector2) -> void:
		_badge(size, YELLOW)
		for x: float in [38, 66]:
			draw_circle(Vector2(x, 42), 6, INK)
		draw_arc(size / 2 + Vector2(0, 4), 25, 0.25, PI - 0.25, 24, INK, 5.0, true)

	func _herz(size: Vector2) -> void:
		_badge(size, Color(0.95, 0.75, 0.78))
		for x: float in [40, 64]:
			draw_circle(Vector2(x, 44), 15, RED)
		draw_colored_polygon(PackedVector2Array([Vector2(27, 51), Vector2(77, 51), Vector2(52, 82)]), RED)

	func _ball(size: Vector2) -> void:
		_badge(size, Color(0.97, 0.97, 0.97))
		draw_arc(size / 2, size.x * 0.42, 0, TAU, 48, INK, 3.0, true)
		for i in 6:
			var at := size / 2 + (Vector2.ZERO if i == 0 else Vector2.UP.rotated(i * TAU / 5) * 34)
			var points := PackedVector2Array()
			for k in 5:
				points.append(at + Vector2.UP.rotated(k * TAU / 5) * (13 if i == 0 else 9))
			draw_colored_polygon(points, INK)

	func _welle(size: Vector2) -> void:
		_badge(size, Color(0.05, 0.45, 0.5))
		for row in 3:
			var points := PackedVector2Array()
			for i in 25:
				points.append(Vector2(20 + i * 2.7, 36 + row * 16 + sin(i * 0.8) * 6))
			draw_polyline(points, Color.WHITE, 5.0, true)

	## Strichmännchen-Unterschrift
	func _scrawl(at: Vector2, wide: float) -> void:
		var points := PackedVector2Array()
		for i in 14:
			points.append(at + Vector2(i * wide / 13, dice.randf_range(-5, 5)))
		draw_polyline(points, Color(0.1, 0.15, 0.5), 1.6, true)

	func _putzplan(size: Vector2) -> void:
		_sheet(size)
		draw_rect(Rect2(0, 0, size.x, 52), GREEN)
		_text("PUTZPLAN", Rect2(14, 8, size.x - 28, 36), Color.WHITE)
		for i in 5:
			_text(["MO", "DI", "MI", "DO", "FR"][i], Rect2(10, 66 + i * 58, 36, 34), INK)
		for row in 6:
			draw_rect(Rect2(8, 58 + row * 58, size.x - 16, 2), INK)
		for x: float in [8, 52, 118, 184, size.x - 10]:
			draw_rect(Rect2(x, 58, 2, 292), INK)
		for row in 5:
			for column in 3:
				if row * 3 + column < 11:
					_scrawl(Vector2(60 + column * 66, 88 + row * 58), 48)

	func _haende(size: Vector2) -> void:
		draw_rect(Rect2(Vector2.ZERO, size), BLUE)
		draw_rect(Rect2(6, 6, size.x - 12, size.y - 12), Color.WHITE, false, 3.0)
		# Hahn, Tropfen, zwei Hände
		draw_rect(Rect2(40, 34, 74, 16), Color.WHITE)
		draw_rect(Rect2(98, 34, 16, 36), Color.WHITE)
		draw_rect(Rect2(62, 22, 12, 14), Color.WHITE)
		for i in 3:
			draw_circle(Vector2(106, 84 + i * 15), 4, Color.WHITE)
		for side: float in [-1.0, 1.0]:
			draw_set_transform(RoomPrint.items()["haende"].position + Vector2(94 + side * 26, 142), side * -0.5)
			draw_rect(Rect2(-16, -14, 32, 40), Color.WHITE)
			for i in 4:
				draw_line(Vector2(-12 + i * 8, -12), Vector2(-12 + i * 8, -34 + absf(i - 1.5) * 5), Color.WHITE, 6.5, true)
		draw_set_transform(RoomPrint.items()["haende"].position)
		_text("HÄNDE WASCHEN", Rect2(14, 194, size.x - 28, 28), Color.WHITE)

	func _ordnung(size: Vector2) -> void:
		_sheet(size, Color(0.98, 0.95, 0.62))
		_text("Bitte sauber", Rect2(20, 26, size.x - 40, 46), Color(0.1, 0.15, 0.5), medium)
		_text("hinterlassen!", Rect2(20, 78, size.x - 40, 46), Color(0.1, 0.15, 0.5), medium)
		draw_line(Vector2(60, 142), Vector2(200, 136), RED, 4.0, true)

	func _triangle(center: Vector2, high: float) -> void:
		var points := PackedVector2Array([center + Vector2(0, -high * 0.55), center + Vector2(high * 0.58, high * 0.45), center + Vector2(-high * 0.58, high * 0.45)])
		draw_colored_polygon(points, INK)
		for i in 3:
			points[i] = center + (points[i] - center) * 0.8 + Vector2(0, 1)
		draw_colored_polygon(points, YELLOW)

	func _rutschig(size: Vector2) -> void:
		draw_rect(Rect2(Vector2.ZERO, size), YELLOW)
		_triangle(Vector2(size.x / 2, 74), 108)
		draw_circle(Vector2(66, 58), 7, INK)
		draw_line(Vector2(68, 64), Vector2(78, 86), INK, 9.0, true)
		draw_line(Vector2(78, 86), Vector2(98, 94), INK, 7.0, true)
		draw_line(Vector2(77, 86), Vector2(88, 104), INK, 7.0, true)
		draw_line(Vector2(70, 70), Vector2(52, 78), INK, 5.0, true)
		_text("ACHTUNG", Rect2(10, 140, size.x - 20, 26), INK)
		_text("NASS", Rect2(10, 168, size.x - 20, 24), INK)

	func _spannung(size: Vector2) -> void:
		_triangle(Vector2(size.x / 2, 70), 116)
		draw_colored_polygon(PackedVector2Array([Vector2(78, 36), Vector2(56, 74), Vector2(70, 74), Vector2(64, 108), Vector2(90, 64), Vector2(75, 64)]), INK)

	func _bottle(size: Vector2, tone: Color, title: String) -> void:
		_sheet(size, tone)
		draw_circle(Vector2(size.x / 2, 50), 30, Color(1, 1, 1, 0.9))
		for i in 3:
			draw_circle(Vector2(36 + i * 13, 54 - (i % 2) * 14), 8, tone)
		_text(title, Rect2(8, 94, size.x - 16, 28), Color.WHITE)

	func _reiniger(size: Vector2) -> void:
		_bottle(size, BLUE, "REINIGER")

	func _seife(size: Vector2) -> void:
		_bottle(size, GREEN, "SEIFE")

	func _wasser(size: Vector2) -> void:
		_sheet(size, Color(0.75, 0.88, 0.95))
		draw_circle(Vector2(size.x / 2, 82), 30, BLUE)
		draw_colored_polygon(PackedVector2Array([Vector2(38, 72), Vector2(size.x - 38, 72), Vector2(size.x / 2, 22)]), BLUE)
		_text("WASSER", Rect2(12, 140, size.x - 24, 40), BLUE)

	func _sicherungen(size: Vector2) -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.2, 0.21, 0.22))
		for row in 2:
			draw_rect(Rect2(10, 12 + row * 86, size.x - 20, 72), Color(0.82, 0.83, 0.84))
			for i in 14:
				var x := 16 + i * 28
				draw_rect(Rect2(x, 20 + row * 86, 24, 44), Color(0.93, 0.93, 0.92))
				var off := row == 1 and i == 9
				draw_rect(Rect2(x + 6, (44 if off else 28) + row * 86, 12, 14), RED if off else INK)
				draw_rect(Rect2(x + 3, 68 + row * 86, 18, 10), PAPER)
				draw_rect(Rect2(x + 5, 72 + row * 86, 13, 2), INK)

	func _leiter(size: Vector2) -> void:
		_sheet(size, Color(0.9, 0.9, 0.9))
		draw_rect(Rect2(0, 0, size.x, 26), GREEN)
		_text("LEITER 3", Rect2(8, 32, size.x - 16, 36), INK)
		_text("max. 150 kg", Rect2(8, 76, size.x - 16, 32), INK, medium)

	func _frei(size: Vector2) -> void:
		draw_rect(Rect2(Vector2.ZERO, size), GREEN)

	func _besetzt(size: Vector2) -> void:
		draw_rect(Rect2(Vector2.ZERO, size), RED)
