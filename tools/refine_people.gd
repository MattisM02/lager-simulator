extends SceneTree
## Rundet die Netze der Figuren: Wo eine Kante sichtbar knickt, wird sie geteilt, und der neue Punkt liegt auf der Wölbung,
## die die Normalen an beiden Enden vorgeben (PN-Dreiecke). Das alte Netz bleibt als erste Fernstufe, dahinter gröbere.
## Schreibt parts/*.res neu; schon gerundete bleiben, wie sie sind. Danach die Bilder ansehen (tools/figures_show.gd):
##   godot --headless --path . -s res://tools/refine_people.gd -- [Teil des Dateinamens] [messen]

const PARTS := Avatar.FOLDER + "parts/"
## So weit (Meter) darf eine Kante von der Wölbung abweichen: an Kopf und Händen wenig, an der Kleidung mehr.
const SAG := 0.0003
const SAG_CLOTH := 0.0011
## Ab diesem Abstand von der Mitte sind es am Körper die Hände.
const HANDS := 0.45
const SHORTEST := 0.0035
const ROUNDS := 2
## Die Ohren sind klein und stark gebogen, sie bekommen eine Runde mehr und kürzere Kanten.
const SAG_EAR := 0.0001
const SHORTEST_EAR := 0.0012
## Ab diesem Winkel (Kosinus) zwischen zwei Flächen ist es eine Kante: Krempe, Kragen, Saum.
const EDGE := 0.7
## Abweichung der alten Netze, ab der Godot auf sie wechselt.
const OLD_ERROR := 0.004


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if not FileAccess.file_exists(PARTS + "m107_head.res"):
		var whole := Avatar._part_mesh("m107", "head")
		ResourceSaver.save(whole, PARTS + "m107_head.res", ResourceSaver.FLAG_COMPRESS)
	for file in DirAccess.get_files_at(PARTS):
		if not file.ends_with(".res") or (args and args[0] != "messen" and not args[0] in file):
			continue
		var source: ArrayMesh = load(PARTS + file)
		if source.has_meta("lods"):
			continue
		var arrays := source.surface_get_arrays(0)
		# Zweite Bildlage und Punktfarben nutzt der Shader nicht.
		arrays[Mesh.ARRAY_TEX_UV2] = null
		arrays[Mesh.ARRAY_COLOR] = null
		if "body" in file:
			_close_tips(arrays)
		var coarse: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var count: int = arrays[Mesh.ARRAY_VERTEX].size()
		var gaps := _weld_normals(arrays)
		var far := _far(arrays.duplicate(true))
		var ears := AABB()
		if "head" in file:
			var high := source.get_aabb().end.z
			ears = AABB(Vector3(0.066, -0.03, high - 0.2), Vector3(0.05, 0.08, 0.11))
		for i in ROUNDS:
			_split(arrays, "body" in file, "helmet" in file, ears)
		if "head" in file:
			_split(arrays, false, false, ears, true)
		var lods := {OLD_ERROR: coarse}
		lods.merge(far)
		var result := ArrayMesh.new()
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		result.set_meta("skin", source.get_meta("skin"))
		result.set_meta("lods", lods)
		var steps := lods.keys().map(func(key: float) -> String: return "%d ab %.1f mm" % [lods[key].size() / 3, key * 1000])
		print("%s: Punkte %d -> %d, Dreiecke %d -> %d, Fernstufen %s, harte Kanten %d" % [file, count, arrays[Mesh.ARRAY_VERTEX].size(),
				coarse.size() / 3, arrays[Mesh.ARRAY_INDEX].size() / 3, steps, gaps])
		if not "messen" in args:
			ResourceSaver.save(result, PARTS + file, ResourceSaver.FLAG_COMPRESS)
	quit()


static func _key(at: Vector3) -> Vector3i:
	return Vector3i((at * 20000.0).round())


## Punkte an Bildnähten liegen doppelt. Sie brauchen dieselbe Normale, sonst reißt das Netz beim Teilen auf.
func _weld_normals(arrays: Array) -> int:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var same := {}
	for i in points.size():
		same.get_or_add(_key(points[i]), []).append(i)
	var hard := 0
	for group: Array in same.values():
		var sum := Vector3.ZERO
		for i: int in group:
			sum += normals[i]
		if group.any(func(i: int) -> bool: return normals[i].dot(sum.normalized()) < 0.5):
			hard += 1
			continue
		for i: int in group:
			normals[i] = sum.normalized()
	arrays[Mesh.ARRAY_NORMAL] = normals
	return hard


## Schließt Löcher an den Fingerkuppen: m107 fehlen dort in der Vorlage Dreiecke.
func _close_tips(arrays: Array) -> void:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var open := {}
	for t in range(0, indices.size(), 3):
		for k in 3:
			var from := indices[t + k]
			var to := indices[t + (k + 1) % 3]
			var back := [_key(points[to]), _key(points[from])]
			if open.has(back):
				open.erase(back)
			else:
				open[[_key(points[from]), _key(points[to])]] = [from, to]
	# Der Rand läuft andersherum als die Dreiecke daran.
	var next := {}
	for edge: Array in open:
		var spot := points[open[edge][0]]
		if absf(spot.x) > 0.6 and spot.z < 0.95:
			next[edge[1]] = [edge[0], open[edge][1]]
	var closed := 0
	while next:
		var start: Vector3i = next.keys()[0]
		var at := start
		var ring := PackedInt32Array()
		while next.has(at):
			ring.append(next[at][1])
			var after: Vector3i = next[at][0]
			next.erase(at)
			at = after
		if at != start or ring.size() < 3:
			print("  offener Rand mit %d Kanten bleibt" % ring.size())
			continue
		for i in range(1, ring.size() - 1):
			indices.append_array([ring[0], ring[i], ring[i + 1]])
		closed += 1
	arrays[Mesh.ARRAY_INDEX] = indices
	print("  Löcher an den Fingern geschlossen: %d" % closed)


## flat: Kanten bleiben auf ihrer Höhe und runden sich nur waagerecht (Krempe), sonst bleiben sie gerade.
func _split(arrays: Array, cloth: bool, flat: bool, ears: AABB, only_ears := false) -> void:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var each := bones.size() / points.size()
	var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var hard := {}
	var facing := {}
	for i in points.size():
		var key := _key(points[i])
		if facing.has(key) and facing[key].dot(normals[i]) < 0.999:
			hard[key] = true
		facing[key] = normals[i]
	var sides := {}
	var edges := {}
	for at in range(0, corners.size(), 3):
		var out := (points[corners[at + 2]] - points[corners[at]]).cross(points[corners[at + 1]] - points[corners[at]]).normalized()
		for k in 3:
			var one := _key(points[corners[at + k]])
			var two := _key(points[corners[at + (k + 1) % 3]])
			var edge := [one, two] if one < two else [two, one]
			if sides.has(edge) and sides[edge].dot(out) < EDGE:
				edges[edge] = true
			sides[edge] = out
	# Beide Seiten einer Naht entscheiden gleich, denn es zählen nur Ort und Normale.
	var made := {}
	var middle := func(a: int, b: int) -> int:
		var pair := Vector2i(mini(a, b), maxi(a, b))
		if made.has(pair):
			return made[pair]
		var way := points[b] - points[a]
		var bow := -(normals[a] * way.dot(normals[a]) - normals[b] * way.dot(normals[b])) / 8.0
		var middle_at := (points[a] + points[b]) / 2.0
		var ear := ears.has_point(Vector3(absf(middle_at.x), middle_at.y, middle_at.z))
		if only_ears and not ear:
			made[pair] = -1
			return -1
		var one := _key(points[a])
		var two := _key(points[b])
		if not ear and edges.has([one, two] if one < two else [two, one]):
			bow = Vector3(bow.x, bow.y, 0.0) if flat else Vector3.ZERO
		var sag := SAG_EAR if ear else SAG_CLOTH if cloth and absf(points[a].x) < HANDS else SAG
		if way.length() < (SHORTEST_EAR if ear else SHORTEST) or bow.length() < sag or normals[a].dot(normals[b]) < (-0.2 if ear else 0.3) or hard.has(_key(points[a])) or hard.has(_key(points[b])):
			made[pair] = -1
			return -1
		points.append((points[a] + points[b]) / 2.0 + bow.limit_length(way.length() * 0.15))
		normals.append((normals[a] + normals[b]).normalized())
		uvs.append((uvs[a] + uvs[b]) / 2.0)
		if tangents:
			var along := Vector3(tangents[a * 4] + tangents[b * 4], tangents[a * 4 + 1] + tangents[b * 4 + 1], tangents[a * 4 + 2] + tangents[b * 4 + 2]).normalized()
			tangents.append_array([along.x, along.y, along.z, tangents[a * 4 + 3]])
		var pull := {}
		for k in each:
			for end: int in [a, b]:
				pull[bones[end * each + k]] = pull.get(bones[end * each + k], 0.0) + weights[end * each + k] / 2.0
		var order := pull.keys()
		order.sort_custom(func(one: int, other: int) -> bool: return pull[one] > pull[other])
		order = order.slice(0, each)
		var total := 0.0
		for bone: int in order:
			total += pull[bone]
		for k in each:
			bones.append(order[k] if k < order.size() else 0)
			weights.append(pull[order[k]] / total if k < order.size() else 0.0)
		made[pair] = points.size() - 1
		return points.size() - 1
	var kept := PackedInt32Array()
	for at in range(0, corners.size(), 3):
		var c := [corners[at], corners[at + 1], corners[at + 2]]
		var m := [middle.call(c[0], c[1]), middle.call(c[1], c[2]), middle.call(c[2], c[0])]
		match m.count(-1):
			3:
				kept.append_array(c)
			0:
				kept.append_array([c[0], m[0], m[2], m[0], c[1], m[1], m[2], m[1], c[2], m[0], m[1], m[2]])
			2:
				var k: int = 0 if m[0] >= 0 else 1 if m[1] >= 0 else 2
				kept.append_array([c[k], m[k], c[(k + 2) % 3], m[k], c[(k + 1) % 3], c[(k + 2) % 3]])
			1:
				# Die ungeteilte Kante liegt zwischen c[k] und c[k + 1].
				var k := m.find(-1)
				var a: int = c[k]
				var b: int = c[(k + 1) % 3]
				var top: int = c[(k + 2) % 3]
				var right: int = m[(k + 1) % 3]
				var left: int = m[(k + 2) % 3]
				kept.append_array([left, right, top, a, b, right, a, right, left])
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = tangents
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_INDEX] = kept


## Gröbere Stufen aus dem alten Netz, für weit weg.
func _far(arrays: Array) -> Dictionary:
	var coarse: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var maker := ImporterMesh.new()
	maker.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
	maker.generate_lods(60.0, 25.0, [])
	var result := {}
	for i in maker.get_surface_lod_count(0):
		var error := maker.get_surface_lod_size(0, i)
		var corners := maker.get_surface_lod_indices(0, i)
		if error > OLD_ERROR * 1.5 and corners.size() < coarse.size() * 0.7:
			result[error] = corners
	return result
