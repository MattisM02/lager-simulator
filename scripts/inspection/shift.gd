class_name Shift
extends RefCounted
## Eine Schicht am Prüfplatz: läuft gegen die Uhr und zählt mit, was dabei herauskommt.

## So lange dauert eine Schicht. Die letzte Lieferung darf man danach noch so lange zu Ende prüfen.
const LENGTH := 210.0
const OVERTIME := 30.0
## Ab so vielen Punkten gibt es einen, zwei, drei Sterne.
const STARS: Array[int] = [300, 750, 1250]
## Lohn je Punkt, bevor Erlös-Ausbauten des Lagers dazukommen.
const PAY := 0.2

var rank := 1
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
	else:
		streak = 0
	clock = 0.0
	return gained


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
	return points * PAY * (1.0 + 0.15 * (rank - 1)) * (1.0 + 0.1 * stars())


func clock_text() -> String:
	var left := ceili(maxf(time_left, 0.0))
	return "%d:%02d" % [left / 60, left % 60]
