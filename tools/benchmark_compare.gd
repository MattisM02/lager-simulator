extends SceneTree
## Vergleicht Läufe von benchmark.gd (mit --fixed-fps 60 und werte=<Datei>) Bild für Bild:
##   godot --headless --path . -s res://tools/benchmark_compare.gd -- alt=a1.csv,a2.csv neu=b1.csv,b2.csv
## Bild 100 ist in jedem Lauf dasselbe. Fremde Programme bremsen es mal hier, mal dort, die eigene
## Arbeit jedes Mal: Darum zählt je Bild der schnellste Lauf. Mindestens vier Läufe je Seite, abwechselnd.
## „Median“ daneben: jeder Lauf für sich ausgewertet, ohne Bereinigung, davon der mittlere.

const GOAL := 1000.0 / 60.0
const COLUMNS := {"Bild": 0, "Eigen": 7, "Skript": 1, "Physik": 2, "Zeichnen": 3, "GPU": 5, "Draws": 6}


func _initialize() -> void:
	var sides := []
	for word in OS.get_cmdline_user_args():
		sides.append([word.get_slice("=", 0), _read(word.get_slice("=", 1).split(","))])
	print("%-12s %-8s %6s | %7s %7s %7s %7s | %s" % ["Szene", "Stand", "Bilder", "Schnitt", "99 %", "längst.", ">16,7", "Schnitt: Eigen, Skript, Physik, Zeichnen, GPU, Draws; längste Bilder; Median der Läufe: Schnitt, 99 %, längstes, >16,7"])
	for scene: String in sides[0][1]:
		for side: Array in sides:
			if side[1].has(scene):
				_print_scene(scene, side[0], side[1][scene])
	quit()


## Szene -> Bild -> Läufe.
func _read(paths: PackedStringArray) -> Dictionary:
	var result := {}
	for path in paths:
		for line in FileAccess.get_file_as_string(path).split("\n", false):
			var parts := line.split(";")
			var values := PackedFloat32Array()
			for text in parts.slice(2):
				values.append(text.to_float())
			var frames: Dictionary = result.get_or_add(parts[0], {})
			(frames.get_or_add(parts[1].to_int(), []) as Array).append(values)
	return result


func _print_scene(scene: String, side: String, frames: Dictionary) -> void:
	var best := {}
	for title: String in COLUMNS:
		best[title] = frames.keys().map(func(frame: int) -> float:
			return frames[frame].map(func(run: PackedFloat32Array) -> float: return run[COLUMNS[title]]).min())
	var times: Array = best.Bild
	var order := range(times.size())
	order.sort_custom(func(a: int, b: int) -> bool: return times[a] > times[b])
	var means := []
	for title: String in COLUMNS:
		if title != "Bild":
			means.append("%.2f" % _mean(best[title]))
	print("%-12s %-8s %6d | %7.2f %7.2f %7.2f %7d | %s; %s; Median %s" % [scene, side, times.size(), _mean(times), times[order[times.size() / 100]], times[order[0]],
			times.filter(func(time: float) -> bool: return time > GOAL).size(), "  ".join(means),
			", ".join(order.slice(0, 4).map(func(i: int) -> String: return "#%d %.1f" % [i, times[i]])), _median(frames)])


func _median(frames: Dictionary) -> String:
	var runs: Array = frames.values().map(func(list: Array) -> int: return list.size())
	var results: Array[Array] = [[], [], [], []]
	for run: int in runs.min():
		var times := frames.values().map(func(list: Array) -> float: return list[run][0])
		times.sort()
		results[0].append(_mean(times))
		results[1].append(times[times.size() - 1 - times.size() / 100])
		results[2].append(times[-1])
		results[3].append(float(times.filter(func(time: float) -> bool: return time > GOAL).size()))
	for values in results:
		values.sort()
	return "%.2f %.2f %.2f %d" % results.map(func(values: Array) -> float: return values[values.size() / 2])


func _mean(values: Array) -> float:
	return values.reduce(func(sum: float, value: float) -> float: return sum + value, 0.0) / values.size()
