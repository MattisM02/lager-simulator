extends TestCase
## Rumpf an der Deichsel: Neigung und Schultern passen zu dem, was die Figur wirklich tut, auch bei 15 Bildern je Sekunde.

var _pull: Node3D


func test_drawbar_body_leans_with_the_work() -> void:
	for fps: float in [60.0, 15.0]:
		var ahead := _go(1.6, false, fps)
		check(ahead.lean.x > 0.0 and ahead.lean.x < deg_to_rad(5), "Ziehen vorwärts: %.1f°" % rad_to_deg(ahead.lean.x))
		var back := _go(-1.0, true, fps)
		check(back.lean.x < deg_to_rad(-5) and back.lean.x > deg_to_rad(-11), "Ziehen rückwärts: %.1f°" % rad_to_deg(back.lean.x))
		check(back.sinks > 0.015, "Rückwärts bleiben die Knie steif")
		var push := _go(1.0, true, fps)
		check(push.lean.x > deg_to_rad(1) and push.lean.x < deg_to_rad(6), "Schieben: %.1f°" % rad_to_deg(push.lean.x))


func test_drawbar_body_braces_when_braking() -> void:
	_pull = Node3D.new()
	add_child(_pull)
	for fps: float in [60.0, 15.0]:
		var body := _go(1.6, false, fps)
		var steady := body.lean.x
		var at := body._at
		var least := steady
		for i in int(fps * 0.6):
			body.follow(Transform3D(Basis.IDENTITY, at), 0.0, false, [null, _pull] as Array[Node3D], 1.0 / fps)
			least = minf(least, body.lean.x)
		check(least < steady - deg_to_rad(3), "Beim abrupten Halt stemmt sich niemand ein (%.1f°)" % rad_to_deg(least))
		check(least > deg_to_rad(-12), "Beim Halt kippt der Rumpf um %.1f°" % rad_to_deg(least))


func test_drawbar_body_turns_to_the_hand_that_pulls() -> void:
	_pull = Node3D.new()
	add_child(_pull)
	check(_go(1.6, false, 60.0, [null, _pull], 0.8).twist < deg_to_rad(-25), "Rechte Hand: Schultern bleiben gerade")
	check(_go(1.6, false, 60.0, [_pull, null], 0.8).twist > deg_to_rad(25), "Linke Hand: Schultern bleiben gerade")
	check(absf(_go(1.6, false, 60.0, [_pull, _pull], 0.8).twist) < 0.01, "Beide Hände: Schultern verdreht")


## Zwei Sekunden in diesem Tempo (m/s), nach vorn oder zurück vom Körper aus.
func _go(speed: float, faces_jack: bool, fps: float, hands := [], steer := 0.0) -> DrawbarBody:
	var body := DrawbarBody.new()
	var held: Array[Node3D] = []
	held.assign(hands)
	for i in int(fps * 2.0):
		body.follow(Transform3D(Basis.IDENTITY, Vector3(0, 0, -speed * i / fps)), steer, faces_jack, held, 1.0 / fps)
	return body
