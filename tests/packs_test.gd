extends TestCase
## Handelsverpackungen: Modelle füllen ihr Maß, ein Material je Ware. Die Einträge selbst prüft wares_test.


func test_models_fill_their_size_from_the_middle_of_the_floor() -> void:
	for id: StringName in Packs.CATALOG:
		var size: Vector3 = Packs.CATALOG[id].size
		var box := Packs.mesh(id).get_aabb()
		check(box.size.is_equal_approx(size) or (box.size - size).length() < 0.0005, "%s ist %s statt %s" % [id, box.size, size])
		check((box.position - Vector3(-size.x / 2, 0, -size.z / 2)).length() < 0.0005, "%s steht nicht mittig auf dem Boden: %s" % [id, box.position])


func test_each_ware_has_one_material_and_stays_small() -> void:
	for id: StringName in Packs.CATALOG:
		var mesh := Packs.mesh(id)
		check(mesh == Packs.mesh(id), "%s wird jedes Mal neu gebaut" % id)
		check(mesh.get_surface_count() == 1 and mesh.surface_get_material(0) == PackModels.material(id) and Packs.case_mesh(id, Stack.grip(id)).surface_get_material(0) == PackModels.material(id), "%s braucht mehrere Materialien" % id)
		var triangles := mesh.surface_get_array_index_len(0) / 3
		check(triangles < 3000, "%s hat %d Dreiecke" % [id, triangles])
		# Gezeichnet wird im Spiel nur der Umkarton, voll oder angebrochen. Die einzelne Packung braucht bloß das Malwerkzeug.
		for count: int in [Stack.grip(id), 1]:
			var case := Packs.case_mesh(id, count).surface_get_array_index_len(0) / 3
			check(case <= (1100 if PackModels.look_of(id).form == "lose" else 300), "%s: Umkarton mit %d Packungen hat %d Dreiecke" % [id, count, case])


func test_wine_cartons_are_all_alike() -> void:
	for id: StringName in [&"weisswein", &"rosewein"]:
		check(Packs.CATALOG[id].size == Packs.CATALOG[&"rotwein"].size, "%s hat ein anderes Maß" % id)
		check(PackModels.look_of(id).form == "weinkarton" and PackModels.look_of(id).grid == Vector3i(3, 1, 2) and PackModels.look_of(id).board == PackModels.WHITE, "%s ist anders verpackt" % id)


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


## Ferne Paletten sind wenige Dreiecke und teilen sich Netz und Schatten, sonst fasst der Renderer sie nicht zusammen.
func test_far_pallets_are_cheap_and_shared() -> void:
	for good in Packs.listing():
		var mesh := Packs.case_far(good, Stack.grip(good))
		check(mesh.get_aabb().size.is_equal_approx(Stack.block(good, Stack.grip(good))), "%s: Kasten für die Ferne hat falsches Maß" % good)
		check(mesh.surface_get_array_index_len(0) == 36, "%s: Kasten hat zu viele Dreiecke" % good)
	var a := PackView.new()
	var b := PackView.new()
	a.show_sorted(&"marmelade", 120)
	b.show_sorted(&"marmelade", 120)
	check(a._block.mesh == b._block.mesh and a._block_shadow.mesh == b._block_shadow.mesh, "Gleiche Paletten haben eigene Netze")
	b.show_sorted(&"marmelade", 60)
	check(a._block.mesh != b._block.mesh and b._block.mesh.get_aabb().size.y < a._block.mesh.get_aabb().size.y, "Halbe Palette sieht in der Ferne voll aus")
	a.free()
	b.free()


func test_every_pack_has_a_voice_and_harder_is_louder() -> void:
	var camera := Camera3D.new()
	add_child(camera)
	camera.make_current()
	for good: StringName in Packs.CATALOG:
		check(PackNoises.MATERIALS.has(PackNoises.material(good)), "%s hat kein Material" % good)
	check(PackNoises.material(&"apfel") == &"kiste" and PackNoises.material(&"rotwein") == &"glas" and PackNoises.material(&"mais") == &"dosen", "Falsches Material")
	check(PackNoises.material(&"wasserkasten") == &"kasten" and PackNoises.material(&"toastbrot") == &"kiste", "Toastbrot klirrt")
	check(PackNoises.material(&"rotwein", true) == &"leer", "Leerer Karton klirrt")
	var loud := -INF
	for speed: float in [0.3, 0.8, 1.5, 4.0, 6.0]:
		Noises._playing.clear()
		await physics_frames(4)
		PackNoises.hit(self, &"chips", Vector3(0, 0, -2), speed)
		check(Noises._playing.size() == 1, "Bei %.1f m/s stumm" % speed)
		var player: AudioStreamPlayer3D = Noises._playing.back()
		check(player.stream == Noises.stream(&"put_carton" if speed < PackNoises.HARD else &"drop_carton"), "Falscher Klang bei %.1f m/s" % speed)
		check(player.volume_db > loud, "%.1f m/s ist nicht lauter: %.1f nach %.1f dB" % [speed, player.volume_db, loud])
		loud = player.volume_db
	Noises._playing.clear()
	PackNoises.hit(self, &"chips", Vector3(0, 0, -2), 0.05)
	check(Noises._playing.is_empty(), "Stillstand macht Lärm")


func test_collapse_stays_within_its_voices_and_tidies_up() -> void:
	var camera := Camera3D.new()
	add_child(camera)
	camera.make_current()
	Noises._playing.clear()
	var goods: Array[StringName] = []
	for i in 60:
		goods.append([&"chips", &"rotwein", &"mais", &"wasserkasten"][i % 4])
	PackNoises.collapse(self, Vector3(0, 0, -3), goods)
	var most := 0
	var banged := false
	for i in 120:
		await physics_frames(1)
		most = maxi(most, Noises._playing.size())
		banged = banged or Noises._playing.any(func(player: Variant) -> bool: return is_instance_valid(player) and player.stream == Noises.stream(&"collapse"))
	check(banged and most > 6 and most <= Noises.VOICES, "%d Stimmen" % most)
	check(find_children("*", "Node", true, false).filter(func(node: Node) -> bool: return node is PackNoises.Crash).is_empty(), "Einsturz räumt sich nicht weg")


func test_sliding_and_wobbling_may_be_called_every_frame() -> void:
	var camera := Camera3D.new()
	add_child(camera)
	camera.make_current()
	Noises._playing.clear()
	await physics_frames(200)
	for i in 60:
		PackNoises.slide(self, &"chips", Vector3(0, 0, -2), 1.5)
		PackNoises.wobble(self, Vector3(0, 0, -2), 0.9)
		await physics_frames(1)
	check(Noises._playing.size() in range(3, 7), "%d Geräusche in einer Sekunde" % Noises._playing.size())
