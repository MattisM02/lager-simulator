class_name TwinJack
extends LongJack
## Lange Ameise: Man steht im offenen Stand hinter dem Antrieb und lenkt wie an der Ameise. Zwei Paletten liegen hintereinander,
## und die Scheren heben sie bis auf Hüfthöhe, damit man sich beim Packen nicht bückt.

var model: TwinJackModel


func _build() -> void:
	title = "Lange Ameise"
	key = "Lange Ameise"
	number = "38"
	_set_drive(Balance.TWIN_JACK)
	places = 2
	reach = SPACING
	wheelbase = TwinJackModel.AXLE_Z - TwinJackModel.DRIVE.z
	axle_z = TwinJackModel.AXLE_Z
	hum_pitch = 1.12
	tracks = [Vector3(0, TwinJackModel.DRIVE.z, 0.09)]
	shades = [Rect2(-0.7, -1.85, 1.4, 2.3), Rect2(-0.5, -1.6, 1.0, 1.7), Rect2(-0.4, 0.1, 0.34, 2.6), Rect2(0.06, 0.1, 0.34, 2.6)]
	seat = TwinJackModel.STAND
	lean = 0.12
	eye_height = 1.6
	eye_reach = -0.14
	has_fork = true
	fork_max = Balance.TWIN_LIFT
	raised = Vector2(0.2, Balance.TWIN_LIFT)
	load_z = TwinJackModel.LOAD_Z
	fork_tip = TwinJackModel.FORK_TIP
	leave_speed = INF
	_add_beam(self, Vector3(0, 0.64, -1.55), -5.0)
	_add_tail(Vector3(0, 0.6, 0.2))
	model = TwinJackModel.create(number)
	body.add_child(model)
	fork.add_child(model.fork)
	_tail_look = model.tail_look
	_tiller = model.tiller
	hands.assign(_tiller.grips)
	_list.transform = TwinJackModel.board().translated_local(Vector3(0, 0, 0.0015))
	_display.transform = TwinJackModel.display().translated_local(Vector3(0, 0, 0.002))
	body.add_child(_list)
	body.add_child(_display)
	panels = {_list: PickList.PAPER, _display: _display.size}
	screen = _display
	board = _list
	# Antrieb, Stand mit Fahrer und Gitter
	Geo.collider(self, Vector3(0.86, 1.0, 1.75), Vector3(0, 0.56, -0.68))
	Geo.collider(self, Vector3(0.8, 0.7, 0.5), Vector3(0, 1.41, -0.05))


func _animate(delta: float) -> void:
	_tiller.turned = steer * Balance.TILLER_TURN
	_tiller.set_state(wish, lifting, sounds.is_honking(), delta)
	model.point(fork_height, steer)
