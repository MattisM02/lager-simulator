class_name PackNoises
## Wie Packungen klingen: abgesetzt, gefallen, aufgeprallt, gerutscht, gewankt, eingestürzt.
## Womit sie verpackt sind, steht in Packs.CATALOG unter „look“; alles Unbekannte ist eine Obstkiste.

## Material -> [sanft, hart, rutschen]
const MATERIALS := {
	&"kiste": [&"crate_put", &"drop_crate", &"slide_crate"],
	&"karton": [&"put_carton", &"drop_carton", &"slide_carton"],
	&"leer": [&"put_empty", &"put_empty", &"slide_carton"],
	&"glas": [&"put_glass", &"drop_glass", &"slide_carton"],
	&"kasten": [&"put_box", &"drop_box", &"slide_crate"],
	&"dosen": [&"put_cans", &"drop_cans", &"slide_carton"],
	&"flaschen": [&"put_shrink", &"drop_shrink", &"slide_foil"],
	&"sack": [&"put_sack", &"drop_sack", &"slide_foil"],
	&"beutel": [&"put_pouch", &"drop_pouch", &"slide_foil"],
	&"rollen": [&"put_rolls", &"put_rolls", &"slide_foil"],
}
## Tempo in m/s: darunter hört man nichts, ab hier klingt es nach Aufprall statt nach Absetzen, ab hier am lautesten.
const LEAST := 0.15
const HARD := 1.6
const FULL := 6.0
## Gewicht (kg), bei dem alles so klingt wie aufgenommen.
const NORMAL := 8.0
## Sekunden zwischen zwei Rutschgeräuschen desselben Materials; sie überlappen sich.
const SLIDE_STEP := 0.3
## Mehr Einzelschläge gibt es bei einem Einsturz nicht, egal wie viel fällt.
const CRASH_HITS := 12

static var _slid := {}
static var _wobbled := -10.0


## Eine Packung trifft auf: speed = Tempo in m/s, 0,5 beim sanften Absetzen. kilo nur, wenn es vom Sortiment abweicht.
static func hit(parent: Node, good: StringName, at: Vector3, speed: float, kilo := -1.0, empty := false) -> void:
	if speed < LEAST:
		return
	var sounds: Array = MATERIALS[material(good, empty)]
	var weight := _weight(good, kilo, empty)
	var volume := clampf(3.0 * log(weight / NORMAL) / log(2.0), -5.0, 3.0)
	if speed < HARD:
		volume += lerpf(-12.0, 0.0, smoothstep(LEAST, 1.0, speed))
	else:
		volume += lerpf(-7.0, 4.0, clampf(inverse_lerp(HARD, FULL, speed), 0.0, 1.0))
	Noises.play(parent, sounds[0 if speed < HARD else 1], at, volume, clampf(pow(NORMAL / weight, 0.12), 0.82, 1.25))


## Eine Packung rutscht. Darf in jedem Bild gerufen werden.
static func slide(parent: Node, good: StringName, at: Vector3, speed: float) -> void:
	if speed < LEAST:
		return
	var id: StringName = MATERIALS[material(good)][2]
	var now := _now()
	if absf(now - float(_slid.get(id, -10.0))) < SLIDE_STEP:
		return
	_slid[id] = now
	Noises.play(parent, id, at, lerpf(-14.0, 0.0, minf(speed / 2.5, 1.0)), lerpf(0.85, 1.15, minf(speed / 3.0, 1.0)))


## Der Stapel wankt: strength 0 bis 1, wie nah er am Kippen ist. Darf in jedem Bild gerufen werden, knarzt je ärger, desto öfter.
static func wobble(parent: Node, at: Vector3, strength: float) -> void:
	var now := _now()
	if strength < 0.05 or absf(now - _wobbled) < lerpf(2.6, 0.9, strength):
		return
	_wobbled = now
	Noises.play(parent, &"creak" if strength < 0.4 else &"wobble", at, lerpf(-14.0, 1.0, strength), lerpf(1.08, 0.92, strength))


## Der Stapel stürzt ein: Er knarzt, kippt und schlägt auf, dazu die Einzelschläge der Waren in goods.
## hits = false, wenn der Aufrufer jede Packung beim Aufkommen selbst mit hit() meldet.
static func collapse(parent: Node, at: Vector3, goods: Array, hits := true) -> void:
	var much := clampf(goods.size() / 30.0, 0.1, 1.0)
	Noises.play(parent, &"wobble", at + Vector3.UP, -2.0, 0.85)
	var crash := Crash.new()
	crash.at = at
	crash.volume = linear_to_db(sqrt(much))
	if hits:
		crash.plan(goods)
	parent.add_child(crash)


static func material(good: StringName, empty := false) -> StringName:
	if not Packs.CATALOG.has(good):
		return &"kiste"
	var look: Dictionary = PackModels.look_of(good)
	var item := StringName(look.get("item", ""))
	match look.form:
		"weinkarton":
			return &"leer" if empty else &"glas"
		"kasten":
			return &"kasten" if item == &"flasche" else &"kiste"
		"sechser":
			return &"flaschen"
		"sack":
			return &"sack"
		"folie":
			return &"rollen" if item == &"rolle" else &"beutel"
	if empty:
		return &"leer"
	return {&"glas": &"glas", &"dose": &"dosen", &"fass": &"dosen", &"kanne": &"dosen", &"eimer": &"kiste", &"kanister": &"kiste", &"kiste": &"kiste",
		&"giesskanne": &"kiste", &"holz": &"kiste", &"platten": &"kiste", &"zwerg": &"glas"}.get(item, &"karton")


static func _weight(good: StringName, kilo: float, empty: bool) -> float:
	if kilo > 0.0:
		return kilo
	return 0.6 if empty else float(Packs.CATALOG[good].weight) if Packs.CATALOG.has(good) else NORMAL


static func _now() -> float:
	return float(Engine.get_physics_frames()) / Engine.physics_ticks_per_second


## Verteilt die Schläge eines Einsturzes über gut eine Sekunde und räumt sich danach weg.
class Crash:
	extends Node

	const BANG := 0.28
	var at := Vector3.ZERO
	var volume := 0.0
	var _time := 0.0
	var _banged := false
	## [Zeit, Ware, Ort, Tempo], das Früheste zuletzt
	var _due: Array[Array] = []

	func plan(goods: Array) -> void:
		var count := mini(goods.size(), PackNoises.CRASH_HITS)
		for i in count:
			var late := pow(randf(), 1.7)
			var turn := randf() * TAU
			var spot := at + Vector3(cos(turn), 0, sin(turn)) * lerpf(0.4, 1.6, late)
			_due.append([BANG + 0.05 + 1.3 * late, goods[i * goods.size() / count], spot, lerpf(5.0, 1.0, late)])
		_due.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])

	func _physics_process(delta: float) -> void:
		_time += delta
		if not _banged and _time >= BANG:
			_banged = true
			Noises.play(get_parent(), &"collapse", at, volume)
		while _due and _due.back()[0] <= _time:
			var one: Array = _due.pop_back()
			PackNoises.hit(get_parent(), one[1], one[2], one[3])
		if _banged and _due.is_empty():
			queue_free()
