class_name QualityWatch
extends RefCounted
## Entscheidet, wann die Automatik die Grafikstufe ändert. Kennt nur Zeiten, keine Grafik.
## Es zählt, ob das Spiel selbst zu lange braucht: Bremst ein anderes Programm, hilft eine niedrigere
## Stufe nicht. Einzelne Hänger (Laden, Ausbau) verfliegen wieder.

## So viele Sekunden zu langsam, mehr als dazwischen flüssig, bis es eine Stufe hinuntergeht.
const PATIENCE := 5.5
## Nach einem Wechsel müssen sich Texturen und Schatten erst fangen.
const SETTLE := 1.0
## So lange muss alles leicht von der Hand gehen, bis es wieder eine Stufe hinaufgeht …
const CALM := 60.0
## … und zwar mit höchstens diesem Anteil der erlaubten Zeit, denn die Stufe darüber kostet mehr.
const EASY := 0.5
## Geht es nach dem Aufstieg so bald wieder hinunter, bleibt es dabei: Sonst flackerte die Grafik.
const PROBATION := 120.0
## Auf Niedrig sieht es deutlich schlechter aus. Fehlt nur wenig zum Ziel, dauert es dorthin länger.
const FAR_OFF := 1.25
const NEARLY := 0.3

var _slow := 0.0
var _calm := 0.0
var _settle := 0.0
var _since_rise := INF
var _may_rise := true


func reset() -> void:
	_slow = 0.0
	_calm = 0.0
	_settle = 0.0
	_since_rise = INF
	_may_rise = true


## Je Bild: seine Dauer, die eigene Arbeit daran (die längere von Prozessor und Grafikkarte, 0 = unbekannt)
## und die Dauer, die es haben darf. next_is_low: Die nächste Stufe hinunter wäre Niedrig.
## 1 = eine Stufe hinunter, −1 = eine hinauf, 0 = so lassen.
func feed(delta: float, work: float, goal: float, next_is_low := false) -> int:
	# Ein so langes Bild ist Laden oder ein verschobenes Fenster.
	if delta > 0.5:
		return 0
	_since_rise += delta
	if _settle > 0.0:
		_settle -= delta
		return 0
	# Ohne Messwert der Grafikkarte zählt nur ein deutliches Ruckeln unter 40 Bildern.
	var slow := delta > goal * 1.5 if work <= 0.0 else delta > goal * 1.15 and work > goal * 0.9
	if slow:
		_slow += delta * (NEARLY if next_is_low and maxf(work, 0.0) > 0.0 and work < goal * FAR_OFF else 1.0)
	else:
		_slow = maxf(_slow - delta, 0.0)
	if work > 0.0 and work < goal * EASY:
		_calm += delta
	else:
		_calm = maxf(_calm - delta * 10.0, 0.0)
	if _slow >= PATIENCE:
		if _since_rise < PROBATION:
			_may_rise = false
		_change()
		return 1
	if _calm >= CALM and _may_rise:
		_change()
		_since_rise = 0.0
		return -1
	return 0


func _change() -> void:
	_slow = 0.0
	_calm = 0.0
	_settle = SETTLE
