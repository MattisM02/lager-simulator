class_name DeskScreens
extends Node3D
## Inhalt der beiden Bildschirme im Leitstand: links der Verdienst, rechts die offenen Aufträge.
## Die Gehäuse baut die Halle.

## Mitte des linken Bildschirms, vom Leitstand an der Nordwand aus.
const AT := Vector3(-1.93, 1.641, 0.284)
const PITCH := 1.2
const TILT := -6.0
## Alle Maße unten gelten für einen 0,76 m breiten Bildschirm, gebaut ist er größer.
const SCALE := 1.45
const EDGE := 0.35
const ROWS := 5
const PHONE := Vector3(-0.42, 1.11, 0.5)
## Weiter weg ist nichts mehr zu lesen.
const SIGHT := 22.0
const TRACK := 0.22
const CHART := 0.15
const SKY := Color(0.36, 0.64, 1.0)
const AMBER := Color(1.0, 0.68, 0.16)
const GREEN := Color(0.32, 0.92, 0.5)
const RED := Color(1.0, 0.32, 0.26)
const PALE := Color(0.62, 0.68, 0.78)
const WHITE := Color(0.94, 0.96, 1.0)

var _game: Game
var _income: Label3D
var _count: Label3D
var _bars: Array[MeshInstance3D] = []
var _rows: Array[Dictionary] = []
var _timer := 0.0
var _mesh := QuadMesh.new()
var _paints := {}
var _lamp: MeshInstance3D
var _phone_text: Label3D


func _init(game: Game) -> void:
	name = "DeskScreens"
	_game = game


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var left := _screen(0)
	_text(left, "VERDIENST JE MINUTE", Vector2(-EDGE, 0.185), Lettering.SCREEN, PALE)
	_income = _text(left, "", Vector2(-EDGE, 0.115), Lettering.NOTICE, GREEN)
	_text(left, "Letzte 4 Minuten", Vector2(EDGE, 0.185), Lettering.SCREEN, PALE, HORIZONTAL_ALIGNMENT_RIGHT)
	_bar(left, Vector2(-EDGE, -0.2), Vector2(EDGE * 2, 0.003), PALE)
	for i in Report.BARS:
		_bars.append(_bar(left, Vector2.ZERO, Vector2.ONE, SKY))
	var right := _screen(1)
	_text(right, "OFFENE AUFTRÄGE", Vector2(-EDGE, 0.185), Lettering.SCREEN, PALE)
	_count = _text(right, "", Vector2(EDGE, 0.185), Lettering.SCREEN, WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
	for i in ROWS:
		var y := 0.118 - i * 0.07
		var row := Node3D.new()
		right.add_child(row)
		_bar(row, Vector2(-0.09, y - 0.011), Vector2(TRACK, 0.022), Color(0.1, 0.14, 0.22), -0.001)
		_rows.append({
			"node": row,
			"number": _text(row, "", Vector2(-EDGE, y), Lettering.SCREEN, WHITE),
			"lane": _text(row, "", Vector2(-0.215, y), Lettering.SCREEN, PALE),
			"bar": _bar(row, Vector2(-0.09, y - 0.011), Vector2(TRACK, 0.022), GREEN),
			"pay": _text(row, "", Vector2(EDGE, y), Lettering.SCREEN, GREEN, HORIZONTAL_ALIGNMENT_RIGHT),
		})
	_build_phone()
	refresh()


func _process(delta: float) -> void:
	visible = global_position.distance_squared_to(_game.player.rig.camera.global_position) < SIGHT * SIGHT
	_timer -= delta
	if visible and _timer <= 0.0:
		_timer = 0.25
		refresh()
		_point_out()


## Telefon rechts neben der Tastatur. Die Leuchte sagt schon von Weitem, ob die Leitung frei ist.
func _build_phone() -> void:
	var dark := Geo.material(Color(0.035, 0.037, 0.042), 0.45)
	var gray := Geo.material(Color(0.62, 0.64, 0.66), 0.5)
	var geo := Geo.new()
	var slope := Vector3(14, 0, 0)
	geo.box(dark, Vector3(0.24, 0.05, 0.24), Vector3.ZERO, slope, 0.015)
	geo.box(dark, Vector3(0.055, 0.035, 0.23), Vector3(-0.08, 0.055, 0), slope, 0.015)
	for z: float in [-0.085, 0.085]:
		geo.box(dark, Vector3(0.06, 0.05, 0.06), Vector3(-0.08, 0.04 - z * 0.25, z), slope, 0.015)
	for i in 12:
		geo.box(gray, Vector3(0.026, 0.01, 0.022), Vector3(0.0 + (i % 3) * 0.038, 0.026 - (i / 3 * 0.034 - 0.02) * 0.25, i / 3 * 0.034 - 0.02), slope, 0.003)
	var phone := geo.instance(self, "Phone")
	phone.position = PHONE
	phone.layers = Layers.INDOOR
	var board := Node3D.new()
	board.position = PHONE + Vector3(0, 0.02, 0)
	add_child(board)
	_lamp = _bar(board, Vector2(-0.005, 0.045), Vector2(0.09, 0.02), GREEN, -0.085)
	_phone_text = _text(board, "", Vector2(0.0, 0.1), Lettering.NOTICE, WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_phone_text.position.z = -0.1


## Einmal darauf hinweisen, dass man hier telefonieren kann.
func _point_out() -> void:
	var player := _game.player
	if _game.progress.learned.has(&"anruf") or not _game.can_call() or player.rig.is_plan() or player.vehicle:
		return
	if player.global_position.distance_to(global_position) < 14.0:
		_game.progress.learned[&"anruf"] = 0.0
		_game.message.emit("Tipp: Am Leitstand kannst du einen Kunden anrufen.")


func refresh() -> void:
	var ready := _game.can_call()
	_lamp.material_override = _paint(GREEN if ready else RED)
	_phone_text.text = "Frei" if ready else (Order.clock(_game.call_left) if _game.call_left > 0.0 else "")
	_phone_text.modulate = GREEN if ready else PALE
	var report := _game.report
	_income.text = Ui.euro(report.per_minute())
	var most := 1
	for amount in report.bars:
		most = maxi(most, amount)
	var step := EDGE * 2 / Report.BARS
	for i in _bars.size():
		# Der laufende Abschnitt steht immer ganz rechts.
		var at := report.bars.size() - _bars.size() + i
		var amount: int = report.bars[at] if at >= 0 else 0
		_bars[i].visible = amount > 0
		_bars[i].material_override = _paint(AMBER if i == _bars.size() - 1 else SKY)
		_place(_bars[i], Vector2(-EDGE + i * step + step * 0.12, -0.197), Vector2(step * 0.76, maxf(CHART * 1.5 * amount / most, 0.004)))
	var own := Guide.own_work(_game)
	var orders := listed(_game.orders, own.get("order"))
	_count.text = str(orders.size())
	for i in ROWS:
		var row := _rows[i]
		var shown := i < orders.size()
		(row.node as Node3D).visible = shown
		if not shown:
			continue
		var order := orders[i]
		var mine: bool = own.get("order") == order
		var color := RED if order.rush > 0.0 else (AMBER if order.helper < 0 else GREEN)
		(row.number as Label3D).text = "#%d" % order.number
		(row.number as Label3D).modulate = color
		(row.lane as Label3D).text = "WA %d" % (order.lane + 1)
		(row.pay as Label3D).text = Ui.euro(_game.reward_for(order, true))
		var bar: MeshInstance3D = row.bar
		var done := done_part(order, own.have if mine else {})
		bar.visible = done > 0.0
		bar.scale.x = maxf(done, 0.001) * TRACK
		bar.position.x = -0.09 + bar.scale.x / 2
		bar.material_override = _paint(color)


## Reihenfolge am Bildschirm: der eilige, der eigene, was noch auf dich wartet, dann das Personal.
static func listed(orders: Array[Order], mine: Order) -> Array[Order]:
	var result: Array[Order] = []
	for test: Callable in [func(order: Order) -> bool: return order.rush > 0.0,
			func(order: Order) -> bool: return order == mine,
			func(order: Order) -> bool: return order.helper < 0,
			func(_order: Order) -> bool: return true]:
		for order in orders:
			if test.call(order) and order not in result:
				result.append(order)
	return result


## Wie weit der Auftrag ist, 0 bis 1. have: was auf der eigenen Palette steht.
static func done_part(order: Order, have: Dictionary) -> float:
	if order.helper >= 0:
		return clampf(order.work, 0.0, 1.0)
	var there := 0
	for good: StringName in order.lines:
		there += mini(have.get(good, 0), order.lines[good])
	return float(there) / maxi(order.crates(), 1)


func _screen(index: int) -> Node3D:
	var screen := Node3D.new()
	screen.position = AT + Vector3(index * PITCH, 0, 0)
	screen.rotation_degrees.x = TILT
	screen.scale = Vector3.ONE * SCALE
	add_child(screen)
	return screen


## at: linke untere Ecke.
func _bar(parent: Node3D, at: Vector2, size: Vector2, color: Color, depth := 0.0) -> MeshInstance3D:
	var bar := MeshInstance3D.new()
	bar.mesh = _mesh
	bar.material_override = _paint(color)
	bar.layers = Layers.INDOOR
	bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bar.position.z = depth
	parent.add_child(bar)
	_place(bar, at, size)
	return bar


func _place(bar: MeshInstance3D, at: Vector2, size: Vector2) -> void:
	bar.scale = Vector3(size.x, size.y, 1.0)
	bar.position = Vector3(at.x + size.x / 2, at.y + size.y / 2, bar.position.z)


func _paint(color: Color) -> StandardMaterial3D:
	if not _paints.has(color):
		var paint := StandardMaterial3D.new()
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.albedo_color = color
		_paints[color] = paint
	return _paints[color]


func _text(parent: Node3D, text: String, at: Vector2, height: float, color: Color, side := HORIZONTAL_ALIGNMENT_LEFT) -> Label3D:
	var label := Geo.sign_text(parent, text, Vector3(at.x, at.y, 0.002), height, color)
	label.horizontal_alignment = side
	label.render_priority = 1
	return label
