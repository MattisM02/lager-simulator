class_name HairStyles
## Frisuren aus einzelnen Strähnen, gebaut wie WearParts in der Ruhepose: x zur linken Hand, y nach oben, z nach vorn.
## Jede hat zwei Hälften: was unter jeder Kopfbedeckung hervorschaut (low) und was nur ohne sie Platz hat.

const LIST: Array[StringName] = [&"", &"rasiert", &"locken", &"bob", &"zopf", &"dutt", &"irokese", &"tolle"]
const NAMES: Array[String] = ["Kurz", "Rasiert", "Locken", "Kinnlang", "Zopf", "Dutt", "Irokese", "Tolle"]
## Bei diesen ist der Rest des Kopfes rasiert, unter Locken kurz geschoren (Shader: under_curls).
const SHAVED: Array[StringName] = [&"rasiert", &"irokese", &"locken"]
## Diese bestehen ganz aus Strähnenkarten, darunter liegt nackte Kopfhaut statt des gemalten Haars.
const ON_SCALP: Array[StringName] = [&"bob", &"rasiert", &"irokese", &"tolle"]
## Ohne gewählte Haarfarbe: Die gemalten Haare der Köpfe sind verschieden, Strähnen und Kopf müssen aber zusammenpassen.
const NATURAL := Color(0.06, 0.034, 0.02, 0.9)
const MIDDLE := Vector3(0, 1.715, -0.005)
## So tief reicht ein Helm.
const RIM := 1.718

static var _mats := {}


static func has_part(style: StringName, low: bool) -> bool:
	return style in ([&"locken", &"bob", &"zopf", &"tolle"] if low else [&"locken", &"bob", &"dutt", &"irokese", &"tolle"])


static func build(style: StringName, geo: Geo, tint: Color, skin: Callable, low: bool, head := "m107") -> void:
	_head = head
	_style = style
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	match style:
		&"locken": _curls(geo, tint, skin, low, dice)
		&"bob": _bob(geo, tint, skin, low, dice)
		&"zopf": _tail(geo, tint, skin, dice)
		&"dutt": _bun(geo, tint, skin, dice)
		&"irokese": _crest(geo, tint, skin, dice)
		&"tolle": _quiff(geo, tint, skin, low, dice)


## Fünf Töne reichen, damit Strähnen sich voneinander abheben. Kaum Glanz, sonst sieht Haar nach Plastik aus.
static func _strand(tint: Color, dice: RandomNumberGenerator, dark := 1.0, spread := 0.2) -> Material:
	var shade := (1.0 + spread * dice.randi_range(-2, 2)) * dark
	var color := Color(minf(tint.r * shade, 1.0), minf(tint.g * shade, 1.0), minf(tint.b * shade, 1.0))
	if not _mats.has(color):
		var made := StandardMaterial3D.new()
		made.albedo_color = color
		made.roughness = 0.8
		made.metallic_specular = 0.22
		_mats[color] = made
	return _mats[color]


## at, aber mindestens so weit draußen wie die Haut auf dieser Höhe.
static func _before(skin: Callable, at: Vector3, out: Vector3, off: float) -> Vector3:
	var axis := Vector3(0, at.y, MIDDLE.z)
	var hit: Vector3 = skin.call(axis + out * 0.3, -out)
	var need := (hit - axis).dot(out) + off + 0.002 - (at - axis).dot(out)
	return at + out * clampf(need, 0.0, 0.02)


static func _on(skin: Callable, way: Vector3) -> Vector3:
	return skin.call(MIDDLE + way * 0.3, -way)


## Wächst hier Haar? Vorn endet es an der Stirn, seitlich über den Ohren, hinten im Nacken.
static func _grows(way: Vector3) -> bool:
	return _room(way) > 0.0


## Wie weit über dem Haaransatz.
static func _room(way: Vector3) -> float:
	var least := remap(way.z, -0.35, 0.0, -0.6, 0.05) if way.z < 0.0 else remap(way.z, 0.0, 0.8, 0.05, 0.36)
	return way.y - clampf(least, -0.6, 0.55)


## Erst ein dichter Grund aus dunklen Knäueln, darüber einzelne feine Locken.
static func _curls(geo: Geo, tint: Color, skin: Callable, low: bool, dice: RandomNumberGenerator) -> void:
	for layer in 2:
		var count := 760 if layer == 0 else 860
		for i in count:
			# Gleichmäßig über die Kugel verteilt
			var high := 1.0 - 2.0 * (i + 0.5) / count
			var turn := i * PI * (3.0 - sqrt(5.0))
			var flat := sqrt(1.0 - high * high)
			var way := Vector3(cos(turn) * flat, high, sin(turn) * flat)
			var lift := dice.randf_range(0.004, 0.017)
			var mat := _strand(tint, dice, 0.6 if layer == 0 else 1.1)
			var start := dice.randf() * TAU
			if not _grows(way):
				continue
			var root := _on(skin, way)
			if (root.y < RIM) != low:
				continue
			# Nach oben mehr Fülle, unter einem Helm wenig
			lift = lift * 0.4 if low else lift + 0.012 * maxf(way.y, 0.0)
			# Zum Ansatz hin läuft es flach aus.
			var full := smoothstep(0.0, 0.32, _room(way))
			lift *= lerpf(-0.2, 1.0, full)
			if layer == 0:
				geo.sphere(mat, dice.randf_range(0.009, 0.013) * lerpf(0.75, 1.0, full), root + way * lift, Vector3.ONE, 6)
				continue
			var across := way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT).normalized()
			var other := way.cross(across)
			var middle := root + way * (lift + 0.008 * lerpf(0.35, 1.0, full))
			var tilt := dice.randf_range(-0.7, 0.7)
			var line: Array[Vector3] = []
			for part in 11:
				var bend := start + part * 0.95
				line.append(middle + (across * cos(bend) + (other + way * tilt) * sin(bend)) * (0.0085 - part * 0.0003) * lerpf(0.6, 1.0, full) + way * part * 0.0009)
			geo.hose(mat, 0.0011, line, 1, 3)


## Der Haaransatz rund um den Kopf: [Winkel von vorn, Höhenwinkel über MIDDLE]. In der Mitte eine leichte Spitze, dann an der
## Schläfe hinunter bis vor das Ohr, über dem Ohr entlang und in den Nacken.
const HAIRLINE: Array[Vector2] = [Vector2(0.0, 0.19), Vector2(0.2, 0.22), Vector2(0.46, 0.24), Vector2(0.64, 0.17), Vector2(0.78, 0.05), Vector2(0.94, -0.1),
		Vector2(1.12, -0.24), Vector2(1.3, -0.3), Vector2(1.42, 0.0), Vector2(1.85, -0.02), Vector2(2.05, -0.35), Vector2(2.5, -0.6), Vector2(3.15, -0.62)]

## Dieser Kopf hat an den Stirnecken eine Kante im Netz: Dort beginnt das Haar so viel tiefer und deckt sie zu.
const CORNERS := {"sf004": 0.1}

## Für welchen Kopf gerade gebaut wird.
static var _head := "m107"
static var _style := &""

## Zur Tolle gehören tiefe Geheimratsecken und Koteletten bis zur Mitte des Ohrs.
const QUIFF_LINE: Array[Vector2] = [Vector2(0.0, 0.33), Vector2(0.25, 0.36), Vector2(0.5, 0.42), Vector2(0.74, 0.34), Vector2(0.94, 0.12), Vector2(1.06, -0.12),
		Vector2(1.12, -0.52), Vector2(1.32, -0.6), Vector2(1.43, -0.2), Vector2(1.62, -0.18), Vector2(1.78, -0.42), Vector2(2.0, -0.68), Vector2(2.4, -0.88), Vector2(3.15, -0.94)]


static func hairline(turn: float, head := _head, style := _style) -> float:
	var side := absf(turn)
	var points: Array = QUIFF_LINE if style == &"tolle" else HAIRLINE
	var high: float = points[-1].y
	for i in points.size() - 1:
		if side <= points[i + 1].x:
			high = lerpf(points[i].y, points[i + 1].y, smoothstep(points[i].x, points[i + 1].x, side))
			break
	high -= CORNERS.get(head, 0.0) * smoothstep(0.35, 0.6, side) * (1.0 - smoothstep(0.85, 1.1, side))
	# Kein Mensch hat eine gleichmäßige Linie, und die Seiten sind verschieden.
	return high + 0.016 * sin(turn * 9.0 + 0.8) + 0.011 * sin(turn * 21.0 + 2.0)


## Für den Shader des Kopfes: 49 Höhen von hinten über links, vorn und rechts herum.
## Lässt _head und _style in Ruhe: build() läuft gleichzeitig in einem anderen Thread und braucht sie.
static func hairline_row(head: String, style := &"") -> PackedFloat32Array:
	var row := PackedFloat32Array()
	for i in 49:
		row.append(hairline((i / 48.0 * 2.0 - 1.0) * PI, head, style))
	return row


static func _way(turn: float, high: float) -> Vector3:
	return Vector3(sin(turn) * cos(high), sin(high), cos(turn) * cos(high))


## Wo der Scheitel vorn beginnt.
const PARTING := -0.17


## Ein Haarfluss für alle Lagen, damit sich nichts kreuzt: Die Wurzeln laufen von der Schläfe den Ansatz hinauf und dann den Scheitel
## nach hinten, die Spitzen in derselben Reihenfolge von vorn nach hinten. Unten eine dunkle Fläche, darüber Karten, am Ansatz feine Härchen.
static func _bob(geo: Geo, tint: Color, skin: Callable, low: bool, dice: RandomNumberGenerator) -> void:
	var hair := HairCards.new(dice)
	# Einzelne Haare am Umriss und die dünne Lage am Ansatz zerfallen mit Schwellwert zu Punkten, darum weich.
	var fine := HairCards.new(dice)
	for half: float in [-1.0, 1.0]:
		var lines := []
		var outs := []
		for i in 41:
			var path := _bob_path(skin, half, lerpf(0.06, 1.0, i / 40.0), 0.17, 0.0, 1.5915)
			lines.append(path[0])
			outs.append(path[1])
		hair.sheet(lines, outs, BOB_SIDE, low)
		var layer := -1
		# Je Lage: Karten, Tiefe hinter dem Ansatz von, bis, Ende im Bild
		for row: Array in [[50, 0.13, 0.2, 0.95], [70, 0.03, 0.3, 0.9], [54, -0.01, 0.13, 0.9], [12, 0.0, 0.2, 0.95]]:
			layer += 1
			for i: int in row[0]:
				var at := clampf((i + dice.randf_range(-0.45, 0.45)) / (row[0] - 1.0), 0.0, 1.0)
				# Zum Ansatz gehören mehr Karten als zum Scheitel.
				at = pow(at, 1.25)
				# Ganz vorn liegen nur lose Strähnen, sonst steht dort eine gerade Kante.
				if layer < 2:
					at = lerpf(0.055 - 0.025 * layer, 1.0, at)
				var path := _bob_path(skin, half, at, dice.randf_range(row[1], row[2]), 0.0014 + 0.0018 * layer + dice.randf_range(0.0, 0.0015), 1.588 + 0.004 * layer + dice.randf_range(-0.0025, 0.0025))
				var width := dice.randf_range(0.018, 0.026) * lerpf(0.6, 1.0, smoothstep(0.1, 0.5, at))
				(fine if layer == 3 or layer == 2 and at < FRONT * 1.2 else hair).card(path[0], path[1], width, layer as HairCards.Kind, dice.randf_range(-0.1, 0.1), lerpf(1.3, 0.92, smoothstep(0.1, 0.5, at)), BOB_SIDE, low, row[3])
		# Haar wächst auf der ganzen Fläche hinter dem Ansatz, nicht nur auf der Linie: Diese Wurzeln füllen den Oberkopf.
		for i in 120:
			var front := i % 5 < 2
			var at := lerpf(0.16, 0.44, dice.randf()) if front else lerpf(0.1, 0.62, i / 119.0)
			var path := _bob_path(skin, half, at, dice.randf_range(0.06, 0.4) if front else dice.randf_range(0.15, 0.75), dice.randf_range(0.0, 0.003), 1.588 + dice.randf_range(0.0, 0.006))
			hair.card(path[0], path[1], dice.randf_range(0.015, 0.024), HairCards.Kind.DENSE if i % 2 else HairCards.Kind.LOOSE, dice.randf_range(-0.1, 0.1), 1.0, BOB_SIDE, low, 0.92)
		# Die vordere Kante: lose Strähnen, die verschieden lang auslaufen, statt eines geraden Schnitts
		for i in 40:
			var path := _bob_path(skin, half, 0.14 * dice.randf(), dice.randf_range(-0.02, 0.1), dice.randf_range(-0.002, 0.004), 1.592 + 0.03 * pow(dice.randf(), 2.0))
			fine.card(path[0], path[1], dice.randf_range(0.008, 0.016), [HairCards.Kind.THIN, HairCards.Kind.THIN, HairCards.Kind.WISP][i % 3], dice.randf_range(-0.3, 0.3), 1.0, BOB_SIDE, low, 0.97)
	hair.finish(geo, HairCards.look(tint))
	if not low:
		_first_hairs(fine, skin, dice)
	fine.finish(geo, HairCards.look(tint, 0.0, true))


## Der wievielte Punkt eines Pfades liegt an der Seite des Kopfes? Darüber ist kein Platz unter einem Helm.
const BOB_SIDE := 9
## Bis zu diesem Anteil wurzeln die Strähnen im Ansatz, danach am Scheitel.
const FRONT := 0.42


## Eine Strähne: [Punkte, Richtungen vom Kopf weg]. at: 0 wurzelt an der Schläfe, FRONT vorn am Scheitel, 1 am Wirbel.
## deep: so weit hinter dem Ansatz (Winkel). off: Abstand der Lage.
static func _bob_path(skin: Callable, half: float, at: float, deep: float, off: float, end_high: float) -> Array:
	var root: Vector3
	var turn: float
	# So weit holt die Strähne nach hinten aus, bevor sie zur Seite fällt. Der gerade Weg vom Scheitelbeginn liefe sonst genau
	# auf dem Ansatz entlang und sähe aus wie eine Rolle.
	var rise := 0.3 * smoothstep(0.0, 0.32, at) * (1.0 - 0.45 * smoothstep(0.32, FRONT, at)) * (1.0 - smoothstep(FRONT, 0.8, at))
	if at < FRONT:
		var part := at / FRONT
		# Vorn am Scheitel ein Hauch Abstand, dort bleibt eine schmale Linie Haut.
		var from := lerpf(half * 0.8, PARTING + half * 0.008, part)
		root = _way(from, hairline(from) + deep)
		turn = lerpf(deg_to_rad(46), deg_to_rad(100), part)
	else:
		var part := (at - FRONT) / (1.0 - FRONT)
		var lean := lerpf(PI / 2.0 - hairline(PARTING) - deep * (1.0 - part), deg_to_rad(-55), part)
		root = Vector3(-0.16 + half * 0.006, cos(lean), sin(lean)).normalized()
		turn = lerpf(deg_to_rad(100), PI - 0.01, part)
	var out := Vector3(sin(turn) * half, 0, cos(turn))
	var aside := (out + Vector3.UP * 0.12).normalized()
	# An der Schläfe liegt es fast an, sonst hat es Fülle. Die Wurzel selbst liegt immer auf der Haut.
	var full := lerpf(0.45, 1.0, smoothstep(0.0, 0.3, at))
	var line: Array[Vector3] = []
	var outs: Array[Vector3] = []
	var ways: Array[Vector3] = []
	for i in BOB_SIDE + 1:
		var part := pow(float(i) / BOB_SIDE, 1.25)
		var bend := 4.0 * pow(part, 0.8) * (1.0 - part)
		ways.append(_behind((root.slerp(aside, pow(part, 1.25)) + Vector3(0, 1.0, -0.75) * rise * bend).normalized(), deep))
	# Rund statt geknickt: Wo die Karten umbiegen, falten sie sich sonst zu Knötchen.
	for again in 3:
		var before := ways.duplicate()
		for i in range(1, BOB_SIDE):
			ways[i] = (before[i] * 2.0 + before[i - 1] + before[i + 1]).normalized()
	for i in BOB_SIDE:
		var part := pow(float(i) / BOB_SIDE, 1.25)
		var way := ways[i]
		line.append(_on(skin, way) + way * (0.0004 + full * (off + 0.0095) * smoothstep(0.0, 0.6, part) * _slope(way)))
		outs.append(way)
	_fall(skin, line, outs, aside, out, off + 0.009 * full, end_high)
	return [line, outs]


## Nahe am Ansatz liegt alles Haar flach und steigt erst nach zwei, drei Zentimetern zur vollen Höhe an.
static func _slope(way: Vector3) -> float:
	var turn := atan2(way.x, way.z)
	var near := smoothstep(0.02, 0.3, asin(way.y) - hairline(turn))
	return lerpf(lerpf(0.12, 1.0, near), 1.0, smoothstep(0.95, 1.3, absf(turn)))


## Langes Haar fällt nie vor den eigenen Ansatz auf die Stirn.
static func _behind(way: Vector3, deep: float) -> Vector3:
	var turn := atan2(way.x, way.z)
	var high := asin(way.y)
	var least := hairline(turn) + 0.03 + maxf(deep, 0.0) * 0.6
	return way if absf(turn) > 1.1 or high >= least else way.slerp(_way(turn, least), 1.0 - smoothstep(0.95, 1.1, absf(turn)))


## Von der Seite des Kopfes frei hinunter bis end_high.
static func _fall(skin: Callable, line: Array[Vector3], outs: Array[Vector3], aside: Vector3, out: Vector3, off: float, end_high: float) -> void:
	var side := _on(skin, aside) + out * off
	line.append(side)
	outs.append(aside)
	# Unten zieht es leicht nach innen, über dem Ohr bleibt Platz.
	for part: float in [0.2, 0.42, 0.7, 1.0]:
		var at := Vector3(side.x, lerpf(side.y, end_high, part), side.z) + out * (0.008 * sin(part * PI) - 0.011 * part * part)
		line.append(_before(skin, at, out, maxf(off - 0.004, 0.003)))
		outs.append((out + Vector3.UP * lerpf(0.1, -0.25, part)).normalized())
	# Kein Knick, wo es vom Kopf herunterfällt
	for turn_round in 2:
		var before := line.duplicate()
		for i in range(BOB_SIDE - 2, line.size() - 1):
			line[i] = before[i] * 0.5 + (before[i - 1] + before[i + 1]) * 0.25 + outs[i] * 0.0006
	# Was unter einer Kopfbedeckung hervorschaut, beginnt unter ihrem Rand, sonst sticht es durch die Schale.
	line[BOB_SIDE].y = minf(line[BOB_SIDE].y, RIM - 0.006)


## Kurze feine Härchen aus der Haut heraus, zur Stirn hin immer weniger. Sie kämmen nach hinten und zur Seite, jedes etwas anders.
static func _first_hairs(fine: HairCards, skin: Callable, dice: RandomNumberGenerator) -> void:
	for i in 230:
		var turn := lerpf(-1.28, 1.28, (i + dice.randf_range(-0.5, 0.5)) / 229.0)
		# Quadriert: die meisten stehen dicht an der Linie, wenige davor.
		var deep := 0.07 - 0.12 * pow(dice.randf(), 1.6)
		# Der Scheitel bleibt frei.
		if absf(turn - PARTING) < 0.012 and deep > 0.05:
			continue
		var aside := signf(turn - PARTING)
		var root := _way(turn, hairline(turn) + deep)
		var long := lerpf(0.1, 0.3, smoothstep(-0.05, 0.07, deep)) * dice.randf_range(0.75, 1.25)
		# An der Schläfe eher nach hinten, über der Stirn eher nach oben
		var steep := lerpf(1.0, 0.15, smoothstep(0.6, 1.2, absf(turn)))
		var to := _way(turn + aside * long * (dice.randf_range(0.35, 0.8) + 0.6 * (1.0 - steep)), hairline(turn) + deep + long * steep * dice.randf_range(0.7, 1.0))
		var line: Array[Vector3] = []
		var outs: Array[Vector3] = []
		for part: float in [0.0, 0.33, 0.66, 1.0]:
			var way := root.slerp(to, part)
			line.append(_on(skin, way) + way * (0.0003 + lerpf(0.0012, 0.005, smoothstep(-0.02, 0.07, deep)) * part * part))
			outs.append(way)
		fine.card(line, outs, dice.randf_range(0.007, 0.013), HairCards.Kind.THIN if deep > 0.01 else HairCards.Kind.WISP, 0.0, 1.15, -1, false, 0.995, Vector2(0.0, 0.22))


## Tolle: vorn hoch und in einer Rolle nach hinten, die Seiten glatt nach hinten gekämmt, im Nacken laufen beide zusammen.
const QUIFF := 0.027
## So viele Punkte liegen vor dem Helmrand, der Rest darunter.
const QUIFF_SIDE := 14
## Bis zu diesem Winkel gehört der Ansatz zur Tolle, dahinter zur Seite.
const QUIFF_WIDE := 0.86


static func _quiff(geo: Geo, tint: Color, skin: Callable, low: bool, dice: RandomNumberGenerator) -> void:
	var hair := HairCards.new(dice)
	var fine := HairCards.new(dice)
	var lines := []
	var outs := []
	for i in 41:
		var path := _quiff_path(skin, lerpf(-QUIFF_WIDE, QUIFF_WIDE, i / 40.0), 0.04, 0.0)
		lines.append(path[0])
		outs.append(path[1])
	hair.sheet(lines, outs, QUIFF_SIDE, low)
	for half: float in [-1.0, 1.0]:
		lines = []
		outs = []
		for i in 21:
			var path := _swept_path(skin, half, i / 20.0, 0.0, 0.0)
			lines.append(path[0])
			outs.append(path[1])
		hair.sheet(lines, outs, QUIFF_SIDE, low)
	for layer in 3:
		var count: int = [110, 130, 90][layer]
		var into := fine if layer == 2 else hair
		for i in count:
			var turn := lerpf(-QUIFF_WIDE, QUIFF_WIDE, clampf((i + dice.randf_range(-0.5, 0.5)) / (count - 1.0), 0.0, 1.0))
			# Die Wurzeln liegen auf der ganzen Fläche, vorn am dichtesten.
			var deep := dice.randf_range(-0.01, 0.1) if i % 2 else 1.5 * pow(dice.randf(), 1.4)
			var path := _quiff_path(skin, turn, deep, 0.001 + 0.0014 * layer + dice.randf_range(0.0, 0.0014))
			into.card(path[0], path[1], dice.randf_range(0.012, 0.02), layer as HairCards.Kind, dice.randf_range(-0.12, 0.12), 0.7, QUIFF_SIDE, low, 0.93)
		for i in 100:
			var path := _swept_path(skin, 1.0 if i % 2 else -1.0, (i + dice.randf()) / 100.0, 0.9 * dice.randf() * dice.randf(), 0.0008 + 0.0011 * layer + dice.randf_range(0.0, 0.001))
			into.card(path[0], path[1], dice.randf_range(0.011, 0.018), layer as HairCards.Kind, dice.randf_range(-0.1, 0.1), 0.7, QUIFF_SIDE, low, 0.95)
	if not low:
		for i in 46:
			var path := _quiff_path(skin, dice.randf_range(-0.7, 0.7), dice.randf_range(0.0, 0.5), dice.randf_range(0.004, 0.009))
			fine.card(path[0], path[1], dice.randf_range(0.006, 0.013), HairCards.Kind.WISP if i % 3 else HairCards.Kind.THIN, dice.randf_range(-0.5, 0.5), 0.5, QUIFF_SIDE, false)
		_first_hairs(fine, skin, dice)
	else:
		_quiff_edge(fine, skin, dice)
		# Koteletten: kurze Karten vor dem Ohr hinunter
		for i in 70:
			var turn := (1.0 if i % 2 else -1.0) * dice.randf_range(1.12, 1.34)
			var from := dice.randf_range(-0.42, -0.08)
			var line: Array[Vector3] = []
			var ways: Array[Vector3] = []
			for part: float in [0.0, 0.33, 0.66, 1.0]:
				var way := _way(turn, from - 0.2 * part)
				line.append(_on(skin, way) + way * (0.0006 + 0.002 * sin(part * PI)))
				ways.append(way)
			fine.card(line, ways, dice.randf_range(0.007, 0.012), HairCards.Kind.THIN if i % 3 else HairCards.Kind.LOOSE, 0.0, 0.9, -1, false, 0.995, Vector2(0.0, 0.3))
	hair.finish(geo, HairCards.look(tint))
	fine.finish(geo, HairCards.look(tint, 0.0, true))


## Eine Strähne vom Ansatz bei turn über den Kopf in den Nacken. Der Helmrand liegt bei allen auf demselben Punkt.
static func _quiff_path(skin: Callable, turn: float, deep: float, off: float) -> Array:
	var first := _way(turn, hairline(turn) + 0.01)
	var begin := atan2(first.y, first.z)
	var from := minf(begin + deep, PI - 0.5)
	# Wo die Strähne hinten unter den Helmrand kommt und wo sie im Nacken endet
	var edge := PI + 0.05
	var end := PI + 0.88
	# Einzelne Locken: Sie sind verschieden hoch und liegen nicht ganz parallel.
	var lock := 0.6 * sin(first.x * 19.0 + 1.3) + 0.4 * sin(first.x * 43.0)
	var line: Array[Vector3] = []
	var outs: Array[Vector3] = []
	for i in 21:
		var part := float(i) / QUIFF_SIDE
		var lean := lerpf(from, edge, pow(part, 1.2)) if i <= QUIFF_SIDE else lerpf(edge, end, (i - QUIFF_SIDE) / 6.0)
		var past := lean - begin
		# Vorn fällt die Welle etwas zu einer Seite, hinten ziehen beide Seiten zur Mitte.
		var x := first.x * lerpf(1.0, 0.45, smoothstep(PI * 0.7, end, lean))
		x += (0.2 + 0.035 * lock) * smoothstep(0.0, 0.7, past) * (1.0 - smoothstep(0.7, 2.0, past)) * (1.0 - x * x)
		var flat := sqrt(1.0 - x * x)
		var way := Vector3(x, sin(lean) * flat, cos(lean) * flat).normalized()
		# In der Mitte am höchsten, zu den Seiten rund auslaufend
		var full := smoothstep(0.0, 0.42, past) * (1.0 - smoothstep(0.45, 1.5, past)) * (1.0 - smoothstep(0.1, 0.8, absf(first.x)))
		full *= (0.9 + 0.16 * lock) * lerpf(0.68, 1.1, smoothstep(-0.6, 0.5, first.x))
		var lift := off * smoothstep(0.0, 0.2, past) + 0.0055 * smoothstep(0.0, 0.35, past) * lerpf(1.0, 0.6, smoothstep(0.5, 0.95, absf(x))) + QUIFF * full
		lift *= lerpf(1.0, 0.25, smoothstep(edge, end, lean))
		var at := _on(skin, way) + way * 0.0005 + (way + (Vector3.UP * 0.5 + Vector3.BACK * 0.7 * (1.0 - smoothstep(0.25, 0.9, past))) * full).normalized() * lift
		if i == QUIFF_SIDE:
			at.y = minf(at.y, RIM - 0.006)
		line.append(at)
		outs.append(way)
	# Das Licht folgt der Welle: unten an der Stirn dunkler, oben auf der Rolle hell.
	for i in range(1, 20):
		var along := (line[i + 1] - line[i - 1]).normalized()
		outs[i] = (outs[i] - along * outs[i].dot(along)).normalized()
	return [line, outs]


## Der kurze Rand über und hinter dem Ohr und im Nacken: feine Härchen nach unten und hinten, die in die Haut auslaufen.
static func _quiff_edge(fine: HairCards, skin: Callable, dice: RandomNumberGenerator) -> void:
	for i in 420:
		var turn := lerpf(1.4, PI, dice.randf())
		var half := 1.0 if i % 2 else -1.0
		var edge := hairline(turn * half)
		var from := minf(edge + 0.3 * dice.randf() * dice.randf() - 0.02, -0.1)
		var long := dice.randf_range(0.1, 0.2)
		var line: Array[Vector3] = []
		var outs: Array[Vector3] = []
		for part: float in [0.0, 0.33, 0.66, 1.0]:
			var way := _way((turn + 0.1 * part * (1.0 - smoothstep(2.6, PI, turn))) * half, from - long * part)
			line.append(_on(skin, way) + way * (0.0004 + 0.0022 * sin(part * PI * 0.8)))
			outs.append(way)
		fine.card(line, outs, dice.randf_range(0.007, 0.013), HairCards.Kind.THIN if i % 3 else HairCards.Kind.WISP, dice.randf_range(-0.2, 0.2), 1.0, -1, false, 0.995, Vector2(0.0, 0.3))


## Eine Strähne an der Seite: von der Schläfe über das Ohr nach hinten. high: 0 knapp über dem Ohr, 1 unter der Tolle.
static func _swept_path(skin: Callable, half: float, high: float, deep: float, off: float) -> Array:
	var start := lerpf(1.05, QUIFF_WIDE - 0.1, high) + deep
	var top := lerpf(-0.1, 0.97, high)
	var begin := maxf(hairline(start) + 0.01, lerpf(-0.02, 0.34, high))
	var last := 2.95
	# Erst suchen, wo sie hinten unter den Helmrand sinkt, dann gleichmäßig verteilen
	var edge := last - 0.1
	for i in 40:
		var turn := lerpf(1.75, last - 0.1, i / 39.0)
		if _swept_high(turn, start, begin, top, high) < -0.05:
			edge = turn
			break
	var line: Array[Vector3] = []
	var outs: Array[Vector3] = []
	for i in 21:
		var turn := lerpf(start, edge, float(i) / QUIFF_SIDE) if i <= QUIFF_SIDE else lerpf(edge, last, (i - QUIFF_SIDE) / 6.0)
		var way := _way(turn * half, _swept_high(turn, start, begin, top, high))
		var lift := 0.0005 + (off + 0.005) * smoothstep(0.0, 0.35, turn - start) * lerpf(1.0, 0.45, smoothstep(edge, last, turn))
		var at := _on(skin, way) + way * lift
		if i == QUIFF_SIDE:
			at.y = minf(at.y, RIM - 0.006)
		line.append(at)
		outs.append(way)
	return [line, outs]


static func _swept_high(turn: float, start: float, begin: float, top: float, high: float) -> float:
	var up := lerpf(begin, top, smoothstep(start, start + 0.5, turn))
	var down := lerpf(up, lerpf(-0.84, -0.6, high), smoothstep(lerpf(1.45, 1.8, high), 2.85, turn))
	return maxf(down, hairline(turn) + 0.03)


static func _tail(geo: Geo, tint: Color, skin: Callable, dice: RandomNumberGenerator) -> void:
	var knot := _on(skin, Vector3(0, -0.05, -1).normalized()) + Vector3(0, 0, -0.008)
	for i in 60:
		var turn := i * 2.4
		var wide := sqrt((i + 0.5) / 60.0)
		var spread := Vector3(cos(turn), 0, sin(turn)) * wide
		geo.hose(_strand(tint, dice), 0.0026, [knot + Vector3(spread.x * 0.05, 0.012 + 0.012 * spread.z, 0.012), knot + Vector3(spread.x * 0.009, spread.z * 0.009, -0.004),
				knot + Vector3(spread.x * 0.02, -0.012 + spread.z * 0.012, -0.034), knot + Vector3(spread.x * 0.024, -0.085, -0.04 + spread.z * 0.016),
				knot + Vector3(spread.x * 0.012, -0.175 - dice.randf_range(0.0, 0.025), -0.026 + spread.z * 0.008)] as Array[Vector3], 3, 5)
	geo.ring(Geo.material(Color(0.7, 0.06, 0.05), 0.8), 0.0105, 0.0045, knot + Vector3(0, 0, -0.008), Vector3(90, 0, 0))


static func _bun(geo: Geo, tint: Color, skin: Callable, dice: RandomNumberGenerator) -> void:
	var way := Vector3(0, 0.8, -0.6).normalized()
	var middle := _on(skin, way) + way * 0.02
	geo.sphere(_strand(tint, dice, 0.5), 0.031, middle, Vector3.ONE, 20)
	var other := way.cross(Vector3.RIGHT)
	for i in 44:
		# Einmal um den Knoten gewickelt, jede Strähne auf eigener Höhe und etwas schräg
		var high := lerpf(-0.8, 0.95, i / 43.0)
		var wide := sqrt(1.0 - high * high * 0.92)
		var line: Array[Vector3] = []
		for part in 13:
			var turn := part * TAU / 12.0
			line.append(middle + (Vector3.RIGHT * cos(turn) + other * sin(turn)) * 0.0325 * wide + way * (high * 0.03 + 0.005 * sin(turn + i * 0.7)))
		geo.hose(_strand(tint, dice), 0.0021, line, 1, 4)
	geo.ring(Geo.material(Color(0.05, 0.05, 0.06), 0.8), 0.024, 0.004, middle - way * 0.02, Vector3(-37, 0, 0))


static func _crest(geo: Geo, tint: Color, skin: Callable, dice: RandomNumberGenerator) -> void:
	for i in 1500:
		var part := dice.randf()
		var turn := lerpf(deg_to_rad(32), deg_to_rad(188), part)
		var side := dice.randf_range(-1.0, 1.0)
		var way := Vector3(side * 0.13, sin(turn), cos(turn)).normalized()
		var root := _on(skin, way) - way * 0.003
		var long := lerpf(0.03, 0.062, sin(PI * clampf(part * 0.9 + 0.12, 0.0, 1.0))) * (1.0 - 0.45 * absf(side)) * dice.randf_range(0.8, 1.05)
		var tip := root + (way + Vector3(-side * 0.16, 0, dice.randf_range(-0.12, 0.05))).normalized() * long
		geo.hose(_strand(tint, dice), 0.0011, [root, root.lerp(tip, 0.6), tip] as Array[Vector3], 1, 3)
