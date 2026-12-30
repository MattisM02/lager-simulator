class_name Drawbar
extends RefCounted
## Die Deichsel zwischen einer Person und dem Gerät, das ihr wie ein Anhänger folgt. Nur Rechnung ohne Zustand, für Spieler
## und Personal gleich. Alles im Raum des Geräts, −Z ist vorn; joint: Gelenk der Deichsel, at: Platz der Person.


## Einschlag, wenn die Person bei at steht: 0 = genau vor dem Gerät, links positiv.
static func swing(joint: Vector3, at: Vector3) -> float:
	return atan2(joint.x - at.x, joint.z - at.z)


static func length(joint: Vector3, at: Vector3) -> float:
	return Vector2(at.x - joint.x, at.z - joint.z).length()


static func place(joint: Vector3, swinged: float, far: float) -> Vector3:
	return joint * Vector3(1, 0, 1) + Basis(Vector3.UP, swinged) * Vector3(0, 0, -far)


## Hält at so weit weg, wie die Deichsel reicht, und vor dem Gerät. reach: kürzester und längster Abstand.
static func hold(joint: Vector3, at: Vector3, reach: Vector2, most: float) -> Vector3:
	return place(joint, clampf(swing(joint, at), -most, most), clampf(length(joint, at), reach.x, reach.y))


## Tempo des Vorderrads (m/s) längs der Deichsel, damit der Abstand wieder in reach passt: über 0 zieht, unter 0 schiebt.
static func pull(far: float, reach: Vector2, delta: float) -> float:
	return (maxf(far - reach.y, 0.0) + minf(far - reach.x, 0.0)) / delta


## Wohin beim Schieben gelenkt wird, damit die Gabel dorthin läuft, wohin man geht. off: Winkel von der Gabel zum Weg.
static func push_swing(off: float, gain: float, most: float) -> float:
	return clampf(-off * gain, -most, most)
