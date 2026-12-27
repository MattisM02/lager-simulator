class_name Avatar
extends Node3D
## Lagerarbeiter: Modell und Bewegungsaufnahmen aus Microsoft Rocketbox (MIT-Lizenz).

const FOLDER := "res://assets/characters/worker/"
## Ab diesem Tempo wird aus Gehen Laufen.
const RUN_FROM := 2.4

## Farben dieser Person, siehe worker.gdshader. "helmet" färbt den Helm. Leer = Original.
var outfit := {}

var _player: AnimationPlayer
var _rig: WorkerRig
var _model: Node3D
var _carry_hands: Array[Node3D] = []


func _ready() -> void:
	_model = (load(FOLDER + "worker.fbx") as PackedScene).instantiate()
	_model.rotation.y = PI
	add_child(_model)
	var mesh: MeshInstance3D = _model.find_children("*", "MeshInstance3D", true, false)[0]
	for i in mesh.mesh.get_surface_count():
		var part: String = ["body", "head", "helmet"][i]
		var material := ShaderMaterial.new()
		material.shader = load("res://assets/shaders/worker.gdshader")
		material.set_shader_parameter("colors", load(FOLDER + "m107_%s_color.jpg" % part))
		material.set_shader_parameter("bumps", load(FOLDER + "m107_%s_normal.jpg" % part))
		material.set_shader_parameter("rough", [0.82, 0.55, 0.35][i])
		for key: String in outfit:
			if key != "helmet":
				material.set_shader_parameter(key, outfit[key])
		if part == "helmet" and outfit.has("helmet"):
			material.set_shader_parameter("vest", outfit.helmet)
		mesh.set_surface_override_material(i, material)
	# Der Körper reicht mit IK weit über die Ruhepose hinaus.
	mesh.extra_cull_margin = 1.0
	_player = _model.find_children("*", "AnimationPlayer", true, false)[0]
	_player.add_animation_library("worker", load(FOLDER + "worker_animations.res"))
	_rig = WorkerRig.new()
	_model.get_node("Skeleton3D").add_child(_rig)
	for side: float in [-1.0, 1.0]:
		var hand := Node3D.new()
		hand.position = Vector3(side * 0.29, 1.03, -0.46)
		add_child(hand)
		_carry_hands.append(hand)
	_player.play("worker/idle")


## look: Blickrichtung relativ zum Körper.
func update(vehicle: Vehicle, speed: float, carrying: bool, look: float, first_person: bool, pitch := 0.0) -> void:
	var clip := "worker/idle"
	var pace := 1.0
	_rig.hip = Vector3.INF
	_rig.lean = 0.0
	_rig.feet = []
	_rig.hands = []
	_rig.palms_inward = vehicle == null
	_rig.on_floor = vehicle == null
	if vehicle:
		_rig.hands = vehicle.hands
		_rig.feet = vehicle.feet
		_rig.lean = vehicle.lean
		if vehicle.hip.is_finite():
			clip = "worker/sit"
			_rig.hip = vehicle.hip - vehicle.seat
	else:
		if carrying:
			_rig.hands = _carry_hands
		if speed > 0.2:
			clip = "worker/run" if speed > RUN_FROM else "worker/walk"
			pace = speed / float(_player.get_animation(clip).get_meta("speed"))
	if _player.current_animation != clip:
		_player.play(clip, 0.22)
	_player.speed_scale = pace
	_rig.look = clampf(wrapf(look, -PI, PI), -1.1, 1.1)
	_rig.hide_head = first_person
	# Innen sitzt die Kamera in den Augen, also etwas vor dem Hals.
	# Beim Blick nach unten rückt der Körper zurück, sonst sieht man in den Kragen.
	_model.position.z = 0.13 + 0.2 * maxf(0.0, -pitch) if first_person else 0.0
