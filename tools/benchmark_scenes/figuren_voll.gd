extends "res://tools/benchmark_scenes/figuren_schlicht.gd"
## Dieselben sechs mit den aufwendigsten Frisuren, Schnurrbart und Teilen an jedem Platz.


func outfit(i: int) -> Dictionary:
	var worn := {}
	for id: StringName in Wearables.LIST:
		var place: StringName = Wearables.LIST[id].slot
		if place != &"kopf" and (not worn.has(place) or (id.hash() + i) % 3 == 0):
			worn[place] = id
	return {"look": {&"body": i % 3, &"hairdo": 2 + i % 5, &"moustache": 2 if i % 3 < 2 else 0, &"bare": 1}, "worn": worn}
