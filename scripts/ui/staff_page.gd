class_name StaffPage
extends VBoxContainer
## Das Personal im Laden: je Aufgabe und Gerät eine Zeile. Jeder Kopf ist einer, der da ist; gelb wartet er, daneben steht worauf.
## Plus stellt ein, Minus entlässt. Ein Klick auf einen Kopf hebt genau diesen heraus: Der Pfeil in einer anderen Zeile teilt ihn dorthin um,
## Minus entlässt ihn. Wer gemeint ist, steht mit Namen unter der Aufgabe, sonst steht dort ihr Lohn. Oben steht, was alle zusammen kosten.

## Einstellen (1) oder entlassen (-1).
signal wanted(id: StringName, way: int)
## Diese Person (ihre Nummer in der Einteilung) wechselt in eine andere Zeile.
signal moved(index: int, to: StringName)
## Genau diese Person geht.
signal dismissed(index: int)
## Einer wartet, weil ihm dieses Gerät fehlt.
signal gear_wanted(kind: StringName)

const SIGNS := {&"kommissionierer": &"tragen", &"stapler": &"stapler", &"bt": &"bt", &"kuehle": &"kuehle"}
const ROLES := {&"fahrer_stapler": &"stapler", &"fahrer_bt": &"bt", &"kuehl_profi": &"kuehle"}
const WAITS := {&"ware": &"einkaeufer", &"geraet": &"bt", &"auftrag": &"auftraege", &"platz": &"fach", &"weg": &"schloss"}
const WAIT_WORDS := {&"ware": "wartet auf Ware", &"geraet": "wartet auf ein Gerät", &"auftrag": "wartet auf Aufträge", &"platz": "wartet auf Platz", &"weg": "kommt nicht durch"}
## Mehr Köpfe passen nicht in die Zeile, dann steht die Zahl da.
const HEADS := 10
## Breite und Höhe eines Kopfs in der niedrigsten Zeile; in höheren wächst er mit.
const HEAD := 24.0
const HEAD_HIGH := 26.0
const HEAD_ZOOM := 1.6
## Die Zeilen teilen sich die Seite, zwischen diesen Höhen.
const LEAST := 60.0
const MOST := 88.0

## Angewählte Zeile und darin die Stelle, von rechts gezählt: 0 ist Plus, dann Minus, Gerät und die Köpfe.
var chosen := 0
var spot := 0
## Wer gerade herausgehoben ist, wie in Staffing.people(); leer, wenn niemand.
var taken := {}
## Was es kostet, diese Person in jene Zeile zu stellen: (Nummer, Zeile) -> Euro.
var price_to := func(_index: int, _to: StringName) -> int: return 0
## Mit Tasten bedient: Dann zeigt ein Rahmen, wo man ist. Die Maus nimmt ihn wieder weg.
var _keys := false
var _money := 0
var _rows: Dictionary[StringName, Row] = {}
var _wages: Label
var _posts: Array[Dictionary] = []
var _people: Array[Dictionary] = []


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
	## Wer in dieser Zeile arbeitet, in der Reihenfolge der Köpfe.
	var people: Array = []
	## Auf diesen Kopf zeigt die Maus oder der Rahmen, -1: auf keinen.
	var hover := -1
	var ringed := -1
	var _wait: Glyph
	## Seit gestern neu und noch niemand eingestellt.
	var _spark := Control.new()
	## Lohn der Zeile oder die gemeinte Person.
	var _about: Label
	var _rings: Dictionary[Button, Panel] = {}

	func _init() -> void:
		var line := Ui.row(self, 14)
		_sign = Glyph.new(&"tragen", 28)
		line.add_child(_sign)
		_spark.mouse_filter = MOUSE_FILTER_IGNORE
		_spark.draw.connect(func() -> void: Ui.spark(_spark, Vector2(-1, -1)))
		_sign.add_child(_spark)
		var words := Ui.column(line, 0)
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		words.custom_minimum_size.x = 290
		_name = Ui.label(words, 18, Ui.TEXT, Ui.BOLD)
		_about = Ui.label(words, Ui.BODY, Ui.MUTED)
		heads.size_flags_horizontal = SIZE_EXPAND_FILL
		heads.custom_minimum_size = Vector2(8 * HEAD, HEAD_HIGH)
		heads.mouse_filter = MOUSE_FILTER_STOP
		heads.draw.connect(_draw_heads)
		heads.mouse_exited.connect(_hover.bind(-1))
		line.add_child(heads)
		_wait = Glyph.new(&"einkaeufer", 22, Ui.ACCENT)
		_wait.mouse_filter = MOUSE_FILTER_STOP
		line.add_child(_wait)
		gear.focus_mode = FOCUS_NONE
		gear.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		gear.size_flags_vertical = SIZE_SHRINK_CENTER
		gear.custom_minimum_size = Vector2(84, 40)
		gear.tooltip_text = "Gerät kaufen"
		Ui.dress(gear, false)
		gear.add_theme_color_override("font_color", Ui.TEXT)
		gear.add_theme_color_override("font_disabled_color", Ui.FAINT)
		line.add_child(gear)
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
		plus.custom_minimum_size = Vector2(140, 40)
		plus.draw.connect(_draw_mover)
		plus.mouse_entered.connect(heads.queue_redraw)
		plus.mouse_exited.connect(heads.queue_redraw)
		# Wen Minus trifft, steht da, bevor man drückt.
		minus.mouse_entered.connect(func() -> void: _hover(-1 if minus.disabled or lifted == 0 else people.size() - 1))
		minus.mouse_exited.connect(_hover.bind(-1))
		for button: Button in [gear, minus, plus]:
			_rings[button] = Ui.ring(button)
		var style := Ui.box(Ui.RAISED, 8, 0, Ui.EDGE)
		style.content_margin_left = 14
		style.content_margin_right = 10
		style.content_margin_top = 8
		style.content_margin_bottom = 8
		add_theme_stylebox_override("panel", style)

	func _hover(at: int) -> void:
		if at != hover:
			hover = at
			heads.queue_redraw()
			_tell()

	## So viel größer als HEAD, damit die Zeile gefüllt ist und alle nebeneinander passen.
	func zoom() -> float:
		return clampf(minf((custom_minimum_size.y - 24.0) / HEAD_HIGH, heads.size.x / (HEAD * maxi(post.most, 1))), 0.8, HEAD_ZOOM)

	## Kopf an dieser Stelle, -1: keiner.
	func head_at(x: float) -> int:
		var at := floori(x / (HEAD * zoom()))
		return at if at >= 0 and at < people.size() and post.most <= HEADS else -1

	## Wo der Rahmen hinkann, von rechts nach links: Knöpfe, dann Köpfe (ihre Stelle).
	func stops() -> Array:
		var result: Array = [plus]
		if not minus.disabled:
			result.append(minus)
		if not gear.disabled:
			result.append(gear)
		if post.most <= HEADS:
			result.append_array(range(people.size() - 1, -1, -1))
		return result

	## Rahmen um diese Stelle, null: um keine.
	func ring(at: Variant) -> void:
		for button in _rings:
			_rings[button].visible = at is Button and at == button
		ringed = at if at is int else people.size() - 1 if at is Button and at == minus and lifted != 0 else -1
		heads.queue_redraw()
		_tell()

	## Wer gemeint ist: der Herausgehobene, sonst der unter Maus oder Rahmen.
	func _tell() -> void:
		var named := {}
		for i in people.size():
			if people[i].get("up", false) or named.is_empty() and i in [hover, ringed]:
				named = people[i]
		_about.visible = post.level == 0
		_about.text = tr("−%s am Tag") % Ui.euro(post.wage * post.count) if post.count > 0 else tr("%s je Person") % Ui.euro(post.wage)
		if named:
			_about.text = named.get("name", "")
			if named.get("idle", false) and WAIT_WORDS.has(named.waits):
				_about.text += "  ·  " + tr(WAIT_WORDS[named.waits])
		Ui.tint(_about, Ui.TEXT if named else Ui.MUTED)

	func show_post(to: Dictionary, money: int, who: Array, lift := -1) -> void:
		post = to
		people = who
		lifted = lift
		var locked: bool = to.level > 0
		_sign.id = SIGNS.get(to.role, &"personal")
		_sign.color = Ui.MUTED if locked else Ui.TEXT
		_spark.visible = to.get("fresh", false)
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
		minus.modulate.a = 0.0 if locked or to.has("fixed") else 1.0
		minus.disabled = to.count == 0 or to.has("fixed")
		var full: bool = to.count >= to.most and not locked
		plus.text = Ui.from_level(tr("ab Stufe %d"), to.level) if locked else tr("Voll") if full else "+  " + Ui.euro(to.price)
		plus.disabled = locked or full or money < to.price
		if lift == 1 and not locked and not full:
			# Kostet der Wechsel einen Aufpreis, steht er dabei.
			var cost: int = to.get("move_price", 0)
			# Davor steht die Person, siehe _draw_mover.
			plus.text = "      →" if cost == 0 else "      →  " + Ui.euro(cost)
			plus.disabled = money < cost
		elif lift >= 0:
			plus.disabled = true
		heads.mouse_default_cursor_shape = CURSOR_POINTING_HAND if to.count > 0 and not to.has("fixed") else CURSOR_ARROW
		heads.queue_redraw()
		plus.queue_redraw()

	## Wer umgeteilt wird, steht auf dem Knopf, der es tut.
	func _draw_mover() -> void:
		if not _takes():
			return
		plus.draw_set_transform(Vector2(12, (plus.size.y - HEAD_HIGH) / 2))
		_figure(plus, 0, Ui.INK if not plus.disabled else Ui.FAINT)
		plus.draw_set_transform(Vector2.ZERO)

	## Der Herausgehobene könnte in diese Zeile.
	func _takes() -> bool:
		return lifted == 1 and post.level == 0 and post.count < post.most

	func _draw_heads() -> void:
		if post.is_empty() or post.level > 0:
			return
		var big := Vector2.ONE * zoom()
		var top := (heads.size.y - HEAD_HIGH * big.y) / 2
		# Zeigt man auf den Knopf, steht die Person schon an ihrem neuen Platz.
		var coming := _takes() and not plus.disabled and (_rings[plus].visible or plus.is_hovered())
		if post.most > HEADS:
			heads.draw_set_transform(Vector2(0, top), 0, big)
			_head(0, Ui.TEXT)
			heads.draw_set_transform(Vector2.ZERO)
			Ui.write(heads, "%d / %d" % [post.count, post.most], Rect2(HEAD * big.x + 6, 0, 120, heads.size.y), HORIZONTAL_ALIGNMENT_LEFT, Ui.BODY, Ui.ACCENT if post.idle > 0 else Ui.TEXT, Ui.font(Ui.BOLD))
			return
		for i: int in post.most:
			var one: Dictionary = people[i] if i < people.size() else {}
			var up: bool = one.get("up", false)
			heads.draw_set_transform(Vector2(0, top - (4 if up else 0)), 0, big)
			# Wer gerade nicht gemeint ist, tritt zurück.
			var faint := 0.45 if lifted == 0 and not up else 1.0
			_head(i * HEAD, Color(Ui.ACCENT, 0.75) if coming and i == post.count else Color(1, 1, 1, 0.14) if i >= post.count else Color(Ui.ACCENT if one.get("idle", false) else Ui.TEXT, faint))
			if up or i == ringed or i == hover and one:
				heads.draw_style_box(Ui.box(Color.TRANSPARENT, 6, 0, Color(1, 1, 1, 1.0 if up or i == ringed else 0.4), 2), Rect2(i * HEAD - 3, -2, HEAD, 30))

	func _head(x: float, color: Color) -> void:
		_figure(heads, x, color)

	func _figure(on: Control, x: float, color: Color) -> void:
		on.draw_circle(Vector2(x + 9, 8), 5.0, color, true, -1.0, true)
		on.draw_style_box(Ui.box(color, 5), Rect2(x + 1, 15, 16, 9))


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


## people: wie Staffing.people(); ohne sie kann man niemanden einzeln wählen.
func refresh(posts: Array[Dictionary], wages: int, money: int, people: Array[Dictionary] = []) -> void:
	_posts = posts
	_people = people
	_money = money
	# Die Nummern wandern, wenn jemand geht oder wechselt: Wer nicht mehr da steht, ist nicht mehr gemeint.
	if taken and not people.any(func(one: Dictionary) -> bool: return one.index == taken.index and one.name == taken.name and one.post == taken.post):
		taken = {}
	_wages.text = tr("−%s am Tag") % Ui.euro(wages)
	# Behält seinen Platz, damit nichts wandert.
	_wages.modulate.a = 1.0 if wages > 0 else 0.0
	chosen = clampi(chosen, 0, maxi(_posts.size() - 1, 0))
	for id in _rows:
		_rows[id].visible = _posts.any(func(post: Dictionary) -> bool: return post.id == id)
	for post in _posts:
		var id: StringName = post.id
		if not _rows.has(id):
			var row := Row.new()
			_rows[id] = row
			add_child(row)
			row.plus.pressed.connect(_add.bind(id))
			row.gear.pressed.connect(func() -> void: gear_wanted.emit(row.post.device))
			row.heads.gui_input.connect(_point.bind(row))
			row.minus.pressed.connect(_remove.bind(id))
	_show()


func _show() -> void:
	# Der Laden gibt die Höhe vor; oben steht noch die Summe.
	var high := clampf((custom_minimum_size.y - 36.0) / maxi(_posts.size(), 1) - 8.0, LEAST, MOST)
	for i in _posts.size():
		var post := _posts[i]
		var row := _rows[post.id]
		row.custom_minimum_size.y = high
		var who := []
		for one in _people:
			if one.post == post.id:
				who.append(one.merged({"up": taken and one.index == taken.index}))
		if taken:
			post.move_price = price_to.call(taken.index, post.id)
		row.show_post(post, _money, who, -1 if taken.is_empty() else int(taken.post != post.id))
		var stops := row.stops()
		row.ring(stops[mini(spot, stops.size() - 1)] if i == chosen and (_keys or Pad.active) else null)


func _point(event: InputEvent, row: Row) -> void:
	if event is InputEventMouseMotion:
		row._hover(row.head_at(event.position.x))
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var at := row.head_at(event.position.x)
		if at >= 0:
			take(row.people[at].index)


func _input(event: InputEvent) -> void:
	if _keys and event is InputEventMouseMotion and is_visible_in_tree():
		_keys = false
		_show()


## Hebt diese Person heraus oder setzt sie zurück.
func take(index: int) -> void:
	var before: int = taken.get("index", -1)
	taken = {}
	for one in _people:
		if one.index == index and index != before:
			taken = one
	# Als Nächstes sucht man die Zeile, in die sie soll: Dort steht der Rahmen gleich auf dem Pfeil.
	spot = 0
	_show()


func _add(id: StringName) -> void:
	if taken and taken.post != id:
		var index: int = taken.index
		taken = {}
		moved.emit(index, id)
	else:
		wanted.emit(id, 1)


func _remove(id: StringName) -> void:
	if taken and taken.post == id:
		var index: int = taken.index
		taken = {}
		dismissed.emit(index)
	else:
		wanted.emit(id, -1)


func rows() -> Array[Row]:
	return _rows.values()


## Pfeile und Steuerkreuz: hoch und runter wählt die Zeile, links und rechts den Kopf oder Knopf darin.
func step(way: Vector2) -> void:
	if _posts.is_empty():
		return
	_keys = true
	if absf(way.y) > 0.5:
		chosen = clampi(chosen + int(signf(way.y)), 0, _posts.size() - 1)
	else:
		var most := _rows[_posts[chosen].id].stops().size() - 1
		spot = clampi(mini(spot, most) - int(signf(way.x)), 0, most)
	_show()


## Enter oder A drückt, was umrahmt ist. In ihrer eigenen Zeile setzt das die herausgehobene Person zurück.
func press() -> void:
	if _posts.is_empty():
		return
	_keys = true
	var row := _rows[_posts[chosen].id]
	var stops := row.stops()
	var at: Variant = stops[mini(spot, stops.size() - 1)]
	if at is int:
		take(row.people[at].index)
	elif at == row.plus and taken and taken.post == row.post.id:
		take(taken.index)
	elif not at.disabled:
		at.pressed.emit()


## Zeile dieser Aufgabe nach vorn holen, siehe FlowChain.
func choose_role(role: StringName) -> void:
	for i in _posts.size():
		if _posts[i].role == role:
			chosen = i
			spot = 0
			return
