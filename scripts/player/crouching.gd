class_name Crouching
extends RefCounted
## Ducken und Rutschen. Der ganze Zustand steckt in state, way und low; Kamera, Figur und Ton leiten sich daraus ab.
## Wer sprintet und duckt, rutscht: Das Tempo ist ein kurzer Schwung, der ausläuft, und geht ins Ducken über.
## Werte in Balance (CROUCH_*, SLIDE_*).

enum {STANDS, DUCKS, SLIDES}

var state := STANDS
## 0 = steht, 1 = ganz unten.
var low := 0.0
## 0 = hockt, 1 = rutscht, für die Haltung der Figur.
var flat := 0.0
## Geschwindigkeit beim Rutschen.
var way := Vector3.ZERO
var _player: Player
var _standing: CapsuleShape3D
var _ducked: CapsuleShape3D
var _middle := 0.0
var _down := false
var _held := false
## Pause bis zum nächsten Rutschen, und wie lange das laufende schon dauert (s).
var _pause := 0.0
var _slid := 0.0
var _noise: SoundMix.Loop
var _wet_noise: SoundMix.Loop


func _init(player: Player, shape: CollisionShape3D) -> void:
	_player = player
	_standing = shape.shape
	_middle = shape.position.y
	_ducked = _standing.duplicate()
	_ducked.height = Balance.CROUCH_HEIGHT


## So weit (m) liegen die Augen gerade tiefer als im Stehen.
func drop() -> float:
	return [0.0, Balance.CROUCH_EYE, Balance.SLIDE_EYE][state]


## Anteil am Gehtempo.
func pace() -> float:
	return Balance.CROUCH_PACE if state == DUCKS else 1.0


## Die Kapsel im Stehen: Mit ihr wird nach freiem Platz gesucht.
func standing() -> CapsuleShape3D:
	return _standing


## Einmal je Physikschritt vor dem Laufen. pressed: hält die Taste; walk: Tempo über dem Boden.
func update(pressed: bool, walk: Vector3, delta: float) -> void:
	var tapped := pressed and not _held
	_held = pressed
	_pause = maxf(_pause - delta, 0.0)
	if Settings.value(&"ducken") == 1:
		_down = _down != tapped
	else:
		_down = pressed
	match state:
		STANDS:
			if _down and _player.is_on_floor():
				if tapped and _may_slide(walk):
					_go(SLIDES)
					way = walk.normalized() * Balance.SLIDE_PACE * sqrt(_player.slide_factor)
					_slid = 0.0
				else:
					_go(DUCKS)
					if low <= 0.0:
						Noises.play(_player, &"duck", _player.global_position)
		DUCKS:
			if not _down and _has_room():
				_go(STANDS)
		SLIDES:
			_slide(delta)
	low = move_toward(low, 0.0 if state == STANDS else 1.0, delta / Balance.CROUCH_TIME)
	flat = move_toward(flat, 1.0 if state == SLIDES else 0.0, delta / Balance.CROUCH_TIME)
	_sound()


## Nach move_and_slide: Wer irgendwo gegenrutscht, bleibt liegen.
func after_move() -> void:
	if state != SLIDES:
		return
	for i in _player.get_slide_collision_count():
		var normal := _player.get_slide_collision(i).get_normal()
		if normal.y < 0.5 and normal.dot(way.normalized()) < -0.4:
			_stop()
			return


## Sofort wieder aufrecht, etwa beim Einsteigen.
func reset() -> void:
	_down = false
	low = 0.0
	flat = 0.0
	way = Vector3.ZERO
	_go(STANDS)
	_sound()


func _may_slide(walk: Vector3) -> bool:
	return _player.sprinting and _player.carried.is_empty() and _pause <= 0.0 and walk.length() > Balance.SLIDE_FROM and _goes_on(walk)


func _slide(delta: float) -> void:
	_slid += delta
	var at := _player.global_position
	var side := Basis(Vector3.UP, _player.rig.yaw).x * Input.get_axis("move_left", "move_right")
	if side and way:
		# Ein wenig lässt sich die Richtung noch ziehen, das Tempo bleibt.
		way = (way + side * way.length() * Balance.SLIDE_STEER * delta).normalized() * way.length()
	var wet: bool = Spills.is_wet(at) and _slid < Balance.SLIDE_LONGEST
	way = way.move_toward(Vector3.ZERO, Balance.SLIDE_DRAG * (Balance.SLIDE_WET if wet else 1.0) * delta)
	if not _player.is_on_floor() or way.length() < Balance.SLIDE_END or not _goes_on(way):
		_stop()
	elif not _down and _has_room():
		_stop()


func _stop() -> void:
	way = way.limit_length(Balance.SLIDE_END)
	_pause = Balance.SLIDE_PAUSE
	_go(DUCKS if _down or not _has_room() else STANDS)


## Geht der Boden vor den Füßen eben weiter? An Kanten, Treppen und auf der Rampe ist Schluss.
func _goes_on(to: Vector3) -> bool:
	var ahead := _player.global_position + to.normalized() * 0.55
	var query := PhysicsRayQueryParameters3D.create(ahead + Vector3.UP * 0.35, ahead + Vector3.DOWN * 0.12, Layers.WORLD, [_player.get_rid()])
	var hit := _player.get_world_3d().direct_space_state.intersect_ray(query)
	return not hit.is_empty() and absf((hit.position as Vector3).y - _player.global_position.y) < 0.1


func _go(to: int) -> void:
	state = to
	var shape: CapsuleShape3D = _standing if to == STANDS else _ducked
	if _player._shape.shape != shape:
		_player._shape.shape = shape
		_player._shape.position.y = _middle - (_standing.height - shape.height) / 2.0


func _has_room() -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _standing
	query.transform.origin = _player.global_position + Vector3.UP * (_middle + 0.03)
	query.collision_mask = Layers.SOLID
	query.exclude = [_player.get_rid()]
	return _player.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _sound() -> void:
	if state == SLIDES and _noise == null:
		_noise = Noises.loop(_player, &"slide")
		_wet_noise = Noises.loop(_player, &"slide_wet")
	if _noise == null:
		return
	var level := clampf(way.length() / Balance.SLIDE_PACE, 0.0, 1.0) if state == SLIDES else 0.0
	var wet := Spills.is_wet(_player.global_position)
	Noises.set_level(_noise, 0.0 if wet else level)
	Noises.set_level(_wet_noise, level if wet else 0.0)
	_noise.pitch_scale = lerpf(0.85, 1.1, level)
	_wet_noise.pitch_scale = _noise.pitch_scale
