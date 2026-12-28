class_name NetRules
## Alle Stellwerte des Mehrspielermodus an einem Ort. Zeiten in Sekunden, Längen in Metern, Größen in Bytes.

## Ändert sich, was über die Leitung geht, steigt diese Zahl: Verschiedene Stände spielen nicht zusammen.
const PROTOCOL := 1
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
## Adresse der eigenen Vermittlung fürs Internet, "" = es gibt keine. Siehe entwuerfe/mehrspieler.md.
const MATCHMAKER := ""
const MATCHMAKER_PORT := 47820
## So lange gilt ein Code in der Vermittlung, wenn sich der Gastgeber nicht mehr meldet.
const CODE_LIFE := 30.0
## Runden zugleich in der Vermittlung, insgesamt und je Adresse.
const MOST_ROUNDS := 2000
const ROUNDS_PER_ADDRESS := 8
const MARK_LENGTH := 16
const JOIN_TIME := 8.0
## So lange darf die Gegenseite schweigen, dann gilt sie als weg. Beim Laden dürfen es LOAD_TIME sein.
const SILENCE := 8.0
const LOAD_TIME := 60.0

# --- Takt ---

## So oft je Sekunde gehen Figuren und fahrende Fahrzeuge hinaus, und so oft der Rest der Welt.
const MOVE_RATE := 20.0
const WORLD_RATE := 10.0
## Fortschritt, Tag und Wetter ändern sich langsam.
const SLOW_RATE := 2.0
## Andere sieht man so viel später: Zwischen zwei Paketen wird überblendet.
const BLEND := 0.1
## Bleibt ein Paket aus, läuft die Bewegung höchstens so lange weiter.
const FORESEE := 0.15
## So lange wartet ein Gast auf die Antwort zu einem Handgriff an der Gabel, ehe er es noch einmal versuchen darf.
const PATIENCE := 0.6

# --- Was der Gastgeber durchgehen lässt ---

## Größte Nachricht eines Gasts, und wie viele je Sekunde.
const GUEST_BYTES := 1024
const GUEST_RATE := 90.0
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

# --- Andere Figuren ---

const TAG_RANGE := 30.0
## Näher als das verschwindet die Figur vor den Augen.
const TOO_CLOSE := 0.7
## Helm und Weste je Platz, der Gastgeber zuerst.
const COLORS: Array[Color] = [Color(1.0, 0.7, 0.1), Color(0.15, 0.5, 1.0), Color(0.95, 0.25, 0.2), Color(0.3, 0.85, 0.4)]
