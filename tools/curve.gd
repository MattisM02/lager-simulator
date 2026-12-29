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
	for step in Balance.JOB_SIZES.size():
		var low: int = Balance.JOB_SIZES[step].level
		var high: int = Balance.JOB_SIZES[step + 1].level if step + 1 < Balance.JOB_SIZES.size() else 999
		var done := model.jobs.filter(func(job: Dictionary) -> bool: return job.level >= low and job.level < high and job.time < 3.0 * 3600.0)
		if done:
			var mean := func(key: String) -> float: return done.reduce(func(sum: float, job: Dictionary) -> float: return sum + float(job[key]), 0.0) / done.size()
			print("  AUFTRAG ab Stufe %d: %.1f Paletten, %.0f €, %.1f min (%d Aufträge)" % [low, mean.call("size"), mean.call("pay"), mean.call("seconds") / 60.0, done.size()])
	var gaps := range(1, model.payouts.size()).map(func(i: int) -> float: return (model.payouts[i] - model.payouts[i - 1]) / 60.0)
	for part: Array in [[0.0, 1.0], [1.0, 3.0], [3.0, 15.0]]:
		var some := []
		for i in gaps.size():
			if model.payouts[i + 1] >= part[0] * 3600.0 and model.payouts[i + 1] < part[1] * 3600.0:
				some.append(gaps[i])
		some.sort()
		if some:
			print("  PAUSE zwischen Auszahlungen, Stunde %d bis %d: Mitte %.1f, neun von zehn bis %.1f, längste %.1f min" % [part[0], part[1], some[some.size() / 2], some[some.size() * 9 / 10], some[-1]])
	print("  STUFEN " + ", ".join([3, 6, 9, 12].map(func(level: int) -> String:
			for key: int in model.level_at:
				if key >= level:
					return "%d: %.0f min" % [level, model.level_at[key] / 60.0]
			return "")))
	print("  GELD " + ", ".join(model.jobs.slice(0, 6).map(func(job: Dictionary) -> String: return "%.1f min: %d Pal. %d €" % [job.time / 60.0, job.size, job.pay])))
	print("  Eigene Aufträge %d, im Schnitt %d € (Personal: %d), Löhne %d €" % [model.own_orders, model.own_pay / maxi(model.own_orders, 1), model.staff_orders, model.wages])
	for until: float in [2.0, 15.0]:
		if until <= hours:
			var gap := model.longest_gap(FRESH, until)
			print("  Längste Pause ohne Neues bis Stunde %d: %.0f min, ab Stunde %.1f" % [until, gap.minutes, gap.from])
	print("  Letztes Neues: Stunde %.1f, letzte neue Anforderung: Stunde %.1f, letzte neue Zahl: Stunde %.1f, letzter Stempel: Stunde %.1f" % [model.last_news([&"gross"]), model.last_news([&"koennen"]), model.last_news([&"zahl"]), model.last_news([&"stempel"])])
	if full:
		for entry in model.news:
			if entry.kind != &"zahl":
				print("  %6.2f h  %s  %s" % [entry.time / 3600.0, entry.kind, entry.id])
