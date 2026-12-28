class_name Ui
extends Object
## Das Aussehen der Oberfläche an einer Stelle: Farben, Abstände, Schriftgrößen und die
## Bausteine daraus. Dunkles Glas, Bernstein für alles Wichtige, Grün für Geld.

const GLASS := Color(0.045, 0.06, 0.085, 0.86)
const SOLID := Color(0.06, 0.075, 0.1, 0.97)
const RAISED := Color(1, 1, 1, 0.065)
const EDGE := Color(1, 1, 1, 0.11)
const ACCENT := Color(1.0, 0.7, 0.1)
const MONEY := Color(0.45, 0.93, 0.55)
const BAD := Color(1.0, 0.45, 0.38)
const TEXT := Color(0.95, 0.96, 0.98)
const MUTED := Color(0.95, 0.96, 0.98, 0.62)
const FAINT := Color(0.95, 0.96, 0.98, 0.3)
## Schrift auf Bernstein.
const INK := Color(0.09, 0.08, 0.05)

const HERO := 32
const HEADLINE := 26
const TITLE := 20
const BODY := 15
const SMALL := 14
const TINY := 13

const MARGIN := 16.0
const GAP := 8
const PAD := 12.0
const RADIUS := 12
const RADIUS_SMALL := 7

const BOLD := 700
const FONT_COLORS: Array[String] = ["font_color", "font_hover_color", "font_pressed_color",
		"font_hover_pressed_color", "font_focus_color"]

static var _fonts := {}
static var _ink := {}


## Barlow liegt dem Spiel bei, damit es auf jedem Rechner gleich aussieht und nichts überläuft.
## Die Grundlinie rückt so weit hoch, dass Versalien und Ziffern in der Mitte der Zeile sitzen, nicht die Zeile selbst.
static func font(weight := 400) -> Font:
	if not _fonts.has(weight):
		var face := FontVariation.new()
		face.base_font = load("res://assets/fonts/Barlow-%s.ttf" % ("Bold" if weight >= BOLD else "Medium"))
		# Gleich breite Ziffern: Beim Hochzählen wackelt der Betrag nicht.
		face.opentype_features = {TextServerManager.get_primary_interface().name_to_tag("tnum"): 1}
		face.baseline_offset = _to_middle(face.base_font)
		face.fallbacks = [_arrows()]
		_fonts[weight] = face
	return _fonts[weight]


## Für einzelne Zeichen auf Tasten und Abzeichen: Dort säße eine Eins mit Zählerbreite sichtbar daneben.
static func sign_font() -> Font:
	if not _fonts.has(&"sign"):
		var face := FontVariation.new()
		face.base_font = (font(BOLD) as FontVariation).base_font
		face.baseline_offset = _to_middle(face.base_font)
		face.fallbacks = [_arrows()]
		_fonts[&"sign"] = face
	return _fonts[&"sign"]


## Barlow kennt keine Pfeile, sie kommen aus einer Schrift des Rechners. Deren Zeilen sind höher: Ungekürzt rückte jede Zeile mit
## einem Pfeil ein Stück nach unten.
static func _arrows() -> Font:
	if not _fonts.has(&"arrows"):
		var face := FontVariation.new()
		var system := SystemFont.new()
		system.font_names = ["Segoe UI", "Noto Sans", "DejaVu Sans", "Helvetica"]
		system.font_weight = 600
		face.base_font = system
		face.spacing_top = -4
		face.spacing_bottom = -4
		_fonts[&"arrows"] = face
	return _fonts[&"arrows"]


## Versatz der Grundlinie in Anteilen der Zeilenhöhe.
static func _to_middle(face: Font) -> float:
	var up := face.get_ascent(1000)
	var down := face.get_descent(1000)
	return ((up + down) / 2 - (up - 1000 * CAPS / 2)) / (up + down)


## Für kleine Überschriften in Großbuchstaben: etwas gesperrt.
static func caption_font() -> Font:
	if not _fonts.has(&"caption"):
		var spaced := FontVariation.new()
		spaced.base_font = (font(BOLD) as FontVariation).base_font
		spaced.baseline_offset = _to_middle(spaced.base_font)
		spaced.spacing_glyph = 1
		_fonts[&"caption"] = spaced
	return _fonts[&"caption"]


## Versalien und Ziffern der Schrift sind 0,7 mal so hoch wie ihre Größe. Danach richtet sich alles senkrecht aus:
## Nach der Zeilenhöhe säße Text zu tief, nach den Zeichen selbst hüpfte er bei jedem g oder p.
const CAPS := 0.7


## Schreibt text in into, senkrecht nach den Versalien gemittelt. Für alles, was sich ändert: Nichts hüpft.
static func write(on: CanvasItem, text: String, into: Rect2, side: HorizontalAlignment, size: int, color: Color, face := font()) -> void:
	on.draw_string(face, Vector2(into.position.x, _line(on, into.get_center().y + size * CAPS / 2, face, size)), text, side, into.size.x, size, color)


## Ab hier kommen in Unicode Pfeile, Rechen- und Bildzeichen.
const ARROWS := 0x2190


## Schreibt ein Zeichen oder Wort, das fest steht, mitten in into: waagerecht nach dem, was man sieht. Pfeile und andere Bilder
## der Schrift sitzen auch senkrecht nach ihrer Form, Buchstaben, Ziffern und Satzzeichen nach den Versalien.
static func write_sign(on: CanvasItem, text: String, into: Rect2, size: int, color: Color) -> void:
	if text == "":
		return
	var seen := ink(text)
	var middle := seen.get_center() * size
	var line := _line(on, into.get_center().y + size * CAPS / 2, sign_font(), size)
	if _is_picture(text):
		# Diese Zeichen kommen aus einer Ersatzschrift, für sie gilt der Versatz der Grundlinie nicht.
		line = into.get_center().y - middle.y
	on.draw_string(sign_font(), Vector2(into.get_center().x - middle.x, line), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


static func _is_picture(text: String) -> bool:
	for i in text.length():
		if text.unicode_at(i) < ARROWS:
			return false
	return true


## Wo draw_string ansetzen muss, damit die Grundlinie bei at liegt, auf ganzen Bildpunkten des Fensters.
static func _line(on: CanvasItem, at: float, face: Font, size: int) -> float:
	var fine := maxf(on.get_viewport().get_final_transform().get_scale().y, 0.01) if on.is_inside_tree() else 1.0
	return roundf(at * fine) / fine - (face as FontVariation).baseline_offset * (face.get_ascent(size) + face.get_descent(size))


## Was von text zu sehen ist, für Schriftgröße 1, ab dem Anfang der Grundlinie.
static func ink(text: String) -> Rect2:
	if _ink.has(text):
		return _ink[text]
	const LARGE := 100
	var server := TextServerManager.get_primary_interface()
	var line := TextLine.new()
	line.add_string(text, sign_font(), LARGE)
	var low := Vector2(INF, INF)
	var high := -low
	var pen := 0.0
	for glyph: Dictionary in server.shaped_text_get_glyphs(line.get_rid()):
		if glyph.font_rid.is_valid():
			for point: Vector3 in server.font_get_glyph_contours(glyph.font_rid, LARGE, glyph.index).get("points", PackedVector3Array()):
				var at := Vector2(pen + glyph.offset.x + point.x, point.y)
				low = low.min(at)
				high = high.max(at)
		pen += glyph.advance
	# Ohne Umriss (Bildschrift) zählt die Zeichenbreite.
	_ink[text] = Rect2(low / LARGE, (high - low) / LARGE) if low.x < INF else Rect2(0, -CAPS, pen / LARGE, CAPS)
	return _ink[text]


static func width(text: String, size: int, face := font()) -> float:
	return face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


static func theme() -> Theme:
	var result := Theme.new()
	result.default_font = font()
	result.default_font_size = BODY
	result.set_color("font_color", "Label", TEXT)
	result.set_stylebox("panel", "PanelContainer", glass())
	result.set_stylebox("panel", "TooltipPanel", box(SOLID, RADIUS_SMALL, 8, EDGE))
	result.set_color("font_color", "TooltipLabel", TEXT)
	result.set_stylebox("normal", "Button", box(RAISED, RADIUS_SMALL, 6, EDGE))
	result.set_stylebox("hover", "Button", box(Color(1, 1, 1, 0.13), RADIUS_SMALL, 6, Color(1, 1, 1, 0.24)))
	result.set_stylebox("pressed", "Button", box(Color(ACCENT, 0.22), RADIUS_SMALL, 6, ACCENT))
	result.set_stylebox("hover_pressed", "Button", box(Color(ACCENT, 0.3), RADIUS_SMALL, 6, ACCENT))
	result.set_stylebox("disabled", "Button", box(Color(1, 1, 1, 0.03), RADIUS_SMALL, 6, EDGE))
	result.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	for color in FONT_COLORS:
		result.set_color(color, "Button", TEXT)
	result.set_color("font_disabled_color", "Button", MUTED)
	return result


static func box(color: Color, radius := RADIUS, margin := 0.0, edge := Color.TRANSPARENT, edge_width := 1) -> StyleBoxFlat:
	var result := StyleBoxFlat.new()
	result.bg_color = color
	result.set_corner_radius_all(radius)
	result.set_content_margin_all(margin)
	if edge.a > 0.0:
		result.border_color = edge
		result.set_border_width_all(edge_width)
	return result


## Die Fläche, auf der alles liegt: dunkel, durchscheinend, mit feiner Kante und weichem Schatten.
static func glass(margin := PAD, edge := EDGE) -> StyleBoxFlat:
	var result := box(GLASS, RADIUS, margin, edge)
	result.shadow_color = Color(0, 0, 0, 0.3)
	result.shadow_size = 10
	result.shadow_offset = Vector2(0, 3)
	return result


static func panel(parent: Node, style: StyleBox = null) -> PanelContainer:
	var result := PanelContainer.new()
	if style:
		result.add_theme_stylebox_override("panel", style)
	parent.add_child(result)
	return result


static func label(parent: Node, size := BODY, color := TEXT, weight := 400) -> Label:
	var result := Label.new()
	result.add_theme_font_size_override("font_size", size)
	result.add_theme_color_override("font_color", color)
	if weight != 400:
		result.add_theme_font_override("font", font(weight))
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(result)
	return result


static func caption(parent: Node, text: String, color := MUTED) -> Label:
	var result := label(parent, TINY, color)
	result.add_theme_font_override("font", caption_font())
	result.text = text.to_upper()
	return result


## Tastenkappe. `strong` für die Taste, die gerade etwas tut.
static func key(parent: Node, text: String, size := SMALL, strong := false) -> KeyCap:
	var result := KeyCap.new(text, size, strong)
	parent.add_child(result)
	return result


static func span(seconds: float) -> String:
	if seconds < 60.0:
		return "%d s" % maxi(roundi(seconds), 1)
	if seconds < 3600.0:
		return "%d min" % roundi(seconds / 60.0)
	if seconds < 86400.0:
		return "%d Std." % roundi(seconds / 3600.0)
	return "%d+ Tagen" % mini(int(seconds / 86400.0), 99)


static func row(parent: Node, gap := GAP) -> HBoxContainer:
	var result := HBoxContainer.new()
	result.add_theme_constant_override("separation", gap)
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(result)
	return result


static func column(parent: Node, gap := GAP) -> VBoxContainer:
	var result := VBoxContainer.new()
	result.add_theme_constant_override("separation", gap)
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(result)
	return result


## Schiebt, was danach kommt, an den anderen Rand.
static func spring(parent: Node) -> void:
	var result := Control.new()
	result.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(result)


## Kräftig für das, was hier zu tun ist; sonst gedämpft mit rotem Text (zu teuer).
static func dress(button: Button, strong: bool) -> void:
	var fills := {"normal": RAISED, "hover": Color(1, 1, 1, 0.13), "pressed": Color(1, 1, 1, 0.04)}
	if strong:
		fills = {"normal": ACCENT, "hover": ACCENT.lightened(0.25), "pressed": ACCENT.darkened(0.15)}
	for state: String in fills:
		button.add_theme_stylebox_override(state, box(fills[state], RADIUS_SMALL, 4, Color.TRANSPARENT if strong else EDGE))
	for color in FONT_COLORS:
		button.add_theme_color_override(color, INK if strong else BAD)
	button.add_theme_font_override("font", font(BOLD))


## Heller Rahmen um den Knopf, den Tastatur oder Gamepad angewählt haben.
static func ring(button: Button) -> Panel:
	var result := Panel.new()
	var look := box(Color.TRANSPARENT, RADIUS_SMALL + 4, 0, Color.WHITE, 2)
	look.set_expand_margin_all(5)
	result.add_theme_stylebox_override("panel", look)
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.set_anchors_preset(Control.PRESET_FULL_RECT)
	button.add_child(result)
	return result


## Schriftfarbe, nur wenn sie sich ändert: Jedes Setzen ordnet die Anzeige sonst neu an.
static func tint(control: Control, color: Color) -> void:
	if not control.has_theme_color_override("font_color") or control.get_theme_color("font_color") != color:
		control.add_theme_color_override("font_color", color)


static func place(control: Control, preset: Control.LayoutPreset, rect: Rect2) -> void:
	control.set_anchors_preset(preset)
	control.offset_left = rect.position.x
	control.offset_top = rect.position.y
	control.offset_right = rect.end.x
	control.offset_bottom = rect.end.y


static func number(value: int) -> String:
	var text := str(absi(value))
	for at in range(text.length() - 3, 0, -3):
		text = text.insert(at, ".")
	return ("−" if value < 0 else "") + text


## Ab einer Million auf drei Stellen gekürzt und abgerundet: 1,25 Mio., 12,5 Mio., 125 Mio.
static func short(value: int) -> String:
	var size := absi(value)
	for unit: Array in [[1000000000000, "Bio."], [1000000000, "Mrd."], [1000000, "Mio."]]:
		if size < unit[0]:
			continue
		var whole: int = size / unit[0]
		var digits := 2 if whole < 10 else (1 if whole < 100 else 0)
		var text := number(whole)
		if digits > 0:
			var scale := 100 if digits == 2 else 10
			text += ",%0*d" % [digits, size * scale / unit[0] % scale]
		return "%s%s %s" % ["−" if value < 0 else "", text, unit[1]]
	return number(value)


static func euro(value: int) -> String:
	return short(value) + " €"


## Einkommen je Sekunde.
static func rate(value: float) -> String:
	return "+%s €/s" % (("%.1f" % value).replace(".", ",") if value < 100.0 else short(roundi(value)))


## "×2" oder "×1,5"
static func times(factor: float) -> String:
	return "×" + ("%.1f" % factor).trim_suffix(".0").replace(".", ",")


static func duration(seconds: float) -> String:
	var minutes := int(seconds / 60.0)
	if minutes >= 24 * 60:
		var days := minutes / (24 * 60)
		return "%d %s %d Std." % [days, "Tag" if days == 1 else "Tage", minutes / 60 % 24]
	if minutes >= 60:
		return "%d Std. %d Min." % [minutes / 60, minutes % 60]
	return "%d Min." % minutes
