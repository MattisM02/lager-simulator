class_name PackSounds
## Geräusche der Regalware.


static func play(parent: Node, id: StringName, at: Vector3, volume := 0.0) -> void:
	Noises.play(parent, id, at, volume)


## Wie diese Packung beim Anfassen klingt.
static func of(good: StringName) -> StringName:
	match PackModels.LOOKS.get(good, PackModels.PLAIN).form:
		"folie", "sechser", "sack":
			return &"film"
		"weinkarton", "kasten":
			return &"glass"
	return &"carton"
