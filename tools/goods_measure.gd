extends SceneTree
## Misst, was der Warenkatalog kostet: Laden, Speicher, Suche, Aufträge ausdenken.
##   godot --headless --path . --audio-driver Dummy -s res://tools/goods_measure.gd [-- 1000]
## Mit Zahl: Der Katalog wird mit Kopien auf so viele Waren aufgefüllt, um zu sehen, wie es später wird.


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var many := OS.get_cmdline_user_args()[0].to_int() if OS.get_cmdline_user_args() else 0
	var own := _timed("Katalog lesen", func() -> int: return Packs._gather().size())
	var ids := Packs.CATALOG.keys()
	for i in maxi(many - ids.size(), 0):
		var copy: Dictionary = Packs.CATALOG[ids[i % ids.size()]].duplicate()
		copy.title = "%s %d" % [copy.title, i]
		copy.erase("cool")
		copy.level = 16 + i / 12
		Packs.CATALOG[StringName("kopie_%d" % i)] = copy
	print("%d Waren, %d davon echt" % [Packs.CATALOG.size(), own])
	Goods.level = 1000
	_timed("Tabellen", func() -> int: return Goods.all().size() + Goods.listed().size())
	_timed("Formen aller Waren", func() -> int:
		Stack.warm()
		return 0)
	_timed("listed(), 1000-mal", func() -> int:
		for i in 1000:
			Goods.listed()
		return 0)
	_timed("Suche, erste", func() -> int: return Goods.search("wein").size())
	_timed("Suche, 100-mal", func() -> int:
		for i in 100:
			Goods.search("saft")
		return 0)
	var listed := Goods.listed().filter(Goods.is_pack)
	var some: Array[StringName] = []
	some.assign(listed.slice(0, 24))
	var rng := RandomNumberGenerator.new()
	_timed("20 Aufträge, 24 Sorten auf Lager", func() -> int:
		var made := 0
		for i in 20:
			rng.seed = i
			made += int(not Order.mix(30, rng, &"", listed, some).is_empty())
		return made)
	var slowest := 0
	var bytes := 0
	var file := 0
	var tris := 0
	var began := Time.get_ticks_usec()
	for good: StringName in ids:
		var at := Time.get_ticks_usec()
		var mesh := Packs.case_mesh(good, Stack.grip(good))
		slowest = maxi(slowest, Time.get_ticks_usec() - at)
		tris += mesh.surface_get_array_index_len(0) / 3
	var all := Time.get_ticks_usec() - began
	for good: StringName in ids:
		var path := PackModels.PRINT % good
		if ResourceLoader.exists(path):
			var texture: Texture2D = load(path)
			bytes += texture.get_image().get_data_size()
			file += FileAccess.get_file_as_bytes(_imported(path)).size()
	print("Umkarton samt Bild: %.1f ms im Mittel, %.1f ms höchstens, %d Dreiecke im Mittel" % [all / 1000.0 / ids.size(), slowest / 1000.0, tris / ids.size()])
	print("Bild je Ware: %d KB im Speicher, %d KB im Export; alle zusammen %.1f MB und %.1f MB" % [bytes / ids.size() / 1024, file / ids.size() / 1024, bytes / 1048576.0, file / 1048576.0])
	quit()


## Wo die importierte Fassung liegt.
static func _imported(path: String) -> String:
	var info := ConfigFile.new()
	info.load(path + ".import")
	return info.get_value("remap", "path.s3tc", info.get_value("remap", "path", path))


func _timed(what: String, work: Callable) -> int:
	var at := Time.get_ticks_usec()
	var result: int = work.call()
	print("%s: %.1f ms (%d)" % [what, (Time.get_ticks_usec() - at) / 1000.0, result])
	return result
