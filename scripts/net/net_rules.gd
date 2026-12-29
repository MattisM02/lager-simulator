class_name NetRules
## Alle Stellwerte des Mehrspielermodus an einem Ort. Zeiten in Sekunden, Längen in Metern, Größen in Bytes.

## Ändert sich, was über die Leitung geht, steigt diese Zahl: Verschiedene Stände spielen nicht zusammen.
const PROTOCOL := 7
## Mit dem Gastgeber.
const MAX_PLAYERS := 4
const CODE_LENGTH := 6
const NAME_LENGTH := 16

# --- Leitung ---

## Hier horcht das Spiel; ist der Anschluss belegt, nimmt es irgendeinen freien.
const GAME_PORT := 47810
## Auf einem davon antwortet ein Gastgeber auf die Suche im lokalen Netz. Mehrere, damit auf einem Rechner mehrere hosten können.
const FIND_PORTS: Array[int] = [47811, 47812, 47813, 47814]
const FIND_EVERY := 0.4
const FIND_TIME := 4.0
## Adresse des eigenen Online-Diensts, etwa "wss://picknpack-online.<Name>.workers.dev". "" = es gibt keinen, dann findet man
## sich nur im eigenen Netz. Das ist die einzige Stelle dafür, siehe dienst/README.md.
const RELAY := ""
## So oft je Sekunde geht online höchstens ein Brief hinaus. Jeder zählt im Tageskontingent des Diensts.
const RELAY_RATE := 12.0
## Wer nichts zu sagen hat, meldet sich trotzdem nach so vielen Sekunden.
const RELAY_ALIVE := 2.5
## Liegen so viele Bytes noch unverschickt, bleiben Bewegungen und Stimme weg, bis es wieder läuft.
const RELAY_STUCK := 16384
## Riss dem Gastgeber die Leitung zum Dienst, versucht er es nach so vielen Sekunden wieder, dann immer seltener.
const RELAY_AGAIN := 3.0
const RELAY_AGAIN_MOST := 20.0
## Ein Gast klopft online höchstens so oft (s) an, der Dienst lässt je Anschluss 20 Versuche in der Minute zu.
const RELAY_RETRY := 6.0
## Erst so lange (s) im eigenen Netz suchen, dann online.
const LAN_FIRST := 1.2
## So lange (s) darf eine eingefügte Adresse brauchen, dann kommt die nächste dran.
const ADDRESS_TIME := 4.0
const MOST_ADDRESSES := 6
const JOIN_TIME := 8.0
## So lange darf die Gegenseite schweigen, dann gilt sie als weg. Beim Laden dürfen es LOAD_TIME sein.
const SILENCE := 8.0
const LOAD_TIME := 60.0
## Reißt eine Leitung, bleibt der Platz so lange frei: gleiche Nummer, gleiche Farbe, dieselbe Stelle, und was man trug.
const KEEP_SEAT := 180.0
const TOKEN_BYTES := 16
## So lange versucht es das Spiel von selbst wieder, mit so viel Pause dazwischen.
const RETRY_TIME := 30.0
const RETRY_EVERY := 1.0
## So nah muss Hingelegtes oder das eigene Fahrzeug noch sein, damit man es beim Zurückkommen wieder hat.
const BACK_REACH := 2.5

# --- Takt ---

## So oft je Sekunde gehen Figuren und fahrende Fahrzeuge hinaus, und so oft der Rest der Welt.
const MOVE_RATE := 20.0
const WORLD_RATE := 10.0
## Fortschritt, Tag und Wetter ändern sich langsam.
const SLOW_RATE := 2.0
## Der Tank der Scheuersaugmaschine geht in Schritten (l) hinaus.
const TANK_STEP := 0.5
## Andere sieht man so viel später: Zwischen zwei Paketen wird überblendet.
const BLEND := 0.1
## Bleibt ein Paket aus, läuft die Bewegung höchstens so lange weiter.
const FORESEE := 0.15
## So lange wartet ein Gast auf die Antwort zu einem Handgriff an der Gabel, ehe er es noch einmal versuchen darf.
const PATIENCE := 0.6

# --- Was der Gastgeber durchgehen lässt ---

## Größte Nachricht eines Gasts, und wie viele je Sekunde.
const GUEST_BYTES := 1024
const GUEST_RATE := 150.0
## So viele unbrauchbare Nachrichten, dann ist die Verbindung zu.
const MOST_BAD := 20
## So viel weiter als die eigene Hand darf die Figur nach Ansicht des Gastgebers weg sein, das deckt die Laufzeit der Pakete.
const REACH_EXTRA := 1.2
const VEHICLE_REACH_EXTRA := 1.5
## Schneller als dieses Vielfache des Erlaubten ist niemand unterwegs; darüber wird zurückgestellt.
const PACE_EXTRA := 1.6
const JUMP_FREE := 2.0
## Falsche Codes je Adresse und Minute.
const WRONG_CODES := 10

# --- Zeigen ---

## So weit (m) reicht es, so lange (s) steht das Zeichen, und so oft darf man höchstens.
const POINT_RANGE := 60.0
const POINT_TIME := 7.0
const POINT_EVERY := 0.4

# --- Stimme ---

## Bis VOICE_NEAR (Meter) voll zu hören, danach je Verdopplung der Entfernung VOICE_DROP dB leiser. Ab VOICE_FADE der Reichweite
## blendet es aus, bei VOICE_RANGE ist Ruhe. Der Gastgeber schickt nur so weit weiter, plus VOICE_EXTRA für den Weg der Figuren.
const VOICE_RANGE := 25.0
const VOICE_NEAR := 2.0
const VOICE_DROP := 5.0
const VOICE_FADE := 0.7
const VOICE_EXTRA := 2.0
## Lautstärke aus der Nähe.
const VOICE_DB := 0.0
## Hinter einer Wand so viel leiser, hinter einem Regal VOICE_RACK davon.
const VOICE_WALL_DB := -14.0
const VOICE_RACK := 0.3
## Bis hier (Hz) bleiben die Höhen: nah, an der Grenze der Reichweite, hinter der Wand.
const VOICE_CUT_NEAR := 7500.0
const VOICE_CUT_FAR := 2600.0
const VOICE_CUT_WALL := 650.0
## So oft (s) wird nach Wänden gesehen.
const VOICE_LOOK := 0.15
## Pakete zu 20 ms, die vor dem ersten Ton bereitliegen, und höchstens. Mehr verzögert, weniger knackt.
const VOICE_WAIT := 3
const VOICE_MOST_WAITING := 12
## So viele fehlende Pakete werden überbrückt, danach ist Pause.
const VOICE_BRIDGE := 5
## Alle so viele Blöcke wird zu viel Vorrat abgebaut.
const VOICE_TRIM_EVERY := 100
## Am Lautsprecher liegt so viel mehr bereit (s), als das Gerät auf einmal holt, siehe SpeakerPace. Das Stück zählt höchstens bis
## VOICE_PIECE_MOST, wird VOICE_PIECE_KEEP lang gemerkt; ein Bild dauert gewöhnlich nicht länger als VOICE_FRAME.
const VOICE_RESERVE := 0.035
const VOICE_PIECE_MOST := 0.25
const VOICE_PIECE_KEEP := 10.0
const VOICE_FRAME := 0.025
## Leiser als das (dB) ist Rauschen und geht auch mit gedrückter Taste nicht hinaus; nach dem letzten Laut bleibt es so lange (s) offen.
const VOICE_GATE := -52.0
const VOICE_HOLD := 0.35
## So viele Blöcke vor dem ersten Laut gehen mit, damit kein Wortanfang fehlt.
const VOICE_BEFORE := 3
## Kommt vom Mikrofon so lange (s) gar nichts, sagt es das Spiel.
const VOICE_DEAF := 2.5
## So viele Sprachpakete je Sekunde nimmt der Gastgeber von einem Gast an, 50 sind es beim Reden.
const VOICE_RATE := 65.0

# --- Andere Figuren ---

const TAG_RANGE := 30.0
## Näher als das verschwindet die Figur vor den Augen.
const TOO_CLOSE := 0.7
## Pfützen gehen frühestens so oft (s) als Ganzes hinaus; das Auslaufen selbst sieht jeder gleich.
const WET_EVERY := 3.0
## So lange (s) fliegt eine selbst geworfene Kiste nach eigener Rechnung, danach gilt der Ort beim Gastgeber.
const OWN_THROW := 2.5
## Verliert eine fremde Kiste zwischen zwei Ständen so viel Tempo (m/s), hört man den Aufprall.
const THUD := 1.5

## So oft (s) kann man höchstens grüßen, und so weit (m) reicht es.
const GREET_EVERY := 1.5
const GREET_RANGE := 25.0

## Der gemeinsame Tag: so lange (s) wird nach dem ersten Ausstempeln und nach dem ersten „Nächster Tag“ auf die anderen gewartet.
const STAMP_WAIT := 60.0
const DAY_WAIT := 60.0
## So lange vorher (s) steht die Restzeit da, und so lange vorher endet die Heimfahrt, damit die Bilanz noch zu lesen ist.
const RIDE_WARN := 20
const RIDE_LAST := 7
## So viele nette Gesten auf der Heimfahrt zahlt der Host einem Gast höchstens.
const RIDE_KIND_MOST := 3
## Vorschläge derselben Person meldet das Spiel dem Host höchstens so oft (s).
const WANT_EVERY := 3.0
## Vorschläge aus Planung, Leitstand und Funk: so viele Umrisse je Person zugleich, und so lange (s) bleiben sie stehen.
const PLANS_MOST := 8
const PLAN_LIFE := 240.0
