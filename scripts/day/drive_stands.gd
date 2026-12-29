class_name DriveStands
extends RefCounted
## Was neben der Straße der Heimfahrt für die Gelegenheiten steht (Drive.CHANCES): Haltebucht mit Stand,
## Feldweg am Stau vorbei, Einmündung im Dorf. Dazu die Mitbringsel, die danach auf dem Armaturenbrett fahren.

const HALF := DriveScene.HALF
## So weit vor dem Stand steht sein Schild.
const SIGN_AHEAD := 150.0


## Rechts der Straße freihalten, was die Gelegenheiten brauchen? Dann weichen Leitpfosten und Bäume aus.
static func needs(drive: Drive, place: float) -> bool:
	for chance in drive.chances:
		match chance.kind:
			&"feldweg":
				if place > chance.from - 5.0 and place < chance.at + 30.0:
					return true
			&"anhalten":
				if place > chance.at - 40.0 and place < chance.at + 40.0:
					return true
			&"vorlassen":
				if absf(place - chance.at) < 11.0:
					return true
	return false


static func build(scene: DriveScene, drive: Drive) -> void:
	for chance in drive.chances:
		match chance.kind:
			&"feldweg":
				# Ohne Glanz, sonst machte die tiefe Sonne eine helle Straße daraus.
				var earth := scene._field(Color(0.42, 0.31, 0.19))
				var side := DriveScene.LANE + Drive.TRACK_SIDE
				scene._strip(earth, chance.from, chance.at + 24.0, side - 1.5, side + 1.5, 0.006)
				for x: float in [-0.75, 0.75]:
					scene._strip(scene._field(Color(0.25, 0.17, 0.1)), chance.from, chance.at + 24.0, side + x - 0.22, side + x + 0.22, 0.012)
				# Auffahrt und Abfahrt überbrücken den Grünstreifen.
				scene._strip(earth, chance.from, chance.from + 105.0, HALF - 0.1, side, 0.004)
				scene._strip(earth, chance.at - 20.0, chance.at + 24.0, HALF - 0.1, side, 0.004)
			&"anhalten":
				scene._strip(Geo.asphalt(), chance.at - 34.0, chance.at + 26.0, HALF - 0.05, HALF + 3.9, 0.004)
				_stand(scene, drive, chance)
			&"vorlassen":
				var yaw := rad_to_deg(drive.spot(chance.at + 3.0).basis.get_euler().y)
				var geo := Geo.new()
				geo.box(Geo.asphalt(), Vector3(16.0, 0.02, 5.2), drive.spot(chance.at + 3.0, HALF + 7.8) * Vector3(0, 0.03, 0), Vector3(0, yaw, 0))
				geo.box(Geo.material(Color(0.86, 0.86, 0.82), 0.8), Vector3(0.35, 0.02, 2.3), drive.spot(chance.at + 3.0, HALF + 2.3) * Vector3(0, 0.035, -1.2), Vector3(0, yaw, 0))
				scene._instance(geo, &"Junction", false)


## Wo der Wartende steht: quer in der Einmündung, dann im Bogen auf die Spur. share: 0 wartet noch, 1 ist er auf der Straße.
static func guest_at(drive: Drive, chance: Drive.Chance, share: float) -> Transform3D:
	var from := drive.spot(chance.at + 3.0, HALF + 5.0)
	from.basis = from.basis.rotated(Vector3.UP, PI / 2)
	var to := drive.spot(chance.at + 3.0, DriveScene.LANE)
	var way := smoothstep(0.0, 1.0, share)
	var place := from.origin.lerp(to.origin, way) + to.basis.z * sin(way * PI) * 1.1
	return Transform3D(Basis(from.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), way * way)), place + Vector3.UP * 0.04)


static func _stand(scene: DriveScene, drive: Drive, chance: Drive.Chance) -> void:
	var where := drive.spot(chance.at + 8.0, HALF + 6.0)
	# Der Tisch schaut dem Ankommenden entgegen, etwas zur Straße gedreht.
	where.basis = where.basis.rotated(Vector3.UP, deg_to_rad(-22.0))
	var title := StringName(chance.what)
	var tone: Color = {&"hofladen": Color(0.72, 0.3, 0.08), &"eis": Color(0.75, 0.35, 0.42), &"flohmarkt": Color(0.15, 0.36, 0.42),
			&"blumen": Color(0.75, 0.55, 0.06), &"fundkiste": Color(0.3, 0.34, 0.36)}[title]
	var node := Node3D.new()
	scene.add_child(node)
	node.transform = where
	var geo := Geo.new()
	var wood := Geo.textured("wood", Color(0.7, 0.55, 0.38), 0.9)
	geo.box(wood, Vector3(2.6, 0.06, 0.8), Vector3(0, 0.82, 0), Vector3.ZERO, 0.01)
	geo.box(wood, Vector3(2.5, 0.62, 0.04), Vector3(0, 0.48, 0.32))
	for x: float in [-1.25, 1.25]:
		geo.box(wood, Vector3(0.07, 0.8, 0.7), Vector3(x, 0.4, 0))
		if title != &"fundkiste":
			for z: float in [-0.75, 0.45]:
				geo.rod(wood, 0.03, Vector3(x * 1.08, 0, z), Vector3(x * 1.08, 2.35 if z < 0.0 else 2.1, z), 8)
	if title != &"fundkiste":
		var cloth := Geo.material(tone, 0.95)
		var light := Geo.material(Color(0.88, 0.86, 0.8), 0.95)
		for i in 9:
			geo.box(light if i % 2 else cloth, Vector3(0.335, 0.02, 1.6), Vector3(-1.34 + i * 0.335, 2.27, -0.12), Vector3(9, 0, 0))
			geo.box(light if i % 2 else cloth, Vector3(0.335, 0.2, 0.02), Vector3(-1.34 + i * 0.335, 2.04, 0.67))
	# Auf dem Tisch liegt, was man mitnehmen kann, in groß und mehrfach.
	for i in 5:
		gift(geo, title, Transform3D(Basis().rotated(Vector3.UP, i * 1.3).scaled(Vector3.ONE * (4.2 if title != &"flohmarkt" or i % 2 else 3.0)), Vector3(-1.0 + i * 0.5, 0.85, 0.05 + (i % 2) * 0.12)))
	geo.instance(node, "Stand")
	if title != &"fundkiste":
		var seller := Avatar.new()
		seller.outfit = Crew.outfit(int(chance.at) % Crew.LOOKS.size()).merged({"gear": []}, true)
		node.add_child(seller)
		seller.position = Vector3(0.5, 0, -0.75)
		seller.rotation.y = PI
		seller.dress(false)
		scene.seller = seller
	# Schild weit davor, damit man sich entscheiden kann, und noch einmal am Stand.
	for spot: Array in [[drive.spot(chance.at - SIGN_AHEAD, HALF + 1.7), 0.0], [drive.spot(chance.at - 12.0, HALF + 4.9), 0.0]]:
		_board(scene, spot[0], tone, String(Drive.STANDS[title].name))


static func _board(scene: DriveScene, at: Transform3D, tone: Color, text: String) -> void:
	var geo := Geo.new()
	var node := Node3D.new()
	scene.add_child(node)
	node.transform = at
	var wood := Geo.textured("wood", Color(0.62, 0.48, 0.33), 0.9)
	var label := Geo.sign_text(node, text.to_upper(), Vector3(0, 1.35, 0.045), Lettering.GATE, Color(0.96, 0.94, 0.88))
	var wide := label.font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.font_size).x * label.pixel_size + 0.3
	for x: float in [-1.0, 1.0]:
		geo.rod(wood, 0.035, Vector3(x * wide * 0.36, 0, 0), Vector3(x * wide * 0.36, 1.6, 0), 8)
	geo.box(Geo.material(tone, 0.9), Vector3(wide, 0.55, 0.05), Vector3(0, 1.35, 0.01), Vector3.ZERO, 0.02)
	geo.instance(node, "Sign")


## Ein Mitbringsel, gut faustgroß. frame: wo und wie groß.
static func gift(geo: Geo, id: StringName, frame: Transform3D) -> void:
	var size := frame.basis.get_scale().x
	var put := func(mat: Material, radius: float, at: Vector3, stretch := Vector3.ONE) -> void: geo.sphere(mat, radius * size, frame * at, stretch, 14)
	var turn := frame.basis.get_euler() * 180.0 / PI
	match id:
		&"hofladen":
			var skin := Geo.material(Color(0.85, 0.32, 0.04), 0.6)
			for i in 6:
				var way := Vector3(cos(i * TAU / 6), 0, sin(i * TAU / 6))
				put.call(skin, 0.022, way * 0.015 + Vector3(0, 0.022, 0), Vector3(1, 0.95, 1))
			geo.rod(Geo.material(Color(0.25, 0.28, 0.1), 0.9), 0.004 * size, frame * Vector3(0, 0.038, 0), frame * Vector3(0.006, 0.056, 0), 6)
		&"eis":
			geo.cylinder(Geo.material(Color(0.9, 0.85, 0.75), 0.7), 0.017 * size, 0.045 * size, frame * Vector3(0, 0.0225, 0), Vector3.ZERO, 0.025 * size, 16)
			geo.cylinder(Geo.material(Color(0.8, 0.35, 0.42), 0.7), 0.0205 * size, 0.012 * size, frame * Vector3(0, 0.026, 0), Vector3.ZERO, 0.0228 * size, 16)
			for i in 3:
				geo.rod(Geo.material([Color(0.1, 0.25, 0.6), Color(0.75, 0.1, 0.08), Color(0.85, 0.65, 0.1)][i], 0.5), 0.0035 * size, frame * Vector3(-0.006 + i * 0.006, 0.01, 0), frame * Vector3(-0.022 + i * 0.022, 0.1 - i * 0.008, 0.004), 6)
		&"flohmarkt":
			var fur := Geo.material(Color(0.42, 0.24, 0.1), 0.95)
			var dark := Geo.material(Color(0.05, 0.035, 0.03), 0.6)
			put.call(fur, 0.021, Vector3(0, 0.026, -0.018), Vector3(0.9, 0.85, 1.5))
			for x: float in [-1.0, 1.0]:
				for z: float in [-0.04, 0.004]:
					geo.rod(fur, 0.006 * size, frame * Vector3(x * 0.011, 0.022, z), frame * Vector3(x * 0.012, 0.0, z), 8)
				put.call(dark, 0.0085, Vector3(x * 0.018, 0.053, 0.014), Vector3(0.5, 1.5, 0.9))
				put.call(dark, 0.0026, Vector3(x * 0.007, 0.062, 0.034))
			put.call(fur, 0.017, Vector3(0, 0.056, 0.018), Vector3(1, 0.95, 1.05))
			put.call(fur, 0.009, Vector3(0, 0.05, 0.036))
			put.call(dark, 0.004, Vector3(0, 0.053, 0.045))
		&"blumen":
			geo.cylinder(Geo.material(Color(0.6, 0.27, 0.15), 0.9), 0.014 * size, 0.032 * size, frame * Vector3(0, 0.016, 0), Vector3.ZERO, 0.02 * size, 14)
			geo.rod(Geo.material(Color(0.16, 0.36, 0.08), 0.9), 0.003 * size, frame * Vector3(0, 0.03, 0), frame * Vector3(0, 0.088, 0.004), 6)
			for i in 12:
				var way := Vector3(cos(i * TAU / 12), sin(i * TAU / 12), 0)
				put.call(Geo.material(Color(0.95, 0.68, 0.03), 0.7), 0.008, Vector3(0, 0.09, 0.01) + way * 0.019, Vector3(1, 1, 0.35))
			put.call(Geo.material(Color(0.18, 0.09, 0.03), 0.95), 0.014, Vector3(0, 0.09, 0.012), Vector3(1, 1, 0.45))
		&"fundkiste":
			var yellow := Geo.material(Color(0.95, 0.72, 0.03), 0.45)
			put.call(yellow, 0.024, Vector3(0, 0.02, 0), Vector3(0.95, 0.8, 1.25))
			put.call(yellow, 0.016, Vector3(0, 0.047, 0.012))
			put.call(yellow, 0.009, Vector3(0, 0.032, -0.028), Vector3(1, 1, 1.2))
			geo.box(Geo.material(Color(0.95, 0.3, 0.04), 0.5), Vector3(0.014, 0.004, 0.014) * size, frame * Vector3(0, 0.044, 0.031), turn)
			for x: float in [-1.0, 1.0]:
				put.call(Geo.material(Color(0.02, 0.02, 0.02), 0.4), 0.0025, Vector3(x * 0.007, 0.052, 0.026))
