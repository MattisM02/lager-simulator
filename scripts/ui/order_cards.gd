class_name OrderCards
extends VBoxContainer
## Rechts oben: die offenen Aufträge. Groß ist nur der, an dem du gerade packst, und der nächste, der auf
## dich wartet. Alle anderen sind eine Zeile, die vom Personal stehen unten. In der Planung ist jeder eine Zeile.
## Es sind höchstens vier Zeilen, in der Halle drei, damit sie frei bleibt; die letzte zählt den Rest.

const WIDTH := 308.0
const RAIN := Color(0.5, 0.78, 1.0)
## So viel bleibt unten für Tacho und Werkzeugleiste frei.
const BELOW := 182.0
const SLIM := 8.0
## Mehr Zeilen gibt es nicht: Was an welchem Tor wartet, steht in der Planung dort auf dem Boden.
const SLIM_MOST := 4
const SLIM_HALL := 3
## So viele Auffrischungen (zehn je Sekunde) darf das Klemmbrett aus dem Blick sein, bevor seine Karte wiederkommt.
const GLANCE := 6
## Bestand und Bedarf werden nur bei jeder wievielten Auffrischung neu gezählt.
const LOOK_EVERY := 5


## Bild einer Ware mit demselben Farbstreifen wie auf den Kisten.
static func picture(side: float) -> TextureRect:
	var result := TextureRect.new()
	result.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	result.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	result.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	result.custom_minimum_size = Vector2(side, side)
	result.mouse_filter = MOUSE_FILTER_IGNORE
	var stripe := ColorRect.new()
	stripe.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	stripe.offset_top = -3
	stripe.mouse_filter = MOUSE_FILTER_IGNORE
	result.add_child(stripe)
	return result


## Eine Ware der großen Karte: Bild, Menge, Name. Rechts steht nur dann ein Zeichen, wenn etwas zu tun oder fertig ist.
class Line extends HBoxContainer:
	const PICTURE := 30.0
	var sign := Glyph.new(&"haken", 18)
	var amount: Label
	var title: Label
	var _picture := OrderCards.picture(PICTURE)

	func _init() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		add_theme_constant_override("separation", 8)
		add_child(_picture)
		amount = Ui.label(self, Ui.BODY, Ui.TEXT, Ui.BOLD)
		title = Ui.label(self, Ui.BODY)
		title.size_flags_horizontal = SIZE_EXPAND_FILL
		title.clip_text = true
		title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		add_child(sign)

	## have: schon auf der Palette, −1 wenn man an diesem Auftrag nicht packt. lack: Wagen, Lkw oder nichts.
	func show_good(good: StringName, texture: Texture2D, wanted: int, have: int, hot: bool, lack: StringName) -> void:
		_picture.texture = texture
		(_picture.get_child(0) as ColorRect).color = Goods.mark(good)
		title.text = Goods.title(good)
		amount.text = Goods.share_text(good, have, wanted) if have >= 0 else "%d×" % Goods.units_in(good, wanted)
		amount.custom_minimum_size.x = 46 if have >= 0 else 30
		# Fertiges tritt zurück und trägt den Haken, zu viel ist rot: Dann ist die erste Zahl größer als die zweite.
		var done := have == wanted
		var over := have > wanted
		sign.id = &"haken" if done else lack
		sign.color = Ui.MONEY if done else Ui.ACCENT if lack == &"einkaeufer" else Ui.TEXT
		# Behält seinen Platz, damit nichts wandert.
		sign.modulate.a = 1.0 if done or lack else 0.0
		Ui.tint(title, Ui.MUTED if done else Ui.ACCENT if hot else Ui.TEXT)
		Ui.tint(amount, Ui.MUTED if done else Ui.BAD if over else Ui.ACCENT if hot else Ui.TEXT)


class Card extends PanelContainer:
	const GOLD := Color(1.0, 0.82, 0.32)
	var number := 0
	var slide: Tween
	var slid := 0
	var _mine := false
	var _rush := false
	var _golden := false
	var _golden_sign: Glyph
	var _timed := false
	var _number: Label
	var _lane: Label
	## Kiste oder Karton: Obst oder Regalware.
	var _kind: Glyph
	var _payout: Label
	var _lines: Array[Line] = []
	var _grid: VBoxContainer
	## Die Waren in der einzeiligen Karte: nur Bild und Anzahl.
	var _minis: Array[HBoxContainer] = []
	var _slim := false
	var _top: HBoxContainer
	var _chip: StyleBoxFlat
	var _work_row: HBoxContainer
	var _worker: Label
	var _who := ""
	var _quirks: Array[QuirkRow] = []
	## Seltener Kunde: Stern in der Farbe des Stempels, Name und Zuschlag.
	var _rare: HBoxContainer
	var _rare_sign: Glyph
	var _rare_name: Label
	var _rare_pay: Label
	var _rare_mini: Glyph
	## Dieselben Zeichen in der einzeiligen Karte.
	var _signs: Array[Glyph] = []
	## Ware, die fehlt oder unterwegs ist, trägt dasselbe Zeichen wie in der Planung.
	var supply := {}
	var _mini_lack: Glyph
	var _work: Meter
	var _job := JobRow.new()
	## Kommende Aufträge: nur wie viele Paletten und Packungen.
	var _load: HBoxContainer
	var _pallets: Label
	var _packs: Label
	var _pack_sign: Glyph

	func _init() -> void:
		add_theme_stylebox_override("panel", Ui.glass(10))
		mouse_filter = MOUSE_FILTER_IGNORE
		var lines := Ui.column(self, 6)
		var top := Ui.row(lines)
		_top = top
		_number = Ui.label(top, Ui.BODY, Ui.ACCENT, Ui.BOLD)
		_kind = Glyph.new(&"kiste", 15, Ui.MUTED)
		top.add_child(_kind)
		_lane = Ui.label(top, Ui.SMALL, Ui.TEXT, Ui.BOLD)
		var chip := Ui.box(Ui.RAISED, 5, 0, Ui.EDGE)
		chip.content_margin_left = 7
		chip.content_margin_right = 7
		_lane.add_theme_stylebox_override("normal", chip)
		_chip = chip
		_rare_mini = Glyph.new(&"stern", 15)
		top.add_child(_rare_mini)
		for i in Variety.QUIRKS.size():
			_signs.append(Glyph.new(&"folge", 15, Ui.ACCENT))
			top.add_child(_signs[i])
		for i in Order.MOST_KINDS:
			var mini := Ui.row(top, 2)
			mini.add_child(OrderCards.picture(18))
			Ui.label(mini, Ui.SMALL, Ui.TEXT, Ui.BOLD)
			_minis.append(mini)
		_load = Ui.row(top, 4)
		_load.add_child(Glyph.new(&"palette", 17, Ui.MUTED))
		_pallets = Ui.label(_load, Ui.SMALL, Ui.TEXT, Ui.BOLD)
		Ui.apart(_load).custom_minimum_size.x = 4
		_pack_sign = Glyph.new(&"kiste", 15, Ui.MUTED)
		_load.add_child(_pack_sign)
		_packs = Ui.label(_load, Ui.SMALL, Ui.TEXT, Ui.BOLD)
		Ui.spring(top)
		_mini_lack = Glyph.new(&"einkaeufer", 16)
		_mini_lack.visible = false
		top.add_child(_mini_lack)
		_payout = Ui.label(top, Ui.BODY, Ui.MONEY, Ui.BOLD)
		_grid = Ui.column(lines, 2)
		for i in Order.MOST_KINDS:
			_lines.append(Line.new())
			_grid.add_child(_lines[i])
		lines.add_child(_job)
		_rare = Ui.row(lines, 6)
		_rare_sign = Glyph.new(&"stern", QuirkRow.SIDE)
		_rare.add_child(_rare_sign)
		_rare_name = Ui.label(_rare, Ui.SMALL, Ui.TEXT, Ui.BOLD)
		Ui.spring(_rare)
		_rare_pay = Ui.label(_rare, Ui.SMALL, Ui.MONEY, Ui.BOLD)
		for i in Variety.QUIRKS.size():
			_quirks.append(QuirkRow.new())
			lines.add_child(_quirks[i])
		_work_row = Ui.row(lines)
		_golden_sign = Glyph.new(&"stern", 16, GOLD)
		_work_row.add_child(_golden_sign)
		_worker = Ui.caption(_work_row, "")
		_work = Meter.new(5, Ui.MONEY)
		_work_row.add_child(_work)

	## Wagen, wenn die Ware fehlt, Lkw, wenn sie unterwegs ist, sonst nichts.
	func _lack(good: StringName) -> StringName:
		var now: Dictionary = supply.get(good, {})
		if now and now.state == Supply.MISSING:
			return &"einkaeufer"
		return &"unterwegs" if now and now.state == Supply.COMING and now.need > now.have else &""

	## known: Der jetzige Auftrag zeigt seine Waren, kommende nur, wie viel Arbeit sie machen.
	## bare: Der Auftrag steht schon auf dem Klemmbrett, hier läuft nur seine Uhr.
	func show_order(order: Order, payout: int, pictures: Dictionary, own := {}, slim := false, hot := &"", bare := false, known := true) -> void:
		var mine: bool = own.get("order") == order
		var rush := order.rush > 0.0
		var golden: bool = order.job != null and order.job.golden and not rush
		if mine != _mine or rush != _rush or slim != _slim or golden != _golden:
			_golden = golden
			_slim = slim
			_mine = mine
			_rush = rush
			var style := Ui.glass(10, Color(Ui.ACCENT, 0.7)) if mine or rush or golden else Ui.glass(10)
			if rush:
				style.bg_color = Color(0.2, 0.125, 0.01, 0.92)
			elif golden:
				style.bg_color = Color(0.17, 0.13, 0.03, 0.92)
				style.set_border_width_all(2)
				style.border_color = GOLD
			# Vier Waren mit zweistelligen Mengen müssen in die eine Zeile passen.
			_top.add_theme_constant_override("separation", 5 if slim else 8)
			_chip.content_margin_left = 3 if slim else 7
			_chip.content_margin_right = _chip.content_margin_left
			if slim:
				style.content_margin_left = 8
				style.content_margin_right = 8
				style.content_margin_top = 4
				style.content_margin_bottom = 4
			add_theme_stylebox_override("panel", style)
			_work.color = Ui.ACCENT if rush else GOLD if golden else Ui.MONEY
			Ui.tint(_worker, Ui.ACCENT if rush else GOLD if golden else Ui.MUTED)
		number = order.number
		_number.text = "#%d" % order.number
		_kind.id = &"karton" if order.is_stacked() else &"kiste"
		_kind.queue_redraw()
		# In der einzelnen Zeile ist kaum Platz: Dort steht nur der Karton, und statt Mengen reichen die Bilder.
		_kind.visible = known and (order.is_stacked() or not slim)
		_load.visible = slim and not known
		var amount := JobRow.load_of(order)
		_pallets.text = str(amount.x)
		_packs.text = str(amount.y)
		_pack_sign.id = _kind.id
		if order.packed:
			# Fertig gepackt, wartet nur noch auf den Transport zur Abgabe.
			_packs.text = ""
			_pack_sign.id = &"unterwegs"
		_lane.text = "WA 3 EXPRESS" if order.is_express() and not slim else "WA %d" % (order.lane + 1)
		Ui.tint(_lane, Ui.ACCENT if order.is_express() else Ui.TEXT)
		_payout.text = "+" + Ui.euro(payout)
		var goods := order.lines.keys()
		_top.visible = not bare
		var job := JobRow.job_of(order)
		_job.visible = job != null
		if job:
			_job.show_job(job, order, slim)
		# Alle Paletten stehen, nur die Mängel sind noch offen: Dann zählt der Lohn, nicht mehr die Ware.
		var closing: bool = job != null and job.closing > 0.0
		if closing:
			_payout.text = "+" + Ui.euro(job.amount())
		_grid.visible = not slim and not bare and not closing
		# Ein Zeichen für alles zusammen, wenn die Karte schmal ist oder jeder Ware dasselbe fehlt. Sonst steht es nur an der einen Zeile.
		var lacks := goods.map(_lack)
		var all_alike := goods.size() > 1 and lacks.all(func(id: StringName) -> bool: return id == lacks[0])
		_mini_lack.id = &"einkaeufer" if &"einkaeufer" in lacks else &"unterwegs"
		_mini_lack.color = Ui.ACCENT if _mini_lack.id == &"einkaeufer" else Ui.TEXT
		# In der Halle steht der Wagen schon mit Taste über den Karten.
		_mini_lack.visible = (slim or all_alike and lacks[0] == &"unterwegs") and lacks.any(func(id: StringName) -> bool: return id != &"")
		for i in _minis.size():
			_minis[i].visible = slim and known and i < goods.size()
			if _minis[i].visible:
				(_minis[i].get_child(0) as TextureRect).texture = pictures.get(goods[i])
				(_minis[i].get_child(0).get_child(0) as ColorRect).color = Goods.mark(goods[i])
				(_minis[i].get_child(1) as Label).text = str(order.lines[goods[i]]) if not order.is_stacked() else ""
				Ui.tint(_minis[i].get_child(1) as Label, Ui.ACCENT if goods[i] == hot else Ui.TEXT)
		for i in _lines.size():
			_lines[i].visible = i < goods.size()
			if i < goods.size():
				_lines[i].show_good(goods[i], pictures.get(goods[i]), order.lines[goods[i]], own.have.get(goods[i], 0) if mine else -1, goods[i] == hot, &"" if all_alike else lacks[i])
		_rare.visible = order.rare != &"" and not slim
		_rare_mini.visible = order.rare != &"" and slim
		if order.rare:
			for star: Glyph in [_rare_sign, _rare_mini]:
				star.color = Rarities.MEDALS[order.rare_tier].color
				star.queue_redraw()
			_rare_name.text = Rarities.title(order)
			_rare_pay.text = Ui.times(Balance.RARE_PAY[order.rare_tier])
		for i in _signs.size():
			_signs[i].visible = slim and i < order.quirks.size()
			if _signs[i].visible:
				_signs[i].id = order.quirks[i].sign_id()
			_quirks[i].visible = not slim and i < order.quirks.size()
		_timed = mine and order.seconds >= 0.0 and not rush and not slim and not _golden
		_work_row.visible = order.work > 0.0 or rush or _timed or _golden
		_golden_sign.visible = _golden
		_worker.visible = rush or _golden or not slim
		# Hohe Nummern und Beträge: Tor, Ware und Lohn sind wichtiger als die Auftragsnummer.
		_number.visible = true
		if slim and get_combined_minimum_size().x > WIDTH:
			_number.visible = false
		var who := Crew.NAMES[order.helper % Crew.NAMES.size()] if order.helper >= 0 else tr("Personal")
		_who = (tr("%s packt") % who).to_upper()
		_worker.text = _who

	## pallet: woran man für diesen Auftrag gerade packt, oder null.
	func show_quirks(order: Order, pallet: Pallet, pictures: Dictionary) -> void:
		for i in mini(order.quirks.size(), _quirks.size()):
			if _quirks[i].visible:
				_quirks[i].show_quirk(order.quirks[i], order, pallet, pictures)

	func show_work(order: Order, progress: Progress, pace := 1.0) -> void:
		if order.rush > 0.0:
			_worker.text = tr("EILT · ×2 · %s") % order.rush_clock()
			_work.show_value(order.rush / Game.RUSH_TIME, false)
		elif _golden and order.job.golden:
			_worker.text = tr("GOLD · %s") % Order.clock(order.job.left)
			_work.show_value(order.job.left / order.job.goal, false)
		elif _timed:
			_show_time(order, progress)
		else:
			_worker.text = _who + ("  ×2" if pace >= CrewMember.BOOST_PACE else "")
			Ui.tint(_worker, Ui.ACCENT if pace >= CrewMember.BOOST_PACE else Ui.MUTED)
			_work.show_value(order.work, _work_row.visible)

	## Wie lange es für den nächsten Zuschlag noch reicht. Danach läuft die Uhr nur noch mit.
	func _show_time(order: Order, progress: Progress) -> void:
		var step := progress.haste(order.effort(), order.seconds)
		Ui.tint(_worker, Ui.MUTED if step.is_empty() else Ui.ACCENT)
		if step.is_empty():
			_worker.text = tr("ZEIT · %s") % Order.clock(order.seconds)
			_work.show_value(0.0, false)
			return
		var end := progress.time_for(order.effort(), step.within)
		_worker.text = "%s · %s · %s" % [tr(step.short).to_upper(), Ui.times(step.factor), Order.clock(end - order.seconds)]
		_work.show_value((end - order.seconds) / end, false)


var _game: Game
var _pictures: Dictionary
## Zuschlag bei Regen oder für gefragte Ware; steht nur da, solange er gilt.
var _bonus: PanelContainer
var _rain: Control
var _rain_text: Label
var _rain_drop: Glyph
## Bild der gefragten Ware, am selben Platz wie der Regen.
var _hot: TextureRect
var _cards: Array[Card] = []
## Platz, der unten frei bleibt: für den Tacho oder die höhere Werkzeugleiste.
var below := BELOW

## Seit so vielen Auffrischungen ist das Klemmbrett nicht im Blick.
var _unseen := GLANCE
## In der Halle: so viele Paletten fehlen, und wo man sie bestellt. Nur wenn wirklich etwas fehlt.
## Der Wegweiser sagt schon, dass bestellt werden muss: Dann steht es hier nicht noch einmal.
var told := false
var _lack: PanelContainer
var _lack_text: Label
## Die Station, die gerade alles aufhält, siehe FlowChain.
var _stuck := {}
var _lack_sign: Glyph
var _supply := {}
var _wait := 0
var _more: PanelContainer
## Zeichen des heutigen Tages, links neben dem Zuschlag.
var _more_text: Label
var _shown := []
## Höchste Auftragsnummer, die schon zu sehen war: Neuere blenden ein.
var _seen := 0
## Wo jeder Auftrag zuletzt stand (Nummer zu Höhe): Rückt er, gleitet seine Karte von dort.
var _places := {}
const GLIDE := 0.28


func _init(game: Game, pictures: Dictionary) -> void:
	_game = game
	_pictures = pictures
	custom_minimum_size.x = WIDTH
	add_theme_constant_override("separation", 6)
	mouse_filter = MOUSE_FILTER_IGNORE
	_bonus = Ui.panel(self, Ui.glass(SLIM))
	_bonus.visible = false
	_bonus.size_flags_horizontal = SIZE_SHRINK_END
	_rain = Ui.row(_bonus, 5)
	_rain_drop = Glyph.new(&"tropfen", 15, RAIN)
	_rain.add_child(_rain_drop)
	_hot = TextureRect.new()
	_hot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hot.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_hot.custom_minimum_size = Vector2(20, 18)
	_hot.mouse_filter = MOUSE_FILTER_IGNORE
	_rain.add_child(_hot)
	_rain_text = Ui.label(_rain, Ui.SMALL, RAIN, Ui.BOLD)
	_lack = Ui.panel(self, Ui.glass(SLIM))
	_lack.visible = false
	_lack.size_flags_horizontal = SIZE_SHRINK_END
	var line := Ui.row(_lack, 6)
	_lack_sign = Glyph.new(&"einkaeufer", 18)
	line.add_child(_lack_sign)
	_lack_text = Ui.label(line, Ui.BODY, Ui.ACCENT, Ui.BOLD)
	Ui.key(line, "toggle_plan")
	_more = Ui.panel(self, Ui.glass(SLIM))
	_more_text = Ui.label(_more, Ui.SMALL, Ui.MUTED, Ui.BOLD)
	_more_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sort_children.connect(_glide)


## Kommt der Zuschlag, gleiten die Aufträge ein Stück nach unten.
func _show_rain() -> void:
	var left := _game.weather.pay_left()
	var hot := _game.demand
	# Regnet es dabei auch noch, wechseln sich beide ab.
	if hot and left > 0.0 and int(_game.demand_left) % 8 < 3:
		hot = &""
	_hot.visible = hot != &""
	_rain_drop.visible = not _hot.visible and left > 0.0
	_rain_text.visible = left > 0.0 or hot != &""
	Ui.tint(_rain_text, Ui.ACCENT if hot else RAIN)
	if hot:
		_hot.texture = _pictures.get(hot)
		_rain_text.text = "%s · %s" % [Ui.times(Game.DEMAND_FACTOR), Order.clock(_game.demand_left)]
	elif left > 0.0:
		_rain_text.text = tr("+%d %% · %d s") % [roundi((Weather.PAY - 1.0) * 100.0), ceili(left)]
	_bonus.visible = left > 0.0 or hot != &""


## Nach dem Anordnen: Jede Karte startet, wo ihr Auftrag eben noch zu sehen war. Nur gezeichnet, nicht verschoben.
func _glide() -> void:
	# Ausgeblendet liegen alle übereinander, davon soll beim Einblenden nichts herausgleiten.
	if not is_visible_in_tree():
		_places = {}
		return
	var now := {}
	for card in cards():
		now[card.number] = card.position.y
		var from: float = _places.get(card.number, card.position.y)
		if card.slide:
			# Mitten im Gleiten zählt, wo sie gerade zu sehen ist.
			if card.slide.is_running() and is_equal_approx(from, card.position.y) and card.slid == card.number:
				continue
			card.slide.kill()
		card.slid = card.number
		card.offset_transform_enabled = true
		card.offset_transform_position = Vector2(0, from - card.position.y)
		if from != card.position.y:
			card.slide = card.create_tween()
			card.slide.tween_property(card, "offset_transform_position", Vector2.ZERO, GLIDE).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_places = now


func cards() -> Array[Card]:
	return _cards.filter(func(card: Card) -> bool: return card.visible)


## Der Auftrag, den man in der Ich-Ansicht auf dem Klemmbrett vor sich liest, oder null.
func _on_board() -> Order:
	var player := _game.player
	var vehicle := player.vehicle
	if vehicle == null or vehicle.board_order == null or not player.rig.is_first_person():
		_unseen = GLANCE
		return null
	_unseen = 0 if player.rig.camera.is_position_in_frustum(vehicle.board.global_position) else _unseen + 1
	return vehicle.board_order if _unseen < GLANCE else null


func refresh() -> void:
	_show_rain()
	var orders := _game.orders
	var hurried := _game.rush_order()
	var room := get_viewport_rect().size.y - DayView.BELOW - below
	var own := Guide.own_work(_game)
	var slim := _game.player.rig.is_plan()
	if not slim:
		orders = orders.filter(_is_open.bind(own)) + orders.filter(func(order: Order) -> bool: return not _is_open(order, own))
	if hurried:
		# Der eilige steht oben, auch wenn nicht alle Karten Platz haben.
		orders = orders.duplicate()
		orders.erase(hurried)
		orders.push_front(hurried)
	# Zeit zum Nachbessern: Diese Aufträge haben keine offene Palette mehr, brauchen aber noch eine Karte.
	var jobs: Object = _game.get("jobs")
	if jobs:
		var closing: Array[Order] = []
		closing.assign(jobs.list.filter(func(job: Object) -> bool: return job.closing > 0.0 and job.staged).map(func(job: Object) -> Order: return job.staged[-1]))
		orders = closing + orders
	var board := null if slim else _on_board()
	# Eine Uhr hat das Klemmbrett nicht: Läuft eine, bleibt sie als schmale Karte stehen.
	if board and board.rush <= 0.0 and board.quirks.is_empty() and (board.seconds < 0.0 or own.get("order") != board):
		orders = orders.filter(func(order: Order) -> bool: return order != board)
	_wait -= 1
	if _wait <= 0:
		_wait = LOOK_EVERY
		_supply = Supply.of(_game)
		var flow := FlowChain.look(_game)
		_stuck = {}
		for station: Dictionary in flow.stations:
			if station.id == flow.stops:
				_stuck = station
	var pallets := 0
	var marks := []
	for good: StringName in _supply:
		pallets += _supply[good].pallets
		marks.append(_supply[good].state if _supply[good].need > 0 else 0)
	# Fehlende Ware geht vor, sonst die Station, an der es klemmt.
	_lack.visible = (pallets > 0 or not _stuck.is_empty()) and not slim and not told and _game.player.has_control()
	_lack_sign.id = &"einkaeufer" if pallets > 0 or _stuck.is_empty() else FlowChain.SIGNS.get(_stuck.id, &"einkaeufer")
	_lack_text.text = str(pallets if pallets > 0 or _stuck.is_empty() else _stuck.amount)
	for card in _cards:
		card.supply = _supply
	var now := [marks, _game.demand, _bonus.visible, slim, room, board.number if board else -1, own.order.number if own else -1, own.get("have"),
			# Bilder neuer Ware entstehen erst nach und nach: Dann zeichnet die Karte sich noch einmal.
			_pictures.size()]
	var factor := _game.reward_factor(true)
	for order in orders:
		now.append([order.number, order.packed, order.lane, _pay(order, factor), order.lines.duplicate(), order.work > 0.0, order.rush > 0.0, order.job != null and order.job.golden, order.seconds >= 0.0, order.helper, order.quirks.map(func(quirk: Quirk) -> StringName: return quirk.id), order.rare, JobRow.key(order)])
	if now != _shown:
		_shown = now
		_lay_out(orders, room, own, slim, board)
	for card in _cards:
		if card.visible:
			for order in orders:
				if order.number == card.number:
					card.show_quirks(order, own.pallet if own.get("order") == order else null, _pictures)
					card.show_work(order, _game.progress, _game.crew.pace(order.helper) if order.helper >= 0 else 1.0)


## Braucht der Auftrag dich noch? Den Rest packt das Personal allein.
func _is_open(order: Order, own: Dictionary) -> bool:
	return not order.packed and (order.helper < 0 or order.rush > 0.0) or own.get("order") == order


## Der jetzige Auftrag: der, an dem du packst, sonst der nächste, der auf dich wartet.
func _current(orders: Array[Order], own: Dictionary, board: Order) -> Order:
	if board or own.get("order"):
		return board if board else own.order
	for order in orders:
		if _is_open(order, own) and not JobRow.is_closing(order):
			return order
	return null


func _lay_out(orders: Array[Order], room: float, own: Dictionary, slim: bool, board: Order) -> void:
	var current := _current(orders, own, board)
	add_theme_constant_override("separation", 3 if slim else 6)
	var gap := get_theme_constant("separation")
	var left := room - (_bonus.get_combined_minimum_size().y if _bonus.visible else 0.0)
	var footer := _more.get_combined_minimum_size().y + gap
	var fit := 0
	var rows := 0
	for i in orders.size():
		if i == _cards.size():
			_cards.append(Card.new())
			add_child(_cards[i])
			move_child(_more, -1)
		var card := _cards[i]
		card.visible = true
		card.show_order(orders[i], _pay(orders[i]), _pictures, own, slim or orders[i] != board and orders[i] != current and not JobRow.is_closing(orders[i]), _game.demand, orders[i] == board, orders[i] == current)
		var need := card.get_combined_minimum_size().y + gap
		if card._slim and rows == (SLIM_MOST if slim else SLIM_HALL) or need + (footer if i < orders.size() - 1 else 0.0) > left:
			break
		left -= need
		fit += 1
		rows += int(card._slim)
		if card.number > _seen:
			_seen = card.number
			card.modulate.a = 0.0
			card.create_tween().tween_property(card, "modulate:a", 1.0, 0.3)
	for i in _cards.size():
		_cards[i].visible = i < fit
	_more.visible = fit < orders.size()
	_more_text.text = tr("+%d weitere") % (orders.size() - fit)


## Beim goldenen Auftrag steht der Lohn für alle Paletten da, sonst der für diese.
func _pay(order: Order, factor := 0.0) -> int:
	return _game.golden.pay_of(order.job) if order.job and order.job.golden else _game.reward_for(order, true, factor)
