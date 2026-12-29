class_name Photo
extends Node
## F12 macht ein Foto ohne Anzeigen und legt es in den Bilderordner. Geht auch in der Pause.

signal taken(text: String)

const FOLDER := "Lager Simulator"

var _hud: CanvasLayer
var _busy := false
var _task := -1


func _init(hud: CanvasLayer) -> void:
	_hud = hud
	process_mode = PROCESS_MODE_ALWAYS


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo() and (event as InputEventKey).keycode == KEY_F12:
		get_viewport().set_input_as_handled()
		take()


func take() -> void:
	if _busy or DisplayServer.get_name() == "headless":
		return
	_busy = true
	_hud.hide()
	# Das erste Bild kann schon unterwegs sein, erst das zweite ist sicher frei.
	for i in 2:
		await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	_hud.show()
	var folder := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES).path_join(FOLDER)
	# Das Packen dauert länger als ein Bild, deshalb nebenher.
	var result := []
	_task = WorkerThreadPool.add_task(func() -> void: result.append(store(image, folder)))
	while not WorkerThreadPool.is_task_completed(_task):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	_busy = false
	taken.emit(tr("Foto gespeichert: Bilder/%s") % FOLDER if result[0] != "" else "Das Foto ließ sich nicht speichern.")


func _exit_tree() -> void:
	if _task != -1:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


## Speichert unter einem freien Namen und gibt den Pfad zurück, leer bei einem Fehler.
static func store(image: Image, folder: String) -> String:
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		return ""
	var stem := folder.path_join("Lager " + Time.get_datetime_string_from_system(false, true).replace(":", "-"))
	var path := stem + ".png"
	var count := 1
	while FileAccess.file_exists(path):
		count += 1
		path = "%s (%d).png" % [stem, count]
	return path if image.save_png(path) == OK else ""
