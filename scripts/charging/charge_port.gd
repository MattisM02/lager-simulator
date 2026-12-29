class_name ChargePort
extends Node3D
## Ladeklappe vorn an einem Gerät: Haube am oberen Scharnier, darunter die Batterie mit einem kurzen Kabel und der Buchse (female).
## Die Buchse steckt entweder auf dem festen Stecker im Gerät (fahrbereit) oder am Stecker des Ladekabels (lädt).

enum Link { DRIVE, LOOSE, CHARGE }

## Haube am Scharnier; aufgeklappt dreht sie sich um ihre X-Achse nach oben und bleibt stehen.
var lid := Node3D.new()
## Was man nur bei offener Haube sieht; geschlossen wird es nicht gezeichnet und nicht gerechnet.
var inside := Node3D.new()
## Sitze der Buchse: auf dem Gerätestecker und, beim Laden, in der Ablage davor (siehe PowerCable.grip).
var seat := Node3D.new()
var cradle := Node3D.new()
## Hier kommt das Batteriekabel aus der Batterie.
var outlet := Node3D.new()
var lead: PowerCable
## Sitz für den Stecker des Ladekabels, fest an der Buchse.
var mate := Node3D.new()
var link := Link.DRIVE
var charger: Charger
var open := false
var _angle := 0.0
var _spin := 0.0
var _lamp := Geo.material(Color(0.25, 0.95, 0.4), 0.35, 0.0, 1.0).duplicate() as StandardMaterial3D
var _flash := StandardMaterial3D.new()
var _blink := 0.0
var _hint: Array[MeshInstance3D] = []


func _init() -> void:
	add_child(lid)
	add_child(inside)
	for node: Node3D in [seat, cradle, outlet]:
		inside.add_child(node)
	inside.hide()
	set_physics_process(false)
	set_process(false)
	_flash.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flash.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_glow()


func _ready() -> void:
	lead = PowerCable.new(outlet, Balance.BATTERY_LEAD)
	lead.grip = seat
	inside.add_child(lead)
	BatteryPlug.female(lead.plug)
	mate.rotation.y = PI
	lead.plug.add_child(mate)
	lead.pause(true)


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
	_lamp.emission_energy_multiplier = 2.4 if link == Link.CHARGE else 0.0
	_lamp.albedo_color = Color(0.25, 0.95, 0.4) if link == Link.CHARGE else Color(0.05, 0.12, 0.07)


## Die Haube geht erst zu, wenn die Buchse wieder im Gerät steckt: So sieht man immer, warum es nicht fährt.
func set_open(to: bool) -> bool:
	if open == to:
		return true
	if not to and link != Link.DRIVE:
		show_why()
		return false
	open = to
	if to and not inside.visible:
		inside.show()
		lead.pause(false)
	set_physics_process(true)
	Noises.play(self, &"locker_open" if to else &"hand_grip", lid.global_position, -9.0, 1.25)
	return true


func is_open() -> bool:
	return open and _angle > deg_to_rad(Balance.CHARGE_LID.angle) * 0.8


func is_shut() -> bool:
	return not open and _angle <= 0.0


## Fahrbereit: Batterie verbunden und Haube zu.
func can_drive() -> bool:
	return link == Link.DRIVE and not open


## Zieht die Buchse vom Gerätestecker oder hebt sie auf. Am Ladekabel bleibt sie.
func pull(hand: Node3D) -> bool:
	if not is_open() or link == Link.CHARGE:
		return false
	if link == Link.DRIVE:
		Noises.play(self, &"cubicle_bolt", seat.global_position, -7.0, 0.7)
	_set_link(Link.LOOSE, hand)
	return true


## Lässt die Buchse los: Sie hängt am kurzen Kabel.
func let_go() -> void:
	if link == Link.LOOSE:
		_set_link(Link.LOOSE, null)


## Steckt die Buchse zurück auf den Gerätestecker.
func connect_drive() -> bool:
	if link != Link.LOOSE or not is_open():
		return false
	_set_link(Link.DRIVE, seat)
	Noises.play(self, &"cubicle_bolt", seat.global_position, -4.0, 0.8)
	return true


## Nur für Charger: Buchse und Ladestecker sind verbunden oder getrennt.
func set_charger(to: Charger) -> void:
	charger = to
	_set_link(Link.CHARGE if to else Link.LOOSE, cradle if to else null)


func _set_link(to: Link, grip: Node3D) -> void:
	link = to
	lead.firm = grip == seat or grip == cradle
	lead.grip = grip
	_glow()


## Kurzes Zeichen, warum nichts fährt: Die lose Buchse blinkt, sonst die offene Haube.
func show_why() -> void:
	if _blink > 0.0:
		return
	_blink = Balance.CHARGE_LID.blink
	var part: Node3D = lid if link == Link.DRIVE else lead.plug
	_hint.assign(part.find_children("*", "MeshInstance3D", true, false))
	for mesh in _hint:
		mesh.material_overlay = _flash
	if link == Link.DRIVE:
		_spin -= 1.6
		set_physics_process(true)
	set_process(true)
	Noises.play(self, &"hand_grip", lid.global_position, -8.0, 0.8)


func _process(delta: float) -> void:
	_blink = maxf(_blink - delta, 0.0)
	var share: float = 1.0 - _blink / float(Balance.CHARGE_LID.blink)
	_flash.albedo_color = Color(1.0, 0.6, 0.15) * (2.0 * pow(sin(share * TAU), 2.0))
	_flash.albedo_color.a = 1.0
	if _blink == 0.0:
		for mesh in _hint:
			mesh.material_overlay = null
		_hint.clear()
		set_process(false)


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
		if not open:
			inside.hide()
			lead.pause(true)
	lid.rotation.x = _angle


## Geschoben kommt das Gerät mit steckendem Kabel nur so weit, bis es strafft. Gibt das erlaubte Tempo zurück.
func leash(speed: float, next: Transform3D, vehicle: Node3D) -> float:
	if charger == null or speed == 0.0:
		return speed
	var cable := charger.cable
	var now := cable.pull_at(mate.global_transform)
	var then := cable.pull_at(next * vehicle.global_transform.affine_inverse() * mate.global_transform)
	# Um eine Ecke gelegt ist es schon früher zu Ende.
	return 0.0 if then > now and (then > 0.99 or cable.stretch > 1.02) else speed
