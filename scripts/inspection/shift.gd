class_name Shift
extends RefCounted
## Eine Schicht am Prüfplatz: läuft gegen die Uhr und zählt mit, was dabei herauskommt.

## So lange dauert eine Schicht. Die letzte Lieferung darf man danach noch so lange zu Ende prüfen.
const LENGTH := 210.0
const OVERTIME := 30.0
## Ab so vielen Punkten gibt es einen, zwei, drei Sterne.
const STARS: Array[int] = [300, 800, 1500]
## Schichtziele: Text mit Platz für die Zahl, und wie viel davon eine gute Schicht schafft.
const GOALS := {
	&"menge": {"text": "%d Lieferungen prüfen", "share": 1.0},
	&"serie": {"text": "Serie von %d richtigen Urteilen", "share": 0.7},
	&"funde": {"text": "%d Fehler finden", "share": 0.8},
	&"tempo": {"text": "%d richtige Urteile mit Tempo-Bonus", "share": 0.6},
}
const GOAL_BONUS := 150
## So lange dauert es, bis nach dem Stempel die nächste Palette auf der Waage steht.
const CHANGEOVER := 6.5
## Lohn je Punkt, bevor Erlös-Ausbauten des Lagers dazukommen.
const PAY := 0.2

var rank := 1
## Meistergrad des Prüfers: mehr Fehler je Lieferung, etwas mehr Lohn.
var grade := 0
var day := 0
var time_left := LENGTH
## Sekunden an der laufenden Lieferung.
var clock := 0.0
var points := 0
var streak := 0
var best_streak := 0
var checked := 0
var right := 0
var found := 0
var errors := 0
## Richtige Urteile, bei denen noch Tempo-Bonus übrig war.
var swift := 0
## Das Ziel dieser Schicht, leer ohne. Wer es schafft, bekommt GOAL_BONUS Punkte.
var goal: StringName = &""
var goal_need := 0
var goal_done := false


func _init(for_rank := 1, on_day := 0) -> void:
	rank = for_rank
	day = on_day


func tick(delta: float) -> void:
	time_left -= delta
	clock += delta


## Feierabend: Es kommt keine neue Lieferung mehr.
func is_closing() -> bool:
	return time_left <= 0.0


## Auch die Nachfrist ist um.
func is_over() -> bool:
	return time_left <= -OVERTIME


## Verbucht ein Urteil und gibt die Punkte dafür zurück. Insgesamt fällt man nie unter null.
## Ist damit das Schichtziel geschafft, steht das als `goal` im Urteil und der Bonus kommt dazu.
func settle(result: Dictionary) -> int:
	var gained := Inspection.points(result, clock, rank, streak, bool(result.get("express", false)))
	gained = maxi(gained, -points)
	points += gained
	checked += 1
	found += int(result.found)
	errors += int(result.errors)
	if result.correct:
		right += 1
		streak += 1
		best_streak = maxi(best_streak, streak)
		swift += int(Inspection.tempo(clock, rank) > 0.0)
	else:
		streak = 0
	clock = 0.0
	if goal != &"" and not goal_done and goal_have() >= goal_need:
		goal_done = true
		points += GOAL_BONUS
		result.goal = true
	return gained


## Gibt der Schicht ein Ziel, so bemessen, dass man es im eigenen Rang mit guter Arbeit schafft.
func set_goal(id: StringName) -> void:
	var pace := LENGTH / (Inspection.par_time(rank) * 0.8 + CHANGEOVER)
	goal = id
	goal_need = maxi(roundi(pace * float(GOALS[id].share)), 2)
	goal_done = false


func goal_have() -> int:
	match goal:
		&"menge": return checked
		&"serie": return best_streak
		&"funde": return found
		&"tempo": return swift
	return 0


func goal_text() -> String:
	return str(GOALS[goal].text) % goal_need if goal != &"" else ""


func stars() -> int:
	var result := 0
	for needed in STARS:
		if points >= needed:
			result += 1
	return result


## Makellos: mindestens drei Lieferungen und kein einziger Fehler.
func is_flawless() -> bool:
	return checked >= 3 and errors == 0


## Lohn vor den Ausbauten des Lagers. Höhere Ränge und Sterne zahlen besser.
func pay() -> float:
	return points * PAY * (1.0 + 0.08 * (rank - 1) + 0.05 * mini(grade, 10)) * (1.0 + 0.1 * stars())


func clock_text() -> String:
	var left := ceili(maxf(time_left, 0.0))
	return "%d:%02d" % [left / 60, left % 60]
