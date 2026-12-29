extends TestCase
## Schrift in der Halle steht nur in den Stufen aus Lettering.


func test_the_hall_uses_only_the_named_heights() -> void:
	var game: Game = add_scene("res://scenes/main.tscn")
	await get_tree().process_frame
	await get_tree().process_frame
	var allowed := Lettering.STEPS.duplicate()
	allowed.append_array([Lettering.FACADE, Lettering.ROOF])
	var seen := {}
	for label: Label3D in game.find_children("*", "Label3D", true, false):
		if label.billboard != BaseMaterial3D.BILLBOARD_DISABLED or _is_free(label):
			continue
		var height := label.pixel_size * label.font_size
		seen[snappedf(height, 0.001)] = true
		check(allowed.any(func(step: float) -> bool: return is_equal_approx(step, height)), "„%s“ (%s) ist %.3f m hoch" % [label.text, game.get_path_to(label), height])
	check(seen.size() >= 6, "Nur %d Höhen gefunden" % seen.size())


func test_lit_boards_hold_their_longest_line() -> void:
	var face := Lettering.face()
	for line: Array in [["LKW FÜLLEN: PRÄMIE", Lettering.HALL, GateBoards.SIZE.x], ["NOCH 2 BIS +€1,500", Lettering.HALL, GateBoards.SIZE.x],
			["EILAUFTRAG", Lettering.HALL, RushSign.SIZE.x], ["0:00  ×2", Lettering.GROUND, RushSign.SIZE.x]]:
		var wide: float = face.get_string_size(line[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 100).x / 100.0 * line[1]
		check(wide < line[2] - 0.15, "„%s“ braucht %.2f von %.2f m" % [line[0], wide, line[2]])


## Bildschirme an Fahrzeugen und was das Personal zeigt, folgen eigenen Regeln.
func _is_free(node: Node) -> bool:
	while node:
		if node is Vehicle or node is CrewMember:
			return true
		node = node.get_parent()
	return false
