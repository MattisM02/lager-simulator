class_name Crouching
extends RefCounted
## Ducken und Rutschen. Der ganze Zustand steckt in state, way und low; Kamera, Figur und Ton leiten sich daraus ab.
## Wer rennt und duckt, rutscht sofort: Das Tempo ist ein kurzer Schwung, der ausläuft und ins Ducken übergeht.
## Aus dem Rutschen springt man jederzeit, der Schwung bleibt. Werte in Balance unter „Zu Fuß“.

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
## Wie lange das Rutschen schon dauert, wie lange es am Boden her ist und wie lange man schon in der Luft ist (s).
var _slid := 0.0
var _fresh := Balance.SLIDE_FRESH
var _air := 0.0
## Vorgemerkte Tasten und Nachlauf nach einer Kante, jeweils was davon übrig ist (s).
var _wants := 0.0
var _asked := 0.0
var _late := 0.0
## Richtung und Bremse des laufenden Rutschens. _top: Tempo, auf das der Schubs noch bringt, danach 0.
var _heading := Vector3.FORWARD
var _drag := 0.0
var _top := 0.0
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
	return [0.0, Balance.CROUCH_EYE, Balance.CROUCH_EYE if Assist.calm() else Balance.SLIDE_EYE][state]


## Anteil am Gehtempo.
func pace() -> float:
	return Balance.CROUCH_PACE if state == DUCKS else 1.0


## Die Kapsel im Stehen: Mit ihr wird nach freiem Platz gesucht.
func standing() -> CapsuleShape3D:
	return _standing


## Vor update(): Springt man in diesem Schritt ab? Die Taste zählt auch kurz vor dem Landen und kurz nach einer Kante.
## Mit Ware in der Hand gilt nur der genaue Moment.
func jumps(pressed: bool, delta: float) -> bool:
	_asked = Balance.JUMP_EARLY if pressed else maxf(_asked - delta, 0.0)
	_late = Balance.JUMP_LATE if _player.is_on_floor() else maxf(_late - delta, 0.0)
	if _player.carried and not (pressed and _player.is_on_floor()):
		return false
	if _asked <= 0.0 or _late <= 0.0 or state == DUCKS or state == SLIDES and not _has_room():
		return false
	_asked = 0.0
	_late = 0.0
	if state == SLIDES:
		_go(STANDS)
		if Settings.value(&"ducken") == 1:
			_down = false
	return true


## Steht man auf dem Boden und springt nicht gerade ab?
func grounded() -> bool:
	return _player.is_on_floor() and _late > 0.0


## Einmal je Physikschritt vor dem Laufen. pressed: hält die Taste; wish: Richtung, in die man will, oder null; walk: Tempo über dem Boden.
func update(pressed: bool, wish: Vector3, walk: Vector3, delta: float) -> void:
	var tapped := pressed and not _held
	_held = pressed
	if Settings.value(&"ducken") == 1:
		_down = _down != tapped
	else:
		_down = pressed
	var landed := grounded() and _air > Balance.JUMP_LATE
	_air = 0.0 if grounded() else _air + delta
	_wants = 0.0 if not _down else Balance.SLIDE_EARLY if tapped or landed else maxf(_wants - delta, 0.0)
	if state != SLIDES and grounded():
		_fresh += delta
	match state:
		STANDS:
			if _down and grounded():
				if _may_slide():
					_start(wish, walk)
				else:
					_go(DUCKS)
					if low <= 0.0:
						Noises.play(_player, &"duck", _player.global_position)
		DUCKS:
			if _down and grounded() and _may_slide():
				_start(wish, walk)
			elif not _down and _has_room():
				_go(STANDS)
		SLIDES:
			_slide(wish, delta)
	low = move_toward(low, 0.0 if state == STANDS else 1.0, delta / Balance.CROUCH_TIME)
	flat = move_toward(flat, 1.0 if state == SLIDES else 0.0, delta / Balance.SLIDE_TIME)
	_sound()


## Tempo über dem Boden nach diesem Schritt. In der Luft bleibt der Schwung, man zieht nur die Richtung.
func stride(walk: Vector3, target: Vector3, delta: float) -> Vector3:
	if _player.carried:
		return walk.move_toward(target, (Balance.LADEN_ACCELERATION.x if grounded() else Balance.LADEN_ACCELERATION.y) * delta)
	if grounded():
		return walk.move_toward(target, Balance.WALK_ACCELERATION * delta)
	if not target:
		return walk.move_toward(target, Balance.AIR_STOP * delta)
	if walk.dot(target) > 0.0:
		target = target.normalized() * maxf(target.length(), walk.length())
	return walk.move_toward(target, Balance.AIR_CONTROL * delta)


## Nach move_and_slide: Wer irgendwo gegenrutscht, bleibt liegen; wer nur streift, rutscht daran entlang.
func after_move() -> void:
	if state != SLIDES:
		return
	for i in _player.get_slide_collision_count():
		var normal := _player.get_slide_collision(i).get_normal()
		if normal.y >= 0.5:
			continue
		if normal.dot(_heading) < -0.4:
			_stop()
			return
		var real := Vector3(_player.velocity.x, 0, _player.velocity.z)
		if real:
			_heading = real.normalized()
			way = way.limit_length(real.length())


## Sofort wieder aufrecht, etwa beim Einsteigen. Auch vorgemerkte Tasten verfallen.
func reset() -> void:
	_down = false
	_asked = 0.0
	_wants = 0.0
	low = 0.0
	flat = 0.0
	way = Vector3.ZERO
	_go(STANDS)
	_sound()


func _may_slide() -> bool:
	return _wants > 0.0 and _player.wants_run and _player.carried.is_empty()


func _start(wish: Vector3, walk: Vector3) -> void:
	var run := _player.run_pace()
	_top = maxf(run, minf(run * Balance.SLIDE_PUSH, Balance.SLIDE_MOST)) if _fresh >= Balance.SLIDE_FRESH else run
	_top = maxf(_top, walk.dot(wish))
	# Schnelle rutschen weiter, aber gleich lange.
	_drag = Balance.SLIDE_DRAG * maxf(1.0, _top / (Balance.WALK_SPEED * Balance.SPRINT * Balance.SLIDE_PUSH)) / _player.slide_factor
	_heading = wish
	way = wish * maxf(walk.dot(wish), 0.0)
	_wants = 0.0
	_fresh = 0.0
	_slid = 0.0
	_go(SLIDES)


func _slide(wish: Vector3, delta: float) -> void:
	_slid += delta
	if wish:
		# Die Richtung lässt sich noch ziehen, das Tempo bleibt. Rückwärts zählt nicht.
		var off := _heading.signed_angle_to(wish, Vector3.UP)
		if absf(off) < 2.0:
			_heading = _heading.rotated(Vector3.UP, clampf(off, -Balance.SLIDE_STEER * delta, Balance.SLIDE_STEER * delta))
	var pace := way.length()
	if pace < _top:
		pace = minf(pace + Balance.SLIDE_RISE * delta, _top)
		if pace == _top:
			_top = 0.0
	else:
		var wet: bool = Spills.is_wet(_player.global_position) and _slid < Balance.SLIDE_LONGEST
		pace = maxf(pace - _drag * (Balance.SLIDE_WET if wet else 1.0) * delta, 0.0)
	way = _heading * pace
	if _top == 0.0 and pace < Balance.SLIDE_END or _air > Balance.JUMP_LATE or not _down and _has_room():
		_stop()


## Das Tempo bleibt; ab hier bremst wieder das Laufen.
func _stop() -> void:
	_top = 0.0
	_go(DUCKS if not _has_room() or _down and grounded() else STANDS)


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
	var level := clampf(way.length() / (Balance.WALK_SPEED * Balance.SPRINT), 0.0, 1.0) if state == SLIDES else 0.0
	var wet := Spills.is_wet(_player.global_position)
	Noises.set_level(_noise, 0.0 if wet else level)
	Noises.set_level(_wet_noise, level if wet else 0.0)
	_noise.pitch_scale = lerpf(0.85, 1.1, level)
	_wet_noise.pitch_scale = _noise.pitch_scale
