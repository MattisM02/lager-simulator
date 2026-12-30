class_name DriveView
extends Control
## Heimfahrt auf dem Bildschirm: Blick aus dem Auto, dazu nur, wie ruhig man fährt. Gas, Bremse und Hupe liegen
## auf denselben Tasten wie im Lager. Enter halten führt gleich nach Hause.

signal arrived(calm: float)

const FADE := 0.5
## So lange stehen Gas und Bremse als Tasten da, wenn man sie nicht schon benutzt.
const TEACH := 9.0
const STEP := 1.0 / 60.0
const LOOPED: Array[StringName] = [&"car_inside", &"rain_car", &"wipers", &"blinker"]

## 0 bis 1, solange die Taste zum Überspringen gehalten wird.
var skipping := 0.0
## Bots und Tests lenken hiermit: Gas und Bremse, je 0 bis 1.
var pedals := Vector2.INF
## Die Stufen des Tages. Solange sie laufen, steht der Wagen.
var parade: LevelParade

var _game: Game
var _drive: Drive
var _scene: DriveScene
var _view: SubViewport
var _cup: CoffeeCup
var _coin: Glyph
var _teach: PanelContainer
## Was gerade zur Wahl steht, und danach kurz, was daraus wurde.
var _ask: PanelContainer
var _ask_key: KeyCap
var _ask_sign: Glyph
var _ask_text: Label
var _told := 0.0
var _sounds := {}
var _rest := 0.0
var _owed := 0.0
var _over := false
## Die Taste zum Abkürzen ist noch von der Stufenfolge unten.
var _held := false
var _used := Vector2.ZERO
var _greeted := false
var _thanked := false
var _seen := &""
var _news := ""


## scene: schon gebaut, siehe RidePrep.
func _init(game: Game, drive: Drive, scene: DriveScene = null) -> void:
	name = "DriveView"
	_scene = scene if scene else DriveScene.new(game, drive)
	_game = game
	_drive = drive
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP


func _ready() -> void:
	var root := get_viewport()
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.msaa_3d = root.msaa_3d
	# Wie die Halle, nur nie mit FSR 2: Das bräuchte hier eigene Shader und hielte auf.
	_view.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if root.scaling_3d_scale < 1.0 else Viewport.SCALING_3D_MODE_BILINEAR
	_view.scaling_3d_scale = root.scaling_3d_scale
	_view.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA if root.screen_space_aa == Viewport.SCREEN_SPACE_AA_DISABLED else root.screen_space_aa
	_view.handle_input_locally = false
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_view)
	# In den Bildpunkten des Fensters, nicht in denen der Oberfläche: Ein SubViewportContainer rechnete nur 720 Zeilen.
	_fit()
	get_window().size_changed.connect(_fit)
	var frame := TextureRect.new()
	frame.texture = _view.get_texture()
	frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.set_anchors_preset(PRESET_FULL_RECT)
	frame.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(frame)
	_view.add_child(_scene)
	_scene.finish()
	# Das Lager ruht so lange: nicht zu sehen, nicht zu hören.
	root.disable_3d = true
	root.audio_listener_enable_3d = false
	_build_hud()
	for id in LOOPED:
		var player := AudioStreamPlayer.new()
		player.stream = Noises.stream(id)
		player.bus = &"Umgebung"
		player.volume_db = -80.0
		add_child(player)
		_sounds[id] = player
	for id: StringName in [&"keys", &"car_door", &"car_start"]:
		_shot(id)


func _fit() -> void:
	_view.size = Vector2i(get_viewport_rect().size * get_viewport().get_screen_transform().get_scale()).max(Vector2i(64, 64))


func _exit_tree() -> void:
	var root := get_viewport()
	root.disable_3d = false
	root.audio_listener_enable_3d = true


func _build_hud() -> void:
	var pill := Ui.panel(self, Ui.glass(10))
	pill.mouse_filter = MOUSE_FILTER_IGNORE
	Ui.place(pill, PRESET_BOTTOM_LEFT, Rect2(Ui.MARGIN, -Ui.MARGIN - 60, 108, 60))
	var row := Ui.row(pill, 9)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	_cup = CoffeeCup.new()
	row.add_child(_cup)
	_coin = Glyph.new(&"muenze", 20)
	row.add_child(_coin)
	_teach = Ui.panel(self, Ui.glass(10))
	_teach.mouse_filter = MOUSE_FILTER_IGNORE
	Ui.place(_teach, PRESET_CENTER_BOTTOM, Rect2(-120, -Ui.MARGIN - 40, 240, 40))
	var keys := Ui.row(_teach, 7)
	keys.alignment = BoxContainer.ALIGNMENT_CENTER
	for entry: String in ["Gas", "Bremse"]:
		if entry != "Gas":
			Ui.apart(keys)
		Ui.key(keys, entry)
		Ui.label(keys, Ui.SMALL, Ui.MUTED).text = entry
	var middle := CenterContainer.new()
	middle.mouse_filter = MOUSE_FILTER_IGNORE
	Ui.place(middle, PRESET_CENTER_BOTTOM, Rect2(-300, -Ui.MARGIN - 48, 600, 48))
	add_child(middle)
	_ask = Ui.panel(middle, Ui.glass(12))
	_ask.mouse_filter = MOUSE_FILTER_IGNORE
	var ask := Ui.row(_ask, 9)
	_ask_key = Ui.key(ask, "E")
	_ask_sign = Glyph.new(&"hand", 22)
	_ask_sign.size_flags_vertical = SIZE_SHRINK_CENTER
	ask.add_child(_ask_sign)
	_ask_text = Ui.label(ask, Ui.BODY, Ui.TEXT, Ui.BOLD)
	_ask.hide()


func _shot(id: StringName, volume := 0.0, pitch := 1.0) -> void:
	var player := AudioStreamPlayer.new()
	player.stream = Noises.stream(id)
	player.volume_db = Noises.SHOTS[id].volume + volume
	player.pitch_scale = pitch
	player.bus = &"Umgebung"
	player.finished.connect(player.queue_free)
	add_child(player)
	player.play()


func _hear(id: StringName, level: float, pitch := 1.0) -> void:
	var player: AudioStreamPlayer = _sounds[id]
	if level < 0.01:
		player.stop()
		return
	player.volume_db = Noises.LOOPS[id].volume + linear_to_db(level)
	player.pitch_scale = pitch
	if not player.playing:
		player.play()


func _process(delta: float) -> void:
	delta = minf(delta, 0.1)
	var gas := Input.get_action_strength(&"move_forward")
	# A am Gamepad ist auch „Abkürzen“ und bremst deshalb nicht.
	var brake := maxf(Input.get_action_strength(&"move_back"), 0.0 if Pad.active else Input.get_action_strength(&"jump"))
	# Am Pad fährt man mit den Schultertasten, wie auf jedem Fahrzeug.
	for pad in Input.get_connected_joypads():
		gas = maxf(gas, Input.get_joy_axis(pad, JOY_AXIS_TRIGGER_RIGHT))
		brake = maxf(brake, Input.get_joy_axis(pad, JOY_AXIS_TRIGGER_LEFT))
	if pedals.is_finite():
		gas = pedals.x
		brake = pedals.y
	var stands := is_instance_valid(parade) and not parade.is_over
	if stands:
		if [&"interact", &"skip_way", &"ui_accept"].any(func(action: StringName) -> bool: return Input.is_action_just_pressed(action)):
			parade.press()
		# Derselbe Druck soll nicht gleich die Fahrt abkürzen.
		_held = true
	elif not Input.is_action_pressed(&"skip_way"):
		_held = false
	if not stands:
		_used = _used.max(Vector2(gas, brake))
	if not _over and not stands:
		# In gleichen Schritten, sonst führe es sich bei wenig Bildern ruppiger.
		_owed += delta
		while _owed >= STEP:
			_owed -= STEP
			_drive.step(STEP, gas, brake)
		if Input.is_action_just_pressed(&"interact"):
			decide()
		if Input.is_action_just_pressed(&"horn"):
			_honk()
		skipping = minf(skipping + delta / Balance.DAY_SKIP, 1.0) if Input.is_action_pressed(&"skip_way") and not _held else 0.0
		if skipping >= 1.0:
			_finish(false)
	_scene.show_drive(delta)
	_cup.tick(delta, _drive.calm, _drive.push)
	_coin.modulate.a = 1.0 if _drive.calm >= Balance.DRIVE_CALM else 0.25
	_show_ask(delta)
	# Wer das Gas noch nicht gefunden hat, sieht die Tasten weiter.
	_teach.visible = not stands and not _ask.visible and (_used.x < 0.1 or _drive.seconds < TEACH and _used.y < 0.1)
	var rain := _game.weather.rain
	_hear(&"car_inside", 0.35 + _drive.speed / Balance.DRIVE_LAND * 0.65, 0.78 + _drive.speed / Balance.DRIVE_LAND * 0.42)
	_hear(&"rain_car", rain)
	_hear(&"wipers", 1.0 if rain > 0.15 else 0.0)
	_hear(&"blinker", 1.0 if _drive.blinks() else 0.0)
	if _drive.is_home() and not _over:
		_rest += delta
		if _rest > 0.9:
			_finish(true)


## Die Gelegenheit ergreifen, die gerade dasteht.
func decide() -> void:
	var chance := _drive.offered()
	if chance == null:
		return
	_drive.take(chance)
	if chance.kind == &"winken":
		_tell("Der Lokführer hupt zurück")
		_answer(0.7, -9.0, 0.55)


func _show_ask(delta: float) -> void:
	_told = maxf(_told - delta, 0.0)
	if _drive.found != _seen:
		_seen = _drive.found
		_tell(Drive.STANDS[_seen].gift)
	for chance in _drive.chances:
		if chance.kind == &"vorlassen" and chance.done and not _thanked:
			_thanked = true
			_tell("Danke!")
			_answer(0.5, -15.0, 1.18)
	var offer := _drive.offered() if not _over else null
	if offer:
		_ask_text.text = Drive.CHANCES[offer.kind].text
		_ask_sign.id = Drive.CHANCES[offer.kind].sign
	_ask_key.visible = offer != null
	_ask_sign.visible = offer != null
	_ask.visible = offer != null or _told > 0.0
	if offer == null and _told > 0.0:
		_ask_text.text = _news


func _tell(text: String) -> void:
	_news = text
	_told = 3.0


func _answer(wait: float, volume: float, pitch: float) -> void:
	await get_tree().create_timer(wait).timeout
	_shot(&"honk", volume, pitch)


## Wer vorn fährt, kennt einen und hupt zurück.
func _honk() -> void:
	_shot(&"honk", -6.0)
	if _greeted:
		return
	_greeted = true
	_answer(0.8, -15.0, 1.18)


func _finish(whole: bool) -> void:
	_over = true
	if whole:
		_shot(&"car_door", -4.0)
	var veil := ColorRect.new()
	veil.color = Color(0.01, 0.012, 0.016)
	veil.set_anchors_preset(PRESET_FULL_RECT)
	veil.modulate.a = 0.0
	add_child(veil)
	var tween := create_tween()
	tween.tween_property(veil, "modulate:a", 1.0, FADE)
	tween.parallel().tween_method(func(level: float) -> void:
		for player: AudioStreamPlayer in _sounds.values():
			player.volume_db = minf(player.volume_db, linear_to_db(level)), 1.0, 0.001, FADE)
	tween.tween_callback(func() -> void: arrived.emit(_drive.calm if whole else -1.0))
