extends TestCase
## Fotos landen als lesbare Bilder unter freien Namen im Ordner.

const FOLDER := "user://test_fotos"


func test_photos_never_overwrite_each_other() -> void:
	var image := Image.create_empty(8, 4, false, Image.FORMAT_RGB8)
	image.fill(Color.RED)
	var paths := {}
	for i in 3:
		var path := Photo.store(image, FOLDER)
		check(path != "" and not paths.has(path), "Foto %d überschreibt ein anderes: %s" % [i, path])
		paths[path] = true
		var back := Image.load_from_file(path)
		check(back != null and back.get_size() == Vector2i(8, 4), "Foto ist nicht lesbar")
	for path: String in paths:
		DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(FOLDER)
