extends TestCase
## Spaßhelme: Sie sitzen an allen neun Köpfen, lassen Ohren und Gesicht frei und kosten nicht viel.

var _avatar: Avatar
## Um so viel sitzt der Kopf der Figur tiefer als der, für den gebaut wird (Avatar._add_gear).
var _lower := Vector3.ZERO


func _figure() -> void:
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
	var shape := _avatar._head_shape()
	var lower := _lower
	return func(from: Vector3, way: Vector3) -> Vector3: return Avatar._on_skin(shape, from + lower, way) - lower


## Die Standardfigur und alle neun Köpfe.
func _heads() -> Array[Dictionary]:
	var looks: Array[Dictionary] = [{}]
	for body: int in [0, 2]:
		for head in Looks.HEADS[body == 2].size():
			looks.append({&"body": body, &"head": head})
	return looks


func _mesh(id: StringName) -> Mesh:
	for holder in _avatar._worn_gear:
		if holder.name == Wearables.LIST[id].gear:
			return (holder.get_node("Gear") as MeshInstance3D).mesh
	return null


## Alle Eckpunkte des Teils, in den Achsen, in denen es gebaut ist.
func _points(id: StringName) -> PackedVector3Array:
	var result := PackedVector3Array()
	var mesh := _mesh(id)
	for surface in mesh.get_surface_count():
		result.append_array(mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX])
	return result


func test_beer_helmet_is_listed_named_and_pictured() -> void:
	var part: Dictionary = Wearables.LIST[&"bierhelm"]
	check(part.slot == &"kopf" and part.tier == 2, "Platz oder Stufe: %s" % part)
	check(part.has("covers") and not part.has("on_helmet") and not part.has("ears"), "Haare, Schutzhelm oder Ohren: %s" % part)
	check(ResourceLoader.exists("res://assets/parts/bierhelm.png"), "Kein Bild für Fundkiste und Spind")
	check(ResourceLoader.exists(FunHelmets.PRINTS), "Kein Druckbogen für die Etiketten")
	TranslationServer.set_locale("en")
	check(TranslationServer.translate(part.name) == "Beer helmet", "Englisch heißt er %s" % TranslationServer.translate(part.name))
	TranslationServer.set_locale("de")
	check(is_equal_approx(FunHelmets.RIM, HairStyles.RIM), "Der Rand liegt nicht dort, wo das Haar geteilt ist")


func test_beer_helmet_fits_every_head() -> void:
	await _figure()
	for look in _heads():
		var who := await _wear(look, &"bierhelm")
		var skin := _skin()
		check(_avatar._worn_gear.size() == 1 and _avatar._helmet_look.get_shader_parameter("stowed"), "%s: Der Schutzhelm ist noch auf" % who)
		# Der Kopf passt in die Schale.
		var top: Vector3 = skin.call(Vector3(0, 2.2, 0), Vector3.DOWN)
		var left: Vector3 = skin.call(Vector3(0.4, 1.74, 0), Vector3.LEFT)
		var back: Vector3 = skin.call(Vector3(0, 1.74, -0.4), Vector3.BACK)
		check(top.y < FunHelmets.RIM + FunHelmets.HIGH - 0.015, "%s: Scheitel bei %.3f, zu hoch für die Schale" % [who, top.y])
		check(left.x < FunHelmets.HALF.x - 0.015, "%s: Kopf %.3f breit, zu breit für die Schale" % [who, left.x])
		check(back.z > 0.02 - FunHelmets.HALF.y, "%s: Hinterkopf bei %.3f, zu tief für die Schale" % [who, back.z])
		# Der Schlauch zum Mund bleibt vor der Haut und endet kurz vor den Lippen.
		var way := FunHelmets._to_mouth(skin)
		var lips: Vector3 = skin.call(Vector3(way[-1].x, way[-1].y, 0.3), Vector3.FORWARD)
		check(lips.z < FunHelmets.MISS, "%s: Der Strahl findet die Lippen nicht" % who)
		check(way[-1].z - lips.z > 0.004 and way[-1].z - lips.z < 0.03, "%s: Mundstück %.3f m vor den Lippen" % [who, way[-1].z - lips.z])
		for i in range(5, way.size() - 1):
			var cheek: Vector3 = skin.call(Vector3(way[i].x, way[i].y, 0.3), Vector3.FORWARD)
			check(cheek.z > FunHelmets.MISS or way[i].z - cheek.z > FunHelmets.HOSE + 0.004, "%s: Der Schlauch steckt bei %s in der Wange" % [who, way[i]])
		# An beiden Ohren bleibt Platz, rechts für den Einzelhörer.
		var ear: Vector3 = WearParts.EARS.get(who, WearParts.EARS["m107"])
		var near_right := INF
		var near_left := INF
		for point in _points(&"bierhelm"):
			near_right = minf(near_right, point.distance_to(ear))
			near_left = minf(near_left, point.distance_to(ear * Vector3(-1, 1, 1)))
		check(near_right > 0.04, "%s: Am rechten Ohr bleiben nur %.3f m für den Hörer" % [who, near_right])
		check(near_left > 0.025, "%s: Der Schlauch kommt dem linken Ohr auf %.3f m nahe" % [who, near_left])
	_avatar.free()


func test_beer_helmet_stays_cheap() -> void:
	await _figure()
	await _wear({}, &"bierhelm")
	var mesh := _mesh(&"bierhelm")
	var corners := 0
	for surface in mesh.get_surface_count():
		corners += (mesh.surface_get_arrays(surface)[Mesh.ARRAY_INDEX] as PackedInt32Array).size()
	check(corners / 3 < 7500, "%d Dreiecke" % (corners / 3))
	check(mesh.get_surface_count() <= 6, "%d Materialien, jedes kostet einen Zeichenaufruf" % mesh.get_surface_count())
	# Nichts hängt unter dem Kinn oder steht weit über den Kopf hinaus.
	var box := AABB(_points(&"bierhelm")[0], Vector3.ZERO)
	for point in _points(&"bierhelm"):
		box = box.expand(point)
	check(box.position.y > 1.58 and box.end.y < 1.92 and absf(box.position.x) < 0.2 and box.end.x < 0.2, "Der Helm reicht von %s bis %s" % [box.position, box.end])
	_avatar.free()
