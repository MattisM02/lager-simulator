extends SceneTree
## Die Kurve des Spiels in Zahlen, ohne Grafik in Sekunden gerechnet:
##   godot --headless --path . -s res://tools/curve.gd -- [stunden=100] [typ=normal] [saat=1] [probe=tor3] [liste]
## "liste" zeigt jede Neuigkeit mit ihrer Zeit. Annahmen stehen in tools/curve_model.gd bei PLAYERS.

const Model := preload("res://tools/curve_model.gd")
const FRESH := [&"gross", &"koennen"]
const MARKS := [0.0, 0.5, 1.0, 2.0, 5.0, 10.0, 15.0, 25.0, 50.0, 100.0, 200.0]


func _initialize() -> void:
	var hours := 100.0
	var types: Array = Model.PLAYERS.keys()
	var full := false
	for word in OS.get_cmdline_user_args():
		if word.begins_with("stunden="):
			hours = float(word.get_slice("=", 1))
		elif word.begins_with("typ="):
			types = [StringName(word.get_slice("=", 1))]
		elif word == "liste":
			full = true
	_compare()
	for type: StringName in types.filter(func(type: StringName) -> bool: return type != &"bot"):
		_tell(type, hours, full)
	quit()


## Dieselben ersten fünf Aufträge wie der Bot, der das echte Spiel spielt.
func _compare() -> void:
	var pay := 0.0
	var seconds := 0.0
	for start in 40:
		var model := Model.new(&"bot", start)
		while model.own_orders < 5:
			model._cycle()
		pay += model.own_pay / 5.0 / 40.0
		seconds += model.time / 5.0 / 40.0
	print("Abgleich: Wie der Bot gerechnet %d € und %d s je Auftrag (Nr. 1 bis 5); gemessen 433 bis 460 € und 54 s." % [pay, seconds])


func _tell(type: StringName, hours: float, full: bool) -> void:
	var start := 1
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("saat="):
			start = int(arg.get_slice("=", 1))
	var model := Model.new(type, start)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("probe="):
			model.trial = Model.TRIALS[StringName(arg.get_slice("=", 1))]
	print("\n== %s ==" % type)
	print("  bis h | Netto €/min | Stufe | Sterne | Ausbauten | Neues | Können | Stempel | nur Zahl | längste Pause (min), mit Stempeln seit der vorigen Zeile")
	for i in range(1, MARKS.size()):
		var to: float = MARKS[i]
		if to > hours:
			break
		var from: float = MARKS[i - 1]
		model.run(to)
		print("  %5.1f | %11d | %5d | %6d | %9d | %5d | %6d | %7d | %8d | %.0f, %.0f" % [to, model.income_per_minute(), model.progress.level, model.progress.stars,
				model.progress.stats[&"bought"], model.count_news([&"gross"], from, to), model.count_news([&"koennen"], from, to),
				model.count_news([&"stempel"], from, to), model.count_news([&"zahl"], from, to), model.longest_gap(FRESH, to).minutes,
				model.longest_gap(FRESH + [&"stempel"], to, from).minutes])
	print("  Eigene Aufträge %d, im Schnitt %d € (Personal: %d)" % [model.own_orders, model.own_pay / maxi(model.own_orders, 1), model.staff_orders])
	for until: float in [2.0, 15.0]:
		if until <= hours:
			var gap := model.longest_gap(FRESH, until)
			print("  Längste Pause ohne Neues bis Stunde %d: %.0f min, ab Stunde %.1f" % [until, gap.minutes, gap.from])
	print("  Letztes Neues: Stunde %.1f, letzte neue Anforderung: Stunde %.1f, letzte neue Zahl: Stunde %.1f, letzter Stempel: Stunde %.1f" % [model.last_news([&"gross"]), model.last_news([&"koennen"]), model.last_news([&"zahl"]), model.last_news([&"stempel"])])
	if full:
		for entry in model.news:
			if entry.kind != &"zahl":
				print("  %6.2f h  %s  %s" % [entry.time / 3600.0, entry.kind, entry.id])
