class_name StaffPage
extends VBoxContainer
## Das Personal im Laden: je Aufgabe und Gerät eine Zeile. Jeder Kopf ist einer, der da ist; gelb wartet er, daneben steht worauf.
## Plus stellt ein, Minus entlässt. Ein Klick auf die Köpfe hebt einen heraus, der Pfeil in einer anderen Zeile teilt ihn dorthin um. Oben steht, was alle zusammen kosten.

## Einstellen (1) oder entlassen (-1).
signal wanted(id: StringName, way: int)
## Einer wechselt von einer Zeile in eine andere.
signal moved(from: StringName, to: StringName)
## Einer wartet, weil ihm dieses Gerät fehlt.
signal gear_wanted(kind: StringName)

const SIGNS := {&"kommissionierer": &"tragen", &"stapler": &"stapler", &"bt": &"bt", &"kuehle": &"kuehle"}
const ROLES := {&"fahrer_stapler": &"stapler", &"fahrer_bt": &"bt", &"kuehl_profi": &"kuehle"}
const WAITS := {&"ware": &"einkaeufer", &"geraet": &"bt", &"auftrag": &"auftraege", &"platz": &"fach", &"weg": &"schloss"}
const WAIT_WORDS := {&"ware": "wartet auf Ware", &"geraet": "wartet auf ein Gerät", &"auftrag": "wartet auf Aufträge", &"platz": "wartet auf Platz", &"weg": "kommt nicht durch"}
## Mehr Köpfe passen nicht in die Zeile, dann steht die Zahl da.
const HEADS := 10

var chosen := 0
## Aus dieser Zeile ist gerade einer herausgehoben.
var taken := &""
var _money := 0
var _rows: Dictionary[StringName, Row] = {}
var _wages: Label
var _posts: Array[Dictionary] = []


class Row extends PanelContainer:
	var plus := Button.new()
	## Fehlendes Gerät kaufen. Behält seinen Platz, auch wenn es nichts zu kaufen gibt.
	var gear := Button.new()
	var minus := Button.new()
	var post := {}
	var _sign: Glyph
	var _name: Label
	var heads := Control.new()
	## Einer ist herausgehoben: von hier (0), er könnte hierher (1), oder es ist niemand unterwegs (-1).
	var lifted := -1
	var _wait: Glyph
	var _wage: Label
	var _on := false

	func _init() -> void:
		var line := Ui.row(self, 14)
		_sign = Glyph.new(&"tragen", 28)
		line.add_child(_sign)
		_name = Ui.label(line, Ui.BODY, Ui.TEXT, Ui.BOLD)
		_name.custom_minimum_size.x = 260
		heads.size_flags_horizontal = SIZE_EXPAND_FILL
		heads.custom_minimum_size = Vector2(HEADS * 24, 26)
		heads.size_flags_vertical = SIZE_SHRINK_CENTER
		heads.mouse_filter = MOUSE_FILTER_STOP
		heads.draw.connect(_draw_heads)
		line.add_child(heads)
		_wait = Glyph.new(&"einkaeufer", 22, Ui.ACCENT)
		_wait.mouse_filter = MOUSE_FILTER_STOP
		line.add_child(_wait)
		gear.focus_mode = FOCUS_NONE
		gear.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		gear.size_flags_vertical = SIZE_SHRINK_CENTER
		gear.custom_minimum_size = Vector2(96, 40)
		gear.tooltip_text = "Gerät kaufen"
		Ui.dress(gear, false)
		gear.add_theme_color_override("font_color", Ui.TEXT)
		gear.add_theme_color_override("font_disabled_color", Ui.FAINT)
		line.add_child(gear)
		_wage = Ui.label(line, Ui.BODY, Ui.MUTED)
		_wage.custom_minimum_size.x = 100
		_wage.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		for button: Button in [minus, plus]:
			button.focus_mode = FOCUS_NONE
			button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
			button.size_flags_vertical = SIZE_SHRINK_CENTER
			Ui.dress(button, button == plus)
			line.add_child(button)
		minus.custom_minimum_size = Vector2(40, 40)
		minus.text = "−"
		minus.add_theme_color_override("font_color", Ui.TEXT)
		minus.add_theme_color_override("font_disabled_color", Ui.FAINT)
		plus.custom_minimum_size = Vector2(130, 40)

	func show_post(to: Dictionary, money: int, on: bool, lift := -1) -> void:
		post = to
		lifted = lift
		var locked: bool = to.level > 0
		_sign.id = SIGNS.get(to.role, &"personal")
		_sign.color = Ui.MUTED if locked else Ui.TEXT
		_name.text = to.name
		Ui.tint(_name, Ui.MUTED if locked else Ui.TEXT)
		_wait.modulate.a = 1.0 if to.idle > 0 and WAITS.has(to.waits) else 0.0
		# Fehlt ein Gerät, steht dort genau dieses.
		_wait.id = &"stapler" if to.waits == &"geraet" and to.role == &"stapler" else WAITS.get(to.waits, &"einkaeufer")
		_wait.tooltip_text = WAIT_WORDS.get(to.waits, "")
		var lacking: bool = to.idle > 0 and to.waits == &"geraet" and to.has("gear_price")
		gear.modulate.a = 1.0 if lacking else 0.0
		gear.mouse_filter = MOUSE_FILTER_STOP if lacking else MOUSE_FILTER_IGNORE
		gear.text = Ui.euro(to.gear_price) if lacking else ""
		gear.disabled = not lacking or money < to.gear_price
		_wage.text = "−" + Ui.euro(to.wage)
		_wage.tooltip_text = "Lohn am Tag"
		_wage.modulate.a = 0.0 if locked else 1.0
		minus.modulate.a = 0.0 if locked or to.has("fixed") else 1.0
		minus.disabled = to.count == 0 or to.has("fixed")
		var full: bool = to.count >= to.most and not locked
		plus.text = tr("Stufe %d") % to.level if locked else tr("Voll") if full else "+  " + Ui.euro(to.price)
		plus.disabled = locked or full or money < to.price
		if lift == 1 and not locked and not full:
			# Kostet der Wechsel einen Aufpreis, steht er dabei.
			var cost: int = to.get("move_price", 0)
			plus.text = "→" if cost == 0 else "→  " + Ui.euro(cost)
			plus.disabled = money < cost
		elif lift >= 0:
			plus.disabled = true
		heads.mouse_default_cursor_shape = CURSOR_POINTING_HAND if to.count > 0 and not to.has("fixed") else CURSOR_ARROW
		if on != _on or not has_theme_stylebox_override("panel"):
			_on = on
			var style := Ui.box(Ui.RAISED, 8, 0, Color.WHITE if on else Ui.EDGE)
			style.content_margin_left = 14
			style.content_margin_right = 10
			style.content_margin_top = 8
			style.content_margin_bottom = 8
			add_theme_stylebox_override("panel", style)
		heads.queue_redraw()

	func _draw_heads() -> void:
		if post.is_empty() or post.level > 0:
			return
		if post.most > HEADS:
			_head(0, Ui.TEXT)
			Ui.write(heads, "%d / %d" % [post.count, post.most], Rect2(26, 0, 120, 26), HORIZONTAL_ALIGNMENT_LEFT, Ui.BODY, Ui.ACCENT if post.idle > 0 else Ui.TEXT, Ui.font(Ui.BOLD))
			return
		for i: int in post.most:
			var up: bool = lifted == 0 and i == post.count - 1
			heads.draw_set_transform(Vector2(0, -4 if up else 0))
			_head(i * 24, Color.WHITE if up else Color(1, 1, 1, 0.14) if i >= post.count else Ui.ACCENT if i >= post.count - post.idle else Ui.TEXT)

	func _head(x: float, color: Color) -> void:
		heads.draw_circle(Vector2(x + 9, 8), 5.0, color, true, -1.0, true)
		heads.draw_style_box(Ui.box(color, 5), Rect2(x + 1, 15, 16, 9))


func _init() -> void:
	add_theme_constant_override("separation", 8)
	var head := Ui.row(self, 8)
	Ui.spring(head)
	_wages = Ui.label(head, Ui.TITLE, Ui.TEXT, Ui.BOLD)


## Führt das Spiel eine Einteilung (game.staff), gilt sie. Sonst je Rolle, was man eingestellt hat; entlassen geht dann nicht.
static func posts_of(game: Game) -> Array[Dictionary]:
	var staff := FlowChain.part(game, "staff")
	if staff:
		var posts: Array[Dictionary] = staff.posts()
		for post in posts:
			if post.waits == &"geraet":
				post.gear_price = staff.price_of_gear(post.device)
		return posts
	var result: Array[Dictionary] = []
	var progress := game.progress
	for id: StringName in Balance.ROLES:
		var role: Dictionary = Balance.ROLES[id]
		result.append({"id": id, "name": role.name, "role": ROLES.get(id, &"kommissionierer"), "count": progress.count(id), "most": role.max, "price": progress.price(id),
				"wage": progress.wage(id), "idle": 0, "waits": &"", "level": 0 if progress.is_unlocked(id) else progress.needed(id), "fixed": true})
	return result


func refresh(posts: Array[Dictionary], wages: int, money: int) -> void:
	_posts = posts
	_money = money
	if not posts.any(func(post: Dictionary) -> bool: return post.id == taken and post.count > 0):
		taken = &""
	_price_moves()
	_wages.text = tr("−%s am Tag") % Ui.euro(wages)
	# Behält seinen Platz, damit nichts wandert.
	_wages.modulate.a = 1.0 if wages > 0 else 0.0
	chosen = clampi(chosen, 0, maxi(_posts.size() - 1, 0))
	for id in _rows:
		_rows[id].visible = _posts.any(func(post: Dictionary) -> bool: return post.id == id)
	for i in _posts.size():
		var id: StringName = _posts[i].id
		if not _rows.has(id):
			var row := Row.new()
			_rows[id] = row
			add_child(row)
			row.plus.pressed.connect(_add.bind(id))
			row.gear.pressed.connect(func() -> void: gear_wanted.emit(row.post.device))
			row.heads.gui_input.connect(func(event: InputEvent) -> void:
				if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
					take(id))
			row.minus.pressed.connect(func() -> void: wanted.emit(id, -1))
		_rows[id].show_post(_posts[i], money, i == chosen and Pad.active, -1 if taken == &"" else int(taken != id))


## Hebt einen aus dieser Zeile heraus oder setzt ihn zurück.
func take(id: StringName) -> void:
	for post in _posts:
		if post.id == id and post.count > 0 and not post.has("fixed"):
			taken = &"" if taken == id else id
			_price_moves()
			for i in _posts.size():
				_rows[_posts[i].id].show_post(_posts[i], _money, i == chosen and Pad.active, -1 if taken == &"" else int(taken != _posts[i].id))


## Was das Umteilen kostet, hängt davon ab, wen man herausgehoben hat: Die Einteilung nennt den Preis je Herkunft.
func _price_moves() -> void:
	for post in _posts:
		if taken != &"" and post.has("move_prices"):
			post.move_price = post.move_prices.get(taken, 0)


func _add(id: StringName) -> void:
	if taken and taken != id:
		var from := taken
		taken = &""
		moved.emit(from, id)
	else:
		wanted.emit(id, 1)


func rows() -> Array[Row]:
	return _rows.values()


## Pfeile und Steuerkreuz: hoch und runter wählt die Zeile, links hebt einen heraus.
func step(way: Vector2) -> void:
	if absf(way.y) > 0.5:
		chosen = clampi(chosen + int(signf(way.y)), 0, _posts.size() - 1)
	elif way.x < 0.0 and _posts:
		take(_posts[chosen].id)
	else:
		press()


## Enter, A oder rechts: einstellen, den Herausgehobenen hierher umteilen oder, in seiner eigenen Zeile, entlassen.
func press() -> void:
	if _posts.is_empty():
		return
	var row := _rows[_posts[chosen].id]
	var button := row.minus if taken == _posts[chosen].id else row.plus if row.gear.disabled else row.gear
	if not button.disabled:
		button.pressed.emit()


## Zeile dieser Aufgabe nach vorn holen, siehe FlowChain.
func choose_role(role: StringName) -> void:
	for i in _posts.size():
		if _posts[i].role == role:
			chosen = i
			return
