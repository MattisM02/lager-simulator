class_name RidePrep
extends SubViewport
## Die Heimfahrt entsteht nach Feierabend nebenher, je Bild ein Stück, und die Grafikkarte übersetzt ihre Programme
## dazu im Hintergrund. Sonst stünde beim Losfahren sekundenlang das Bild.

var _game: Game
var _scene: DriveScene


func _init(game: Game) -> void:
	name = "RidePrep"
	_game = game
	own_world_3d = true
	size = Vector2i(16, 16)
	render_target_update_mode = UPDATE_DISABLED
	process_mode = PROCESS_MODE_DISABLED


## Jedes Bild: baut weiter, sobald der Heimweg absehbar ist.
func tick() -> void:
	var day := _game.day
	if not day.rides or not (day.is_working() and day.is_over() or day.phase == Day.Phase.EVENING):
		return
	if _scene and _scene.is_dated() and not day.is_working():
		drop()
	if _scene == null:
		_scene = DriveScene.new(_game, day.route())
		add_child(_scene)
		return
	_scene.build_next()


## Die fertige Szene zu dieser Fahrt, oder null, wenn sie nicht oder nicht mehr stimmt.
func take(drive: Drive) -> DriveScene:
	var ready := _scene
	if ready == null or not ready.shows(drive) or ready.is_dated():
		drop()
		return null
	_scene = null
	remove_child(ready)
	return ready


func drop() -> void:
	if _scene:
		_scene.queue_free()
	_scene = null
