class_name Player
extends CharacterBody3D
## First-Person-Spieler: Gehen (WASD), Umsehen (Maus), Springen (Leertaste).
## Esc gibt die Maus frei, ein Linksklick fängt sie wieder.

const WALK_SPEED := 4.5
const ACCELERATION := 35.0
const AIR_ACCELERATION := 8.0
const JUMP_VELOCITY := 4.2
const MOUSE_SENSITIVITY := 0.0022
const MAX_PITCH := deg_to_rad(88.0)

## Aus für Werkzeuge, die die Szene zeigen, ohne die Maus zu übernehmen.
@export var capture_mouse := true

# Der Kopf ist top_level und dreht sich ohne Physik-Interpolation: Umsehen reagiert
# sofort, die Position folgt trotzdem weich zwischen zwei Physik-Schritten.
@onready var _head: Node3D = $Head
@onready var _eye_height := _head.position.y


func _ready() -> void:
	_head.rotation = Vector3(0.0, global_rotation.y, 0.0)
	_head.global_position = global_position + Vector3.UP * _eye_height
	if capture_mouse:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if event is InputEventMouseMotion and captured:
		look((event as InputEventMouseMotion).screen_relative)
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event.is_action_pressed("capture_mouse") and capture_mouse and not captured:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	_head.global_position = get_global_transform_interpolated().origin + Vector3.UP * _eye_height


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta
	elif Input.is_action_just_pressed("jump"):
		velocity.y = JUMP_VELOCITY

	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var target := Basis(Vector3.UP, _head.rotation.y) * Vector3(input.x, 0.0, input.y) * WALK_SPEED
	var acceleration := ACCELERATION if is_on_floor() else AIR_ACCELERATION
	var walk := Vector3(velocity.x, 0.0, velocity.z).move_toward(target, acceleration * delta)
	velocity = Vector3(walk.x, velocity.y, walk.z)
	move_and_slide()


## Dreht den Blick um eine Mausbewegung in Pixeln.
func look(mouse_delta: Vector2) -> void:
	_head.rotation.y = wrapf(_head.rotation.y - mouse_delta.x * MOUSE_SENSITIVITY, -PI, PI)
	_head.rotation.x = clampf(_head.rotation.x - mouse_delta.y * MOUSE_SENSITIVITY, -MAX_PITCH, MAX_PITCH)


## Blickrichtung als Drehung um X (Neigung) und Y (Richtung) in Radiant.
func get_look_angles() -> Vector2:
	return Vector2(_head.rotation.x, _head.rotation.y)
