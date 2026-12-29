class_name Usable
extends Node3D
## Ein Ding, das man mit E benutzt, solange man es direkt ansieht: Hahn, Spülung, Lichtschalter. Rein zum Spaß.
## Neue Dinge erben hiervon und bauen in _changed() ihre Bewegung; mehr muss niemand über sie wissen.
## Der ganze Zustand ist count, also wie oft es benutzt wurde. shared() und follow() reichen ihn an Mitspieler weiter.

signal used

const GROUP := &"usables"
## So weit (m) reicht die Hand vom Auge aus.
const REACH := 1.6
## Hinweis am Bildrand: nur die Taste.
const NO_TEXT := "E  "

## Beim Gast: (id, wer) -> void, bittet den Host. Leer heißt, hier wird entschieden.
static var ask := Callable()

## Eindeutig im Spiel, für Mitspieler.
var id := &""
## Wohin man schauen muss, in eigenen Achsen, und wie genau (m).
var spot := Vector3.ZERO
var radius := 0.16
## Personen grüßt man auch aus zwei Schritten.
var reach := REACH
## Steht im Hinweis hinter der Taste, etwa ein Name. Leer: nur die Taste.
var label := &""
## Hängt an nichts, geht also von vorn und hinten.
var both_sides := false
var count := 0
## Geht nach so vielen Sekunden selbst wieder aus. 0: bleibt an.
var lasts := 0.0

var _left := 0.0


func _init() -> void:
	add_to_group(GROUP)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


## Worauf jemand gerade direkt schaut, sonst null.
static func aimed(player: Player) -> Usable:
	var eye := player.eye()
	var gaze := player._gaze()
	var best: Usable
	var closest := 1.0
	for thing: Usable in player.get_tree().get_nodes_in_group(GROUP):
		var way := thing.to_global(thing.spot) - eye
		var along := way.dot(gaze)
		if not thing.both_sides and thing.to_local(eye).z < 0.0:
			continue
		if along <= 0.0 or way.length_squared() > thing.reach * thing.reach or not thing.is_visible_in_tree():
			continue
		var miss := (way - gaze * along).length() / thing.radius
		if miss < closest:
			closest = miss
			best = thing
	if best:
		# Nicht durch die Wand; kurz vor dem Ding darf sein eigener Körper stehen.
		var to := best.to_global(best.spot)
		var ray := PhysicsRayQueryParameters3D.create(eye, to.move_toward(eye, 0.25), Layers.WORLD, [player.get_rid()])
		if player.get_world_3d().direct_space_state.intersect_ray(ray):
			return null
	return best


static func shared(tree: SceneTree) -> Dictionary:
	var state := {}
	for thing: Usable in tree.get_nodes_in_group(GROUP):
		state[thing.id] = thing.count
	return state


static func follow(tree: SceneTree, state: Dictionary) -> void:
	for thing: Usable in tree.get_nodes_in_group(GROUP):
		var there: int = state.get(thing.id, thing.count)
		if there != thing.count:
			thing.count = there
			thing._run()


## Jemand drückt E darauf.
func use(by: Node3D) -> void:
	if ask.is_valid():
		ask.call(id, by)
	elif _allows(by):
		_bump()


## Bei Dingen mit zwei Zuständen: an oder zu.
func is_on() -> bool:
	return count % 2 == 1


func _bump() -> void:
	count += 1
	_run()


func _run() -> void:
	_left = lasts if is_on() else 0.0
	_changed()
	used.emit()


func _process(delta: float) -> void:
	if _left > 0.0:
		_left -= delta
		if _left <= 0.0 and is_on() and not ask.is_valid():
			_bump()


## Darf by es gerade benutzen?
func _allows(_by: Node3D) -> bool:
	return true


## Der Zustand hat sich geändert: Bewegung und Klang.
func _changed() -> void:
	pass


# --- Hilfen zum Bauen ---------------------------------------------------------------------------


func _show(geo: Geo, parent: Node3D = self) -> MeshInstance3D:
	var part := geo.instance(parent)
	part.layers = Layers.INDOOR
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return part


func _sound(what: StringName, volume := 0.0, pitch := 1.0) -> void:
	Noises.play(self, what, to_global(spot), volume, pitch)
