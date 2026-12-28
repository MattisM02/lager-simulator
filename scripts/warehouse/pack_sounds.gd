class_name PackSounds
## Geräusche der Regalware. Die eigenen Aufnahmen (carton, glass, film, creak, collapse) liegen im Zweig klang;
## bis er hier ist, springt je ein vorhandenes ein. Danach genügt in play() ein Noises.play(parent, id, at, volume).

## Geräusch -> [Ersatz, Tonhöhe, Lautstärke]
const STAND_IN := {
	&"carton": [&"crate", 0.8, -4.0],
	&"glass": [&"crate", 1.5, -6.0],
	&"film": [&"crate", 1.2, -9.0],
	&"creak": [&"wood", 0.5, -9.0],
	&"collapse": [&"wood", 0.35, 5.0],
}


static func play(parent: Node, id: StringName, at: Vector3, volume := 0.0) -> void:
	var spare: Array = STAND_IN[id]
	Noises.play(parent, spare[0], at, volume + spare[2], spare[1])


## Wie diese Packung beim Anfassen klingt.
static func of(good: StringName) -> StringName:
	match PackModels.LOOKS.get(good, PackModels.PLAIN).form:
		"folie", "sechser", "sack":
			return &"film"
		"weinkarton", "kasten":
			return &"glass"
	return &"carton"
