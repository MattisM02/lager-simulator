extends TestCase
## Kamera von oben: Rand, Ecke, Tafeln, Fokusverlust, Ziehen, Zoom auf den Zeiger, Folgen, Halle verlassen.

var _game: Game
var _player: Player
var _view: PlanView
var _size: Vector2


func clean_up() -> void:
	Goods.only_fruit = false
	super()


func _open() -> void:
	Goods.only_fruit = true
	_game = add_scene("res://scenes/main.tscn")
	_player = _game.get_node("Player")
	_player.capture_mouse = false
	_game.weather._left = INF
	await physics_frames(5)
	var area := _game.hall.floor_rect()
	_player.global_position = Vector3(area.get_center().x, 0.1, area.get_center().y)
	await physics_frames(5)
	_player.toggle_plan()
	await physics_frames(120)
	_view = _player.plan_view
	_size = get_viewport().get_visible_rect().size
	check(_player.rig.is_plan(), "Kommt in der Halle nicht nach oben")


func _point(at: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at
	event.global_position = at
	get_viewport().push_input(event, true)


func _middle_button(at: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_MIDDLE
	event.pressed = down
	event.position = at
	event.global_position = at
	get_viewport().push_input(event, true)


## Weg des Blickpunkts, gedreht wie das Bild: x nach rechts, y nach unten.
func _moved(at: Vector2, time := 0.4) -> Vector2:
	_view.center()
	_point(_free())
	await physics_frames(60)
	var from := _player.rig.plan_focus
	_point(at)
	await get_tree().create_timer(time).timeout
	var way := (_player.rig.plan_focus - from).rotated(Vector3.UP, -_player.rig.plan_yaw)
	return Vector2(way.x, way.z)


## Eine Stelle ohne Tafel, weit weg vom Rand.
func _free() -> Vector2:
	return Vector2(_size.x * 0.5, _size.y * 0.42)


func test_plan_view_scrolls_at_edges_and_corners() -> void:
	await _open()
	var right: Vector2 = await _moved(Vector2(_size.x - 1, _size.y * 0.42))
	check(right.x > 1.0 and absf(right.y) < 0.1, "Rechter Rand: %s" % right)
	var corner: Vector2 = await _moved(Vector2(1, 1))
	check(corner.x < -0.5 and corner.y < -0.5, "Ecke: %s" % corner)
	var soft: Vector2 = await _moved(Vector2(_size.x - PlanView.EDGE + 1, _size.y * 0.42))
	check(soft.x > 0.1 and soft.x < right.x * 0.7, "Am Anfang des Randes nicht langsamer: %s gegen %s" % [soft, right])
	var none: Vector2 = await _moved(_free() + Vector2(40, 0))
	check(none.length() < 0.05, "Schiebt mitten im Bild: %s" % none)


## Gleich schnell bei wenigen und bei vielen Bildern.
func test_plan_view_scrolls_the_same_at_every_frame_rate() -> void:
	await _open()
	_view.set_process(false)
	var ways := []
	for frames: int in [20, 144]:
		_player.rig.plan_focus = _player.rig.focus_near(_player.global_position)
		_view._last_focus = _player.rig.plan_focus
		_view._speed = Vector2.ZERO
		_view._armed = true
		_view._pointer = Vector2(_size.x - 1, _size.y * 0.42)
		var from := _player.rig.plan_focus
		for i in frames:
			_view._push_by_edge(0.5 / frames)
		ways.append(_player.rig.plan_focus.distance_to(from))
	var before: int = Settings.value(&"randtempo")
	Settings.change(&"randtempo", 0)
	_view._speed = Vector2.ZERO
	var still := _player.rig.plan_focus
	for i in 60:
		_view._push_by_edge(1.0 / 60.0)
	Settings.change(&"randtempo", before)
	check(_player.rig.plan_focus.is_equal_approx(still), "Ausgeschaltet schiebt der Rand weiter")
	check(ways[0] > 1.0 and absf(ways[0] - ways[1]) < ways[1] * 0.15, "20 und 144 Bilder: %s" % [ways])


func test_plan_view_stays_calm_over_panels() -> void:
	await _open()
	var bar: Control = get_tree().get_first_node_in_group("plan_bar")
	var rect := bar.get_global_rect()
	for at: Vector2 in [Vector2(rect.position.x + 3, rect.get_center().y), Vector2(rect.end.x - 3, rect.get_center().y), Vector2(rect.get_center().x, rect.end.y - 3)]:
		var way: Vector2 = await _moved(at)
		check(way.length() < 0.05, "Schiebt über der Leiste bei %s: %s" % [at, way])
	var rim: Vector2 = await _moved(Vector2(rect.get_center().x, _size.y - 1))
	check(rim.y > 0.5, "Ganz unten schiebt es nicht: %s" % rim)


## Wer mit dem Zeiger am Rand umschaltet, fährt nicht gleich los.
func test_plan_view_waits_after_opening() -> void:
	await _open()
	_player.toggle_plan()
	await physics_frames(90)
	_player.toggle_plan()
	await physics_frames(2)
	var from := _player.rig.plan_focus
	_point(Vector2(_size.x - 1, _size.y * 0.42))
	await physics_frames(60)
	check(_player.rig.plan_focus.distance_to(from) < 0.05, "Fährt sofort los")
	_point(_free())
	await physics_frames(3)
	_point(Vector2(_size.x - 1, _size.y * 0.42))
	await physics_frames(30)
	check(_player.rig.plan_focus.distance_to(from) > 0.5, "Fährt danach gar nicht")


func test_plan_view_lets_go_when_another_window_is_in_front() -> void:
	await _open()
	check(_view.mouse_mode() == Input.MOUSE_MODE_CONFINED, "Der Zeiger kann das Fenster verlassen")
	_point(Vector2(_size.x - 1, _size.y * 0.42))
	_view.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await physics_frames(5)
	var from := _player.rig.plan_focus
	await physics_frames(40)
	check(_player.rig.plan_focus.distance_to(from) < 0.05, "Schiebt, während ein anderes Fenster vorn ist")
	check(_view.mouse_mode() == Input.MOUSE_MODE_VISIBLE, "Der Zeiger bleibt gefangen")
	_view.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	check(_view.mouse_mode() == Input.MOUSE_MODE_CONFINED, "Zurück im Spiel ist der Zeiger frei")
	_player.in_menu = true
	check(_view.mouse_mode() == Input.MOUSE_MODE_VISIBLE, "Im Menü ist der Zeiger gefangen")
	_player.in_menu = false


func test_plan_view_drags_the_ground_with_the_pointer() -> void:
	await _open()
	_point(_free())
	_middle_button(_free(), true)
	await physics_frames(2)
	var ground := _view._ground()
	for i in 10:
		_point(_free() + Vector2(8, 4) * (i + 1))
		await physics_frames(1)
	await physics_frames(3)
	check(_view._ground().distance_to(ground) < 0.15, "Der Boden rutscht unter dem Zeiger um %.2f m" % _view._ground().distance_to(ground))
	_middle_button(_free() + Vector2(80, 40), false)
	var from := _player.rig.plan_focus
	await physics_frames(60)
	check(_player.rig.plan_focus.distance_to(from) < 0.05, "Bleibt nach dem Loslassen nicht stehen")
	check(not _view.following, "Folgt nach dem Verschieben weiter")
	var event := InputEventKey.new()
	event.physical_keycode = KEY_SPACE
	event.pressed = true
	get_viewport().push_input(event, true)
	await physics_frames(120)
	check(_view.following and _player.rig.plan_focus.distance_to(_player.rig.focus_near(_player.global_position)) < 0.2, "Leertaste holt die Figur nicht zurück")


func test_plan_view_zooms_to_the_pointer() -> void:
	await _open()
	var at := _size * Vector2(0.62, 0.35)
	_point(at)
	await physics_frames(2)
	var ground := _view._ground()
	_player.zoom(-1)
	await physics_frames(120)
	check(_view._ground().distance_to(ground) < 0.3, "Zoomt am Zeiger vorbei: %.2f m" % _view._ground().distance_to(ground))


func test_plan_view_follows_and_ends_outside() -> void:
	await _open()
	var from := _player.rig.plan_focus
	_player.global_position.x += 4.0
	await physics_frames(120)
	check(_player.rig.plan_focus.distance_to(from) > 3.0, "Folgt der Figur nicht")
	var area := _game.plan_area()
	_player.global_position = Vector3(area.end.x + 6.0, 0.1, area.get_center().y)
	await physics_frames(5)
	check(not _player.rig.is_plan(), "Bleibt draußen in der Vogelperspektive")
	_player.toggle_plan()
	check(not _player.rig.is_plan(), "Öffnet sich draußen")
	for i in 20:
		_player.zoom(1)
	check(not _player.rig.is_plan(), "Das Mausrad kommt draußen nach oben")


## Von oben fährt man das Fahrzeug, Gabel und Zoom kommen sich nicht in die Quere.
func test_plan_view_drives_the_vehicle() -> void:
	await _open()
	var jack: Vehicle = get_tree().get_nodes_in_group("vehicles").filter(func(vehicle: Vehicle) -> bool: return vehicle.has_fork)[0]
	_player.global_position = jack.global_position
	_player.toggle_plan()
	await physics_frames(5)
	_player.enter(jack)
	_player.toggle_plan()
	await physics_frames(30)
	var from := jack.global_position
	Input.action_press("move_forward")
	await physics_frames(60)
	Input.action_release("move_forward")
	check(_player.vehicle == jack and jack.global_position.distance_to(from) > 0.3, "Fährt von oben nicht")
