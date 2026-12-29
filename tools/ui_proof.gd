extends SceneTree
## Prüfbogen für die optische Mitte: zeichnet jeden Baustein der Oberfläche in allen Zuständen, misst, wie weit die sichtbaren
## Bildpunkte von der Mitte ihrer Fläche weg sind, und legt vergrößerte Bilder mit Fadenkreuz ab.
##   godot --path . --audio-driver Dummy --screen 1 -s res://tools/ui_proof.gd -- <Ordner> [en]
## Gemessen wird, was sich ändert, wenn man das Motiv ausblendet: Hintergrund, Rand und Schatten zählen also nicht mit.
## Senkrecht zählt bei Schrift die Höhe von H und 0, damit g und Ü nichts verschieben. Bei Zeichen zählt
## die Mitte zwischen Umriss und Schwerpunkt.

## Bildpunkte je Oberflächenpunkt: 960x540, 1280x720, 1920x1080, 2560x1440.
const SCALES: Array[float] = [0.75, 1.0, 1.5, 2.0]
const CELL := Vector2(190, 64)
const ACROSS := 6
const ZOOM := 3
## So viel darf es in Oberflächenpunkten daneben liegen, bevor es in der Liste auffällt; ein Bildpunkt ist immer erlaubt.
const SHOUT := 0.8

var _folder := ""
var _studio: SubViewport
var _root: Control
## Womit ein Motiv gemessen wird: Schrift, Zeichen oder nur, ob es auf der senkrechten Achse seiner Fläche steht.
enum {LETTERS, SIGN, AXIS}
## [Name, Fläche, Motiv ausblenden, Motiv auf Versalien stellen, Art]
var _pieces: Array[Array] = []


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	create_timer(120.0).timeout.connect(quit.bind(1))
	_folder = OS.get_cmdline_user_args()[0]
	if "en" in OS.get_cmdline_user_args():
		Settings.change(&"sprache", 1)
	DirAccess.make_dir_recursive_absolute(_folder)
	for scale in SCALES:
		await _proof(scale)
		await _pack_sheet(scale)
	quit()


func _proof(scale: float) -> void:
	_pieces.clear()
	_studio = SubViewport.new()
	_root = Control.new()
	_root.theme = Ui.theme()
	_studio.add_child(_root)
	root.add_child(_studio)
	_studio.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_build()
	var room := Vector2(ACROSS, ceilf(float(_pieces.size()) / ACROSS)) * CELL
	_studio.size = Vector2i(room * scale)
	_studio.size_2d_override = Vector2i(room)
	_studio.size_2d_override_stretch = true
	_root.size = room
	for i in 12:
		await process_frame
	var shown := await _photo()
	var places := _pieces.map(func(piece: Array) -> Rect2: return (piece[1] as Callable).call())
	for piece in _pieces:
		piece[2].call()
	var bare := await _photo()
	for piece in _pieces:
		piece[3].call()
	var capital := await _photo()
	var lines: Array[String] = []
	var sheet := shown.duplicate() as Image
	sheet.resize(sheet.get_width() * ZOOM, sheet.get_height() * ZOOM, Image.INTERPOLATE_NEAREST)
	for i in _pieces.size():
		var cell := Rect2(Vector2(i % ACROSS, i / ACROSS) * CELL, CELL)
		var middle: Vector2 = places[i].get_center()
		var across := _ink(shown, bare, cell, scale, 0.25 if _pieces[i][4] == AXIS else 0.5)
		var along := _ink(capital, bare, cell, scale)
		var off := Vector2(INF, INF)
		if not across.is_empty() and not along.is_empty():
			var kind: int = _pieces[i][4]
			# Zeichen: auf halbem Weg zwischen Umriss und Schwerpunkt, wie in Glyph beschrieben.
			off = ((across.mass + across.box.get_center()) / 2 if kind != LETTERS else Vector2(across.box.get_center().x, along.box.get_center().y)) - middle
			if kind == AXIS:
				off.y = 0.0
		lines.append("%s%-34s  x %+.2f  y %+.2f" % ["! " if maxf(absf(off.x), absf(off.y)) > maxf(SHOUT, 1.01 / scale) else "  ", _pieces[i][0], off.x, off.y])
		_cross(sheet, middle * scale * ZOOM, places[i].size * scale * ZOOM)
	var name := "x%d" % roundi(scale * 100)
	sheet.save_png(_folder.path_join(name + ".png"))
	print("== ", name)
	print("\n".join(lines))
	_studio.queue_free()


func _photo() -> Image:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	return _studio.get_texture().get_image()


## Umriss und Schwerpunkt dessen, was sich zwischen zwei Bildern unterscheidet, in Oberflächenpunkten.
func _ink(with: Image, without: Image, cell: Rect2, scale: float, edge := 0.5) -> Dictionary:
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	var sum := Vector2.ZERO
	var weight := 0.0
	var from := Vector2i(cell.position * scale)
	var to := Vector2i(cell.end * scale)
	for y in range(from.y, mini(to.y, with.get_height())):
		for x in range(from.x, mini(to.x, with.get_width())):
			var a := with.get_pixel(x, y)
			var b := without.get_pixel(x, y)
			var change := absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) + absf(a.a - b.a)
			if change < 0.06:
				continue
			sum += (Vector2(x, y) + Vector2(0.5, 0.5)) * change
			weight += change
			# Halb getroffene Randpunkte zählen nicht als ganzer Rand.
			if change > edge:
				low = low.min(Vector2(x, y))
				high = high.max(Vector2(x + 1, y + 1))
	if weight == 0.0 or low.x == INF:
		return {}
	return {"box": Rect2(low / scale, (high - low) / scale), "mass": sum / weight / scale}


func _cross(on: Image, at: Vector2, size: Vector2) -> void:
	var tint := Color(1.0, 0.1, 0.6)
	for i in range(-int(size.x / 2) - 12, int(size.x / 2) + 12):
		if absi(i) > int(size.x / 2) - 9:
			_dot(on, at + Vector2(i, 0), tint)
	for i in range(-int(size.y / 2) - 12, int(size.y / 2) + 12):
		if absi(i) > int(size.y / 2) - 6:
			_dot(on, at + Vector2(0, i), tint)


func _dot(on: Image, at: Vector2, tint: Color) -> void:
	if Rect2i(0, 0, on.get_width(), on.get_height()).has_point(Vector2i(at)):
		on.set_pixelv(Vector2i(at), tint)


func _slot() -> Control:
	var result := CenterContainer.new()
	var i := _pieces.size()
	result.position = Vector2(i % ACROSS, i / ACROSS) * CELL
	result.size = CELL
	_root.add_child(result)
	return result


func _build() -> void:
	for text: String in ["E", "R", "1", "F1", "Tab", "Umschalt", "≡", "↓", "WASD", "Ä"]:
		for strong: bool in [false, true]:
			var cap := Ui.key(_slot(), text, Ui.SMALL if not strong else Ui.BODY, strong)
			cap.text = text
			var plain := cap.custom_minimum_size
			# Pfeile und Striche sitzen nach ihrer eigenen Form, alles andere nach der Höhe eines H.
			_pieces.append(["Taste %s%s" % [text, " aktiv" if strong else ""], func() -> Rect2:
				return Rect2(cap.global_position, cap.face().size), func() -> void:
				cap.text = ""
				cap.custom_minimum_size = plain, func() -> void:
				cap.text = text if text.unicode_at(0) >= Ui.ARROWS else "H"
				cap.custom_minimum_size = plain, LETTERS])
	for text: String in ["Weiter", "Einstellungen gj", "1.234.567 €", "3 → 4"]:
		for state: String in ["normal", "hover", "pressed", "disabled"]:
			_button("Knopf %s %s" % [text, state], text, state, -1)
	for state: String in ["normal", "hover", "pressed"]:
		_button("Knopf stark %s" % state, "Kaufen", state, 1)
		_button("Knopf schwach %s" % state, "900 €", state, 0)
	for number: String in ["1", "5", "12", "88", "100"]:
		for id: StringName in [&"stufe"]:
			var badge := Glyph.new(id, 34)
			badge.text = number
			_slot().add_child(badge)
			_pieces.append(["Abzeichen " + number, badge.get_global_rect, func() -> void: badge.text = "", func() -> void: badge.text = "H" if number.length() < 3 else "HHH", LETTERS])
	for title: String in ["Neuer Auftrag #9", "Ton an", "1/3"]:
		var pill := Ui.panel(_slot(), Ui.glass(8))
		var words := Ui.label(pill, Ui.BODY)
		words.text = title
		_label("Fläche " + title, words, pill.get_global_rect)
	var tip := Ui.panel(_slot(), _root.theme.get_stylebox("panel", "TooltipPanel"))
	var told := Ui.label(tip, Ui.BODY)
	told.text = "Warenkunde"
	_label("Tooltip", told, tip.get_global_rect)
	var headed := Ui.panel(_slot(), Ui.box(Ui.RAISED, 6, 8))
	_label("Überschrift", Ui.caption(headed, "Packen"), headed.get_global_rect)
	for size: int in [Ui.TINY, Ui.SMALL, Ui.BODY, Ui.TITLE, Ui.HERO]:
		var shown := ["%d Übung" % size]
		var board := Control.new()
		board.custom_minimum_size = Vector2(160, 40)
		board.draw.connect(func() -> void:
			board.draw_rect(Rect2(Vector2.ZERO, board.size), Ui.RAISED)
			Ui.write(board, shown[0], Rect2(Vector2.ZERO, board.size), HORIZONTAL_ALIGNMENT_CENTER, size, Ui.TEXT))
		_slot().add_child(board)
		_pieces.append(["Gezeichnet %d" % size, board.get_global_rect, func() -> void:
			shown[0] = ""
			board.queue_redraw(), func() -> void:
			shown[0] = "H"
			board.queue_redraw(), LETTERS])
	_screens()
	_packing()
	for id in _signs():
		var plate := Ui.panel(_slot(), Ui.box(Ui.RAISED, 6, 8, Ui.EDGE))
		var glyph := Glyph.new(id, 32)
		plate.add_child(glyph)
		_pieces.append(["Zeichen " + id, plate.get_global_rect, func() -> void: glyph.self_modulate.a = 0.0, func() -> void: glyph.self_modulate.a = 1.0, SIGN])


## Bausteine fürs Stapeln, noch ohne Platz im Spiel.
func _packing() -> void:
	for state in 3:
		var stand := PackSigns.Stand.new()
		stand.show_state(state)
		_slot().add_child(stand)
		_plate("Stand %d" % state, stand)
	for fruit: bool in [true, false]:
		var kind := PackSigns.Kind.new()
		kind.show_kind(fruit)
		_slot().add_child(kind)
		_plate("Art %s" % ("Obst" if fruit else "Regalware"), kind)


func _plate(name: String, plate: PackSigns.Plate) -> void:
	_pieces.append([name, plate.get_global_rect, func() -> void: plate.glyph.self_modulate.a = 0.0,
			func() -> void: plate.glyph.self_modulate.a = 1.0, SIGN])


## Alle Bausteine fürs Stapeln nebeneinander in jeder Größe, zum Ansehen.
func _pack_sheet(scale: float) -> void:
	var studio := SubViewport.new()
	studio.size = Vector2i(Vector2(900, 330) * scale)
	studio.size_2d_override = Vector2i(900, 330)
	studio.size_2d_override_stretch = true
	studio.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(studio)
	var back := ColorRect.new()
	back.color = Color(0.4, 0.42, 0.45)
	back.size = Vector2(900, 330)
	back.theme = Ui.theme()
	studio.add_child(back)
	var pictures := Pictures.new()
	root.add_child(pictures)
	var lines := Ui.column(back, 14)
	lines.position = Vector2(16, 16)
	var top := Ui.row(lines, 14)
	for state in 3:
		var stand := PackSigns.Stand.new()
		stand.show_state(state)
		top.add_child(stand)
	for fruit: bool in [true, false]:
		var kind := PackSigns.Kind.new()
		kind.show_kind(fruit)
		top.add_child(kind)
	for height: float in [0.0, 0.14, 1.11, 1.8, 1.94, 2.12]:
		var gauge := PackSigns.Height.new()
		gauge.show_height(height)
		top.add_child(gauge)
	var bottom := Ui.row(lines, 14)
	var goods: Array = Goods.CATALOG.keys()
	for counts: Array in [[1], [6, 12], [12, 4, 100]]:
		var next := PackSigns.Next.new()
		next.show_packs(range(counts.size()).map(func(i: int) -> Dictionary:
			return {"picture": pictures.goods[goods[i]], "count": counts[i], "fragile": i != 1}))
		bottom.add_child(next)
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	studio.get_texture().get_image().save_png(_folder.path_join("stapeln_x%d.png" % roundi(scale * 100)))
	studio.queue_free()
	pictures.queue_free()


## Bildschirm am Fahrrad mit Zeichen über der Zahl, einmal ganz und einmal ohne das Zeichen.
func _screens() -> void:
	for words: String in ["8 m", "128 m"]:
		for part in 2:
			var phone := VehicleScreen.create(Vector2(0.15, 0.085), 0.06)
			var holder := SubViewportContainer.new()
			var stage := SubViewport.new()
			stage.own_world_3d = true
			stage.transparent_bg = true
			stage.size = Vector2i(180, 60)
			var camera := Camera3D.new()
			camera.projection = Camera3D.PROJECTION_ORTHOGONAL
			camera.size = 0.09
			camera.position.z = 0.2
			stage.add_child(camera)
			stage.add_child(phone)
			holder.add_child(stage)
			_slot().add_child(holder)
			phone.show_page({"sign": &"bt", "big": words})
			var shown: Node3D = phone._big if part == 1 else phone._sign
			var axis := (phone._left + 0.075 - VehicleScreen.MARGIN) / 2 * 60 / 0.09
			_pieces.append(["Bildschirm %s %s" % [words, "Zahl" if part == 1 else "Zeichen"], func() -> Rect2:
				return Rect2(holder.global_position + Vector2(axis, 0), holder.size), shown.hide, shown.show, AXIS])


func _signs() -> Array:
	var found := []
	for line in (load("res://scripts/ui/glyph.gd") as GDScript).source_code.split("\n"):
		if line.begins_with("\t\t&\""):
			for hit in RegEx.create_from_string("&\"(\\w+)\"").search_all(line):
				found.append(StringName(hit.get_string(1)))
	return found


func _label(name: String, label: Label, area: Callable) -> void:
	var color := label.get_theme_color("font_color")
	_pieces.append([name, area, func() -> void:
		label.custom_minimum_size = label.size
		label.add_theme_color_override("font_color", Color.TRANSPARENT),
		func() -> void:
			label.text = "H"
			label.add_theme_color_override("font_color", color), LETTERS])


func _button(name: String, text: String, state: String, strong: int) -> void:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(150, 40)
	_slot().add_child(button)
	if strong >= 0:
		Ui.dress(button, strong == 1)
	button.add_theme_stylebox_override("normal", button.get_theme_stylebox(state))
	button.disabled = state == "disabled"
	_pieces.append([name, button.get_global_rect, func() -> void: button.text = "", func() -> void: button.text = "H", LETTERS])
