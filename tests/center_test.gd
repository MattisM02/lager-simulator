extends TestCase
## Optische Mitte der Bausteine, gerechnet aus Schrift und Form. Gemessen an echten Bildpunkten: tools/ui_proof.gd.


func test_every_sign_sits_in_its_optical_middle() -> void:
	var ids := {}
	for line in (load("res://scripts/ui/glyph.gd") as GDScript).source_code.split("\n"):
		if line.begins_with("\t\t&\""):
			for hit in RegEx.create_from_string("&\"(\\w+)\"").search_all(line):
				ids[StringName(hit.get_string(1))] = true
	check(ids.size() > 40, "Nur %d Zeichen gefunden" % ids.size())
	for id: StringName in ids:
		var glyph := Glyph.new(id, 32)
		var shape := glyph.seen()
		check(shape.size.x > 0.3 and shape.size.y > 0.3, "%s ist leer oder winzig: %s" % [id, shape])
		check(Rect2(0, 0, 1, 1).grow(Glyph.SPILL + 0.001).encloses(shape), "%s ragt aus seinem Feld: %s" % [id, shape])
		if not id in Glyph.STILL:
			glyph._shift = Vector2.ZERO
			glyph._to_middle()
			var mass := Vector2(glyph._mass.x, glyph._mass.y) / glyph._mass.z + Glyph._shifts[id]
			var off := (mass + shape.get_center()) / 2 - Vector2(0.5, 0.5)
			check(maxf(absf(off.x), absf(off.y)) < 0.025, "%s sitzt %.3f, %.3f neben der Mitte" % [id, off.x, off.y])
		glyph.free()


func test_letters_sit_in_the_middle_of_their_line() -> void:
	for face: FontVariation in [Ui.font(), Ui.font(Ui.BOLD), Ui.sign_font(), Ui.caption_font()]:
		var high := face.base_font.get_ascent(1000) + face.base_font.get_descent(1000)
		var base := face.base_font.get_ascent(1000) + face.baseline_offset * high
		check(absf(base - Ui.CAPS * 500 - high / 2) < 5.0, "Versalien liegen %.1f ‰ neben der Zeilenmitte" % (base - Ui.CAPS * 500 - high / 2))
	for size: int in [Ui.TINY, Ui.SMALL, Ui.BODY, Ui.TITLE, Ui.HERO]:
		var plain := Ui.font().get_string_size("3 4", HORIZONTAL_ALIGNMENT_LEFT, -1, size).y
		check(is_equal_approx(Ui.font().get_string_size("3 → 4", HORIZONTAL_ALIGNMENT_LEFT, -1, size).y, plain), "Ein Pfeil macht die Zeile bei %d höher" % size)
	# Die Annahme dahinter: So hoch sind Versalien und Ziffern wirklich.
	for letter: String in ["H", "E", "1", "5"]:
		var seen := Ui.ink(letter)
		check(absf(seen.size.y - Ui.CAPS) < 0.03 and absf(seen.end.y) < 0.02, "%s: %s" % [letter, seen])


func test_key_caps_keep_their_height_whatever_they_say() -> void:
	var cap := KeyCap.new("E")
	add_child(cap)
	var high := cap.custom_minimum_size.y
	for text: String in ["1", "Umschalt", "↓", "≡", "Ä", "Maus 4"]:
		cap.text = text
		check(cap.custom_minimum_size.y == high, "%s ändert die Höhe" % text)
		check(cap.custom_minimum_size.x >= Ui.ink(text).size.x * Ui.SMALL + 8, "%s passt nicht auf die Taste" % text)
	check(cap.face().end.y == cap.size.y - KeyCap.FOOT, "Der Fuß zählt zur Fläche")


func test_screens_center_what_they_show() -> void:
	for size: Vector2 in [Vector2(0.105, 0.14), Vector2(0.15, 0.085)]:
		var screen := VehicleScreen.create(size)
		add_child(screen)
		for page: Dictionary in [{"sign": &"kiste", "bar": 0.5}, {"sign": &"bt", "big": "8 m"}]:
			screen.show_page(page)
			var seen := screen._sign.seen()
			var top := screen._sign.position.y + screen._sign.side() * (0.5 - seen.position.y)
			var bottom := size.y / 2 - VehicleScreen.BAR - screen._drop(page, []) if page.has("bar") else screen._big.position.y - VehicleScreen.SIGN_BIG * 0.4
			if page.has("big"):
				check(is_equal_approx(screen._sign.position.x, screen._big.position.x) and absf(screen._big.get_aabb().get_center().x) < 0.002, "Zeichen und Zahl stehen nicht auf einer Achse")
			check(absf(top + bottom) < 0.006, "%s: oben %.3f, unten %.3f" % [page, top, bottom])
