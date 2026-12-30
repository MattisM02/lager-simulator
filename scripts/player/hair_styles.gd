class_name HairStyles
## Frisuren aus einzelnen Strähnen, gebaut wie WearParts in der Ruhepose: x zur linken Hand, y nach oben, z nach vorn.
## Jede hat zwei Hälften: was unter jeder Kopfbedeckung hervorschaut (low) und was nur ohne sie Platz hat.

const LIST: Array[StringName] = [&"", &"rasiert", &"locken", &"bob", &"zopf", &"dutt", &"irokese"]
const NAMES: Array[String] = ["Kurz", "Rasiert", "Locken", "Kinnlang", "Zopf", "Dutt", "Irokese"]
## Bei diesen ist der Rest des Kopfes rasiert, unter Locken kurz geschoren (Shader: under_curls).
const SHAVED: Array[StringName] = [&"rasiert", &"irokese", &"locken"]
## Diese bestehen ganz aus Strähnenkarten, darunter liegt nackte Kopfhaut statt des gemalten Haars.
const ON_SCALP: Array[StringName] = [&"bob"]
## Ohne gewählte Haarfarbe: Die gemalten Haare der Köpfe sind verschieden, Strähnen und Kopf müssen aber zusammenpassen.
const NATURAL := Color(0.06, 0.034, 0.02, 0.9)
const MIDDLE := Vector3(0, 1.715, -0.005)
## So tief reicht ein Helm.
const RIM := 1.718

static var _mats := {}


static func has_part(style: StringName, low: bool) -> bool:
	return style in ([&"locken", &"bob", &"zopf"] if low else [&"locken", &"bob", &"dutt", &"irokese"])


static func build(style: StringName, geo: Geo, tint: Color, skin: Callable, low: bool) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	match style:
		&"locken": _curls(geo, tint, skin, low, dice)
		&"bob": _bob(geo, tint, skin, low, dice)
		&"zopf": _tail(geo, tint, skin, dice)
		&"dutt": _bun(geo, tint, skin, dice)
		&"irokese": _crest(geo, tint, skin, dice)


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


## Vom Scheitel zu beiden Seiten hinunter, vorn bis an die Schläfen. Unten eine dunkle Fläche, darüber drei Lagen Karten.
static func _bob(geo: Geo, tint: Color, skin: Callable, low: bool, dice: RandomNumberGenerator) -> void:
	var hair := HairCards.new(dice)
	for half: float in [-1.0, 1.0]:
		var lines := []
		var outs := []
		for i in 25:
			var path := _bob_path(skin, half, lerpf(0.05, 1.0, i / 24.0), 0.0, 1.5915)
			lines.append(path[0])
			outs.append(path[1])
		hair.sheet(lines, outs, BOB_SIDE, low)
		for layer in 4:
			var count: int = [30, 26, 16, 7][layer]
			for i in count:
				var back := clampf((i + dice.randf_range(-0.4, 0.4)) / (count - 1.0), 0.0, 1.0)
				var path := _bob_path(skin, half, back, 0.0022 + 0.0024 * layer + dice.randf_range(0.0, 0.0015), 1.588 + 0.004 * layer + dice.randf_range(-0.0025, 0.0025))
				hair.card(path[0], path[1], dice.randf_range(0.02, 0.028), layer as HairCards.Kind, dice.randf_range(-0.1, 0.1), 0.92, BOB_SIDE, low, [0.95, 0.9, 0.9, 0.95][layer])
	if not low:
		_hairline(hair, skin, -1.0, dice)
		_hairline(hair, skin, 1.0, dice)
	hair.finish(geo, HairCards.look(tint))


## Der wievielte Punkt von _bob_path liegt an der Seite des Kopfes? Darüber ist kein Platz unter einem Helm.
const BOB_SIDE := 6


## Eine Strähne vom Scheitel nach unten: [Punkte, Richtungen vom Kopf weg]. back: 0 an der Schläfe, 1 am Hinterkopf.
static func _bob_path(skin: Callable, half: float, back: float, off: float, end_high: float) -> Array:
	var turn := lerpf(deg_to_rad(56), PI - 0.01, back)
	var out := Vector3(sin(turn) * half, 0, cos(turn))
	var aside := (out + Vector3.UP * 0.12).normalized()
	var line: Array[Vector3] = []
	var outs: Array[Vector3] = []
	var lean := lerpf(deg_to_rad(65), deg_to_rad(-55), pow(back, 0.8))
	# Zwischen beiden Seiten bleibt eine schmale Linie Kopfhaut.
	var root := Vector3(-0.16 + half * 0.011, cos(lean), sin(lean)).normalized()
	# Vorn liegt es flach auf der Haut, dahinter hat es Fülle; vom Scheitel fällt es weich ab.
	var front := smoothstep(0.0, 0.25, back)
	var full := lerpf(0.0012, 0.0095, front)
	for part: float in [0.0, 0.1, 0.24, 0.4, 0.58, 0.79]:
		var way := root.slerp(aside, part)
		line.append(_on(skin, way) + way * (0.0004 + off * lerpf(0.2, 1.0, smoothstep(0.0, 0.5, part)) * lerpf(0.5, 1.0, front) + lerpf(full, 0.009, part) * smoothstep(-0.05, 0.62, part)))
		outs.append(way)
	var side := _on(skin, aside) + out * (off + 0.009)
	line.append(side)
	outs.append(aside)
	# Unten zieht es leicht nach innen, über dem Ohr bleibt Platz.
	for part: float in [0.2, 0.42, 0.7, 1.0]:
		var at := Vector3(side.x, lerpf(side.y, end_high, part), side.z) + out * (0.008 * sin(part * PI) - 0.011 * part * part)
		line.append(_before(skin, at, out, off + 0.005))
		outs.append((out + Vector3.UP * lerpf(0.1, -0.25, part)).normalized())
	# Kein Knick, wo es vom Kopf herunterfällt
	for turn_round in 2:
		var before := line.duplicate()
		for i in range(3, line.size() - 1):
			line[i] = before[i] * 0.5 + (before[i - 1] + before[i + 1]) * 0.25 + outs[i] * 0.0006
	return [line, outs]


## Der Ansatz an Stirn und Schläfe: kurze dünne Strähnen aus der Haut heraus, die sich unter das lange Haar legen.
static func _hairline(hair: HairCards, skin: Callable, half: float, dice: RandomNumberGenerator) -> void:
	for i in 44:
		var turn := deg_to_rad(lerpf(-6.0, 74.0, (i + dice.randf_range(-0.4, 0.4)) / 43.0))
		# Knapp unter dem Haar beginnen
		var high := lerpf(0.41, 0.16, smoothstep(0.1, 1.15, absf(turn))) + dice.randf_range(-0.075, 0.03)
		var root := Vector3(sin(turn) * half * cos(high), sin(high), cos(turn) * cos(high))
		var to := (root + Vector3(half * 0.42, 0.34 * cos(turn), -0.3)).normalized()
		var line: Array[Vector3] = []
		var outs: Array[Vector3] = []
		for part: float in [0.0, 0.35, 0.7, 1.0]:
			var way := root.slerp(to, part)
			line.append(_on(skin, way) + way * (0.0004 + 0.006 * part * part))
			outs.append(way)
		hair.card(line, outs, dice.randf_range(0.012, 0.02), [HairCards.Kind.THIN, HairCards.Kind.LOOSE, HairCards.Kind.WISP][i % 3], 0.0, 1.0)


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
