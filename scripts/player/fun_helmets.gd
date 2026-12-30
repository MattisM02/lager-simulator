class_name FunHelmets
## Spaßhelme aus dem Automaten: dieselbe glänzende Kunststoffschale mit breitem Schirm, links und rechts ein schwarzer Halter,
## darüber klare Schläuche. Der Bierhelm trägt zwei Dosen und einen Schlauch zum Mund, der Seifenblasenhelm zwei bunte
## Fläschchen und oben einen Pustering. Was sich daran bewegt, macht HelmetMotion.
## Gebaut wie in WearParts in Metern in der Ruhepose: x zur linken Hand, y nach oben, z nach vorn.

## Unterer Rand der Schale, wie beim Schutzhelm: Was vom Haar darunter liegt, bleibt sichtbar (HairStyles.RIM).
const RIM := 1.718
## Halbe Breite und halbe Tiefe der Schale am Rand, und ihre Höhe.
const HALF := Vector2(0.105, 0.126)
const HIGH := 0.116
## Hinten ist die Schale um so viel flacher als vorn.
const BACK := 0.93
## So weit (Bogenmaß) reicht der Schirm um die Stirn, und so weit (m) nach vorn.
const BRIM_TURN := 1.15
const BRIM_REACH := 0.092
const BRIM_THICK := 0.004
## Mitte der Gefäße neben der Schale: Abstand zur Kopfmitte, Höhe des Bodens, nach vorn.
const SIDE := Vector3(0.158, 1.682, -0.004)
## Halbmesser und Höhe einer Dose mit 0,5 l.
const CAN := Vector2(0.033, 0.168)
## Halbmesser der Schläuche, außen.
const HOSE := 0.0055
## Wo der Verbinder auf der Schale liegt.
const JOINT := Vector3(0, 1.84, 0.045)
## Der Schlauch zum Mund läuft links am Gesicht herunter: Rechts sitzt der Einzelhörer.
const MOUTH_SIDE := 1.0
## Trifft ein Strahl von vorn (z = 0,3) die Haut nicht, liegt sein Ergebnis weiter vorn als das (Avatar._on_skin).
const MISS := 0.138
## Druckbogen aus tools/wear_prints.py und der Ausschnitt der Bierdose darauf, einen Bildpunkt eingerückt.
const PRINTS := "res://assets/textures/wear_prints.png"
const PRINT_BEER := Rect2(1.5 / 1024.0, 0.0, 381.0 / 1024.0, 1.0)
## Halbmesser und Höhe eines Fläschchens samt Deckel, und der Ausschnitt seines Etiketts.
const BOTTLE := Vector2(0.033, 0.154)
const PRINT_BUBBLE := Rect2(385.5 / 1024.0, 0.0, 317.0 / 1024.0, 220.0 / 512.0)
## Mitte und Halbmesser des Pusterings oben auf dem Seifenblasenhelm. Er steht quer zum Laufwind.
const RING := Vector3(0, 1.894, 0.0)
const RING_WIDE := 0.03
## Die beiden Farben der Fläschchen.
const PINK := Color(0.93, 0.13, 0.48)
const BLUE := Color(0.1, 0.33, 0.9)
## Wo der Schlauch des Bierhelms am freiesten hängt: Dort misst HelmetMotion, wie er schwingt.
const LOOSE := Vector3(0.09, 1.66, 0.06)

static var _looks := {}


static func build(item: StringName, geo: Geo, tint: Color, skin: Callable) -> void:
	match item:
		&"bierhelm": _beer_helmet(geo, tint, skin)
		&"seifenblasenhelm": _bubble_helmet(geo, tint)


## Was sich am fertigen Helm bewegt: Der Schlauch schwingt leicht, aus dem Ring steigen Blasen. piece: sein Netz.
static func finish(item: StringName, piece: MeshInstance3D) -> void:
	if item != &"bierhelm" and item != &"seifenblasenhelm":
		return
	var motion := HelmetMotion.new()
	motion.name = "Motion"
	motion.blows = item == &"seifenblasenhelm"
	motion.position = RING if motion.blows else LOOSE
	piece.add_child(motion)


## Zwei Dosen in den Haltern, von beiden ein Schlauch zum Verbinder oben, von dort einer zum Mund.
static func _beer_helmet(geo: Geo, tint: Color, skin: Callable) -> void:
	_shell(geo, tint)
	var beer := _fill(Color(0.93, 0.56, 0.04), 0.35)
	for side: float in [-1.0, 1.0]:
		_holder(geo, side)
		_can(geo, Vector3(side * SIDE.x, SIDE.y, SIDE.z))
		var top := Vector3(side * SIDE.x, SIDE.y + CAN.y, SIDE.z)
		geo.cylinder(_dark(), 0.0085, 0.006, top + Vector3(0, -0.001, 0), Vector3.ZERO, -1.0, 12)
		var way := _over(top, side, JOINT + Vector3(side * 0.03, 0, 0))
		# Ein Rest steht im Bogen über der Dose.
		_tube(geo, beer, HOSE * 0.66, way, 5, 4, false, 1.0, Vector2(0.0, 0.3), _arc)
		_tube(geo, _clear(), HOSE, way, 7, 4, false, 1.0, Vector2(0, 1), _arc)
	_joint(geo)
	var down := _to_mouth(skin)
	_tube(geo, beer, HOSE * 0.66, down, 5, 4, false, 1.0, Vector2(0.52, 0.985), _hang)
	_tube(geo, _clear(), HOSE, down, 7, 4, false, 1.0, Vector2(0, 1), _hang)
	# Mundstück: schwingt mit dem losen Ende.
	var along := (down[-1] - down[-2]).normalized()
	var tip: Array[Vector3] = [down[-1] - along * 0.012, down[-1] + along * 0.004]
	_tube(geo, _dark(), HOSE * 1.25, tip, 8, 1, false, 1.0, Vector2(0, 1), func(_t: float) -> float: return 1.0)


## Weg eines Schlauchs vom Gefäß (top: Mitte seines Deckels) im Bogen über die Schale nach to.
static func _over(top: Vector3, side: float, to: Vector3) -> Array[Vector3]:
	return [top + Vector3(0, -0.006, 0), top + Vector3(-side * 0.004, 0.026, 0.004), Vector3(side * 0.118, top.y + 0.03, 0.018),
			Vector3(side * 0.07, RIM + HIGH + 0.032, to.z * 0.5 + 0.019), to]


## Wie frei ein Schlauch an der Stelle t (0 bis 1) hängt. Der Bogen ist an beiden Enden fest.
static func _arc(t: float) -> float:
	return sin(t * PI) * 0.45


## Der Schlauch zum Mund liegt oben auf der Schale auf, unten hängt er frei.
static func _hang(t: float) -> float:
	return smoothstep(0.42, 1.0, t)


## Zwei bunte Fläschchen in den Haltern, von beiden ein Schlauch zum Sockel oben, darauf der Pustering.
static func _bubble_helmet(geo: Geo, tint: Color) -> void:
	_shell(geo, tint)
	var colors: Array[ShaderMaterial] = [_fill(PINK, 0.12, 0.2), _fill(BLUE, 0.12, 0.2)]
	var base := Vector3(0, RIM + HIGH + 0.004, 0.0)
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		_holder(geo, side)
		_bottle(geo, Vector3(side * SIDE.x, SIDE.y, SIDE.z), colors[i], colors[1 - i])
		var top := Vector3(side * SIDE.x, SIDE.y + BOTTLE.y, SIDE.z)
		var way := _over(top, side, base + Vector3(side * 0.016, 0.002, 0))
		# Seifenlauge steht im Bogen und kurz vor dem Sockel.
		_tube(geo, colors[i], HOSE * 0.66, way, 5, 4, false, 1.0, Vector2(0.0, 0.34), _arc)
		_tube(geo, colors[i], HOSE * 0.66, way, 5, 4, false, 1.0, Vector2(0.8, 1.0), _arc)
		_tube(geo, _clear(), HOSE, way, 7, 4, false, 1.0, Vector2(0, 1), _arc)
	# Sockel, Stiel und Ring
	geo.cylinder(_dark(), 0.02, 0.012, base, Vector3.ZERO, 0.016, 16)
	geo.rod(colors[0], 0.0042, base + Vector3(0, 0.008, 0), RING - Vector3(0, RING_WIDE, 0), 8)
	var ring: Array[Vector3] = []
	for i in 16:
		var turn := TAU * i / 16.0
		ring.append(RING + Vector3(sin(turn), cos(turn), 0) * RING_WIDE)
	_tube(geo, colors[0], 0.0042, ring, 6, 1, true)
	# Die Rillen, an denen die Lauge hängt.
	for i in 16:
		var turn := TAU * (i + 0.5) / 16.0
		var out := Vector3(sin(turn), cos(turn), 0)
		geo.rod(colors[0], 0.0016, RING + out * (RING_WIDE - 0.0075), RING + out * (RING_WIDE - 0.002), 4)


## Fläschchen mit Schraubdeckel: Körper in einer Farbe, Deckel in der anderen, darum das Etikett.
static func _bottle(geo: Geo, foot: Vector3, body: Material, cap: Material) -> void:
	var r := BOTTLE.x
	_lathe(geo, body, foot, [Vector2(0.0, 0.004), Vector2(r * 0.8, 0.0), Vector2(r, 0.008), Vector2(r, 0.022)])
	_lathe(geo, _printed(), foot, [Vector2(r, 0.022), Vector2(r, 0.094)], 28, PRINT_BUBBLE)
	_lathe(geo, body, foot, [Vector2(r, 0.094), Vector2(r, 0.102), Vector2(r * 0.86, 0.114), Vector2(0.015, 0.124), Vector2(0.015, 0.13)])
	_lathe(geo, cap, foot, [Vector2(0.0185, 0.127), Vector2(0.0195, 0.129), Vector2(0.0195, 0.149), Vector2(0.017, BOTTLE.y),
			Vector2(0.0, BOTTLE.y)], 20)


## Weg des Schlauchs vom Verbinder über die Schale, hinter dem Ende des Schirms herunter und an der Wange entlang zum Mund.
## skin(von, Richtung) gibt den Punkt auf der Haut: So liegt er an jedem Kopf an, ohne hineinzustechen.
static func _to_mouth(skin: Callable) -> Array[Vector3]:
	var s := MOUTH_SIDE
	var way: Array[Vector3] = [JOINT + Vector3(0, 0, 0.02), Vector3(s * 0.034, 1.812, 0.086), Vector3(s * 0.078, 1.773, 0.073),
			Vector3(s * 0.103, 1.742, 0.044), Vector3(s * 0.105, 1.703, 0.042), Vector3(s * 0.1, 1.668, 0.054)]
	for spot: Vector2 in [Vector2(0.082, 1.637), Vector2(0.054, 1.616)]:
		var cheek: Vector3 = skin.call(Vector3(s * spot.x, spot.y, 0.3), Vector3.FORWARD)
		# Schmale Gesichter trifft der Strahl hier nicht, dann kommt MISS zurück: Es ist nichts im Weg.
		way.append(Vector3(s * spot.x, spot.y, 0.064 if cheek.z > MISS else clampf(cheek.z + 0.016, 0.064, 0.125)))
	var lips: Vector3 = skin.call(Vector3(s * 0.02, 1.606, 0.3), Vector3.FORWARD)
	way.append(Vector3(s * 0.022, 1.606, clampf(lips.z + 0.009, 0.1, 0.14)))
	return way


## Die Schale mit Rand, dunkler Innenseite und Schirm, aus einem Guss in der Farbe tint.
static func _shell(geo: Geo, tint: Color) -> void:
	var plastic := Geo.material(tint, 0.14)
	_sheet(geo, plastic, _dome(0.0, 1.0), 48, 12)
	# Von unten sieht man hinein.
	_sheet(geo, _dark(), _dome(-0.0035, 0.4), 32, 4, true)
	var rim: Array[Vector3] = []
	for i in 30:
		var turn := TAU * i / 30.0
		rim.append(Vector3(sin(turn) * (HALF.x + 0.0005), RIM + 0.0025, _deep(cos(turn)) * (HALF.y + 0.0005)))
	_tube(geo, plastic, 0.0036, rim, 5, 1, true)
	_sheet(geo, plastic, _brim(0.0), 36, 5, true)
	_sheet(geo, plastic, _brim(BRIM_THICK), 36, 5)
	var top := _brim(0.0)
	var under := _brim(BRIM_THICK)
	_sheet(geo, plastic, func(u: float, v: float) -> Vector3:
		# Vorderkante, leicht gerundet
		var high: Vector3 = top.call(u, 1.0)
		var low: Vector3 = under.call(u, 1.0)
		return high.lerp(low, v) + Vector3(0, 0, 0.0012 * sin(v * PI)), 36, 2, true)


static func _dome(grow: float, upto: float) -> Callable:
	return func(u: float, v: float) -> Vector3:
		var lean := v * upto * PI / 2.0
		var wide := pow(cos(lean), 0.68)
		return Vector3(sin(u * TAU) * (HALF.x + grow) * wide, RIM + (HIGH + grow) * sin(lean), _deep(cos(u * TAU)) * (HALF.y + grow) * wide)


## Tiefe der Schale in einer Richtung: forward von -1 (hinten) bis 1 (vorn). Hinten ist sie flacher.
static func _deep(forward: float) -> float:
	return forward * (1.0 + (BACK - 1.0) * clampf(-forward, 0.0, 1.0))


## Der Schirm: so breit wie die Schale, vorn rund, zu den Seiten und nach vorn leicht abfallend. drop: so viel tiefer.
static func _brim(drop: float) -> Callable:
	return func(u: float, v: float) -> Vector3:
		var turn := (u - 0.5) * 2.0 * BRIM_TURN
		# An den Enden läuft er spitz in die Schale.
		var reach := BRIM_REACH * pow(maxf(cos(turn / BRIM_TURN * PI / 2.0), 0.0), 0.5) * v
		var x := sin(turn) * (HALF.x - 0.003 + 0.007 * v)
		return Vector3(x, RIM + 0.013 - drop - 0.017 * v - 0.75 * x * x * v, cos(turn) * (HALF.y - 0.003) + reach)


## Schwarzer Halter: Klammer an der Schale, Steg, Boden und ein Ring um das Gefäß.
static func _holder(geo: Geo, side: float) -> void:
	var dark := _dark()
	var middle := Vector3(side * SIDE.x, SIDE.y, SIDE.z)
	var inner := side * (SIDE.x - CAN.x - 0.005)
	geo.box(dark, Vector3(0.026, 0.05, 0.058), Vector3(side * 0.11, 1.764, SIDE.z), Vector3.ZERO, 0.005)
	geo.box(dark, Vector3(0.006, 0.086, 0.04), Vector3(inner, SIDE.y + 0.04, SIDE.z), Vector3.ZERO, 0.002)
	geo.cylinder(dark, CAN.x + 0.004, 0.006, middle + Vector3(0, -0.003, 0), Vector3.ZERO, -1.0, 24)
	for high: float in [0.006, 0.062]:
		var ring: Array[Vector3] = []
		for i in 14:
			var turn := TAU * i / 14.0
			ring.append(middle + Vector3(sin(turn) * (CAN.x + 0.0034), high, cos(turn) * (CAN.x + 0.0034)))
		_tube(geo, dark, 0.0075 if high > 0.03 else 0.005, ring, 5, 1, true, 0.36)


## Dose mit 0,5 l: blankes Blech oben und unten, dazwischen das Etikett, vorn und hinten je einmal.
static func _can(geo: Geo, foot: Vector3) -> void:
	var tin := _tin()
	var r := CAN.x
	var h := CAN.y
	_lathe(geo, tin, foot, [Vector2(0.0, 0.003), Vector2(r * 0.74, 0.0), Vector2(r * 0.93, 0.004), Vector2(r, 0.012)])
	_lathe(geo, _printed(), foot, [Vector2(r, 0.012), Vector2(r, h * 0.885)], 28, PRINT_BEER)
	_lathe(geo, tin, foot, [Vector2(r, h * 0.885), Vector2(r * 0.985, h * 0.91), Vector2(r * 0.83, h * 0.985), Vector2(r * 0.83, h),
			Vector2(r * 0.76, h), Vector2(r * 0.74, h - 0.004), Vector2(0.0, h - 0.004)])
	# Lasche
	geo.box(tin, Vector3(0.011, 0.0012, 0.02), foot + Vector3(0, h - 0.0032, 0.008), Vector3.ZERO, 0.0005)


## Verbinder mit Rillen, quer auf der Schale; nach vorn geht der Schlauch zum Mund ab.
static func _joint(geo: Geo) -> void:
	var grey := _tin()
	geo.rod(grey, HOSE * 1.05, JOINT + Vector3(-0.034, 0, 0), JOINT + Vector3(0.034, 0, 0), 12)
	geo.rod(grey, HOSE * 1.05, JOINT, JOINT + Vector3(0, 0, 0.024), 12)
	geo.sphere(grey, HOSE * 1.5, JOINT, Vector3.ONE, 12)
	for arm: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.BACK]:
		for i in 3:
			var at := JOINT + arm * (0.012 + 0.006 * i)
			geo.rod(grey, HOSE * 1.42, at, at + arm * 0.0026, 12)


## Blankes Blech der Dosen; auch der Verbinder ist daraus, das spart ein Material.
static func _tin() -> StandardMaterial3D:
	return Geo.material(Color(0.86, 0.87, 0.89), 0.3, 0.6)


## Schwarzer Kunststoff der Halter; auch das Mundstück ist daraus, deshalb kann er mit dem Schlauch schwingen.
static func _dark() -> ShaderMaterial:
	return _fill(Color(0.03, 0.032, 0.036), 0.0, 0.42)


## Klarer Schlauch: Man sieht hindurch, die Kanten glänzen. Er schwingt mit (hose.gdshader).
static func _clear() -> ShaderMaterial:
	if not _looks.has(&"clear"):
		var look := ShaderMaterial.new()
		look.shader = load("res://assets/shaders/hose.gdshader")
		_looks[&"clear"] = look
	return _looks[&"clear"]


## Dichte Farbe, die mit dem Schlauch schwingen kann: was in ihm steht, das Mundstück, die Fläschchen.
static func _fill(color: Color, glow: float, roughness := 0.15) -> ShaderMaterial:
	var key := [color, glow, roughness]
	if not _looks.has(key):
		var look := ShaderMaterial.new()
		look.shader = load("res://assets/shaders/hose_fill.gdshader")
		look.set_shader_parameter(&"tint", color)
		look.set_shader_parameter(&"glow", glow)
		look.set_shader_parameter(&"roughness", roughness)
		_looks[key] = look
	return _looks[key]


static func _printed() -> StandardMaterial3D:
	if not _looks.has(&"printed"):
		var look := StandardMaterial3D.new()
		look.albedo_texture = load(PRINTS)
		look.roughness = 0.38
		look.metallic = 0.25
		Geo.like_all(look)
		_looks[&"printed"] = look
	return _looks[&"printed"]


## Fläche aus spot(u, v) mit u rundherum und v nach oben, dazu mit Bildkoordinaten. back: von der anderen Seite zu sehen.
static func _sheet(geo: Geo, mat: Material, spot: Callable, columns: int, rows: int, back := false) -> void:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	const NEAR := 0.002
	for row in rows + 1:
		for column in columns + 1:
			var u := float(column) / columns
			var v := minf(float(row) / rows, 0.998)
			points.append(spot.call(u, v))
			var across: Vector3 = spot.call(u + NEAR, v) - spot.call(u - NEAR, v)
			var up: Vector3 = spot.call(u, minf(v + NEAR, 0.999)) - spot.call(u, maxf(v - NEAR, 0.0))
			var out := across.cross(up).normalized()
			normals.append(-out if back else out)
			if row < rows and column < columns:
				var at := row * (columns + 1) + column
				var over := at + columns + 1
				indices.append_array([at, at + 1, over + 1, at, over + 1, over] if back else [at, over, over + 1, at, over + 1, at + 1])
	_add(geo, mat, points, normals, indices)


## Drehkörper um die Hochachse über foot: profile aus (Halbmesser, Höhe) von unten nach oben, jede Stufe mit eigener Kante.
## print: Ausschnitt des Druckbogens. Er legt sich zweimal herum, einmal nach vorn und einmal nach hinten lesbar.
static func _lathe(geo: Geo, mat: Material, foot: Vector3, profile: Array[Vector2], sides := 24, print := Rect2()) -> void:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var halves := 2 if print.has_area() else 1
	var columns := sides / halves
	for step in profile.size() - 1:
		var ends: Array[Vector2] = [profile[step], profile[step + 1]]
		var slope := ends[1] - ends[0]
		var out := Vector2(slope.y, -slope.x).normalized()
		for half in halves:
			var base := points.size()
			for column in columns + 1:
				var turn := TAU * (float(column) / sides + half * 0.5) - (PI / 2.0 if halves == 2 else 0.0)
				var way := Vector3(sin(turn), 0, cos(turn))
				for end in 2:
					points.append(foot + way * ends[end].x + Vector3(0, ends[end].y, 0))
					normals.append(way * out.x + Vector3(0, out.y, 0))
					uvs.append(Vector2(print.position.x + print.size.x * column / columns, print.end.y - print.size.y * end))
				if column < columns:
					var at := base + column * 2
					indices.append_array([at, at + 1, at + 3, at, at + 3, at + 2])
	_add(geo, mat, points, normals, indices, uvs)


## Glatter Schlauch durch alle Punkte, ein einziges Netz ohne Stoßkanten. closed: ein Ring. flat: quer so viel dünner als
## hoch. part: nur dieser Abschnitt der Länge, von 0 bis 1. swing(t): wie frei er an der Stelle t der ganzen Länge hängt,
## von 0 (fest) bis 1; das steht dann in UV2.x für hose.gdshader.
static func _tube(geo: Geo, mat: Material, radius: float, path: Array[Vector3], sides := 8, steps := 6, closed := false,
		flat := 1.0, part := Vector2(0, 1), swing := Callable()) -> void:
	var line: Array[Vector3] = []
	var count := path.size()
	for i in count if closed else count - 1:
		var before := path[posmod(i - 1, count)] if closed else path[maxi(i - 1, 0)]
		var after := path[posmod(i + 2, count)] if closed else path[mini(i + 2, count - 1)]
		for step in steps:
			line.append(path[i].cubic_interpolate(path[(i + 1) % count], before, after, float(step) / steps))
	var first := 0
	var whole := line.size()
	if not closed:
		line.append(path[-1])
		whole = line.size()
		first = roundi(part.x * (whole - 1))
		line = line.slice(first, roundi(part.y * (whole - 1)) + 1)
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var marks := PackedVector2Array()
	var indices := PackedInt32Array()
	var rings := line.size()
	var side := Vector3.UP
	for i in rings:
		var ahead := line[(i + 1) % rings] if closed else line[mini(i + 1, rings - 1)]
		var behind := line[posmod(i - 1, rings)] if closed else line[maxi(i - 1, 0)]
		var along := (ahead - behind).normalized()
		# Die Querrichtung wandert mit, damit sich der Schlauch nicht verdreht.
		side -= along * side.dot(along)
		if side.length() < 0.01:
			side = along.cross(Vector3.RIGHT)
		side = side.normalized()
		var up := along.cross(side)
		for k in sides:
			var turn := TAU * k / sides
			points.append(line[i] + (side * cos(turn) + up * sin(turn) * flat) * radius)
			if swing.is_valid():
				marks.append(Vector2(swing.call(float(first + i) / maxi(whole - 1, 1)), 0.0))
			normals.append((side * cos(turn) * flat + up * sin(turn)).normalized())
	for i in rings if closed else rings - 1:
		for k in sides:
			var at := i * sides + k
			var beside := i * sides + (k + 1) % sides
			var next := (i + 1) % rings * sides + k
			var across := (i + 1) % rings * sides + (k + 1) % sides
			indices.append_array([at, next, across, at, across, beside])
	_add(geo, mat, points, normals, indices, PackedVector2Array(), marks)


## marks: zweite Bildkoordinaten. In x steht bei Schläuchen, wie frei die Stelle hängt.
static func _add(geo: Geo, mat: Material, points: PackedVector3Array, normals: PackedVector3Array, indices: PackedInt32Array,
		uvs := PackedVector2Array(), marks := PackedVector2Array()) -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	if not uvs.is_empty():
		arrays[Mesh.ARRAY_TEX_UV] = uvs
	if not marks.is_empty():
		arrays[Mesh.ARRAY_TEX_UV2] = marks
	geo.append(mat, arrays, Transform3D.IDENTITY, Basis.IDENTITY)
