extends TestCase
## Regeln der Wareneingangsprüfung, ohne Szene: Lieferungen, Urteile, Punkte, Laufbahn.


func test_clean_delivery_has_no_faults_at_any_rank() -> void:
	var rng := _rng(1)
	for rank in range(1, Inspection.RANKS.size() + 1):
		for i in 60:
			var delivery := Inspection.generate(rng, rank, i, 80, [])
			var truth := Inspection.faults(delivery, rank)
			check(truth.rows.is_empty() and truth.crates.is_empty(),
					"Rang %d: einwandfreie Lieferung hat Fehler %s" % [rank, truth])
			check(delivery.crates.size() == delivery.ordered_count and delivery.crates.size() <= Pallet.MAX_CRATES,
					"%d Kisten bei %d bestellten" % [delivery.crates.size(), delivery.ordered_count])


## Jede Abweichung muss an ihrem Rang auch wirklich einen Fehler ergeben, sonst wäre sie unsichtbar.
func test_every_anomaly_shows_up_as_a_fault() -> void:
	var rng := _rng(2)
	var expected := {
		&"papiere_ware": &"ware", &"falsche_ware": &"ware", &"papiere_menge": &"menge", &"fehlmenge": &"menge",
		&"haltbar": &"haltbar", &"charge": &"charge", &"herkunft": &"herkunft", &"kuehlung": &"kuehlung",
	}
	for anomaly: StringName in Inspection.ANOMALIES:
		var rank := maxi(int(Inspection.ANOMALIES[anomaly]), 2)
		for i in 80:
			var delivery := Inspection.generate(rng, rank, i, 200, [anomaly])
			var truth := Inspection.faults(delivery, rank)
			if expected.has(anomaly):
				check(expected[anomaly] in truth.rows, "%s: Zeile %s stimmt trotzdem (%s)" % [anomaly, expected[anomaly], truth.rows])
			elif anomaly == &"leicht":
				check(truth.rows == [&"gewicht"] and truth.crates.is_empty(), "leicht: %s" % truth)
			elif anomaly == &"schmuggel":
				check(truth.rows == [&"gewicht"] and truth.crates.size() == 1 and delivery.loot != "", "schmuggel: %s" % truth)
			else:
				check(truth.rows.is_empty() and not truth.crates.is_empty() and truth.crates.size() <= 3, "%s: %s" % [anomaly, truth])


## Fehlende Kisten merkt auch die Waage: Wer rechnet, muss nicht zählen.
func test_missing_crates_show_on_the_scale() -> void:
	var rng := _rng(3)
	for i in 40:
		var delivery := Inspection.generate(rng, 2, i, 10, [&"fehlmenge"])
		check(Inspection.faults(delivery, 2).rows == [&"menge", &"gewicht"], "Fehlmenge: %s" % Inspection.faults(delivery, 2))
		check(Inspection.faults(delivery, 1).rows == [&"menge"], "Rang 1 kennt die Waage noch nicht")


## Einzelne fremde oder faule Kisten verstimmen die Waage nicht.
func test_single_bad_crates_stay_within_the_tolerance() -> void:
	var rng := _rng(4)
	for i in 200:
		var delivery := Inspection.generate(rng, 4, i, 10, [&"fremd", &"faul"])
		check(not Inspection.row_fails(delivery, &"gewicht"), "Waage %d statt %d" % [delivery.weight, delivery.noted_weight])
		check(not Inspection.row_fails(delivery, &"ware"), "Fremde Kisten machen die ganze Ware falsch")
		check(delivery.crates.count(delivery.main_good()) > delivery.crates.size() / 2, "Hauptware ist nicht eindeutig")


func test_rank_decides_what_counts() -> void:
	var rng := _rng(5)
	var delivery := Inspection.generate(rng, 6, 1, 10, [&"charge", &"schmuggel"])
	check(Inspection.faults(delivery, 1).rows.is_empty() and Inspection.faults(delivery, 1).crates.is_empty(),
			"Ein Anfänger soll das noch nicht finden: %s" % Inspection.faults(delivery, 1))
	check(Inspection.faults(delivery, 4).rows == [&"gewicht", &"charge"] and Inspection.faults(delivery, 4).crates.is_empty(), "Rang 4")
	check(Inspection.faults(delivery, 5).crates.size() == 1, "Rang 5 durchleuchtet")
	check(Inspection.rows(1) == [&"ware", &"menge"], "Rang 1 prüft %s" % [Inspection.rows(1)])
	check(Inspection.rows(6).size() == Inspection.ROWS.size(), "Der Meister prüft alles")
	var seen := 0
	for rank in range(1, Inspection.RANKS.size() + 1):
		seen += Inspection.news(rank).size()
		check(rank == 1 or Inspection.rank_for(int(Inspection.RANKS[rank - 1].points)) == rank, "Rang %d passt nicht zu seinen Punkten" % rank)
	check(seen == Inspection.CHECKS.size() + Inspection.CRATE_CHECKS.size() + Inspection.NOTES.size(), "Nicht jede Regel wird einmal angekündigt")


func test_judgement_counts_found_missed_and_invented() -> void:
	var rng := _rng(6)
	var delivery := Inspection.generate(rng, 4, 1, 10, [&"fehlmenge", &"faul"])
	var truth := Inspection.faults(delivery, 4)
	var none_rows: Array[StringName] = []
	var none_crates: Array[int] = []
	var perfect := Inspection.judge(delivery, 4, truth.rows, truth.crates)
	check(perfect.correct and not perfect.released and perfect.found == truth.rows.size() + truth.crates.size(), "Alles gefunden: %s" % perfect)
	var waved := Inspection.judge(delivery, 4, none_rows, none_crates)
	check(not waved.correct and waved.released and waved.missed_rows == truth.rows and waved.missed_crates == truth.crates, "Durchgewinkt: %s" % waved)
	var wrong_rows: Array[StringName] = [&"menge", &"gewicht", &"charge"]
	var picky := Inspection.judge(delivery, 4, wrong_rows, truth.crates)
	check(not picky.correct and picky.wrong_rows == [&"charge"] and picky.errors == 1, "Erfunden: %s" % picky)
	var clean := Inspection.generate(rng, 4, 2, 10, [])
	check(Inspection.judge(clean, 4, none_rows, none_crates).correct, "Freigabe einer guten Lieferung")
	var marked: Array[int] = [0]
	check(not Inspection.judge(clean, 4, none_rows, marked).correct, "Gute Kiste gesperrt")


func test_points_reward_speed_finds_and_streaks() -> void:
	var right := {"correct": true, "found": 0, "errors": 0}
	var slow := Inspection.points(right, 999.0, 3, 0)
	var fast := Inspection.points(right, 1.0, 3, 0)
	var base := Inspection.right_points(3)
	check(slow == base and fast > slow and fast <= base + Inspection.SPEED, "langsam %d, schnell %d" % [slow, fast])
	check(Inspection.points({"correct": true, "found": 2, "errors": 0}, 999.0, 3, 0) == base + 2 * Inspection.FOUND, "Funde zählen nicht")
	check(Inspection.points(right, 999.0, 3, 5) == roundi(base * 1.5) and Inspection.points(right, 999.0, 3, 99) == base * 2, "Serie verdoppelt höchstens")
	check(Inspection.right_points(1) == Inspection.RIGHT and Inspection.right_points(6) > Inspection.right_points(4), "Mehr Prüfungen sind nicht mehr wert")
	check(Inspection.points({"correct": false, "found": 0, "errors": 2}, 1.0, 3, 9) == -2 * Inspection.ERROR, "Fehler kosten")
	check(Inspection.par_time(6) > Inspection.par_time(1), "Mehr Zeilen brauchen mehr Zeit")


func test_driver_has_an_excuse_for_every_fault() -> void:
	var rng := _rng(3)
	check(Inspection.excuse(Inspection.generate(rng, 6, 1, 60, []), 6) == "", "Ausrede ohne Fehler")
	for anomaly: StringName in Inspection.ANOMALIES:
		var said := Inspection.excuse(Inspection.generate(rng, 6, 1, 60, [anomaly]), 6)
		check(said in Inspection.EXCUSES.values(), "Keine Ausrede für %s: „%s“" % [anomaly, said])
	var both := Inspection.generate(rng, 6, 1, 60, [&"haltbar", &"faul"])
	check(Inspection.excuse(both, 6) == Inspection.EXCUSES[&"faul"] and Inspection.excuse(both, 6) != Inspection.excuse(both, 0), "Kisten gehen nicht vor")
	for id: StringName in Inspection.ROWS:
		check(Inspection.EXCUSES.has(id), "Zeile %s ohne Ausrede" % id)


func test_shift_goal_pays_once_when_reached() -> void:
	var right := {"correct": true, "found": 1, "errors": 0}
	for id: StringName in Shift.GOALS:
		for rank: int in [1, 6]:
			var shift := Shift.new(rank, 2)
			shift.set_goal(id)
			check(shift.goal_need >= 2 and shift.goal_text().contains(str(shift.goal_need)), "Ziel %s ohne Zahl: „%s“" % [id, shift.goal_text()])
			var paid := 0
			var plain := 0
			for i in 20:
				shift.tick(1.0)
				var result := right.duplicate()
				plain += shift.settle(result)
				paid += int(result.get("goal", false))
			check(shift.goal_done and paid == 1, "Ziel %s in Rang %d: %d-mal gezahlt" % [id, rank, paid])
			check(shift.points == plain + Shift.GOAL_BONUS, "Bonus für %s fehlt oder doppelt" % id)
	var none := Shift.new(1, 0)
	none.settle(right.duplicate())
	check(not none.goal_done and none.goal_text() == "", "Schicht ohne Ziel zahlt trotzdem")


func test_express_deliveries_pay_for_speed() -> void:
	var right := {"correct": true, "found": 0, "errors": 0}
	check(Inspection.tempo(0.0, 3) == 1.0 and Inspection.tempo(Inspection.par_time(3), 3) == 0.0, "Tempo läuft nicht von 1 nach 0")
	check(Inspection.points(right, 1.0, 3, 0, true) == Inspection.right_points(3) + Inspection.SPEED * Inspection.EXPRESS_SPEED, "Eilsendung zählt Tempo nicht dreifach")
	check(Inspection.points(right, 999.0, 3, 0, true) == Inspection.right_points(3), "Langsame Eilsendung bringt mehr als eine gewöhnliche")
	var rng := _rng(5)
	var hurried := 0
	for i in 400:
		check(not Inspection.generate(rng, 1, i, 60).express, "Eilsendung schon im ersten Rang")
		hurried += int(Inspection.generate(rng, 4, i, 60).express)
		check(not Inspection.generate(rng, 4, i, 60, [&"faul"]).express, "Lehrlieferung eilt")
	check(hurried > 30 and hurried < 110, "%d von 400 eilen" % hurried)
	var told := Inspection.rules(2).filter(func(rule: Array) -> bool: return rule[0] == "Eilsendung")
	check(told.size() == 1 and told[0][2] and Inspection.rules(1).all(func(rule: Array) -> bool: return rule[0] != "Eilsendung"),
			"Dienstanweisung nennt die Eilsendung nicht ab Rang 2")


func test_shift_keeps_score_and_never_goes_below_zero() -> void:
	var shift := Shift.new(1, 7)
	check(shift.settle({"correct": false, "found": 0, "errors": 3}) == 0 and shift.points == 0, "Minus auf dem Lohnzettel")
	for i in 4:
		shift.tick(500.0)
		shift.settle({"correct": true, "found": 1, "errors": 0})
	check(shift.streak == 4 and shift.best_streak == 4 and shift.right == 4 and shift.checked == 5, "Zählung: %d %d" % [shift.streak, shift.checked])
	check(shift.points == 160 + 176 + 192 + 208, "Punkte %d" % shift.points)
	shift.settle({"correct": false, "found": 1, "errors": 1})
	check(shift.streak == 0 and shift.best_streak == 4 and not shift.is_flawless(), "Serie reißt nicht")
	check(shift.stars() == 1 and shift.pay() > 0.0, "%d Sterne" % shift.stars())
	check(shift.is_closing() and shift.is_over(), "Uhr läuft nicht ab")
	check(Shift.new().clock_text() == "3:30", "Uhr zeigt %s" % Shift.new().clock_text())


func test_career_ranks_up_and_survives_saving() -> void:
	var career := Career.new()
	check(career.rank() == 1 and career.rank_progress() == 0.0, "Start")
	var shift := Shift.new(1, 0)
	shift.points = 600
	shift.checked = 5
	shift.best_streak = 5
	var news := career.add(shift)
	check(news.rank_before == 1 and news.rank == 2 and not news.record, "Aufstieg: %s" % news)
	check(news.news.size() == Inspection.news(2).size() and news.news.size() > 0, "Neue Regeln fehlen: %s" % news.news)
	check(career.flawless == 1 and career.best_points == 600 and career.points_left() == 900, "Bestwerte")
	check(is_equal_approx(career.rank_progress(), 0.1), "Fortschritt %.2f" % career.rank_progress())
	shift.points = 700
	check(career.add(shift).record, "Bestwert nicht erkannt")
	career.loot.append("Goldbarren")
	var copy := Career.new()
	copy.from_save(career.to_save())
	check(copy.to_save() == career.to_save() and copy.rank() == career.rank(), "Spielstand: %s" % copy.to_save())
	# Ganz oben geht es mit Meistergraden weiter.
	var top := int(Inspection.RANKS.back().points)
	career.points = top
	check(career.rank() == Inspection.RANKS.size() and career.grade() == 0 and career.title() == Inspection.rank_title(6), "Frischer Meister: %s" % career.title())
	check(career.points_left() == Career.GRADE_STEP and career.rank_progress() == 0.0 and career.next_title() == "Meistergrad 1", "Weg zum ersten Grad")
	career.points = top + Career.GRADE_STEP - 100
	shift.points = 100
	var raised := career.add(shift)
	check(raised.grade_before == 0 and raised.grade == 1 and raised.rank == raised.rank_before, "Meistergrad: %s" % raised)
	check(career.title().ends_with("Grad 1") and career.points_left() == Career.GRADE_STEP and career.next_title() == "Meistergrad 2", "Titel %s" % career.title())
	career.points += Career.GRADE_STEP / 4
	check(is_equal_approx(career.rank_progress(), 0.25), "Fortschritt im Grad %.2f" % career.rank_progress())
	var plain := Shift.new(6, 0)
	var graded := Shift.new(6, 0)
	plain.points = 1000
	graded.points = 1000
	graded.grade = 3
	check(graded.pay() > plain.pay(), "Meistergrad zahlt nicht mehr")


## Ein gewürfelter Tag: nie zu viele Kisten, nie leere Texte, und Fehler in vernünftigem Maß.
func test_random_deliveries_are_sound() -> void:
	var rng := _rng(7)
	var several := [0, 0]
	for rank in range(1, Inspection.RANKS.size() + 2):
		# Die letzte Runde prüft den Meister im achten Grad.
		var grade := 8 if rank > Inspection.RANKS.size() else 0
		rank = mini(rank, Inspection.RANKS.size())
		var faulty := 0
		for i in 300:
			var delivery := Inspection.generate(rng, rank, i, 350 + i % 30, null, grade)
			if rank == Inspection.RANKS.size():
				several[int(grade > 0)] += int(delivery.anomalies.size() > 1)
			check(delivery.anomalies.size() <= (3 if grade > 0 else 2), "%d Fehler auf einmal" % delivery.anomalies.size())
			var smuggled := delivery.flaws.has(&"schmuggel")
			check(not smuggled or rank < Inspection.SCANNER_RANK or Inspection.row_fails(delivery, &"gewicht"),
					"Schmuggel ohne Ausschlag der Waage: %s, %d statt %d kg" % [delivery.anomalies, delivery.weight, delivery.noted_weight])
			var truth := Inspection.faults(delivery, rank)
			faulty += int(not truth.rows.is_empty() or not truth.crates.is_empty())
			check(delivery.crates.size() >= 4 and delivery.crates.size() <= Pallet.MAX_CRATES, "%d Kisten" % delivery.crates.size())
			check(delivery.crates.size() == delivery.flaws.size(), "Kisten und Mängel laufen auseinander")
			check(delivery.noted_count >= 4 and delivery.noted_count <= Pallet.MAX_CRATES, "Lieferschein: %d" % delivery.noted_count)
			check(delivery.weight > 0 and delivery.supplier != "" and delivery.noted_lot.length() == 7, "Lücke im Papier")
			check(truth.crates.size() <= 6, "%d Kisten zu sperren" % truth.crates.size())
			for row in Inspection.rows(rank):
				check(Inspection.wanted(delivery, row).size() in [1, 2], "Zeile %s ohne Vorgabe" % row)
				check(not Inspection.row_fails(delivery, row) or Inspection.explain(delivery, row) != "", "Zeile %s ohne Erklärung" % row)
		check(faulty > 120 and faulty < 220, "Rang %d: %d von 300 fehlerhaft" % [rank, faulty])
	check(several[1] > several[0] * 1.3, "Meistergrad bringt nicht mehr Fehler je Lieferung: %s" % [several])


func test_dates_wrap_around_the_year() -> void:
	check(Delivery.date(1) == "01.01." and Delivery.date(59) == "28.02." and Delivery.date(60) == "01.03.", "Jahresanfang")
	check(Delivery.date(365) == "31.12." and Delivery.date(366) == "01.01.", "Jahreswechsel: %s" % Delivery.date(366))


func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng
