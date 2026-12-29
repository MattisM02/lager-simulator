class_name UpgradeCard
extends PanelContainer
## Ein Ausbau im Laden: Name, was die nächste Stufe ändert, und was sie kostet.
## Wann er sich lohnt, steht nur auf der angewählten Karte.
## Der Preisknopf steht immer an derselben Stelle, auch gesperrt oder voll ausgebaut.

signal wanted(id: StringName)
## Der Preisknopf ist unten: Gedrückt halten kauft weiter.
signal held(id: StringName)
signal released
signal hovered(id: StringName)

enum State { NONE, OPEN, DEAR, LOCKED, MAXED }
## Übergang, bis der Ausbaubaum steht: Die Bereiche liegen in drei Spalten.
const GROUPS := {&"geschaeft": "Geschäft", &"halle": "Geschäft", &"team": "Personal"}
const GROUP_COLORS := {"Geschäft": Ui.ACCENT, "Selbst arbeiten": Color(0.45, 0.76, 1.0), "Personal": Color(0.78, 0.68, 1.0)}
## Etwas höher als der Inhalt: Fremde Zeichen machen eine Zeile höher, der Knopf bleibt trotzdem unten.
const SIZE := Vector2(316, 102)
const PRICE_SIZE := Vector2(124, 30)
## Luft links und rechts von der Auskunft auf grünem Grund.
const WORTH_AIR := 7.0


## Stufen als Punkte; bei vielen Stufen ein durchgehender Balken.
class Pips extends Control:
	const MOST := 12
	var count := 0
	var most := 1
	var color := Ui.ACCENT

	func _init() -> void:
		custom_minimum_size.y = 6
		size_flags_horizontal = SIZE_EXPAND_FILL
		size_flags_vertical = SIZE_SHRINK_CENTER
		mouse_filter = MOUSE_FILTER_IGNORE

	func show_count(now: int, of: int) -> void:
		if now != count or of != most:
			count = now
			most = of
			queue_redraw()

	func _draw() -> void:
		var parts := mini(most, MOST)
		var gap := 3.0 if most <= MOST else 0.0
		var each := minf((size.x - gap * (parts - 1)) / parts, 22.0)
		var done := float(count) if most <= MOST else float(count) * parts / most
		for i in parts:
			var full := clampf(done - i, 0.0, 1.0)
			var at := Rect2(i * (each + gap), 0, each, size.y)
			draw_rect(at, Color(1, 1, 1, 0.14))
			if full > 0.0:
				draw_rect(Rect2(at.position, Vector2(each * full, size.y)), color)


var id: StringName
## Mit Maus oder Tasten angewählt.
var chosen := false:
	set(value):
		if value != chosen:
			chosen = value
			add_theme_stylebox_override("panel", Ui.box(Ui.RAISED, Ui.RADIUS, 10, Ui.ACCENT if chosen else Color.TRANSPARENT, 2 if chosen else 1))
			_show_worth()
## Hebt die gedämpfte Schrift kurz auf ein kräftiges Gold.
const GOLDEN := Color(1.6, 1.12, 0.16, 1.6)

var _pulse: Tween
var _state := State.NONE
var _color: Color
var _body: HBoxContainer
var _foot: HBoxContainer
var _icon: Glyph
var _now: Label
var _pips: Pips
## Wann der Kauf sein Geld wieder eingespielt hat; beim lohnendsten grün hinterlegt.
var _worth: Label
var _worth_text := ""
var _worth_short := ""
var _best := false
var _price: Button
## Wie nah das Geld am Preis ist, hinter dem Knopf.
var _saved: Panel
var _flash: Panel
## Um wie viel der Kauf das Einkommen hebt; bei gehaltener Taste zählt es weiter.
var _gain: Label
var _gained := 0.0
var _rise: Tween


static func group_of(what: StringName) -> String:
	return GROUPS.get(Progress.UPGRADES[what].area, "Selbst arbeiten")


func _init(upgrade: StringName) -> void:
	id = upgrade
	var data: Dictionary = Progress.UPGRADES[id]
	_color = GROUP_COLORS.get(group_of(id), Ui.ACCENT)
	custom_minimum_size = SIZE
	add_theme_stylebox_override("panel", Ui.box(Ui.RAISED, Ui.RADIUS, 10))
	var all := Ui.column(self, 0)
	_body = Ui.row(all, 10)
	_foot = Ui.row(all, 10)
	var tile := Ui.panel(_body, Ui.box(Color(_color, 0.14), 10, 8))
	tile.size_flags_vertical = SIZE_SHRINK_BEGIN
	_icon = Glyph.new(id, 30, _color)
	tile.add_child(_icon)
	var lines := Ui.column(_body, 1)
	lines.size_flags_horizontal = SIZE_EXPAND_FILL
	var top := Ui.row(lines)
	var title := Ui.label(top, Ui.BODY, Ui.TEXT, Ui.BOLD)
	title.text = data.name
	_now = Ui.label(lines, Ui.SMALL, Ui.MUTED)
	_now.clip_text = true
	# Der Pfeil kommt aus einer höheren Schrift. Der Platz dafür steht immer da, sonst rückt die Zeile von Karte zu Karte.
	_now.custom_minimum_size.y = 20
	_now.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# Unter dem Zeichen entlang: So hat die Auskunft neben dem Preis Platz.
	var bottom := _foot
	bottom.size_flags_vertical = SIZE_EXPAND | SIZE_SHRINK_END
	var left := Ui.column(bottom, 4)
	left.size_flags_horizontal = SIZE_EXPAND_FILL
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	_worth = Ui.label(left, Ui.TINY, Ui.MUTED, Ui.BOLD)
	_worth.clip_text = true
	_worth.add_theme_stylebox_override("normal", Ui.box(Color.TRANSPARENT, 5))
	_pips = Pips.new()
	_pips.color = _color
	left.add_child(_pips)
	_price = Button.new()
	_price.focus_mode = FOCUS_NONE
	_price.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_price.custom_minimum_size = PRICE_SIZE
	_price.clip_text = true
	_price.add_theme_font_size_override("font_size", Ui.BODY)
	_price.add_theme_font_override("font", Ui.body_font(Ui.BOLD))
	_price.pressed.connect(func() -> void: wanted.emit(id))
	_price.button_down.connect(func() -> void: held.emit(id))
	_price.button_up.connect(released.emit)
	mouse_entered.connect(func() -> void: hovered.emit(id))
	bottom.add_child(_price)
	_saved = Panel.new()
	_saved.show_behind_parent = true
	_saved.mouse_filter = MOUSE_FILTER_IGNORE
	_saved.add_theme_stylebox_override("panel", Ui.box(Color(Ui.ACCENT, 0.17), Ui.RADIUS_SMALL))
	_price.add_child(_saved)
	# Ein Schein in der Farbe der Spalte bis an den Kartenrand; der Text bleibt lesbar.
	_flash = Panel.new()
	var shine := Ui.box(Color(_color, 0.3), Ui.RADIUS, 0, _color, 2)
	shine.set_expand_margin_all(10)
	_flash.add_theme_stylebox_override("panel", shine)
	_flash.self_modulate.a = 0.0
	_flash.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_flash)
	_gain = Ui.label(_flash, Ui.BODY, Ui.INK, Ui.BOLD)
	_gain.add_theme_stylebox_override("normal", Ui.box(Ui.MONEY, Ui.RADIUS_SMALL, 5))
	_gain.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_gain.size.x = PRICE_SIZE.x
	_gain.hide()


func state() -> State:
	return _state


func refresh(progress: Progress, money: int) -> void:
	var count := progress.count(id)
	var most: int = Progress.UPGRADES[id].max
	var price := progress.price(id)
	var now := State.OPEN if money >= price else State.DEAR
	if not progress.is_unlocked(id):
		now = State.LOCKED
	elif progress.is_maxed(id):
		now = State.MAXED
	if now != _state:
		_state = now
		_dress()
	_pips.show_count(count, most)
	_saved.size = Vector2(PRICE_SIZE.x * clampf(float(money) / price, 0.0, 1.0), PRICE_SIZE.y)
	match now:
		State.LOCKED:
			_now.text = tr("Ab Lagerstufe %d") % progress.needed(id)
		State.MAXED:
			_now.text = progress.effect(id, count)
			_price.text = "MAX"
		_:
			_now.text = change(progress.effect(id, count) if count > 0 else "", progress.effect(id, count + 1))
			_price.text = Ui.euro(price)


## "+7 % Gehtempo" und "+14 % Gehtempo" wird "+7 % → +14 % Gehtempo". Ändert sich mehr als eine Zahl, zählt nur das Neue.
static func change(before: String, after: String) -> String:
	var old := before.split(" ")
	var new := after.split(" ")
	if before == "" or old.size() != new.size():
		return after
	var differ := range(new.size()).filter(func(i: int) -> bool: return old[i] != new[i])
	if differ.size() != 1:
		return after
	var at: int = differ[0]
	var end := at + 2 if at + 1 < new.size() and new[at + 1] in ["%", "€/s"] else at + 1
	return " ".join(old.slice(0, end)) + " → " + " ".join(new.slice(at))


const PARTNERS := {&"auftraege": "Kunden", &"personal": "Personal", &"schulung": "Schulung"}


## seconds: bis der Kauf sich bezahlt gemacht hat, INF = lässt sich nicht beziffern.
## partner: der Ausbau, mit dem zusammen das gilt.
func show_worth(seconds: float, best: bool, partner := &"") -> void:
	var known := is_finite(seconds) and _state in [State.OPEN, State.DEAR]
	_worth_text = ("+ %s: %s" % [tr(PARTNERS[partner]), Ui.span(seconds)] if partner else tr("lohnt nach %s") % Ui.span(seconds)) if known else ""
	_worth_short = Ui.span(seconds) if known else ""
	if best != _best:
		_best = best
		_dress_price()
		_worth.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if best else HORIZONTAL_ALIGNMENT_LEFT
		_worth.add_theme_color_override("font_color", Ui.INK if best else Ui.MUTED)
		_worth.add_theme_stylebox_override("normal", Ui.box(Ui.MONEY if best else Color.TRANSPARENT, 5))
	_show_worth()


func _show_worth() -> void:
	_worth.text = _worth_text if chosen else "Empfohlen" if _best else ""
	# Lieber ein kürzeres Wort als ein abgeschnittenes.
	if chosen and _worth_text != "" and _width(_worth_text) > _worth_room():
		_worth.text = _worth_short


func _width(text: String) -> float:
	return Ui.width(text, Ui.TINY, Ui.font(Ui.BOLD))


func _worth_room() -> float:
	return custom_minimum_size.x - 20.0 - PRICE_SIZE.x - 10.0 - WORTH_AIR * 2.0


## Gekauft: Die Karte federt und leuchtet, die neue Wirkung wird golden,
## und wächst dadurch das Einkommen (€/s), springt der Zuwachs aus dem Knopf.
func celebrate(income := 0.0) -> void:
	pivot_offset = size / 2
	_icon.pivot_offset = _icon.size / 2
	if _pulse:
		_pulse.kill()
	var tween := create_tween().set_parallel()
	_pulse = tween
	tween.tween_property(self, "scale", Vector2(1.045, 1.045), 0.07).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.07)
	tween.tween_property(_icon, "scale", Vector2(1.4, 1.4), 0.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(_icon, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.1)
	tween.tween_property(_flash, "self_modulate:a", 0.0, 0.7).from(1.0).set_ease(Tween.EASE_IN)
	tween.tween_property(_now, "self_modulate", Color.WHITE, 0.5).from(GOLDEN).set_delay(0.6)
	_now.self_modulate = GOLDEN
	_show_gain(income)


func _show_gain(income: float) -> void:
	if _gain.visible:
		income += _gained
	_gained = income
	if income < 0.05:
		return
	_gain.text = Ui.rate(income)
	if _rise:
		_rise.kill()
	_rise = create_tween()
	var button := _price.global_position - _flash.global_position
	var above := button.y - _gain.size.y - 5.0
	if not _gain.visible:
		_gain.show()
		_gain.position = button
		_rise.tween_property(_gain, "position:y", above, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		_gain.position.y = above
	_gain.modulate.a = 1.0
	_rise.tween_property(_gain, "modulate:a", 0.0, 0.35).set_delay(1.6)
	_rise.tween_callback(_gain.hide)


func _dress() -> void:
	var locked := _state == State.LOCKED
	_body.modulate.a = 0.78 if locked else 1.0
	_foot.modulate.a = _body.modulate.a
	_icon.id = &"schloss" if locked else id
	_icon.color = Ui.TEXT if locked else _color
	_now.add_theme_color_override("font_color", Ui.MONEY if _state == State.MAXED else Ui.MUTED)
	_saved.visible = _state == State.DEAR
	_pips.visible = not locked
	_price.modulate.a = 0.0 if locked else 1.0
	_price.disabled = locked or _state == State.MAXED
	_price.mouse_default_cursor_shape = CURSOR_ARROW if _price.disabled else CURSOR_POINTING_HAND
	_dress_price()


## Kräftig ist nur der Knopf des empfohlenen Ausbaus. Bezahlbare haben gelbe Schrift, zu teure graue.
func _dress_price() -> void:
	var strong := _best and _state == State.OPEN
	Ui.dress(_price, strong)
	if not strong:
		for color in Ui.FONT_COLORS:
			_price.add_theme_color_override(color, Ui.ACCENT if _state == State.OPEN else Ui.MUTED)
	_price.add_theme_color_override("font_disabled_color", Ui.MONEY if _state == State.MAXED else Ui.MUTED)
