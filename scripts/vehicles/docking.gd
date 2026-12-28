class_name Docking
## Lenkhilfe beim Einfahren: Wer mit leerer Gabel auf eine Palette zufährt und nicht selbst lenkt, wird sanft auf ihre
## Achse geführt. Gas, Tempo und Anhalten bleiben beim Fahrer, ebenso alles mit Last: Die Punktlandung im Fach ist Können.


## Der Lenkbefehl (-1 bis 1), turn ist der des Fahrers.
static func steer(vehicle: Vehicle, throttle: float, turn: float) -> float:
	# Nur in Richtung der Gabel: load_z > 0 heißt, sie liegt hinten.
	if not vehicle.has_fork or not is_zero_approx(turn) or not vehicle._has_room() or throttle * vehicle.load_z >= 0.0:
		return turn
	var goal := _goal(vehicle)
	if goal.is_empty():
		return turn
	# Ein Kreisbogen führt die starre Achse zu einem Punkt auf der Palettenachse, ein Stück voraus.
	var axle := Vector3(0, 0, vehicle.axle_z)
	var along: Vector3 = goal.along
	var foot: Vector3 = goal.at + along * (axle - goal.at).dot(along)
	var aim := foot + along * Assist.DOCK_AHEAD - axle
	var wanted := atan(-2.0 * aim.x * vehicle.wheelbase / aim.length_squared())
	return clampf(wanted / vehicle.max_steer, -Assist.DOCK_FORCE, Assist.DOCK_FORCE)


## Die Palette, auf die die Gabel zeigt, im Raum des Fahrzeugs: {at, along} oder leer. along zeigt in Fahrtrichtung.
static func _goal(vehicle: Vehicle) -> Dictionary:
	var places: Array[Transform3D] = [Transform3D(Basis.IDENTITY, Hall.EMPTY_STACK)]
	for pallet in Pallet.near(vehicle.get_tree(), vehicle.load_point(), Assist.DOCK_RANGE):
		if pallet.collision_layer != 0:
			places.append(pallet.global_transform)
	var way := signf(vehicle.load_z)
	var result := {}
	var least := Assist.DOCK_SIDE
	for place in places:
		var at := vehicle.to_local(place.origin)
		var ahead := (at.z - vehicle.load_z) * way
		if ahead < -0.1 or ahead > Assist.DOCK_RANGE or absf(at.x) >= least or absf(at.y - vehicle.fork_height) > 0.3:
			continue
		var along := vehicle.global_basis.inverse() * place.basis.z
		along = Vector3(along.x, 0, along.z).normalized() * signf(along.z) * way
		if along.angle_to(Vector3(0, 0, way)) > Assist.DOCK_ANGLE:
			continue
		least = absf(at.x)
		result = {"at": Vector3(at.x, 0, at.z), "along": along}
	return result
