extends SceneTree
## Verschiebt neue Ware die Wirtschaft? Gewinn (Verkauf minus Einkauf) je Auftrag, einmal nur mit dem Grundsortiment, einmal mit allem.
## Gerechnet mit den Preisen im Spiel (Goods.sell), nicht mit denen im Katalog. Gleiche Startwerte, ohne Zuschläge und Löhne. Grenze über alle Wellen zusammen: LIMIT, bis Stufe 10 EARLY.
##   godot --headless --path . --audio-driver Dummy -s res://tools/goods_worth.gd [-- Stufe Stufe ...]
## Endet mit 1, wenn eine Grenze gerissen ist.

const LIMIT := 0.15
const EARLY := 0.06
const ORDERS := 120


func _initialize() -> void:
	await process_frame
	var levels: Array = Array(OS.get_cmdline_user_args()).map(func(text: String) -> int: return text.to_int())
	var over := false
	for level: int in levels if levels else [5, 10, 15, 20, 25]:
		Goods.level = level
		Goods.cool = 2
		var listed := Goods.listed()
		for kind: Array in [
				["Regal", func(good: StringName) -> bool: return Goods.is_pack(good) and not Goods.is_cool(good)],
				["Kühle", Goods.is_cool],
				["Obst", func(good: StringName) -> bool: return not Goods.is_pack(good)]]:
			var all := listed.filter(kind[1])
			var before := _worth(all.filter(_is_old), kind[0])
			var after := _worth(all, kind[0])
			var more: float = after.x / before.x - 1.0
			var bad: bool = more > (EARLY if level <= 10 else LIMIT)
			over = over or bad
			print("Stufe %d %s: Gewinn %.0f -> %.0f (%+.1f %%), Griffe %.1f -> %.1f%s" % [level, kind[0], before.x, after.x, more * 100.0, before.y, after.y, "  ZU VIEL" if bad else ""])
	quit(int(over))


func _is_old(good: StringName) -> bool:
	var entry: Dictionary = Packs.CATALOG[good] if Goods.is_pack(good) else Goods.FRUITS[good]
	return not (entry.has("level") or entry.has("cool"))


## Gewinn und Griffe je Auftrag.
func _worth(goods: Array[StringName], kind: String) -> Vector2:
	var sum := Vector2.ZERO
	for i in ORDERS:
		var rng := RandomNumberGenerator.new()
		rng.seed = i * 7919
		var lines := {}
		match kind:
			"Obst": lines = Order._crates(30, rng, &"", goods.duplicate())
			"Kühle": lines = Stack.invent(goods, Balance.COOL_STAGE, rng, &"", Balance.INVENT_LONG)
			_: lines = Order.mix(30, rng, &"", goods, [] as Array[StringName])
		for good: StringName in lines:
			sum += Vector2(lines[good] * (Goods.sell(good) - Goods.buy(good)), lines[good] / float(Goods.unit(good)))
	return sum / ORDERS
