class_name HairStyles
## Frisuren aus einzelnen Strähnen, gebaut wie WearParts in der Ruhepose: x zur linken Hand, y nach oben, z nach vorn.
## Jede hat zwei Hälften: was unter jeder Kopfbedeckung hervorschaut (low) und was nur ohne sie Platz hat.

const LIST: Array[StringName] = [&"", &"rasiert", &"locken", &"bob", &"zopf", &"dutt", &"irokese"]
const NAMES: Array[String] = ["Kurz", "Rasiert", "Locken", "Kinnlang", "Zopf", "Dutt", "Irokese"]
## Bei diesen ist der Rest des Kopfes rasiert, unter Locken kurz geschoren (Shader: under_curls).
const SHAVED: Array[StringName] = [&"rasiert", &"irokese", &"locken"]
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


## Vom Scheitel zu beiden Seiten hinunter, vorn bis an die Schläfen: viele feine Strähnen in fast einem Ton.
static func _bob(geo: Geo, tint: Color, skin: Callable, low: bool, dice: RandomNumberGenerator) -> void:
	const COUNT := 105
	for layer in 3:
		for half: float in [-1.0, 1.0]:
			for i in COUNT:
				var back := clampf((i + dice.randf_range(-0.6, 0.6)) / (COUNT - 1.0), 0.0, 1.0)
				var turn := lerpf(deg_to_rad(54), PI - 0.01, back)
				var out := Vector3(sin(turn) * half, 0, cos(turn))
				var off := 0.0025 + 0.0035 * layer + dice.randf_range(0.0, 0.002)
				var aside := (out + Vector3.UP * 0.12).normalized()
				var line: Array[Vector3] = []
				if not low:
					var lean := lerpf(deg_to_rad(47), deg_to_rad(-55), back)
					var root := Vector3(-0.1 + half * 0.03, cos(lean), sin(lean)).normalized()
					for part: float in [0.0, 0.3, 0.65]:
						var way := root.slerp(aside, part)
						line.append(_on(skin, way) + way * off * (0.35 if part == 0.0 else 1.0))
				var side := _on(skin, aside) + out * (off + 0.003)
				line.append(side)
				var end := Vector3(side.x, 1.594 + 0.006 * layer + dice.randf_range(-0.004, 0.004), side.z)
				# Wangen und Kiefer sind manchmal breiter: Das Haar liegt davor, nicht darin.
				line.append(_before(skin, side.lerp(end, 0.55) + out * 0.006, out, off))
				line.append(_before(skin, end - out * 0.01, out, off))
				geo.hose(_strand(tint, dice, 1.0, 0.07), 0.0031, line, 3, 4)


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
