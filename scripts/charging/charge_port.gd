class_name ChargePort
extends Node3D
## Ladeklappe vorn an einem Gerät: Haube am Scharnier, darunter Batterie und Buchse. Kennt das Ladegerät, dessen Stecker steckt.

## Haube am Scharnier; aufgeklappt dreht sie sich um ihre X-Achse nach oben.
var lid := Node3D.new()
## Was man nur bei offener Haube sieht; geschlossen wird es nicht gezeichnet.
var inside := Node3D.new()
## Sitz des Steckers, siehe PowerCable.grip.
var socket := Node3D.new()
var charger: Charger:
	set(value):
		charger = value
		_glow()
var open := false
var _angle := 0.0
var _spin := 0.0
var _lamp := Geo.material(Color(0.25, 0.95, 0.4), 0.35, 0.0, 1.0).duplicate() as StandardMaterial3D


func _init() -> void:
	add_child(lid)
	add_child(socket)
	add_child(inside)
	inside.hide()
	set_physics_process(false)
	_glow()


## Teilt die Punkte eines Materials an der Ebene z = at: Was davor liegt, kommt in den vorderen Teil. Beide bleiben hohl.
static func split(whole: Geo, mat: Material, at: float, gap: float) -> Array[Geo]:
	var arrays: Array = Geo.parts(whole.mesh())[0]
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var result: Array[Geo] = []
	for front: bool in [true, false]:
		var edge := at - gap / 2.0 if front else at + gap / 2.0
		var way := -1.0 if front else 1.0
		var spots := PackedVector3Array()
		var outs := PackedVector3Array()
		var order := PackedInt32Array()
		for t in range(0, indices.size(), 3):
			var kept: Array[Vector3] = []
			var facing: Array[Vector3] = []
			for k in 3:
				var a := indices[t + k]
				var b := indices[t + (k + 1) % 3]
				var inside := (points[a].z - edge) * way
				var next := (points[b].z - edge) * way
				if inside >= 0.0:
					kept.append(points[a])
					facing.append(normals[a])
				if inside * next < 0.0:
					var share := inside / (inside - next)
					kept.append(points[a].lerp(points[b], share))
					facing.append(normals[a].lerp(normals[b], share).normalized())
			for k in range(1, kept.size() - 1):
				for corner: int in [0, k, k + 1]:
					order.append(spots.size())
					spots.append(kept[corner])
					outs.append(facing[corner])
		var part := []
		part.resize(Mesh.ARRAY_MAX)
		part[Mesh.ARRAY_VERTEX] = spots
		part[Mesh.ARRAY_NORMAL] = outs
		part[Mesh.ARRAY_INDEX] = order
		result.append(Geo.new().append(mat, part, Transform3D.IDENTITY, Basis.IDENTITY))
	return result


## Rahmen und Wanne an der Schnittkante: Der Rand folgt dem Umriss des Teils, hole (x/y) ist die Öffnung, floor_z ihr Grund.
static func tray(into: Geo, shell: Geo, shell_mat: Material, rim: Material, lining: Material, edge: float, hole: Rect2, floor_z: float) -> void:
	var middle := hole.get_center()
	var by_angle := {}
	for spot in (Geo.parts(shell.mesh())[0][Mesh.ARRAY_VERTEX] as PackedVector3Array):
		if absf(spot.z - edge) < 0.0002:
			var flat := Vector2(spot.x, spot.y) - middle
			by_angle[snappedf(flat.angle(), 0.01)] = flat
	var angles := by_angle.keys()
	angles.sort()
	var face := signf(edge - floor_z)
	var half := hole.size / 2.0
	var count := angles.size()
	for i in count:
		var ring: Array[Vector2] = []
		for angle: float in [angles[i], angles[(i + 1) % count]]:
			var outer: Vector2 = by_angle[angle]
			var share := minf(half.x / maxf(absf(outer.x), 0.0001), half.y / maxf(absf(outer.y), 0.0001))
			ring.append(outer + middle)
			ring.append(outer * share + middle)
		var out := [Vector3(ring[0].x, ring[0].y, edge), Vector3(ring[2].x, ring[2].y, edge), Vector3(ring[3].x, ring[3].y, edge), Vector3(ring[1].x, ring[1].y, edge)]
		_quad(into, rim, out, Vector3(0, 0, face))
	var a := hole.position
	var b := hole.end
	var near := [Vector3(a.x, a.y, edge), Vector3(b.x, a.y, edge), Vector3(b.x, b.y, edge), Vector3(a.x, b.y, edge)]
	var deep := near.map(func(spot: Vector3) -> Vector3: return Vector3(spot.x, spot.y, floor_z))
	_quad(into, lining, deep, Vector3(0, 0, face))
	for i in 4:
		var j := (i + 1) % 4
		var inward: Vector3 = Vector3(middle.x, middle.y, 0) - (near[i] + near[j]) / 2.0
		inward.z = 0.0
		_quad(into, lining, [near[i], near[j], deep[j], deep[i]], inward.normalized())


static func _quad(into: Geo, mat: Material, corners: Array, normal: Vector3) -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	var facing := PackedVector3Array([normal, normal, normal, normal])
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array(corners)
	arrays[Mesh.ARRAY_NORMAL] = facing
	# Vorderseite im Uhrzeigersinn
	var turns: float = (corners[1] - corners[0]).cross(corners[2] - corners[0]).dot(normal)
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 2, 1, 0, 3, 2] if turns > 0.0 else [0, 1, 2, 0, 2, 3])
	into.append(mat, arrays, Transform3D.IDENTITY, Basis.IDENTITY)


## Lämpchen an der Buchse: aus oder leuchtend, solange geladen wird.
func lamp() -> Material:
	return _lamp


func _glow() -> void:
	_lamp.emission_energy_multiplier = 2.4 if charger else 0.0
	_lamp.albedo_color = Color(0.25, 0.95, 0.4) if charger else Color(0.05, 0.12, 0.07)


func set_open(to: bool) -> void:
	# Mit steckendem Stecker geht sie nicht zu.
	if open == to or (not to and charger):
		return
	open = to
	inside.show()
	set_physics_process(true)
	Noises.play(self, &"locker_open" if to else &"hand_grip", lid.global_position, -9.0, 1.25)


## Weit genug auf, um den Stecker anzusetzen.
func is_open() -> bool:
	return open and _angle > deg_to_rad(Balance.CHARGE_LID.angle) * 0.8


func is_shut() -> bool:
	return not open and _angle <= 0.0


func _physics_process(delta: float) -> void:
	var goal := deg_to_rad(Balance.CHARGE_LID.angle) if open else 0.0
	_spin += ((goal - _angle) * Balance.CHARGE_LID.pull - _spin * (Balance.CHARGE_LID.brake if open else Balance.CHARGE_LID.shut_brake)) * delta
	_angle += _spin * delta
	if _angle < 0.0:
		_angle = 0.0
		if _spin < -1.0:
			Noises.play(self, &"locker_close", lid.global_position, -8.0, 1.2)
		_spin *= -0.18
	if absf(_spin) < 0.02 and absf(goal - _angle) < 0.002:
		_angle = goal
		_spin = 0.0
		set_physics_process(false)
		inside.visible = open
	lid.rotation.x = _angle


## Mit steckendem Kabel kommt das Gerät nur so weit, bis es strafft. Gibt das erlaubte Tempo zurück.
func leash(speed: float, next: Transform3D, vehicle: Node3D) -> float:
	if charger == null or speed == 0.0:
		return speed
	var cable := charger.cable
	var now := cable.pull_at(socket.global_transform)
	var then := cable.pull_at(next * vehicle.global_transform.affine_inverse() * socket.global_transform)
	# Um eine Ecke gelegt ist es schon früher zu Ende.
	if then > now and (then > 0.99 or cable.stretch > 1.02):
		return 0.0
	return clampf(speed, -Balance.PLUGGED_PACE, Balance.PLUGGED_PACE)
