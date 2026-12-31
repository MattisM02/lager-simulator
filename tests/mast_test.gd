extends TestCase
## Hoher Mast des Staplers: fünf Ebenen, eingefahren durch jedes Tor.

const FREE := Vector3(0, 0, 8)


func test_mast_reaches_the_fifth_level_in_time() -> void:
	var game: Game = add_scene("res://scenes/main.tscn")
	var player: Player = game.get_node("Player")
	await physics_frames(10)
	game._order_timer = 1000.0
	player.crew = null
	game.lend_forklift()
	var lift: Forklift = get_tree().get_nodes_in_group("vehicles").filter(func(v: Vehicle) -> bool: return v is Forklift)[0]
	check(lift.fork_max + 2.0 < Hall.HEIGHT, "Die Last stößt ans Dach")
	lift.fork_max = Balance.FORK_TOP
	lift.global_transform = Transform3D(Basis.IDENTITY, FREE)
	player.enter(lift)
	lift.grab(Pallet.create(&"aepfel", 8))
	await physics_frames(5)
	check(_top(lift) < 3.1, "Eingefahren %.2f m hoch" % _top(lift))
	lift._fork_target = 9.4
	var frames := 0
	while lift._fork_target >= 0.0 and frames < 900:
		await physics_frames(1)
		frames += 1
	print("    Mast: 9,4 m in %.1f s, oben %.2f m, Last bis %.2f m" % [frames / 60.0, _top(lift), lift.fork_height + lift.load_pallet.height()])
	check(is_equal_approx(lift.fork_height, 9.4) and frames < 60 * 8, "%.1f m in %.1f s" % [lift.fork_height, frames / 60.0])
	check(maxf(_top(lift), lift.fork_height + 2.05) < 11.6, "Ausgefahren %.2f m hoch" % _top(lift))
	# Kein Rahmen fährt aus dem davor heraus.
	var below := 0.0
	for frame in lift._frames:
		check(frame.position.y - below < Forklift.MAST_LONG - 0.4, "Rahmen verliert den davor")
		below = frame.position.y
	# Angetippt bleibt die Gabel fein.
	lift.fork_height = 5.0
	Input.action_press("fork_up")
	await physics_frames(20)
	Input.action_release("fork_up")
	check(absf(lift.fork_height - 5.0) < 0.3, "Fährt beim Tippen %.2f m" % (lift.fork_height - 5.0))


func _top(lift: Forklift) -> float:
	var result := 0.0
	for mesh: MeshInstance3D in lift.find_children("*", "MeshInstance3D", true, false):
		if mesh.is_visible_in_tree() and not lift.load_pallet.is_ancestor_of(mesh) and mesh.get_parent() in lift._frames + [lift]:
			result = maxf(result, (mesh.global_transform * mesh.get_aabb()).end.y)
	return result
