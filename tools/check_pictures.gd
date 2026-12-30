extends SceneTree
## Prüft, ob die Warenbilder gefüllt sind. Braucht eine Grafikkarte (auch eine nachgebildete), ohne Bildschirm gibt es keine Aufnahme:
## godot --path . -s res://tools/check_pictures.gd
## Endet mit 1, wenn ein Bild leer bleibt.

## So viele weitere Waren, die erst auf Nachfrage fotografiert werden.
const LATER := 12
## So viele Sekunden darf es dauern.
const PATIENCE := 30
## So viel der Fläche muss mindestens bedeckt sein.
const FILLED := 0.1


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 60
	var pictures := Pictures.new()
	root.add_child(pictures)
	var later := Goods.listed().filter(func(good: StringName) -> bool: return not pictures.goods.has(good)).slice(0, LATER)
	for good: StringName in later:
		pictures.of_good(good)
	var empty: Array = pictures.goods.keys()
	for i in PATIENCE * 2:
		await create_timer(0.5).timeout
		empty = empty.filter(func(good: StringName) -> bool: return _filled(pictures.goods[good]) < FILLED)
		if empty.is_empty():
			break
	print("Warenbilder: %d geprüft, davon %d nachgereicht, leer: %s" % [pictures.goods.size(), later.size(), empty])
	quit(0 if empty.is_empty() and later.size() > 0 else 1)


## Anteil der Punkte, die nicht durchsichtig sind.
func _filled(picture: Texture2D) -> float:
	var image := picture.get_image()
	var count := 0
	for y in range(0, image.get_height(), 4):
		for x in range(0, image.get_width(), 4):
			count += int(image.get_pixel(x, y).a > 0.5)
	return count / (image.get_width() * image.get_height() / 16.0)
