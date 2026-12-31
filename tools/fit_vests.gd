extends SceneTree
## Lässt die Weste am Körper anliegen: Sie ist im Modell ein dicker Mantel, dessen Ränder bis 3 cm abstehen.
## Schreibt die neue Lage der Punkte als Meta "fit" (Punkte), "fit_turn" (Normalen), "fit_bones" und "fit_weights" in
## parts/<Körper>_body.res.
## Die Ruhepose bleibt, denn an ihr hängen alle Höhen im Shader; Avatar setzt "fit" erst danach ein.
## Nach tools/refine_people.gd aufrufen, beliebig oft:
##   godot --headless --path . -s res://tools/fit_vests.gd -- [m107] [m108] [f101]

const FOLDER := "res://assets/characters/worker/"
## Körper und wie hell die Fläche der Weste im Bild mindestens ist, dunkler ist der Rand
const PEOPLE := {"m107": 0.82, "m108": 0.92, "f101": 0.92}
## So dick bleibt der Rand, und so weit reicht das Anlegen in die Fläche hinein, in Metern.
const RIM := 0.004
const REACH := 0.08
## Höchstens so weit rückt der Stoff nach innen.
const MOST := 0.02
## So weit gleicht der Rand seine Nachbarn an, sonst wird er zackig.
const SMOOTH := 0.025
## Bögen an Armloch und Hals: so weit reicht das Glätten. Am Hals weniger, sonst rutscht die Weste über das Funkgerät.
const ROUND := 0.045
const ROUND_NECK := 0.03
## Taille: Höhe, halbe Breite des Bereichs, Einzug an der Seite und vorn als Anteil
const WAIST := [1.1, 0.12, 0.075, 0.05]
const ARMS := ["UpperArm", "Forearm", "Hand", "Finger"]

enum {OTHER, RIM_SIDE, FACE}


func _init() -> void:
	_fit_all.call_deferred()


func _fit_all() -> void:
	var wanted := OS.get_cmdline_user_args()
	for person: String in PEOPLE:
		if wanted.is_empty() or person in wanted:
			await _fit(person)
	quit()


func _fit(person: String) -> void:
	var path := FOLDER + "parts/%s_body.res" % person
	var mesh: ArrayMesh = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var raise := 0.068 if person.begins_with("f") else 0.0
	# Gleiche Stellen zusammenfassen: An den Nähten der Textur liegen Punkte doppelt.
	var spots := {}
	var spot_of := PackedInt32Array()
	var places: Array[Vector3] = []
	for point in points:
		var key := (point * 50000.0).round()
		if not spots.has(key):
			spots[key] = places.size()
			places.append(point)
		spot_of.append(spots[key])
	var kinds := _kinds(arrays, person, raise)
	# Normalen der Außenfläche und Nachbarn über den Rand
	var out: Array[Vector3] = []
	out.resize(places.size())
	var linked: Array[Dictionary] = []
	var on := [{}, {}, {}]
	for i in places.size():
		linked.append({})
	for t in kinds.size():
		var three := [spot_of[corners[t * 3]], spot_of[corners[t * 3 + 1]], spot_of[corners[t * 3 + 2]]]
		var way := (places[three[2]] - places[three[0]]).cross(places[three[1]] - places[three[0]])
		if way.dot(normals[corners[t * 3]]) < 0.0:
			way = -way
		for k in 3:
			on[kinds[t]][three[k]] = true
			if kinds[t] == FACE:
				out[three[k]] += way
			elif kinds[t] == RIM_SIDE:
				linked[three[k]][three[(k + 1) % 3]] = true
				linked[three[k]][three[(k + 2) % 3]] = true
	# Wie hoch steht jeder Punkt der Außenkante über der Innenkante?
	var edge: Array[Dictionary] = []
	for spot: int in on[RIM_SIDE]:
		if on[FACE].has(spot):
			var up := out[spot]
			if places[spot].z + raise < 1.06:
				# Der Saum legt sich an die Hüfte, statt hochzurutschen.
				up.z = 0.0
			up = up.normalized()
			var foot := Vector3.INF
			var least := INF
			for inner in _across(spot, linked, on):
				var way := places[spot] - places[inner]
				var aside := (way - up * way.dot(up)).length()
				if aside < least and way.dot(up) > 0.0:
					least = aside
					foot = places[inner]
			if foot != Vector3.INF:
				edge.append({"at": places[spot], "up": up, "foot": foot, "tall": (places[spot] - foot).dot(up)})
	var tall := edge.map(func(one: Dictionary) -> float: return one.tall)
	tall.sort()
	print("%s: %d Randpunkte, Höhe Mitte %.1f mm, 90 %% %.1f mm" % [person, edge.size(), tall[tall.size() / 2] * 1000.0, tall[tall.size() * 9 / 10] * 1000.0])
	# Alles über der Innenkante rückt im selben Verhältnis zusammen, auch Kragen und Hemd: So bleibt jede Lage über der anderen.
	var moved: Array[Vector3] = places.duplicate()
	for spot in places.size():
		var at := places[spot]
		if absf(at.x) > 0.3 or at.z + raise < 0.8:
			continue
		var up := Vector3.ZERO
		var above := 0.0
		var rim := 0.0
		var weight := 0.0
		var nearest := INF
		for one in edge:
			var away := at.distance_to(one.at)
			nearest = minf(nearest, minf(away, at.distance_to(one.foot)))
			var near := exp(-away * away / (SMOOTH * SMOOTH)) + 1e-12
			up += one.up * near
			above += (at - one.foot).dot(one.up) * near
			rim += one.tall * near
			weight += near
		above /= weight
		rim /= weight
		if nearest < REACH and above > 0.0 and rim > RIM:
			var press := minf(rim - RIM, MOST) / rim
			moved[spot] = at - up.normalized() * minf(above, rim * 1.3) * press * smoothstep(REACH, 0.0, nearest)
	# Armloch und Halsausschnitt sind im Modell Vielecke: zu Bögen glätten, die Umgebung geht mit.
	var bent: Array[Vector3] = []
	for one in edge:
		var middle := Vector3.ZERO
		var weight := 0.0
		var wide := lerpf(ROUND_NECK, ROUND, smoothstep(0.12, 0.16, absf(one.at.x)))
		for other in edge:
			var near: float = exp(-one.at.distance_squared_to(other.at) / (wide * wide)) * maxf(one.up.dot(other.up), 0.0)
			middle += other.at * near
			weight += near
		bent.append((middle / weight - one.at) * smoothstep(1.2, 1.26, one.at.z + raise))
	for spot in places.size():
		var sum := Vector3.ZERO
		var weight := 0.0
		var nearest := INF
		for k in edge.size():
			var away: float = minf(places[spot].distance_to(edge[k].at), places[spot].distance_to(edge[k].foot))
			nearest = minf(nearest, away)
			var near := exp(-away * away / (0.012 * 0.012)) + 1e-12
			sum += bent[k] * near
			weight += near
		moved[spot] += sum / weight * smoothstep(0.05, 0.0, nearest)
	# Das Unterhemd am Hals bleibt, sonst klafft ein Spalt zum Kopf.
	for spot in places.size():
		var at := places[spot]
		if at.y < 0.0 and at.z + raise > 1.36:
			moved[spot] = at.lerp(moved[spot], maxf(smoothstep(0.045, 0.075, absf(at.x)), smoothstep(1.4, 1.36, at.z + raise)))
	# Taille für alle Lagen zugleich, nur die Arme nicht
	var limbs := _limbs(arrays, mesh.get_meta("skin"))
	for i in points.size():
		var spot := spot_of[i]
		if limbs[i] >= 0.0 and places[spot] != Vector3.INF:
			var rest := places[spot]
			var tuck: float = exp(-pow((rest.z + raise - WAIST[0]) / WAIST[1], 2.0)) * (1.0 - limbs[i])
			moved[spot].x -= rest.x * WAIST[2] * tuck
			moved[spot].y -= (rest.y + 0.02) * WAIST[3] * tuck
			places[spot] = Vector3.INF
	var guides := _tuck_in(person, moved, corners, spot_of, kinds, on, limbs, raise)
	_follow(mesh, arrays, spot_of, guides)
	_press_edges(person, mesh, moved, corners, spot_of, kinds, limbs, raise, await _poses(person))
	var fitted := PackedVector3Array()
	for i in points.size():
		fitted.append(moved[spot_of[i]])
	mesh.set_meta("fit", fitted)
	mesh.set_meta("fit_turn", _turned(points, fitted, normals, corners))
	ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS)


## Hose und Hemd bleiben am Saum hinter der Weste, sonst stehen ihre Dreiecke zackig davor. Kurz unter dem Saum läuft das aus.
## Gibt je Stelle zurück, welchem Punkt der Weste sie folgt und wie sehr.
func _tuck_in(person: String, moved: Array[Vector3], corners: PackedInt32Array, spot_of: PackedInt32Array, kinds: PackedByteArray,
		on: Array, limbs: PackedFloat32Array, raise: float) -> Dictionary:
	const GAP := 0.009
	const BELOW := 0.045
	const FOLLOW := 0.1
	var guides := {}
	var sources := PackedInt32Array()
	var faces := PackedVector3Array()
	for t in kinds.size():
		if kinds[t] != OTHER:
			sources.append(corners[t * 3])
			for k in 3:
				faces.append(moved[spot_of[corners[t * 3 + k]]])
	var vest := TriangleMesh.new()
	vest.create_from_faces(faces)
	var arm := {}
	for i in limbs.size():
		arm[spot_of[i]] = maxf(arm.get(spot_of[i], 0.0), limbs[i])
	var count := 0
	var most := 0.0
	for spot in moved.size():
		var at := moved[spot]
		if on[FACE].has(spot) or on[RIM_SIDE].has(spot) or arm.get(spot, 0.0) > 0.05 or at.z + raise < 0.8 or at.z + raise > 1.06:
			continue
		var axis := Vector3(0, -0.02, at.z)
		var way := Vector3(at.x, at.y + 0.02, 0)
		var wide := way.length()
		way /= wide
		var up := 0.0
		while up < FOLLOW:
			var hit := vest.intersect_ray(axis + Vector3(0, 0, up), way * 1000.0)
			if not hit.is_empty():
				guides[spot] = [sources[hit.face_index], smoothstep(FOLLOW, 0.02, up)]
				var room: float = Vector2(hit.position.x, hit.position.y + 0.02).length() - GAP
				if wide > room and up < BELOW:
					var back := (wide - room) * (1.0 - up / BELOW)
					moved[spot] -= way * back
					count += 1
					most = maxf(most, back)
				break
			up += 0.005
	print("%s: %d Punkte hinter die Weste, höchstens %.1f mm" % [person, count, most * 1000.0])
	return guides


## Auch zwischen seinen Punkten bleibt der Stoff hinter der Weste: Seine Dreiecke sind groß, ihre Kanten stünden sonst davor.
## Geprüft wird im Stehen und im Gehen, denn erst die Beine schieben die Hose nach vorn.
func _press_edges(person: String, mesh: ArrayMesh, moved: Array[Vector3], corners: PackedInt32Array, spot_of: PackedInt32Array,
		kinds: PackedByteArray, limbs: PackedFloat32Array, raise: float, poses: Array) -> void:
	const BEHIND := 0.004
	const FAR := 0.03
	const PARTS := 5
	const TURNS := 8
	var before := moved.duplicate()
	var cover: Array[PackedInt32Array] = []
	var under: Array[PackedInt32Array] = []
	var used := {}
	var owned := {}
	for t in kinds.size():
		var three := PackedInt32Array([spot_of[corners[t * 3]], spot_of[corners[t * 3 + 1]], spot_of[corners[t * 3 + 2]]])
		var high := (moved[three[0]].z + moved[three[1]].z + moved[three[2]].z) / 3.0 + raise
		if high < 0.8 or high > 1.1 or limbs[corners[t * 3]] > 0.05 or kinds[t] == RIM_SIDE:
			continue
		(cover if kinds[t] == FACE else under).append(three)
		for spot in three:
			used[spot] = true
			if kinds[t] == FACE:
				owned[spot] = true
	var bones: PackedInt32Array = mesh.get_meta("fit_bones")
	var weights: PackedFloat32Array = mesh.get_meta("fit_weights")
	var each := bones.size() / spot_of.size()
	var left := 0
	for turn in TURNS:
		left = 0
		for pose: Array in poses:
			var turned := {}
			var now := {}
			for i in spot_of.size():
				var spot := spot_of[i]
				if not used.has(spot) or turned.has(spot):
					continue
				var mixed := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)
				for k in each:
					var one: Transform3D = pose[bones[i * each + k]]
					var much := weights[i * each + k]
					mixed.basis.x += one.basis.x * much
					mixed.basis.y += one.basis.y * much
					mixed.basis.z += one.basis.z * much
					mixed.origin += one.origin * much
				turned[spot] = mixed
				now[spot] = mixed * moved[spot]
			var faces := PackedVector3Array()
			for three in under:
				for spot in three:
					faces.append(now[spot])
			var cloth := TriangleMesh.new()
			cloth.create_from_faces(faces)
			var push := {}
			for three in cover:
				var rest := (moved[three[0]] + moved[three[1]] + moved[three[2]]) / 3.0
				var way: Vector3 = ((turned[three[0]] as Transform3D).basis * Vector3(rest.x, rest.y + 0.02, 0)).normalized()
				for i in PARTS + 1:
					for j in PARTS + 1 - i:
						var at: Vector3 = (now[three[0]] * i + now[three[1]] * j + now[three[2]] * (PARTS - i - j)) / PARTS
						var hit := cloth.intersect_segment(at + way * FAR, at - way * BEHIND)
						if hit.is_empty():
							continue
						var deep: float = (hit.position - at).dot(way) + BEHIND
						var below: PackedInt32Array = under[hit.face_index]
						var share := Geometry3D.get_triangle_barycentric_coords(hit.position, now[below[0]], now[below[1]], now[below[2]])
						left += 1 if deep > BEHIND + 0.001 else 0
						for k in 3:
							if not owned.has(below[k]) and share[k] * deep > push.get(below[k], Vector3.ZERO).length():
								push[below[k]] = way * share[k] * deep
			for spot: int in push:
				moved[spot] -= (turned[spot] as Transform3D).basis.inverse() * push[spot]
	var most := 0.0
	for spot in moved.size():
		most = maxf(most, moved[spot].distance_to(before[spot]))
	print("%s: Kanten in %d Haltungen bis %.1f mm nach innen, %d Stellen stehen noch vor" % [person, poses.size(), most * 1000.0, left])


## Wie die Knochen im Stehen und in einigen Augenblicken des Gehens liegen, je Haltung eine Reihe nach Nummer im Skin.
func _poses(person: String) -> Array:
	var result := []
	for speed: float in [0.0, 1.4]:
		var avatar := Avatar.new()
		root.add_child(avatar)
		avatar.wear({"look": {&"body": Looks.BODIES.find(person)}})
		for i in 90:
			avatar.update(null, speed, false, 0.0, false)
			await process_frame
			if i < 40 or (i - 40) % (50 if speed == 0.0 else 6) != 0:
				continue
			for shown: MeshInstance3D in avatar.find_children("*", "MeshInstance3D", true, false):
				if shown.skin and shown.is_visible_in_tree():
					var skeleton: Skeleton3D = shown.get_node(shown.skeleton)
					var pose: Array[Transform3D] = []
					for k in shown.skin.get_bind_count():
						var bone := shown.skin.get_bind_bone(k)
						if bone < 0:
							bone = skeleton.find_bone(shown.skin.get_bind_name(k))
						pose.append(skeleton.get_bone_global_pose(bone) * shown.skin.get_bind_pose(k))
					result.append(pose)
					break
		avatar.free()
	return result


## Der Stoff unter dem Saum geht mit denselben Knochen wie die Weste darüber. Vorher zog ihn schon im Stehen das Bein nach vorn.
func _follow(mesh: ArrayMesh, arrays: Array, spot_of: PackedInt32Array, guides: Dictionary) -> void:
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var new_bones := bones.duplicate()
	var new_weights := weights.duplicate()
	var each := bones.size() / spot_of.size()
	for i in spot_of.size():
		if not guides.has(spot_of[i]):
			continue
		var guide: Array = guides[spot_of[i]]
		var mixed := {}
		for k in each:
			var own := bones[i * each + k]
			var other := bones[guide[0] * each + k]
			mixed[own] = mixed.get(own, 0.0) + weights[i * each + k] * (1.0 - guide[1])
			mixed[other] = mixed.get(other, 0.0) + weights[guide[0] * each + k] * guide[1]
		var order := mixed.keys()
		order.sort_custom(func(a: int, b: int) -> bool: return mixed[a] > mixed[b])
		order.resize(mini(order.size(), each))
		var sum := 0.0
		for bone: int in order:
			sum += mixed[bone]
		for k in each:
			new_bones[i * each + k] = order[k] if k < order.size() else 0
			new_weights[i * each + k] = mixed[order[k]] / sum if k < order.size() else 0.0
	mesh.set_meta("fit_bones", new_bones)
	mesh.set_meta("fit_weights", new_weights)


## Was jedes Dreieck ist, verrät seine Farbe im Bild: leuchtend orange oder grau die Fläche, dunkelorange der Rand.
func _kinds(arrays: Array, person: String, raise: float) -> PackedByteArray:
	var picture := Image.load_from_file(FOLDER + "%s_body_color.jpg" % person)
	var size := picture.get_size()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var at: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var result := PackedByteArray()
	for t in range(0, corners.size(), 3):
		var a := corners[t]
		var b := corners[t + 1]
		var c := corners[t + 2]
		var middle := (points[a] + points[b] + points[c]) / 3.0
		var kind := OTHER
		if absf(middle.x) < 0.26 and middle.z + raise > 0.88:
			var seen: Array[Color] = []
			for share: Vector3 in [Vector3.ONE / 3.0, Vector3(0.6, 0.2, 0.2), Vector3(0.2, 0.6, 0.2), Vector3(0.2, 0.2, 0.6)]:
				var spot := (at[a] * share.x + at[b] * share.y + at[c] * share.z).posmod(1.0)
				seen.append(picture.get_pixel(mini(int(spot.x * size.x), size.x - 1), mini(int(spot.y * size.y), size.y - 1)))
			seen.sort_custom(func(one: Color, two: Color) -> bool: return one.v < two.v)
			var color := seen[1].lerp(seen[2], 0.5)
			if color.s > 0.55 and color.r >= color.g and color.g >= color.b:
				kind = RIM_SIDE if color.v < PEOPLE[person] else FACE
			elif color.s < 0.3 and color.v > 0.55 and middle.z + raise < 1.3:
				kind = FACE
		result.append(kind)
	return result


## Punkte der Innenkante, die über höchstens fünf Kanten des Rands erreichbar sind.
func _across(from: int, linked: Array[Dictionary], on: Array) -> Array[int]:
	var seen := {from: true}
	var front: Array[int] = [from]
	for step in 5:
		var further: Array[int] = []
		var found: Array[int] = []
		for spot in front:
			for other: int in linked[spot]:
				if not seen.has(other):
					seen[other] = true
					further.append(other)
					if on[OTHER].has(other):
						found.append(other)
		if not found.is_empty():
			return found
		front = further
	return []


## Wie sehr jeder Punkt an den Armen hängt, 0 bis 1.
func _limbs(arrays: Array, skin: Skin) -> PackedFloat32Array:
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var count: int = arrays[Mesh.ARRAY_VERTEX].size()
	var each := bones.size() / count
	var arm := []
	for i in skin.get_bind_count():
		var title := String(skin.get_bind_name(i))
		arm.append(ARMS.any(func(part: String) -> bool: return part in title))
	var result := PackedFloat32Array()
	for i in count:
		var sum := 0.0
		for k in each:
			if arm[bones[i * each + k]]:
				sum += weights[i * each + k]
		result.append(clampf(sum, 0.0, 1.0))
	return result


## Die Normalen drehen sich so weit mit, wie sich die Fläche dreht; harte Kanten bleiben hart.
func _turned(before: PackedVector3Array, after: PackedVector3Array, normals: PackedVector3Array, corners: PackedInt32Array) -> PackedVector3Array:
	var was := PackedVector3Array()
	var now := PackedVector3Array()
	was.resize(before.size())
	now.resize(before.size())
	for t in range(0, corners.size(), 3):
		var a := corners[t]
		var b := corners[t + 1]
		var c := corners[t + 2]
		var old := (before[c] - before[a]).cross(before[b] - before[a])
		var new := (after[c] - after[a]).cross(after[b] - after[a])
		for k: int in [a, b, c]:
			was[k] += old
			now[k] += new
	var result := PackedVector3Array()
	for i in before.size():
		if was[i].length_squared() < 1e-16 or now[i].length_squared() < 1e-16 or was[i].normalized().dot(now[i].normalized()) < -0.5:
			result.append(normals[i])
		else:
			result.append((Quaternion(was[i].normalized(), now[i].normalized()) * normals[i]).normalized())
	return result
