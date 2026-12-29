class_name JobRow
extends HBoxContainer
## Ein Auftrag über mehrere Paletten: je Palette ein Zeichen, gefüllt = fertig, gelb = daran packst du, leer = kommt noch,
## rot = steht da, hat aber Mängel. Daneben, was schon zusammengekommen ist, und am Ende die Zeit zum Nachbessern.

enum Mark { DONE, FLAWED, NOW, OPEN }
const COLORS: Array[Color] = [Ui.MONEY, Ui.BAD, Ui.ACCENT, Color(1, 1, 1, 0.24)]

var marks: Array[Mark] = []
var _signs := Control.new()
var _slim := false
var _amount: Label
var _clock: Label


func _init() -> void:
	add_theme_constant_override("separation", 8)
	mouse_filter = MOUSE_FILTER_IGNORE
	_signs.mouse_filter = MOUSE_FILTER_IGNORE
	_signs.size_flags_vertical = SIZE_SHRINK_CENTER
	_signs.draw.connect(_draw_signs)
	add_child(_signs)
	Ui.spring(self)
	_clock = Ui.label(self, Ui.SMALL, Ui.BAD, Ui.BOLD)
	_amount = Ui.label(self, Ui.SMALL, Ui.MONEY, Ui.BOLD)


## Der Auftrag über mehrere Paletten, zu dem diese gehört, oder null.
static func job_of(order: Order) -> Object:
	return order.get("job")


## Fertige zählt der Job selbst; order ist die, die gerade ausliegt.
static func marks_of(job: Object, order: Order) -> Array[Mark]:
	var result: Array[Mark] = []
	for done: Order in job.staged:
		result.append(Mark.DONE if (done.get("flaws") as Dictionary).is_empty() else Mark.FLAWED)
	if order not in job.staged and result.size() < job.size:
		result.append(Mark.NOW)
	while result.size() < job.size:
		result.append(Mark.OPEN)
	return result


## Alle Paletten stehen, nur an den Mängeln lässt sich noch etwas tun.
static func is_closing(order: Order) -> bool:
	var job := job_of(order)
	return job != null and job.closing > 0.0


## Paletten und Packungen des ganzen Auftrags. Was noch nicht ausgedacht ist, zählt wie der Schnitt der übrigen.
static func load_of(order: Order) -> Vector2i:
	var job := job_of(order)
	var parts: Array = [order]
	if job:
		parts = job.staged + job.ahead + ([] if order in job.staged else [order])
	var packs: int = parts.reduce(func(sum: int, part: Order) -> int: return sum + part.lines.values().reduce(func(a: int, b: int) -> int: return a + b, 0), 0)
	var size: int = job.size if job else 1
	return Vector2i(size, roundi(packs * float(size) / parts.size()))


## Woran man merkt, dass sich die Zeile ändert.
static func key(order: Order) -> Array:
	var job := job_of(order)
	return [marks_of(job, order), job.amount(), ceili(job.closing)] if job else []


func show_job(job: Object, order: Order, slim: bool) -> void:
	_slim = slim
	marks = marks_of(job, order)
	# In der schmalen Karte ein dünner Streifen über die ganze Breite, sonst Paletten.
	_signs.custom_minimum_size = Vector2(0, 4) if slim else Vector2(marks.size() * 24 - 6, 16)
	_signs.size_flags_horizontal = SIZE_EXPAND_FILL if slim else SIZE_FILL
	get_child(1).visible = not slim
	_amount.visible = not slim and job.amount() > 0
	_amount.text = Ui.euro(job.amount())
	_clock.visible = job.closing > 0.0
	_clock.text = Order.clock(job.closing)
	_signs.queue_redraw()


func _draw_signs() -> void:
	for i in marks.size():
		var color := COLORS[marks[i]]
		if _slim:
			var wide := (_signs.size.x + 3.0) / marks.size()
			_signs.draw_rect(Rect2(i * wide, 0, wide - 3.0, _signs.size.y), color)
			continue
		# Ware auf einer Palette; was noch kommt, ist nur ein Umriss.
		var load_there := Rect2(i * 24 + 2, 0.5, 14, 10)
		if marks[i] in [Mark.DONE, Mark.FLAWED]:
			_signs.draw_rect(load_there, color)
		else:
			_signs.draw_rect(load_there.grow(-0.75), color, false, 1.5)
		_signs.draw_rect(Rect2(i * 24, 12, 18, 2), color)
		for foot in 3:
			_signs.draw_rect(Rect2(i * 24 + foot * 7.5, 14, 3, 2), color)
