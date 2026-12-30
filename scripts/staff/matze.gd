class_name Matze
extends CrewMember
## Der alte Chef. Frei erfunden, aus demselben Baukasten wie das Personal, aber kein Teil davon: Wohin er geht und wann er
## etwas sagt, bestimmt Tutorial.

## Kopf und Kleidung lassen sich hier tauschen, siehe Avatar.outfit.
const LOOK := {"vest": Color(0.85, 0.33, 0.1), "cloth": Color(0.13, 0.13, 0.15), "helmet": Color(0.9, 0.9, 0.88), "skin": Vector3(1.0, 0.9, 0.85),
		"body": "m107", "head": "m101", "hat": &"schiebermuetze", "hat_color": Color(0.4, 0.36, 0.3), "hair": Color(0.43, 0.4, 0.36, 0.95), "cropped": 1.0, "neck": 1.485,
		"age": 1.9, "beard": 1.75, "flush": 1.3, "girth": 0.085, "bulk": 0.012, "worn": 1.0, "soil": 0.55, "plaid": Color(0.3, 0.05, 0.04),
		"habit": &"becher", "stance": Vector3(-0.05, 0.0, 0.05), "mood": {"smile": -0.9, "brows": -1.0, "squint": 0.55},
		"gear": [&"schnauzbart", &"klemmbrett", &"schluessel", &"becher", &"armbanduhr"]}
## Wie lange ein Satz steht: fest, je Zeichen.
const READING := Vector2(1.4, 0.05)
## Bis hier ist die Sprechblase normal groß, dahinter wächst sie mit, damit man sie lesen kann (Meter), höchstens so viel.
const SPEECH_NEAR := 4.0
const SPEECH_ZOOM := 3.2

## Dorthin zeigt er, INF heißt gar nicht.
var points := Vector3.INF
## Bleibt unterwegs stehen und dreht sich um.
var pauses := false
var _tween: Tween


func _init() -> void:
	super()
	nickname = "Matze"
	outfit = LOOK


func _ready() -> void:
	super()
	_avatar.keep_left_hand_up()
	badge.hide()
	_bar.hide()
	tag.hide()


## Geht los. An Ort und Stelle dreht er sich um.
func walk(way: PackedVector3Array) -> void:
	rest(way[-1])
	take_way(way)
	# Kopf frei, und kein zweiter Becher in der Pause.
	_in_meeting = true


func stand_at(at: Vector3) -> void:
	position = at
	walk(PackedVector3Array([at]))


## Wohin er unterwegs ist.
func goal() -> Vector3:
	return _goal if _goal.is_finite() else position


func is_talking() -> bool:
	return _tween != null and _tween.is_running()


func grumble(text: String) -> void:
	if _tween:
		_tween.kill()
	if _speech == null:
		_speech = Speech.new()
		_speech.position.y = 2.14
		add_child(_speech)
	text = tr(text)
	_speech.show_text(text)
	_zoom_speech()
	var time := READING.x + READING.y * text.length()
	_tween = create_tween()
	_tween.tween_callback(_avatar.talk.bind(true))
	_tween.tween_method(_speech.fade, 0.0, 1.0, 0.12)
	_tween.tween_interval(time * 0.55)
	_tween.tween_callback(_avatar.talk.bind(false))
	_tween.tween_interval(time * 0.45)
	_tween.tween_method(_speech.fade, 1.0, 0.0, 0.25)
	_tween.tween_callback(_speech.hide)


func bubble(camera: Camera3D) -> Rect2:
	return _speech.rect(camera) if _speech else Rect2()


func _zoom_speech() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera and _speech and _speech.visible:
		_speech.zoom(clampf(camera.global_position.distance_to(global_position) / SPEECH_NEAR, 1.0, SPEECH_ZOOM))
		_speech.is_near = _is_heard(camera.global_position)


## Seine Worte stehen vor allem, auch vor Wänden. Darum nur für alle in seinem Raum oder mit freiem Blick zu ihm; sonst
## führt der Wegweiser.
func _is_heard(from: Vector3) -> bool:
	if Entrance._zone(from) == Entrance._zone(global_position):
		return true
	var query := PhysicsRayQueryParameters3D.create(from, _speech.global_position, Layers.WORLD)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## listener: dorthin schaut er im Stehen. taps: wippt mit dem Fuß. late: schaut auf die Uhr.
func act(delta: float, listener: Vector3, taps: bool, late: bool) -> void:
	var stands := is_resting() or pauses
	_wait = delta * 2.0 if pauses else 0.0
	heeds = listener
	# Beim Zeigen steht er halb zur Sache und schaut trotzdem zu einem hin.
	rest_look = points if points.is_finite() else listener
	if pauses:
		hear_horn(listener)
		# Wer wartet, steckt nicht fest.
		gait.waits()
	_avatar.point_at(points if stands else Vector3.INF)
	_avatar.tap(taps and stands)
	_avatar.check_time(late and stands)
	work(delta)
	_zoom_speech()
