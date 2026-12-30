class_name SkinTone
## Der Hautton eines Kopfes: Farbe im Bild mal gewählte Einstellung. Dunkle Haut würde so fast schwarz und rot, darum
## bleibt sie hier über einer Mindesthelligkeit, und das Verhältnis der Farben rückt zu dem echter Haut.

## Farbe der Wangen in den Kopfbildern (linear), gemessen
const CHEEKS := {
	"m107": Vector3(0.665, 0.323, 0.198), "m101": Vector3(0.701, 0.275, 0.156), "m102": Vector3(0.212, 0.087, 0.044),
	"m105": Vector3(0.584, 0.323, 0.216), "m108": Vector3(0.604, 0.283, 0.138), "f101": Vector3(0.658, 0.25, 0.133),
	"f170": Vector3(0.617, 0.262, 0.153), "sf003": Vector3(0.624, 0.266, 0.156), "sf004": Vector3(0.571, 0.27, 0.112),
}
const LIGHT := Vector3(0.2126, 0.7152, 0.0722)
## So hell bleibt auch die dunkelste Haut.
const DARKEST := 0.08
## Grün und Blau im Verhältnis zu Rot, bei dunkler und bei heller Haut
const DARK_HUE := Vector2(0.53, 0.36)
const FAIR_HUE := Vector2(0.56, 0.41)
## Wie weit die Farbe dorthin rückt: dunkel, hell
const PULL := Vector2(0.8, 0.45)


## Womit der Shader die Farben des Kopfbilds malnimmt.
static func shade(head: String, tone: Vector3) -> Vector3:
	var base: Vector3 = CHEEKS.get(head, CHEEKS["m107"])
	var now := base * tone
	var bright := now.dot(LIGHT)
	var fair := smoothstep(0.08, 0.3, bright)
	var hue := DARK_HUE.lerp(FAIR_HUE, fair)
	var wanted := Vector3(1.0, hue.x, hue.y)
	wanted *= bright / wanted.dot(LIGHT)
	var result := now.lerp(wanted, lerpf(PULL.x, PULL.y, fair))
	result *= Vector2(bright, DARKEST).length() / result.dot(LIGHT)
	return result / base
