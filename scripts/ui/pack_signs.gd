class_name PackSigns
extends Object
## Bausteine fürs Stapeln, ohne Worte: Stand des Stapels, Füllhöhe, nächste Packungen, Art des Auftrags.
## Sie kennen das Packen nicht, man gibt ihnen nur Werte. Zu sehen sind sie im Prüfbogen (tools/ui_proof.gd).
##   var stand := PackSigns.Stand.new();  stand.show_state(Stack.SHAKY)
##   var gauge := PackSigns.Height.new(); gauge.show_height(1.42)
##   var next := PackSigns.Next.new();    next.show_packs([{"picture": bild, "count": 6, "fragile": true}])
##   var kind := PackSigns.Kind.new();    kind.show_kind(true)

## Zielhöhe einer gepackten Palette, in Metern ab Boden.
const TARGET := Vector2(1.8, 2.0)
## Bis hier reicht die Skala.
const TOP := 2.2


## Plakette mit einem Zeichen, immer gleich groß. Der Rand trägt die Farbe mit, damit sie auch im Augenwinkel wirkt.
class Plate extends PanelContainer:
	const SIZE := Vector2(48, 48)
	var glyph: Glyph

	func _init(id: StringName, tint: Color) -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		custom_minimum_size = SIZE
		size_flags_vertical = SIZE_SHRINK_CENTER
		size_flags_horizontal = SIZE_SHRINK_CENTER
		glyph = Glyph.new(id, 30, tint)
		glyph.size_flags_horizontal = SIZE_SHRINK_CENTER
		add_child(glyph)
		_dress(id, tint)

	func _dress(id: StringName, tint: Color) -> void:
		glyph.id = id
		glyph.color = tint
		add_theme_stylebox_override("panel", Ui.glass(6, Color(tint, 0.8)))


## Stabil, wackelig, kippt. Die Zahlen sind dieselben wie Stack.GOOD, SHAKY und BAD.
class Stand extends Plate:
	const LOOKS: Array[Array] = [[&"stabil", Ui.MONEY], [&"wackelig", Ui.ACCENT], [&"kippt", Ui.BAD]]
	var _state := 0

	func _init() -> void:
		super(LOOKS[0][0], LOOKS[0][1])

	## Verschlechtert sich der Stand, zuckt die Plakette einmal.
	func show_state(state: int) -> void:
		if state == _state:
			return
		var worse := state > _state
		_state = state
		_dress(LOOKS[state][0], LOOKS[state][1])
		if worse and is_inside_tree():
			pivot_offset = size / 2
			create_tween().tween_property(self, "scale", Vector2.ONE, 0.3).from(Vector2.ONE * 1.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Obst wird sortenrein aus Bodenreihen geholt, Regalware gestapelt.
class Kind extends Plate:
	func _init() -> void:
		super(&"obst", Ui.MONEY)

	func show_kind(fruit: bool) -> void:
		_dress(&"obst" if fruit else &"regalware", Ui.MONEY if fruit else Ui.ACCENT)


## Füllhöhe: Säule mit grünem Zielfeld, darunter die Zahl in Metern.
class Height extends PanelContainer:
	const COLUMN := Vector2(18, 96)
	const TEXT_HIGH := 22.0
	var _height := 0.0
	var _board := Control.new()

	func _init() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		add_theme_stylebox_override("panel", Ui.glass(8))
		size_flags_vertical = SIZE_SHRINK_CENTER
		size_flags_horizontal = SIZE_SHRINK_CENTER
		# Breit genug für jede Zahl, sonst zappelt die Anzeige beim Stapeln.
		_board.custom_minimum_size = Vector2(ceilf(Ui.width("0,00 m", Ui.SMALL, Ui.font(Ui.BOLD))) + 2.0, COLUMN.y + TEXT_HIGH)
		_board.mouse_filter = MOUSE_FILTER_IGNORE
		_board.draw.connect(_paint)
		add_child(_board)

	func show_height(meters: float) -> void:
		meters = snappedf(meters, 0.01)
		if meters != _height:
			_height = meters
			_board.queue_redraw()

	func color() -> Color:
		return Ui.TEXT if _height < TARGET.x else Ui.MONEY if _height <= TARGET.y else Ui.BAD

	func _paint() -> void:
		var column := Rect2(Vector2((_board.size.x - COLUMN.x) / 2, 0), COLUMN)
		_board.draw_style_box(Ui.box(Color(1, 1, 1, 0.12), 4), column)
		var full := COLUMN.y * clampf(_height / TOP, 0.0, 1.0)
		if full > 1.0:
			_board.draw_style_box(Ui.box(color(), 4 if full > 8.0 else 0), Rect2(column.position.x, column.end.y - full, COLUMN.x, full))
		# Zwei Striche rahmen die Zielhöhe, breiter als die Säule, damit sie auch vor der Füllung stehen.
		for edge: float in [TARGET.x, TARGET.y]:
			var y := column.end.y - COLUMN.y * edge / TOP - 1
			_board.draw_rect(Rect2(column.position.x - 5, y, COLUMN.x + 10, 2), Ui.MONEY)
			if _height > edge:
				_board.draw_rect(Rect2(column.position.x, y, COLUMN.x, 2), Ui.INK)
		Ui.write(_board, Words.decimal(_height, 2) + " m", Rect2(0, COLUMN.y + 6, _board.size.x, TEXT_HIGH - 6),
				HORIZONTAL_ALIGNMENT_CENTER, Ui.SMALL, color(), Ui.font(Ui.BOLD))


## Was als Nächstes auf die Palette kommt: vorn groß, dahinter kleiner. Zerbrechliches trägt das Glas.
class Next extends PanelContainer:
	const MOST := 3
	const BIG := 48.0
	const SMALL := 32.0
	var _row: HBoxContainer

	func _init() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		add_theme_stylebox_override("panel", Ui.glass(8))
		size_flags_vertical = SIZE_SHRINK_CENTER
		size_flags_horizontal = SIZE_SHRINK_CENTER
		_row = Ui.row(self, 10)

	## packs: [{picture: Texture2D, count: int, fragile: bool}], vorn das Nächste.
	func show_packs(packs: Array) -> void:
		for old in _row.get_children():
			_row.remove_child(old)
			old.queue_free()
		for i in mini(packs.size(), MOST):
			var pack: Dictionary = packs[i]
			var side := BIG if i == 0 else SMALL
			var lines := Ui.column(_row, 3)
			lines.alignment = BoxContainer.ALIGNMENT_CENTER
			var picture := TextureRect.new()
			picture.texture = pack.picture
			picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			picture.custom_minimum_size = Vector2(side, BIG)
			picture.size_flags_horizontal = SIZE_SHRINK_CENTER
			picture.modulate.a = 1.0 if i == 0 else 0.75
			lines.add_child(picture)
			# Zahl und Glas sind eine Gruppe unter dem Bild.
			var below := Ui.row(lines, 3)
			below.alignment = BoxContainer.ALIGNMENT_CENTER
			if pack.get("fragile", false):
				below.add_child(Glyph.new(&"zerbrechlich", 16, Ui.TEXT))
			var count := Ui.label(below, Ui.SMALL, Ui.TEXT if i == 0 else Ui.MUTED, Ui.BOLD)
			count.text = "%d×" % pack.count
