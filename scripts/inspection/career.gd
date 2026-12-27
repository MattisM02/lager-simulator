class_name Career
extends RefCounted
## Laufbahn als Prüfer: Punkte aus allen Schichten, der Rang daraus und die Bestwerte.
## Gehört zur Person, nicht zum Standort, und zieht deshalb mit um.

## So viele Punkte liegen zwischen zwei Meistergraden.
const GRADE_STEP := 4000

var points := 0
var shifts := 0
var checked := 0
var found := 0
var flawless := 0
var best_points := 0
var best_streak := 0
var best_stars := 0
## Schmuggelware, die man schon einmal gefunden hat.
var loot: Array[String] = []
## Hat der Spieler den Prüfplatz schon einmal aus der Nähe gesehen?
var greeted := false


func rank() -> int:
	return Inspection.rank_for(points)


## Meistergrad: Nach dem höchsten Rang legt man die Latte alle GRADE_STEP Punkte selbst höher.
func grade() -> int:
	return maxi(points - int(Inspection.RANKS.back().points), 0) / GRADE_STEP


## Titel mit Meistergrad, wenn es einen gibt.
func title() -> String:
	return Inspection.rank_title(rank()) + (" · Grad %d" % grade() if grade() > 0 else "")


## Wie das heißt, worauf man gerade hinarbeitet.
func next_title() -> String:
	return Inspection.rank_title(rank() + 1) if rank() < Inspection.RANKS.size() else "Meistergrad %d" % (grade() + 1)


## Anteil des Wegs zum nächsten Rang oder Meistergrad, 0 bis 1.
func rank_progress() -> float:
	var now := rank()
	if now >= Inspection.RANKS.size():
		return float((points - int(Inspection.RANKS.back().points)) % GRADE_STEP) / GRADE_STEP
	var from := int(Inspection.RANKS[now - 1].points)
	var to := int(Inspection.RANKS[now].points)
	return clampf(float(points - from) / (to - from), 0.0, 1.0)


## Punkte, die zum nächsten Rang oder Meistergrad noch fehlen.
func points_left() -> int:
	var now := rank()
	if now >= Inspection.RANKS.size():
		return GRADE_STEP - (points - int(Inspection.RANKS.back().points)) % GRADE_STEP
	return int(Inspection.RANKS[now].points) - points


## Trägt eine beendete Schicht ein. Antwort: {rank_before, rank, record, news}.
func add(shift: Shift) -> Dictionary:
	var before := rank()
	var grade_before := grade()
	var record := shift.points > best_points and shifts > 0
	points += shift.points
	shifts += 1
	checked += shift.checked
	found += shift.found
	flawless += int(shift.is_flawless())
	best_points = maxi(best_points, shift.points)
	best_streak = maxi(best_streak, shift.best_streak)
	best_stars = maxi(best_stars, shift.stars())
	var news: PackedStringArray = []
	for reached in range(before + 1, rank() + 1):
		news.append_array(Inspection.news(reached))
	return {"rank_before": before, "rank": rank(), "grade_before": grade_before, "grade": grade(), "record": record, "news": news}


func to_save() -> Dictionary:
	return {"points": points, "shifts": shifts, "checked": checked, "found": found, "flawless": flawless,
			"best_points": best_points, "best_streak": best_streak, "best_stars": best_stars, "loot": loot.duplicate(), "greeted": greeted}


func from_save(data: Dictionary) -> void:
	points = data.get("points", 0)
	shifts = data.get("shifts", 0)
	checked = data.get("checked", 0)
	found = data.get("found", 0)
	flawless = data.get("flawless", 0)
	best_points = data.get("best_points", 0)
	best_streak = data.get("best_streak", 0)
	best_stars = data.get("best_stars", 0)
	loot.assign(data.get("loot", []))
	greeted = data.get("greeted", shifts > 0)
