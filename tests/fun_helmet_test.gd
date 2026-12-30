extends TestCase
## Spaßhelme: Sie sitzen an allen neun Köpfen, lassen Ohren und Gesicht frei, kosten nicht viel, der Schlauch schwingt nur
## leicht, und Seifenblasen bleiben wenige.

const HELMETS: Array[StringName] = [&"bierhelm", &"seifenblasenhelm"]

var _avatar: Avatar
## Um so viel sitzt der Kopf der Figur tiefer als der, für den gebaut wird (Avatar._add_gear).
var _lower := Vector3.ZERO


func _figure() -> void:
	seed(7)
	_avatar = Avatar.new()
	add_child(_avatar)
	await physics_frames(1)


func _wear(look: Dictionary, id: StringName) -> String:
	_avatar.wear({"look": look, "worn": {&"kopf": id}})
	await physics_frames(1)
	_lower = Vector3(0, -0.073, -0.064) if (_avatar.outfit.get("body", "m107") as String).begins_with("f") else Vector3.ZERO
	return _avatar.outfit.get("head", "Standard")


## skin(von, Richtung) wie in Avatar._add_gear, für den Kopf, den die Figur gerade hat.
func _skin() -> Callable:
	var shape := Avatar._head_shape(_avatar.outfit)
	var lower := _lower
	return func(from: Vector3, way: Vector3) -> Vector3: return Avatar._on_skin(shape, from + lower, way) - lower


## Die Standardfigur und alle neun Köpfe.
func _heads() -> Array[Dictionary]:
	var looks: Array[Dictionary] = [{}]
	for body: int in [0, 2]:
		for head in Looks.HEADS[body == 2].size():
			looks.append({&"body": body, &"head": head})
	return looks


func _piece(id: StringName) -> MeshInstance3D:
	for holder in _avatar._worn_gear:
		if holder.name == Wearables.LIST[id].gear:
			return holder.get_node("Gear") as MeshInstance3D
	return null


## Alle Eckpunkte des Teils, in den Achsen, in denen es gebaut ist.
func _points(id: StringName) -> PackedVector3Array:
	var result := PackedVector3Array()
	var mesh := _piece(id).mesh
	for surface in mesh.get_surface_count():
		result.append_array(mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX])
	return result


func _mean(list: Array[int]) -> float:
	var sum := 0
	for value in list:
		sum += value
	return float(sum) / maxi(list.size(), 1)


## Die Figur läuft so lange geradeaus. each(): nach jedem Bild.
func _walk(seconds: float, speed: float, first_person := false, each := Callable()) -> void:
	for i in roundi(seconds * 60.0):
		_avatar.position.x += speed / 60.0
		# Erst update() zeigt den Kopf, oder lässt ihn in der Ich-Sicht weg.
		_avatar.update(null, speed, false, 0.0, first_person)
		await physics_frames(1)
		if each.is_valid():
			each.call()


func test_helmets_are_listed_named_and_pictured() -> void:
	var english := {&"bierhelm": "Beer helmet", &"seifenblasenhelm": "Bubble helmet"}
	for id in HELMETS:
		var part: Dictionary = Wearables.LIST[id]
		check(part.slot == &"kopf" and part.has("covers") and not part.has("on_helmet") and not part.has("ears"), "%s: Platz, Haare, Schutzhelm oder Ohren: %s" % [id, part])
		check(ResourceLoader.exists("res://assets/parts/%s.png" % id), "%s: kein Bild für Fundkiste und Spind" % id)
		TranslationServer.set_locale("en")
		check(TranslationServer.translate(part.name) == english[id], "%s heißt auf Englisch %s" % [id, TranslationServer.translate(part.name)])
		TranslationServer.set_locale("de")
	check(Wearables.LIST[&"bierhelm"].tier == 2 and Wearables.LIST[&"seifenblasenhelm"].tier == 3, "Der Seifenblasenhelm liegt nicht eine Stufe über dem Bierhelm")
	check(ResourceLoader.exists(FunHelmets.PRINTS), "Kein Druckbogen für die Etiketten")
	check(is_equal_approx(FunHelmets.RIM, HairStyles.RIM), "Der Rand liegt nicht dort, wo das Haar geteilt ist")


func test_helmets_fit_every_head() -> void:
	await _figure()
	for id in HELMETS:
		for look in _heads():
			var who := "%s an %s" % [id, await _wear(look, id)]
			var skin := _skin()
			check(_avatar._worn_gear.size() == 1 and _avatar._helmet_look.get_shader_parameter("stowed"), "%s: Der Schutzhelm ist noch auf" % who)
			# Der Kopf passt in die Schale.
			var top: Vector3 = skin.call(Vector3(0, 2.2, 0), Vector3.DOWN)
			var left: Vector3 = skin.call(Vector3(0.4, 1.74, 0), Vector3.LEFT)
			var back: Vector3 = skin.call(Vector3(0, 1.74, -0.4), Vector3.BACK)
			check(top.y < FunHelmets.RIM + FunHelmets.HIGH - 0.012, "%s: Scheitel bei %.3f, zu hoch für die Schale" % [who, top.y])
			check(left.x < FunHelmets.HALF.x - 0.015, "%s: Kopf %.3f breit, zu breit für die Schale" % [who, left.x])
			check(back.z > 0.02 - FunHelmets.HALF.y * FunHelmets.BACK, "%s: Hinterkopf bei %.3f, zu tief für die Schale" % [who, back.z])
			# An beiden Ohren bleibt Platz, rechts für den Einzelhörer.
			var ear: Vector3 = WearParts.EARS.get(_avatar.outfit.get("head", "m107"), WearParts.EARS["m107"])
			var near_right := INF
			var near_left := INF
			for point in _points(id):
				near_right = minf(near_right, point.distance_to(ear))
				near_left = minf(near_left, point.distance_to(ear * Vector3(-1, 1, 1)))
			check(near_right > 0.04, "%s: Am rechten Ohr bleiben nur %.3f m für den Hörer" % [who, near_right])
			check(near_left > 0.025, "%s: Der Helm kommt dem linken Ohr auf %.3f m nahe" % [who, near_left])
			if id != &"bierhelm":
				continue
			# Der Schlauch zum Mund bleibt vor der Haut und endet kurz vor den Lippen.
			var way := FunHelmets._to_mouth(skin)
			var lips: Vector3 = skin.call(Vector3(way[-1].x, way[-1].y, 0.3), Vector3.FORWARD)
			check(lips.z < FunHelmets.MISS, "%s: Der Strahl findet die Lippen nicht" % who)
			check(way[-1].z - lips.z > 0.004 and way[-1].z - lips.z < 0.03, "%s: Mundstück %.3f m vor den Lippen" % [who, way[-1].z - lips.z])
			for i in range(5, way.size() - 1):
				var cheek: Vector3 = skin.call(Vector3(way[i].x, way[i].y, 0.3), Vector3.FORWARD)
				check(cheek.z > FunHelmets.MISS or way[i].z - cheek.z > FunHelmets.HOSE + 0.004, "%s: Der Schlauch steckt bei %s in der Wange" % [who, way[i]])
	_avatar.free()


func test_helmets_stay_cheap() -> void:
	await _figure()
	for id in HELMETS:
		await _wear({}, id)
		var mesh := _piece(id).mesh
		var corners := 0
		for surface in mesh.get_surface_count():
			corners += (mesh.surface_get_arrays(surface)[Mesh.ARRAY_INDEX] as PackedInt32Array).size()
		check(corners / 3 < 7500, "%s: %d Dreiecke" % [id, corners / 3])
		check(mesh.get_surface_count() <= 6, "%s: %d Materialien, jedes kostet einen Zeichenaufruf" % [id, mesh.get_surface_count()])
		# Nichts hängt unter dem Kinn oder steht weit über den Kopf hinaus.
		var box := AABB(_points(id)[0], Vector3.ZERO)
		for point in _points(id):
			box = box.expand(point)
		check(box.position.y > 1.58 and box.end.y < 1.94 and absf(box.position.x) < 0.2 and box.end.x < 0.2, "%s reicht von %s bis %s" % [id, box.position, box.end])
	_avatar.free()


func test_hose_sways_a_little_and_comes_to_rest() -> void:
	await _figure()
	await _wear({}, &"bierhelm")
	var motion := _piece(&"bierhelm").get_node("Motion") as HelmetMotion
	await _walk(0.2, 0.0)
	var most := 0.0
	# Kopfschütteln: zwei Mal je Sekunde 25 cm hin und her.
	for i in 90:
		_avatar.position.x = sin(i / 60.0 * TAU * 2.0) * 0.25
		await _walk(1.0 / 60.0, 0.0)
		var sway := motion.sway
		most = maxf(most, sway.length())
		check(sway.length() <= HelmetMotion.REACH + 0.0001 and sway.z >= 0.0, "Der Schlauch schlägt %s aus" % sway)
	check(most > 0.003, "Der Schlauch rührt sich nicht (%.4f m)" % most)
	await _walk(3.0, 0.0)
	check(motion.sway.length() < 0.0006, "Der Schlauch schwingt nach drei Sekunden noch %.4f m" % motion.sway.length())
	_avatar.free()


func test_bubbles_rise_when_walking_and_more_when_running() -> void:
	await _figure()
	await _wear({}, &"seifenblasenhelm")
	await _walk(4.0, 0.0)
	check(get_tree().get_nodes_in_group(SoapBubbles.GROUP).is_empty(), "Im Stehen entstehen Blasen")
	var motion := _piece(&"seifenblasenhelm").get_node("Motion") as HelmetMotion
	var most := [0]
	var off := [0.0]
	# Wie viele Blasen in jedem Bild zugleich da sind.
	var seen: Array[int] = []
	var count := func() -> void:
		seen.append(0)
		for each: SoapBubbles in get_tree().get_nodes_in_group(SoapBubbles.GROUP):
			seen[-1] = each.count()
			most[0] = maxi(most[0], each.count())
			for bubble in each._bubbles:
				if bubble.age < 0.02:
					off[0] = maxf(off[0], bubble.at.distance_to(motion.global_position))
	await _walk(20.0, Balance.WALK_SPEED, false, count)
	var pool := SoapBubbles.of(_avatar)
	var walked := pool.blown
	check(walked >= 12 and walked <= 34, "Beim Gehen entstanden in 20 s %d Blasen" % walked)
	check(pool._bubbles.all(func(bubble: SoapBubbles.Bubble) -> bool: return bubble.age < 0.6 or bubble.at.y > 1.9), "Die Blasen steigen nicht")
	await _walk(20.0, Balance.WALK_SPEED * Balance.SPRINT, false, count)
	var ran := pool.blown - walked
	check(ran > walked, "Beim Rennen entstanden %d Blasen, beim Gehen %d" % [ran, walked])
	check(most[0] > 0 and most[0] <= SoapBubbles.MOST_EACH[0], "Eine Person hatte %d Blasen zugleich" % most[0])
	check(off[0] < 0.25, "Eine Blase entstand %.2f m neben dem Ring" % off[0])
	# Auf den ersten Blick: im Gehen 3 bis 5 zugleich, im Rennen 8 bis 12. Gezählt ab der achten Sekunde.
	var walking := _mean(seen.slice(480, 1200))
	var running := _mean(seen.slice(1680, 2400))
	check(walking > 2.5 and walking < 6.0, "Im Gehen sind im Mittel %.1f Blasen zugleich da" % walking)
	check(running > 7.5 and running <= 12.0, "Im Rennen sind im Mittel %.1f Blasen zugleich da" % running)
	# Bleibt sie stehen, platzen die letzten, und der Vorrat ruht.
	await _walk(SoapBubbles.LIFE.y + SoapBubbles.POP + 0.5, 0.0)
	check(pool.count() == 0 and not pool.visible and not pool.is_processing(), "Nach dem Stehenbleiben sind noch %d Blasen da" % pool.count())
	_avatar.free()
	pool.free()


func test_bubbles_are_capped_and_fewer_on_low() -> void:
	await _figure()
	var pool := SoapBubbles.of(_avatar)
	for level in SoapBubbles.MOST.size():
		pool.level = level
		for i in 50:
			pool.blow(1, Vector3(0, 2, 0), Vector3.ZERO)
		check(pool.count(1) == SoapBubbles.MOST_EACH[level], "Stufe %d: eine Person hat %d Blasen" % [level, pool.count(1)])
		for owner in range(2, 40):
			for i in 10:
				pool.blow(owner, Vector3(owner, 2, 0), Vector3.ZERO)
		check(pool.count() == SoapBubbles.MOST[level], "Stufe %d: in der Halle sind %d Blasen" % [level, pool.count()])
		check(pool.multimesh.instance_count >= pool.count(), "Stufe %d: mehr Blasen als Plätze im Netz" % level)
		await physics_frames(roundi((SoapBubbles.LIFE.y + SoapBubbles.POP) * 60.0) + 5)
		check(pool.count() == 0, "Stufe %d: Blasen platzen nicht von selbst" % level)
	check(SoapBubbles.MOST[2] < SoapBubbles.MOST[0] and SoapBubbles.MOST_EACH[2] < SoapBubbles.MOST_EACH[0], "Auf niedriger Grafik gibt es nicht weniger Blasen")
	_avatar.free()
	pool.free()


func test_bubble_in_front_of_the_eyes_pops_at_once() -> void:
	await _figure()
	var camera := Camera3D.new()
	add_child(camera)
	camera.position = Vector3(5, 1.7, 5)
	camera.make_current()
	var pool := SoapBubbles.of(_avatar)
	pool.blow(1, camera.position + Vector3(0, 0, -0.15), Vector3.ZERO)
	pool.blow(2, camera.position + Vector3(0, 0.8, -1.0), Vector3.ZERO)
	await physics_frames(roundi(SoapBubbles.POP * 60.0) + 3)
	check(pool.count(1) == 0, "Eine Blase hängt 15 cm vor der Kamera")
	check(pool.count(2) == 1, "Eine ferne Blase ist gleich geplatzt")
	_avatar.free()
	camera.free()
	pool.free()


func test_first_person_shows_no_helmet_and_blows_above_the_eyes() -> void:
	await _figure()
	await _wear({}, &"seifenblasenhelm")
	var camera := Camera3D.new()
	_avatar.add_child(camera)
	camera.position = Vector3(0, 1.66, -0.08)
	camera.make_current()
	await _walk(0.3, 0.0, true)
	var piece := _piece(&"seifenblasenhelm")
	var whole := (piece.get_parent().get_parent() as Node3D).global_basis.get_scale().y
	check(piece.global_basis.get_scale().y < 0.01 * whole, "In der Ich-Sicht ist der Helm noch %.3f groß" % (piece.global_basis.get_scale().y / whole))
	var low := [INF]
	var old := [0.0]
	var watch := func() -> void:
		for each: SoapBubbles in get_tree().get_nodes_in_group(SoapBubbles.GROUP):
			for bubble in each._bubbles:
				old[0] = maxf(old[0], bubble.age)
				if bubble.age < 0.05:
					low[0] = minf(low[0], bubble.at.y - camera.global_position.y)
	await _walk(15.0, Balance.WALK_SPEED, true, watch)
	var pool := SoapBubbles.of(_avatar)
	check(pool.blown >= 2, "In der Ich-Sicht entstehen keine Blasen")
	check(low[0] > 0.2, "Eine Blase entsteht %.2f m über den Augen" % low[0])
	check(old[0] > 1.0, "Die Blasen platzen gleich wieder, die älteste wurde %.2f s alt" % old[0])
	_avatar.free()
	pool.free()


func test_locker_keeps_every_head_part_within_reach() -> void:
	var game: Game = add_scene("res://scenes/main.tscn")
	await physics_frames(2)
	var view: WardrobeView = (game.get_node("Hud") as Hud)._wardrobe
	game.day.locker_used.emit()
	view.turn_to(WardrobeView.Page.PARTS)
	view._choose_slot(&"kopf")
	var count := Wearables.of_slot(&"kopf").size() + 1
	for line: int in [0, count / 2, count - 1]:
		view._pick(line)
		await physics_frames(3)
		var shown: Array = view._grid.get_children().map(func(card: Button) -> int: return card.pressed.get_connections()[0].callable.get_bound_arguments()[0])
		check(shown.size() <= WardrobeView.ACROSS * WardrobeView.DOWN, "Kachel %d gewählt: %d Kacheln stehen da" % [line, shown.size()])
		check(line in shown, "Kachel %d gewählt, zu sehen sind %s" % [line, shown])
		check(view._panel.get_combined_minimum_size().y <= 700.0, "Kachel %d gewählt: Der Spind ist %d hoch" % [line, view._panel.get_combined_minimum_size().y])
	view.close()
