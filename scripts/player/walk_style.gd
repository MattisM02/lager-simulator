class_name WalkStyle
extends RefCounted
## Wie jemand geht. Fest je Person, allein aus Kleidung und Körper abgeleitet: Im Mehrspieler geht sie bei allen gleich.
## Tempo und Wege kommen von woanders, hier steht nur, wie es aussieht. Aufnahmen: tools/bake_gaits.gd.

const MEN: Array[StringName] = [&"walk", &"walk_easy", &"walk_brisk"]
const WOMEN: Array[StringName] = [&"walk_f", &"walk_f_easy", &"walk_f_brisk"]
## Ab diesem Alter und diesem Bauch (siehe Avatar.outfit) geht man ruhiger.
const OLD := 0.7
const STOUT := 0.04
## So viel länger oder kürzer als üblich sind die Schritte höchstens.
const LENGTH := 0.06

var walk := &"walk"
## Gehen, Joggen, Sprint, siehe GaitMix.
var gaits: Array[StringName] = []
var length := 1.0


func _init(outfit: Dictionary, own: bool) -> void:
	var woman: bool = (outfit.get("body", "m107") as String).begins_with("f")
	walk = WOMEN[0] if woman else MEN[0]
	if not own and not outfit.is_empty():
		_find(outfit, woman)
	gaits.assign([walk, &"run_f", &"sprint_f"] if woman else [walk, &"run", &"sprint"])


func _find(outfit: Dictionary, woman: bool) -> void:
	var code := hash("%s %s %s" % [outfit.get("body", ""), outfit.get("head", ""), outfit.get("vest", "")])
	length = 1.0 + LENGTH * (code / 7 % 201 / 100.0 - 1.0)
	if outfit.has("gait"):
		walk = outfit.gait
	elif not woman and outfit.get("age", 0.0) >= OLD:
		walk = &"walk_calm"
	elif not woman and outfit.get("girth", 0.0) >= STOUT:
		walk = &"walk_broad"
	else:
		walk = (WOMEN if woman else MEN)[code % 3]
