extends TestCase
## Handelsverpackungen: Katalog stimmt, Modelle füllen ihr Maß, ein Material für alle.


func test_models_fill_their_size_from_the_middle_of_the_floor() -> void:
	for id: StringName in Packs.CATALOG:
		var size: Vector3 = Packs.CATALOG[id].size
		var box := Packs.mesh(id).get_aabb()
		check(box.size.is_equal_approx(size) or (box.size - size).length() < 0.0005, "%s ist %s statt %s" % [id, box.size, size])
		check((box.position - Vector3(-size.x / 2, 0, -size.z / 2)).length() < 0.0005, "%s steht nicht mittig auf dem Boden: %s" % [id, box.position])


func test_all_share_one_material_and_stay_small() -> void:
	for id: StringName in Packs.CATALOG:
		var mesh := Packs.mesh(id)
		check(mesh == Packs.mesh(id), "%s wird jedes Mal neu gebaut" % id)
		check(mesh.get_surface_count() == 1 and mesh.surface_get_material(0) == PackModels.material(), "%s braucht ein eigenes Material" % id)
		var triangles := mesh.surface_get_array_index_len(0) / 3
		check(triangles < 3000, "%s hat %d Dreiecke" % [id, triangles])
		var far: Array = Geo.lods_of(mesh)[0].values().map(func(part: PackedInt32Array) -> int: return part.size() / 3)
		check(triangles < 130 or not far.is_empty() and far.min() < triangles / 4.0, "%s hat keine einfache Fernfassung" % id)


func test_catalog_is_plausible() -> void:
	check(Packs.CATALOG.size() >= 40, "nur %d Packungen" % Packs.CATALOG.size())
	check(Packs.CATALOG.keys() == PackModels.LOOKS.keys(), "Katalog und Aussehen passen nicht zusammen")
	var titles := {}
	for id: StringName in Packs.CATALOG:
		var pack: Dictionary = Packs.CATALOG[id]
		titles[pack.title] = true
		var density: float = pack.weight / (pack.size.x * pack.size.y * pack.size.z) / 1000.0
		check(density > 0.02 and density < 1.5, "%s wiegt %.2f kg je Liter" % [id, density])
		check(maxf(pack.size.x, pack.size.z) <= 0.8 and pack.size.y <= 0.5, "%s passt auf keine Palette" % id)
		check(pack.bears > 0.0 and pack.sell > pack.buy and pack.buy > 0.0, "%s: Last oder Preis falsch" % id)
	check(titles.size() == Packs.CATALOG.size(), "Namen doppelt")


func test_wine_cartons_are_all_alike() -> void:
	for id: StringName in [&"weisswein", &"rosewein"]:
		check(Packs.CATALOG[id].size == Packs.CATALOG[&"rotwein"].size, "%s hat ein anderes Maß" % id)
		check(PackModels.LOOKS[id].form == "weinkarton" and PackModels.LOOKS[id].grid == Vector3i(3, 1, 2) and PackModels.LOOKS[id].board == PackModels.WHITE, "%s ist anders verpackt" % id)


func test_crushed_packs_sag_but_keep_their_place() -> void:
	for id: StringName in Packs.CATALOG:
		var size: Vector3 = Packs.CATALOG[id].size
		var box := Packs.mesh(id, true).get_aabb()
		check(box.size.y < size.y * 0.97 and box.size.y > size.y * 0.6, "%s eingedrückt %.2f statt %.2f hoch" % [id, box.size.y, size.y])
		check(box.size.x < size.x * 1.2 and box.size.z < size.z * 1.12, "%s quillt auf %s auf" % [id, box.size])


func test_damage_grows_in_stages() -> void:
	for id: StringName in Packs.CATALOG:
		var size: Vector3 = Packs.CATALOG[id].size
		var whole := Packs.damaged(id, PackModels.Damage.WHOLE)
		for stage: PackModels.Damage in [PackModels.Damage.DENTED, PackModels.Damage.TORN, PackModels.Damage.BURST]:
			var mesh := Packs.damaged(id, stage)
			var box := mesh.get_aabb().size
			check(mesh.get_surface_count() == 1 and mesh.surface_get_material(0) == whole.surface_get_material(0), "%s Stufe %d braucht ein eigenes Material" % [id, stage])
			check(box.y > size.y * 0.4 and box.y < size.y * 1.15, "%s Stufe %d ist %.2f statt %.2f hoch" % [id, stage, box.y, size.y])
			check(box.x < size.x * 1.35 and box.z < size.z * 1.35, "%s Stufe %d quillt auf %s auf" % [id, stage, box])
			check(Packs.damaged(id, stage) == mesh, "%s Stufe %d wird jedes Mal neu gebaut" % [id, stage])
			var torn := 0.0
			var marks: Variant = mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
			if marks != null:
				for mark: Vector2 in marks:
					torn = maxf(torn, mark.x)
			check((torn > 0.5) == (stage > PackModels.Damage.DENTED), "%s Stufe %d: Riss %.2f" % [id, stage, torn])


func test_a_pack_without_a_look_becomes_a_plain_carton() -> void:
	var mesh := PackModels.mesh(&"gibt_es_nicht", Vector3(0.4, 0.3, 0.2))
	check(mesh.get_aabb().size.is_equal_approx(Vector3(0.4, 0.3, 0.2)), "schlichter Karton hat falsches Maß")


func test_prints_belong_to_the_catalog() -> void:
	check(FileAccess.get_file_as_string("res://assets/textures/packs.key") == PackModels.print_key(), "Aufdrucke veraltet: tools/pack_prints.gd laufen lassen")
	var sheet: Texture2D = load(PackModels.PRINTS)
	check(sheet.get_size() == Vector2(PackModels.COLUMNS, PackModels.rows()) * PackModels.CELL, "Bild ist %s groß" % sheet.get_size())
