extends TestCase
## Haltungen beim Tragen: Leichtes anders als Schweres, Hände an der Oberfläche, freie Sicht.

const SAMPLES := {&"kiste": [&"aepfel", 1], &"kisten": [&"aepfel", 4], &"kasten": [&"wasserkasten", 2], &"unterarme": [&"hundefutter", 4],
		&"locker": [&"tee", 2], &"seitlich": [&"spiralnudeln", 4], &"gestapelt": [&"mais", 6], &"brust": [&"mehl", 9]}


func _many(good: StringName, count: int) -> Array[StringName]:
	var goods: Array[StringName] = []
	goods.resize(count)
	goods.fill(good)
	return goods


func test_one_pack_is_held_differently_than_many() -> void:
	for id: StringName in SAMPLES:
		check(HoldPose.of(_many(SAMPLES[id][0], SAMPLES[id][1])).id == id, "%s wird %s getragen" % [SAMPLES[id], HoldPose.of(_many(SAMPLES[id][0], SAMPLES[id][1])).id])
	for row: Dictionary in Balance.HOLDS:
		check(SAMPLES.has(row.id), "%s kommt nie vor" % row.id)
	for good: StringName in [&"tee", &"wasser", &"waschpulver", &"mehl"]:
		check(HoldPose.of(_many(good, 1)).id != HoldPose.of(_many(good, Goods.grip(good) * 2)).id, "%s: eine wie viele" % good)


## Für alles im Lager und jede Menge: Hände berühren die Ware und stecken nicht darin, der Bauch auch nicht, und man sieht
## darüber hinweg.
func test_hands_touch_and_nothing_pokes_through() -> void:
	Goods.level = 30
	for good: StringName in Goods.all():
		for count: int in [1, 2, 3, Goods.unit(good), Goods.unit(good) * 2]:
			var goods := _many(good, count)
			var pose := HoldPose.of(goods)
			var name := "%d %s (%s)" % [count, good, pose.id]
			var places := HoldPose.places(goods, pose)
			check(places.size() == Goods.units(goods).size(), name)
			var meshes: Array[Mesh] = []
			for unit in Goods.units(goods):
				meshes.append(Goods.unit_mesh(unit[0], unit[1]))
			var all := LoadRoom.around(places, meshes)
			var held := HoldPose.box(goods, pose)
			check(all.position.y > -0.02 and held.position.y - pose.layer * Goods.CRATE_SIZE.y < 0.03 and all.grow(0.03).encloses(held), "%s: hängt neben den Händen" % name)
			check(all.end.z < -0.15, "%s: steckt %.2f im Bauch" % [name, all.end.z])
			var top: float = pose.height + all.end.y
			check(top < Player.EYE_HEIGHT - 0.1, "%s: %.2f m hoch vor den Augen" % [name, top])
			var free := 0
			for hand in HoldPose.hands(pose, held):
				if hand.is_empty():
					free += 1
					continue
				var at: Vector3 = hand.at.origin
				check(not held.grow(-0.002).has_point(at) and held.grow(0.002).has_point(at), "%s: Hand bei %s, Ware %s" % [name, at, held])
				# Handrücken und Handgelenk bleiben draußen.
				var wrist: Vector3 = hand.at * Vector3(0, WorkerRig.WRIST_UP, WorkerRig.WRIST_BACK)
				check(not held.has_point(wrist), "%s: Handgelenk steckt darin" % name)
			check(free == int(pose.id == &"locker"), "%s: %d Hände frei" % [name, free])


## In der Hand der Spielfigur liegt es genauso, die freie Hand schwingt mit, und beim Dazunehmen springt nichts.
func test_player_uses_the_same_hold() -> void:
	var game: Game = add_scene("res://scenes/main.tscn")
	await physics_frames(3)
	var player := game.player
	for id: StringName in SAMPLES:
		player.carry([])
		player.carry(_many(SAMPLES[id][0], SAMPLES[id][1]))
		await physics_frames(40)
		var hands := player._avatar._rig.hands
		check(hands.size() == 2 and hands.count(null) == int(id == &"locker"), "%s: Hände %s" % [id, hands])
		var held: AABB = player._held_box
		for hand in hands:
			if hand:
				var at := hand.position - Vector3.UP * player.carry_height() - player._heft
				check(held.grow(0.03).has_point(at), "%s: Hand %s neben der Ware %s" % [id, at, held])
	player.carry(_many(&"mehl", 1))
	await physics_frames(30)
	var before := player._carry_nodes[0].global_position
	player.carry(_many(&"mehl", 9))
	await physics_frames(1)
	check(player._carry_nodes[0].global_position.distance_to(before) < 0.12, "Springt um %.2f m" % player._carry_nodes[0].global_position.distance_to(before))
	await physics_frames(60)
	check(absf(player.carry_height() - HoldPose.of(_many(&"mehl", 9)).height) < 0.02, "Kommt nicht zur Ruhe")
	player.carry([])
	await physics_frames(30)
	check(player._avatar._rig.hands.is_empty() and player._avatar.strain < 0.01, "Hände halten noch fest")


## Kein Handgelenk wird beim Tragen weiter verdreht, als es ein Mensch kann; sonst rutschte die Hand von der Ware ab.
func test_wrists_stay_natural_while_carrying() -> void:
	Goods.level = 30
	var game: Game = add_scene("res://scenes/main.tscn")
	await physics_frames(3)
	var rig: WorkerRig = game.player._avatar._rig
	for load: Array in SAMPLES.values() + [[&"reis", 9], [&"traubensaft", 8], [&"hundefutter", 8], [&"weisswein", 5]]:
		game.player.carry([])
		game.player.carry(_many(load[0], load[1]))
		await physics_frames(25)
		for side in 2:
			var name := "%d %s, %s" % [load[1], load[0], ["links", "rechts"][side]]
			var strain := rig.strain[side]
			check(absf(strain.x) < Balance.WRIST_BEND, "%s: %.0f° gebeugt" % [name, rad_to_deg(strain.x)])
			check(-strain.y < Balance.WRIST_THUMB and strain.y < Balance.WRIST_LITTLE, "%s: %.0f° zur Seite" % [name, rad_to_deg(strain.y)])
