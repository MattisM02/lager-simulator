class_name SoapBubbles
extends MultiMeshInstance3D
## Alle Seifenblasen der Halle in einem Zeichenaufruf. Je Person und insgesamt gedeckelt, auf niedriger Grafik
## weniger. Gibt es gerade keine, ruht der Knoten ganz. Wer pustet: HelmetMotion.

const GROUP := &"soap_bubbles"
const LOOK := "res://assets/shaders/soap_bubble.gdshader"
## Höchstens so viele zugleich, je Grafikstufe (hoch, mittel, niedrig): in der Halle und je Person.
const MOST: Array[int] = [40, 28, 14]
const MOST_EACH: Array[int] = [12, 9, 5]
## So lange lebt eine Blase (s), so groß ist ihr Halbmesser (m), so schnell steigt sie (m/s).
const LIFE := Vector2(1.6, 3.0)
const SIZE := Vector2(0.04, 0.12)
const RISE := Vector2(0.1, 0.28)
## Zur Kamera hin wird jede durchsichtig (Shader), näher als das verschwindet sie: Keine hängt einem vor dem Gesicht.
const NEAR := 0.45
## So lange wächst eine Blase aus dem Ring, je Meter Halbmesser (s): Die großen brauchen länger.
const GROW := 3.5
## So lange dauert das Platzen (s), und so viel Abstand halten die leisen Geräusche dazu (s).
const POP := 0.09
const POP_GAP := 0.18

class Bubble:
	var owner := 0
	var at := Vector3.ZERO
	var speed := Vector3.ZERO
	var rise := 0.2
	var age := 0.0
	var life := 3.0
	var size := 0.02
	var phase := 0.0
	## Seit so vielen Sekunden platzt sie; kleiner als null: noch ganz.
	var pop := -1.0

## So viele Blasen sind hier bisher entstanden.
var blown := 0
## Grafikstufe: 0 hoch, 1 mittel, 2 niedrig. Im Spiel folgt sie dessen Einstellung, sonst (Werkzeuge, Tests) gilt hoch.
var level := 0

var _bubbles: Array[Bubble] = []
var _game: Game
var _quiet := 0.0


## Der eine Vorrat der Halle, in der node steht. Beim ersten Mal entsteht er.
static func of(node: Node) -> SoapBubbles:
	var tree := node.get_tree()
	for pool: SoapBubbles in tree.get_nodes_in_group(GROUP):
		if not pool.is_queued_for_deletion():
			return pool
	var home := node
	while not home is Game and home.get_parent() != null and home.get_parent() != tree.root:
		home = home.get_parent()
	var fresh := SoapBubbles.new()
	fresh.name = "SoapBubbles"
	fresh._game = home as Game
	home.add_child(fresh)
	return fresh


func _ready() -> void:
	add_to_group(GROUP)
	top_level = true
	global_transform = Transform3D.IDENTITY
	# Eine Scheibe, die sich zur Kamera dreht; die Kugel rechnet der Shader. Rund bei jeder Größe, zwei Dreiecke je Blase.
	var ball := QuadMesh.new()
	ball.size = Vector2(2.0, 2.0)
	var look := ShaderMaterial.new()
	look.shader = load(LOOK)
	ball.material = look
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = ball
	multimesh.instance_count = MOST[0]
	multimesh.visible_instance_count = 0
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Die Blasen stehen in Weltmaßen überall in der Halle; ohne Blasen ist der Knoten ohnehin aus.
	custom_aabb = AABB(Vector3(-500, -20, -500), Vector3(1000, 80, 1000))
	_rest()


## So viele Blasen gibt es gerade, alle oder die einer Person.
func count(owner := 0) -> int:
	if owner == 0:
		return _bubbles.size()
	return _bubbles.filter(func(bubble: Bubble) -> bool: return bubble.owner == owner).size()


## Eine Blase von owner bei at; drift ist das Tempo dessen, der pustet. Sagt, ob noch eine Platz hatte.
func blow(owner: int, at: Vector3, drift: Vector3) -> bool:
	if _game:
		level = clampi(_game._quality, 0, MOST.size() - 1)
	if _bubbles.size() >= MOST[level] or count(owner) >= MOST_EACH[level]:
		return false
	var bubble := Bubble.new()
	bubble.owner = owner
	bubble.at = at
	bubble.rise = randf_range(RISE.x, RISE.y)
	# Sie nimmt viel Schwung mit und bleibt erst nach und nach zurück: So hängt die Wolke dicht hinter dem, der läuft.
	bubble.speed = drift * randf_range(0.55, 0.8) + Vector3(randf_range(-0.15, 0.15), bubble.rise, randf_range(-0.15, 0.15))
	bubble.life = randf_range(LIFE.x, LIFE.y)
	# Gemischt: viele kleine, ab und zu eine große.
	bubble.size = lerpf(SIZE.x, SIZE.y, pow(randf(), 1.25))
	bubble.phase = randf()
	_bubbles.append(bubble)
	blown += 1
	visible = true
	set_process(true)
	return true


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	var eye := camera.global_position if camera else Vector3(0, -999, 0)
	_quiet -= delta
	var shown := 0
	for i in range(_bubbles.size() - 1, -1, -1):
		var bubble := _bubbles[i]
		bubble.age += delta
		if bubble.at.distance_squared_to(eye) < NEAR * NEAR:
			# Dort ist sie schon durchsichtig: Sie verschwindet ohne Platzen und ohne Geräusch.
			_bubbles.remove_at(i)
			continue
		if bubble.pop < 0.0 and bubble.age >= bubble.life:
			bubble.pop = 0.0
			if _quiet <= 0.0:
				_quiet = POP_GAP
				Noises.play(self, &"drip", bubble.at, -7.0, randf_range(1.5, 1.9))
		if bubble.pop >= 0.0:
			bubble.pop += delta
			if bubble.pop >= POP:
				_bubbles.remove_at(i)
				continue
		else:
			# Träge Luft: Der Schwung klingt ab, sie steigt weiter und taumelt.
			var wander := Vector3(sin(bubble.age * 1.7 + bubble.phase * 40.0), 0.0, cos(bubble.age * 1.3 + bubble.phase * 23.0)) * 0.05
			bubble.speed = bubble.speed.lerp(Vector3(wander.x, bubble.rise, wander.z), minf(delta * 1.1, 1.0))
			bubble.at += bubble.speed * delta
	for bubble in _bubbles:
		var burst := maxf(bubble.pop, 0.0) / POP
		# Sie wächst aus dem Ring und bläht sich beim Platzen kurz.
		var grown := bubble.size * smoothstep(0.0, GROW * bubble.size, bubble.age) * (1.0 + 0.35 * burst)
		multimesh.set_instance_transform(shown, Transform3D(Basis.from_scale(Vector3.ONE * maxf(grown, 0.0005)), bubble.at))
		multimesh.set_instance_custom_data(shown, Color(bubble.phase, burst, 0.0, 0.0))
		shown += 1
	multimesh.visible_instance_count = shown
	if shown == 0:
		_rest()


func _rest() -> void:
	visible = false
	set_process(false)
