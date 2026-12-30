class_name WheelHands
extends RefCounted
## Wo zwei Hände ein Lenkrad halten: Sie gehen mit dem Kranz mit, und wer dabei zu weit herumkäme, greift um. Immer nur eine
## Hand löst sich, die andere hält. Winkel zählen von oben (12 Uhr) gegen den Uhrzeigersinn, für die linke Hand also positiv;
## für die rechte gilt alles gespiegelt. Folgt allein aus dem Winkel des Rads.

## So weit darf die linke Hand herum, vom Fahrer aus gesehen: von kurz hinter 12 Uhr bis vor 6 Uhr.
const REACH := Vector2(-0.2, 2.5)
## So weit vom anderen Ende ihres Bereichs fasst die Hand neu, wenn der ganze Kranz frei ist.
const FRESH := 0.35

## Ruhestelle und freie Stellen am Kranz für die linke Hand; leer = überall.
var home := PI / 2
var spots: Array[float] = []
## Gehaltene Stelle am Kranz [links, rechts], für beide wie für die linke Hand gezählt.
var held: Array[float] = []
var _from: Array[float] = []
## 1 = Hand hält, dazwischen ist sie unterwegs.
var _done: Array[float] = [1.0, 1.0]


func _init(rest: float, free: Array[float] = []) -> void:
	home = rest
	spots = free
	held = [rest, rest]
	_from = [rest, rest]


## turned: Winkel des Rads, positiv nach links.
func update(turned: float, delta: float) -> void:
	for i in 2:
		_done[i] = minf(_done[i] + delta / Balance.REGRIP_TIME, 1.0)
	for i in 2:
		if _done[0] < 1.0 or _done[1] < 1.0:
			return
		var mine := turned if i == 0 else -turned
		var at := held[i] + mine
		if at > REACH.y or at < REACH.x:
			_take(i, _next(at > REACH.y, mine))
		elif spots.is_empty() and absf(turned) < 0.1 and absf(held[i] - home) > 0.35:
			_take(i, home)


## Stelle am Kranz, auch unterwegs, gezählt wie für die linke Hand.
func place(i: int) -> float:
	return lerpf(_from[i], held[i], smoothstep(0.0, 1.0, _done[i]))


## Wie weit die Hand gerade offen ist: 0 hält, 1 ist mitten im Umgreifen.
func open(i: int) -> float:
	return sin(_done[i] * PI)


## Liegt die Hand an ihrer Ruhestelle? 0 bis 1.
func at_home(i: int) -> float:
	return 1.0 - smoothstep(0.05, 0.35, absf(place(i) - home))


func _take(i: int, spot: float) -> void:
	if is_equal_approx(spot, held[i]):
		return
	_from[i] = held[i]
	held[i] = spot
	_done[i] = 0.0


func _next(beyond: bool, mine: float) -> float:
	if spots.is_empty():
		return (REACH.x + FRESH if beyond else REACH.y - FRESH) - mine
	var best := home
	var far := -INF
	for spot in spots:
		var at := spot + mine
		if at >= REACH.x and at <= REACH.y:
			var away := REACH.y - at if beyond else at - REACH.x
			if away > far:
				far = away
				best = spot
	return best
