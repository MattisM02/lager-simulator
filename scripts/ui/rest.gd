class_name Rest
extends Object
## Wann Anzeigen zurücktreten, solange sich auf ihnen nichts tut. Alle Werte stehen hier.
## Ändert sich etwas, sind sie sofort wieder da, ebenso in der Planung, in jedem Fenster und mit F1.

## So viele Sekunden steht eine Anzeige noch da, nachdem sich auf ihr etwas getan hat.
const AFTER := 6.0
## Ab dieser Lagerstufe, oder nach dem ersten Umzug, gilt man als eingearbeitet: Dann ruhen auch Geld, offene Angebote und Tempo.
## Stufe 15 hat man bei normalem Tempo nach etwa einer Stunde.
const LEVEL := 15
## Wie deutlich eine ruhende Anzeige noch zu sehen ist: 0 = gar nicht, 1 = wie immer.
const MONEY := 0.5
const GOAL := 0.0
const SHOP := 0.0
## Nur am Hubwagen. Am Stapler bleiben die Ebenen stehen, die braucht man zum Einlagern.
const SPEED := 0.0
## Änderung der Deckkraft je Sekunde: schnell da, langsam weg.
const COME := 5.0
const GO := 1.2


static func knows_the_job(progress: Progress) -> bool:
	return progress.level >= LEVEL or progress.site > 0


static func step(now: float, awake: bool, resting: float, delta: float) -> float:
	return move_toward(now, 1.0 if awake else resting, delta * (COME if awake else GO))
