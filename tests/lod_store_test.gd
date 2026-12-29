extends TestCase
## Die gemerkten groben Fassungen der Netze.


func test_a_known_mesh_comes_back_the_same() -> void:
	var build := func() -> ArrayMesh:
		var geo := Geo.new()
		geo.cylinder(Geo.material(Color(0.31, 0.7, 0.2)), 0.5, 1.0, Vector3.ZERO, Vector3.ZERO, -1.0, 64)
		return geo.mesh_with_lods()
	# Aus der Datei kennt er es vielleicht schon.
	LodStore._read = true
	LodStore._known = {}
	var known := 0
	var first: ArrayMesh = build.call()
	check(LodStore._known.size() == known + 1, "Neues Netz nicht gemerkt")
	var again: ArrayMesh = build.call()
	check(LodStore._known.size() == known + 1, "Gleiches Netz noch einmal gerechnet")
	check(Geo.lods_of(first) == Geo.lods_of(again) and not Geo.lods_of(first)[0].is_empty(), "Andere grobe Fassungen")


func test_a_broken_file_is_ignored() -> void:
	const PATH := "user://lods_test.cache"
	check(LodStore._load(PATH) == {}, "Fehlende Datei")
	var file := FileAccess.open_compressed(PATH, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	file.store_var([1, 2, 3])
	file.close()
	check(LodStore._load(PATH) == {}, "Falscher Inhalt")
	DirAccess.remove_absolute(PATH)
