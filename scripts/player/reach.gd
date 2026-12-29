class_name Reach
## Was am Boden liegt und welches Ding davon man meint. Gilt für alles in der Gruppe „lying“, siehe LooseCrate.


## Das Ding, auf das man blickt, oder null. width: So weit darf der Blick danebenliegen. fits(Ding): Passt es noch in die Hände?
static func looked_at(tree: SceneTree, eye: Vector3, gaze: Vector3, width: float, reach: float, fits := Callable()) -> Node3D:
	var best: Node3D = null
	var least := INF
	for node: Node3D in tree.get_nodes_in_group("lying"):
		var way: Vector3 = node.grip_point() - eye
		var along := way.dot(gaze)
		# Was noch fliegt, greift man nicht aus der Luft.
		if node is LooseCrate and node.flying:
			continue
		if along <= 0.0 or way.length() > reach or fits.is_valid() and not fits.call(node):
			continue
		var beside := (way - gaze * along).length()
		# Je weiter weg, desto kleiner sieht man es: Erst zählt der Blick, dann die Nähe.
		var score := beside + along * 0.1
		if beside < width and score < least and (not fits.is_valid() or fits.call(node)):
			least = score
			best = node
	return best


## So weit weg wirkt es, wenn man nicht genau hinsieht: Vor einem zählt mehr als hinter einem.
static func score(offset: Vector3, facing: Vector3) -> float:
	return offset.length() - 0.7 * facing.dot(offset.normalized())
