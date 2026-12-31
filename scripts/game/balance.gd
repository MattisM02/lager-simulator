class_name Balance
## Alle Stellschrauben des Spiels an einem Ort: Tempo, Preise, Löhne, Auftragsraten, Ausbauten.
## Hier ändern, speichern, starten – die anderen Klassen lesen nur von hier, auch die Texte im Laden.
## Zeiten in Sekunden, Tempo in m/s, Geld in Euro. Bei Vector2 liegt der Wert zufällig zwischen x und y.
## Ziele und Aufgaben stehen in progress.gd, Ein- und Verkaufspreise der Waren in goods.gd.

# --- Start und Halle ---

const START_MONEY := 1200
## Startgeld obendrauf je Stern nach einem Umzug.
const STAR_MONEY := 1000
## Fünfzehn Plätze: 50 € je Platz, wie früher bei neun.
const RACK_PRICE := 750
## Ein Stück Bodenreihe mit drei Plätzen für Obstpaletten.
const FLOOR_PRICE := 150
## Freier Gang zwischen zwei Bodenreihen: Hier muss die Ameise mit Palette durch und an den Enden wenden.
const FLOOR_AISLE := 3.8
## So breit muss der Gang vor einem Fach sein, damit man mit Palette hineinkommt: Regal mit dem Stapler, Bodenplatz mit der Ameise.
const FORK_AISLE := 3.4
const JACK_AISLE := 2.4
## Greifplatz unten im Regal: Mit höchstens diesem Anteil einer vollen Palette gilt er als knapp.
const REFILL_AT := 0.25
## Zeichen am leeren Greifplatz: Reserve steht bereit (nachstellen), oder es ist nirgends Nachschub da (bestellen).
const NEED_REFILL := Color(1.0, 0.62, 0.05, 0.95)
const NEED_MISSING := Color(1.0, 0.16, 0.1, 0.95)
## Höhe der Regalböden. Dazwischen müssen eine volle Palette, der Holm und das Anheben passen.
const RACK_LEVELS: Array[float] = [0.0, 2.3, 4.6, 6.9, 9.2]
## Volle Regalreihe: so viele Regale nebeneinander heben alle Erlöse um diesen Anteil.
const ROW_GROUP := 4
const ROW_BONUS := 0.02

# --- Paletten ---

## Lagen je voller Palette, vier Kisten je Lage: sieben Lagen sind samt Holz 1,82 m hoch.
## Gepackte Paletten sind immer 1,8 bis 2 m hoch.
const PALLET_LAYERS := 7
## In solchen Schritten bestellen Kunden Obst: immer eine volle Lage.
const GRIP_CRATES := 4

# --- Stapeln von Regalware ---

## Jede einzelne Packung braucht so viel eigene Auflage (Anteil ihrer Unterseite) und ihre Mitte darüber, sonst fällt der Griff
## nach so vielen Sekunden.
const PACK_SUPPORT := 0.4
const LOOSE_DELAY := 0.35
## So viel (m) darf eine Säule höher sein als der tiefste freie Platz, ehe die Vorschau von allein zuerst die Lage füllt.
const TOWER_LEAD := 0.62
## So oft wird ein Auftrag mit einer sperrigen Ware ausprobiert, bevor er ohne sie kommt.
const INVENT_LONG := 500
## Wie schwer das Stapeln ist: &"leicht", &"normal" oder &"schwer". Nur hier umstellen, alles Übrige steht in STACK_RULES.
const STACK_MODE := &"normal"
## snap: So nah (m) zieht ein Rand oder Nachbar die Packung an.
## overhang: So weit (m) darf sie über die Palette ragen.
## least_support: So viel der Unterseite muss mindestens aufliegen, sonst geht es dort nicht.
## level_gap: Höhenunterschied (m), den zwei Packungen darunter haben dürfen und trotzdem beide tragen.
## bears: Vielfaches der Belastbarkeit aus dem Katalog. load_warning: Ab diesem Anteil davon wackelt es.
## delay: Sekunden vom ersten Knarzen bis zum Einsturz. ride: So schnell schaukelt sich ein wackeliger Stapel beim Fahren auf.
## topple: Schwerpunkthöhe (m), ab der einseitiges Beladen gefährlich wird; größer verzeiht mehr.
## assist: Passt es am angesehenen Platz nicht gut, springt die Vorschau so weit (m) auf den nächsten guten.
## behind: Ebenso weit, wenn es dort schon zu hoch ist. Sonst käme man an eine Lücke hinter einer vollen Säule nicht heran.
## ahead: Dabei meidet sie Plätze, nach denen der Rest des Auftrags nicht mehr passte.
## rescue: So viele Sekunden bleiben unterwegs, einen aufgeschaukelten Stapel zu beruhigen.
## first: So viele der ersten Paletten gelten die leichten Regeln. level: So viele Lagerstufen knifflige Mischungen früher (+) oder später (−).
const STACK_RULES := {
	&"normal": {"snap": 0.1, "overhang": 0.03, "least_support": 0.4, "level_gap": 0.035, "bears": 1.0, "load_warning": 0.8, "delay": 3.0, "ride": 1.0, "topple": 0.5, "assist": 0.25, "behind": 0.9, "ahead": false, "rescue": 1.2, "first": 3, "level": 0},
	&"leicht": {"snap": 0.16, "overhang": 0.06, "least_support": 0.4, "level_gap": 0.04, "bears": 1.6, "load_warning": 0.9, "delay": 5.0, "ride": 0.4, "topple": 0.6, "assist": 9.0, "behind": 9.0, "ahead": true, "rescue": 2.5, "first": 3, "level": -3},
	&"schwer": {"snap": 0.06, "overhang": 0.02, "least_support": 0.5, "level_gap": 0.03, "bears": 0.9, "load_warning": 0.75, "delay": 2.2, "ride": 1.3, "topple": 0.42, "assist": 0.0, "behind": 0.6, "ahead": false, "rescue": 0.8, "first": 1, "level": 3},
}
## Ein Griff Regalware: höchstens so hoch (m) und so viele Packungen.
const GRIP_HEIGHT := 0.62
const GRIP_PACKS := 12
## So schwer trägt sich ein Umkarton, dessen Packungen zusammen CASE_HEAVY kg wiegen; leichtere entsprechend weniger (kg).
const CASE_KILO := 24.0
const CASE_HEAVY := 110.0
## So hoch steht Vorrat samt Palette höchstens, damit er unter die nächste Regalebene passt (m).
const SUPPLY_TOP := 2.0
## Verkaufspreis von Regalware, wenn ihr Eintrag nur den Einkauf nennt: mal x, plus y.
const PACK_SELL := Vector2(1.985, 0.37)
## So viele Griffe hat ein Auftrag höchstens.
const MOST_GRIPS := 16
## Eine volle, ebene Lage bringt sofort so viel Trinkgeld (€, wächst mit dem Lohn).
const LAYER_PAY := 4.0
## Beim Setzen hält man den Griff so, dass er nur bis hier reicht (m), aber höchstens so viel tiefer als sonst.
const SET_VIEW := 1.0
const SET_LOWEST := 0.38
## Beim Zielen auf die Palette ist der Griff in den Händen so durchsichtig, wenn er groß ist (über so vielen Metern).
const SET_THROUGH := 0.36
const SET_BULKY := 0.3
## So schnell (m/s) klingt es, wenn man eine Packung ordentlich absetzt.
const SET_DOWN := 0.5
## So viel näher (m) zählt eine Packung am Boden gegenüber Scherben daneben.
const HEAP_FIRST := 0.6
## Der Wegweiser schickt erst das Fahrzeug nachholen, wenn die Ware so weit davon weg liegt (m) und es bei allem,
## was noch fehlt, zusammen so viel Weg spart (m, je Gang einmal gezählt).
const RIDE_FROM := 12.0
const RIDE_WORTH := 36.0
## Höher als das (m, ab Holzfläche) lässt sich nichts stellen, und so hoch (m, ab Boden) sind Aufträge geplant.
const STACK_TOP := 1.856
const STACK_PLAN := Vector2(1.8, 1.95)
## So viel tiefer (m) darf die oberste Lage stellenweise enden: Oben muss nicht alles eben sein.
const STACK_STEP := 0.3
## Stürzt etwas herunter, ist jede Packung mit dieser Wahrscheinlichkeit eingedrückt.
const CRUSH_CHANCE := 0.15
## Bruch nach Tempo beim Aufprall (m/s), für jede lose Packung, ob gestürzt oder geworfen: Bis x hält sie immer, ab y nie,
## dazwischen steigt die Gefahr gleichmäßig. Was überhaupt bricht, steht bei der Ware unter „spill“.
const BREAK_GLASS := Vector2(2.0, 7.0)
const BREAK_SOFT := Vector2(4.0, 12.0)
## Was heil bleibt, sieht man trotzdem an: ab so viel Tempo (m/s) verbeult, ab so viel aufgerissen. Nur Aussehen, verkauft wird es normal.
const PACK_DENT := Vector2(4.5, 6.0)
## Zieht man etwas unter anderem heraus, wackelt der Rest so stark (1 = Kippgrenze).
const PULL_SHAKE := 0.8
## Trifft eine Packung schneller als x (m/s) einen Stapel, wackelt er, ab y kippt er um.
const HIT_STACK := Vector2(2.5, 6.0)
## Davon läuft dieser Anteil des Inhalts aus, je Haufen höchstens so viele Liter.
const SPILL_SHARE := 0.12
const SPILL_MOST := 1.6
## Stürzt ein Stapel, laufen zusammen höchstens so viele Liter aus. Den Rest saugt die Pappe auf.
const SPILL_FALL := 4.5
## Abzug je eingedrückter Packung als Vielfaches ihres Verkaufspreises, höchstens dieser Anteil am Lohn.
const CRUSH_COST := 2.0
const CRUSH_MOST := 0.3
## Prämie für einen Stapel, der fest steht, dicht ist (Anteil am Raum) und nichts Eingedrücktes enthält.
const NEAT_FACTOR := 1.15
const NEAT_DENSITY := 0.55
## Im Verband gestapelt: So viele Griffe über der ersten Lage liegen auf mindestens zweien.
const BOND_FACTOR := 1.05
const BOND_SHARE := 0.3
## Ruppig ist Fahren ab dieser Beschleunigung (m/s²), quer oder beim Bremsen; ein Anstoß zählt so viel je m/s.
## Ladung in der Kurve (siehe RideLoad). Eine voll beladene Ameise schafft quer höchstens etwa 2,9 m/s², der BT 2,5; schneller
## fahren heißt weitere Kurven, nicht mehr Zug. RIDE_CAP: mehr zählt nicht (Stöße hat ROUGH_BUMP), RIDE_SMOOTH: Trägheit (s).
const RIDE_CAP := 6.0
const RIDE_SMOOTH := 0.14
## Langsam auf der Stelle zu drehen, kippt nichts: In der Kurve zählt der Zug erst über x m/s und ab y m/s ganz.
const RIDE_PACE := Vector2(0.9, 1.7)
## Mehr als RIDE_MOST hält nichts (dann rutscht es), weniger als RIDE_LEAST nie: Vorsichtiges Fahren kippt nichts.
const RIDE_MOST := 5.0
const RIDE_LEAST := 1.3
## So viel davon bleibt ganz ohne Verband, bei wackeligem Stapel (risk 1), und mit Gabel auf RIDE_HIGH m. Folie hält zusätzlich.
const RIDE_UNBONDED := 0.76
const RIDE_SHAKY := 0.5
const RIDE_RAISED := 0.45
## Ganz aus rutschiger Folie (slip 1 im Warenkatalog), nach Gewicht gemittelt.
const RIDE_SLIPPERY := 0.7
const RIDE_HIGH := 1.5
const RIDE_FILM := 1.35
## Ab diesem Anteil neigt sich die Ladung sichtbar; Neigung an der Grenze und kurz vor dem Fall (rad).
const RIDE_LEANS := 0.55
const RIDE_LEAN := 0.035
const RIDE_FALL := 0.1
## Aufschaukeln über der Grenze (je s), Sockel dabei, und Beruhigen.
const RIDE_RATE := 1.3
const RIDE_KICK := 0.25
const RIDE_CALM := 0.9
## Zuerst fallen so viele Griffe oder Kisten von den obersten RIDE_TOPS m; so weit ist es danach schon wieder aufgeschaukelt.
const RIDE_SHED := 3
const RIDE_TOPS := 0.3
const RIDE_AFTER := 0.4
const ROUGH_BUMP := 0.35

# --- Abspringen (Vehicle.roll_out); Ducken und Rutschen stehen bei „Zu Fuß“ ---

## Abspringen in Fahrt: So weit (m) rollt die Ameise bei vollem Tempo höchstens noch, langsamer im Quadrat weniger.
const ROLL_MOST := 2.0
## Der eigene Schwung dabei: Anteil vom Tempo, höchstens so viel (m/s).
const HOP_PACE := 0.7
const HOP_MOST := 3.0

# --- Gabel, Paletten und Schieben (ForkContact, Shoving) ---

## Breite der Gabel und ihre Dicke; so hoch über dem Boden der Palette passt sie noch in die Öffnungen (m).
const FORK_WIDE := 0.54
const FORK_THICK := 0.07
const FORK_OPENING := 0.1
## Höchstens so weit neben der Mitte (m) und so schräg (rad) fährt sie hinein; drinnen führt sie die Palette in diesen Grenzen mit.
const FORK_SIDE := 0.14
const FORK_ANGLE := deg_to_rad(9.0)
## So weit (m) darf die Palette über die Gabelspitze ragen, damit sie sich heben lässt.
const FORK_DEEP := 0.25
## Eine leere Palette, und ab diesem Gewicht (kg) schiebt sie sich am zähesten.
const PALLET_KILO := 25.0
const PUSH_FULL := 450.0
## So schnell (m/s) lässt sie sich leer und voll schieben.
const PUSH_PACE := Vector2(1.7, 0.45)
## Ab diesem Tempo (m/s) ist es ein Rempler, und so stark rüttelt er je m/s an der Ware.
const PUSH_RAM := 1.9
const PUSH_SHAKE := 0.3
## Zu Fuß bewegt man höchstens so viel (kg), so schnell (m/s).
const PUSH_FOOT := 40.0
const PUSH_FOOT_PACE := 1.1
## So weit neben ihrem Platz (quer, längs) gehört eine Palette nicht mehr dorthin.
const PUSH_LEAVES := Vector2(0.4, 0.5)
## So weit rings um ein Fahrzeug wird nach Paletten gesehen (m).
const PUSH_LOOK := 2.6
## Hängt ein Fahrzeug an etwas fest, das nicht nachgibt, dreht es sich davon weg: turn (rad/s) beim Lenken, ease davon ohne Lenken.
## Ohne Lenken nur, wenn die Berührung so weit außen liegt (Anteil der halben Breite); mitten davor bleibt es stehen.
## give: So weit (m) darf es dabei je Schritt zurückweichen. steer: ab diesem Lenkausschlag gilt es als gewollt.
## held: Langsamer als das (m/s) gilt es als festgefahren, wenn neben ihm kein Platz zum Drehen ist.
const VEER := {"turn": 1.4, "ease": 0.6, "outside": 0.55, "give": 0.03, "steer": 0.2, "held": 0.3}
## Um lose Paletten macht das Personal einen Bogen: So viel weiter darf der Umweg sein.
const PALLET_DETOUR := 6.0

## Ein Rempler allein schaukelt die Ladung höchstens so weit auf (1 = Kippgrenze), je Sekunde ruhiger Fahrt wird es so viel weniger.
const SWING_MOST := 1.2
const SWING_CALM := 0.35

# --- Aufträge ---

## So viele Aufträge liegen höchstens an, und so oft kommt ein neuer (jeweils ohne Ausbau).
const MAX_ORDERS := 4
const ORDER_INTERVAL := 45.0
## So viele Paletten hat ein Auftrag ab dieser Lagerstufe: {Paletten: Gewicht}. Der allererste und jeder eilige hat eine.
## Mehr als ein Lkw fasst (Truck.CAPACITY), darf es nie sein.
const JOB_SIZES: Array[Dictionary] = [
	{"level": 1, "sizes": {2: 1}},
	{"level": 3, "sizes": {2: 1, 3: 1}},
	{"level": 6, "sizes": {3: 1, 4: 1}},
	{"level": 9, "sizes": {3: 3, 4: 3, 5: 2, 6: 2}},
]
## So viel mehr zahlt jede Palette, je mehr der Auftrag hat; bezahlt wird alles auf einmal, wenn die letzte dasteht.
const JOB_BONUS: Array[float] = [0.0, 0.0, 0.1, 0.15, 0.2, 0.25, 0.3, 0.35, 0.4]
## So viele Paletten verträgt eine Bahn, bereitgestellte und erwartete zusammen; darüber wird der nächste Auftrag kleiner.
const LANE_ROOM := 8
## Sind alle Paletten da, aber nicht alle einwandfrei, kann man so viele Sekunden noch eine zurückholen.
const JOB_GRACE := 6.0
## Der kleinere Auftrag zur Auswahl soll in so vielen Sekunden zu schaffen sein: etwas weniger als ein Arbeitstag.
const SMALL_JOB_TIME := 480.0
## So stark zählt die neueste Palette für das gemerkte Tempo.
const PALLET_TIME_LEARNS := 0.3
## Unperfekt abgegeben: Bezahlt wird der gelieferte Anteil, dazu geht dieser Teil vom Fehlenden ab. Falsches zählt nicht.
const MISSING_CUT := 0.25
## Ein Stapel, der so wackelt (0 fest, 1 kippt), kostet so viel vom Lohn.
const SHAKY_RISK := 0.75
const SHAKY_CUT := 0.05
## Grundgebühr je Auftrag und je Sorte darin; dazu kommt der Verkaufspreis der Kisten.
const ORDER_FEE := 5
const KIND_FEE := 14
## Mit jedem Auftrag zahlen die Kunden so viel mehr Grundgebühr, bis so viele geschafft sind.
const FEE_GROWTH := 5
const GROWTH_ORDERS := 15
## Jeder Auftrag füllt eine ganze Palette, in vollen Lagen. So viele Sorten sind darin, zuerst und später;
## je Auftragsnummer rückt die Obergrenze alle drei, die Untergrenze ab MORE_KINDS_FROM nach.
const ORDER_KINDS := Vector2i(2, 4)
const MORE_KINDS_FROM := 9
## Die ersten Aufträge sind Obst, dann kommt sicher einer mit Regalware, danach ist es dieser Anteil.
const FRUIT_FIRST := 2
const SHELF_SHARE := 0.4
## Regalware je Lagerstufe, ab 1: Damit fängt das Lager an, danach kommt mit jeder Stufe eine Zeile dazu. Erst Festes,
## das alles trägt; Schwieriges (GOOD_TRAITS) später und immer neben etwas Einfachem.
## Weitere Ware nennt ihre Stufe selbst (scripts/goods/, „level“) und kommt danach.
const GOODS_LEVELS: Array[Array] = [
	[&"mehl", &"reis", &"wasser", &"penne", &"milch", &"muesli", &"toastbrot", &"toilettenpapier", &"zucker", &"tomaten"],
	[&"spaghetti", &"mais", &"spiralnudeln", &"salz"],
	[&"ravioli", &"cola", &"kuechenrolle", &"erbsen"],
	[&"marmelade", &"katzenfutter", &"haferflocken", &"orangenlimo"],
	[&"waschpulver", &"kaffee", &"apfelsaft", &"taschentuecher"],
	[&"nudelsosse", &"thunfisch", &"energydrink", &"schokolade"],
	[&"wasserkasten", &"gurkenglas", &"orangensaft", &"kekse"],
	[&"rotwein", &"fluessigwaschmittel", &"zahnpasta", &"muellbeutel"],
	[&"cornflakes", &"bierkasten", &"weisswein", &"tee"],
	[&"oel", &"hundefutter", &"shampoo", &"nusscreme"],
	[&"salzstangen", &"essig", &"bierdosen", &"katzenstreu"],
	[&"eier", &"rosewein", &"spuelmittel", &"fruchtgummi"],
	[&"chips", &"windeln", &"ketchup", &"knaeckebrot"],
	[&"sekt", &"gummistiefel", &"kaffeebohnen"],
	[&"akkuschrauber", &"pfannen"],
]
## Was schwerer zu packen ist und darum mehr bringt: so viel mal Verkaufspreis. Schwer macht es der Stapel selbst: Glas
## zerspringt beim Sturz, Empfindliches trägt fast nichts, Schweres gehört nach unten, Sperriges lässt wenig Partner zu.
## Ware mit eigener Stufe nennt ihre Eigenschaft selbst (scripts/goods/, „trait“).
const GOOD_TRAITS := {
	&"zerbrechlich": {"pay": 1.25, "goods": [&"marmelade", &"nudelsosse", &"gurkenglas", &"rotwein", &"weisswein", &"rosewein", &"sekt", &"oel", &"essig"]},
	&"schwer": {"pay": 1.15, "goods": [&"waschpulver", &"wasserkasten", &"bierkasten"]},
	&"empfindlich": {"pay": 1.35, "goods": [&"cornflakes", &"salzstangen", &"eier", &"chips"]},
	&"sperrig": {"pay": 1.2, "goods": [&"hundefutter", &"windeln", &"gummistiefel", &"akkuschrauber"]},
}
## Von einer Ware, die man noch nie verladen hat, verlangt der erste Auftrag möglichst höchstens so viele Griffe.
const NEW_GOOD_GRIPS := 2
const NEW_GOOD_TRIES := 3
## So oft fragt ein Auftrag ausdrücklich nach etwas, das noch nie verladen wurde.
const NEW_GOOD_SHARE := 0.35
## So viele noch nie verladene Waren sind dafür auf einmal im Rennen, sonst füllt sich das Lager mit lauter angebrochenen Paletten.
const NEW_GOODS_AT_ONCE := 4
## So knifflig ist ein Auftrag mit Regalware ab dieser Lagerstufe: wie viele Sorten, wie viele verschiedene Formen
## (Viertel, halbes Viertel, langer Riegel) mindestens, und wie viele gleiche Griffe höchstens.
const SHELF_STAGES: Array[Dictionary] = [
	{"level": 1, "kinds": Vector2i(3, 4), "shapes": 2, "same": 6},
	{"level": 3, "kinds": Vector2i(4, 4), "shapes": 2, "same": 5},
	{"level": 6, "kinds": Vector2i(4, 5), "shapes": 3, "same": 5},
	{"level": 10, "kinds": Vector2i(5, 5), "shapes": 3, "same": 4},
]
## Regalware packt sich langsamer als Obst: so viel mehr Zeit rechnet die Bestzeit, und so viel mehr zahlt der Kunde.
const SHELF_EFFORT := 1.5
const SHELF_FACTOR := 1.0
## So viel mehr zahlt der Kunde am Express-Tor.
const EXPRESS := 1.5
## Fährt ein Lkw voll ab, gibt es diesen Anteil vom Lohn seiner Aufträge obendrauf.
const FULL_TRUCK := 0.1
## Eilaufträge: Dauer, Lohn und Pause dazwischen.
const RUSH_TIME := 150.0
const RUSH_FACTOR := 2.0
const RUSH_PAUSE := Vector2(200.0, 360.0)
## Eine gefragte Ware zahlt so lange ein Mehrfaches.
const DEMAND_TIME := 120.0
const DEMAND_FACTOR := 4.0
const DEMAND_PAUSE := Vector2(140.0, 240.0)
## Anruf am Leitstand: Pause danach, Zuschlag und wie viele Aufträge vorher verladen sein müssen.
const CALL_PAUSE := 120.0
const CALL_FACTOR := 1.5
const CALL_AFTER := 2

# --- Wareneingang und Einlagern ---

const DELIVERY_TIME := 5.0
## Angeliefert werden immer volle Paletten.
const DELIVERY_CRATES := PALLET_LAYERS * 4
## Prämie fürs Einlagern. Wer die Fachmitte auf PRECISE Meter trifft, bekommt das Doppelte.
const STORE_PAY := 24.0
const PRECISE := 0.12
## So schief (rad) darf sie dabei höchstens stehen.
const PRECISE_ANGLE := deg_to_rad(5.0)
## Einrasten im Fach: Höchstens so weit (m, rad) rückt eine Palette von selbst zur Mitte, sonst bleibt sie, wo man sie absetzt.
## Nur seitlich rückt sie weiter, bis so viel (m) neben die Mitte: Daneben ist schon der Nachbarplatz.
const SNAP_MOST := 0.15
const SNAP_TURN := deg_to_rad(5.0)
const SNAP_ASIDE := 0.04
const SNAP_TIME := 0.3
## Tour: Wer die nächste Palette rasch einlagert, bekommt je Palette so viel mehr, bis zur TOUR_FULL-ten.
const TOUR_TIME := 35.0
const TOUR_STEP := 0.5
const TOUR_FULL := 3
## Nach so vielen eingelagerten Paletten am Stück führt der Wegweiser zurück zum eigenen Auftrag, auch wenn noch welche warten.
const STORE_IN_ROW := TOUR_FULL
## Mit der Ameise nur so viele: Den freien Platz füllt der Einkauf gleich wieder, sonst käme man nie zum Packen.
const STORE_ON_JACK := 1
## So viele Plätze im Wareneingang lässt der Nachschub auf Vorrat frei (was einem Auftrag fehlt, darf sie nehmen), sonst könnte man selbst nichts mehr bestellen.
const INBOUND_SPARE := 2

# --- Selbst packen und fahren ---

## So lange zählt der nächste Griff noch zur Folge; je Griff gibt es so viele Euro mehr.
const GRIP_TIME := 9.0
const MAX_GRIPS := 10
const GRIP_PAY := 1.0
## Zuschlag für schnelles Packen: bis zu welchem Vielfachen der Bestzeit es wie viel mehr gibt.
const HASTE: Array[Dictionary] = [
	{"name": "Neue Bestzeit", "short": "Bestzeit", "within": 1.0, "factor": 1.5},
	{"name": "Flott gepackt", "short": "Flott", "within": 1.3, "factor": 1.2},
]
## Serie: So lange nach einer Verladung zählt die nächste noch dazu; jede bringt so viel mehr.
const STREAK_TIME := 100.0
const STREAK_STEP := 0.1
const MAX_STREAK := 10
## Saubere Fahrt: so viele Meter ohne Anstoßen, dann zahlt der Auftrag das Mehrfache.
const CLEAN_WAY := 10.0
const CLEAN_FACTOR := 1.2

# --- Zu Fuß ---

const WALK_SPEED := 4.5
## Anlaufen und Bremsen am Boden (m/s²). In der Luft lenkt man mit AIR_CONTROL, ohne Taste bremst AIR_STOP; Schwung bleibt.
const WALK_ACCELERATION := 60.0
const AIR_CONTROL := 18.0
const AIR_STOP := 6.0
## Mit Ware in der Hand läuft man träger an: am Boden, in der Luft (m/s²).
const LADEN_ACCELERATION := Vector2(35.0, 8.0)
const JUMP_VELOCITY := 4.2
## So lange (s) springt man noch, nachdem der Boden weg ist, und so früh vor dem Landen zählt die Taste schon.
const JUMP_LATE := 0.12
const JUMP_EARLY := 0.15
## Mit Ware springt man flacher: so viel weniger je Kiste, höchstens JUMP_LOADED.
const JUMP_PER_CRATE := 0.05
const JUMP_LOADED := 0.25
## Bewegung beim Springen, siehe Leap. Längen in m, Zeiten in s, Winkel in rad.
## dip: Kniebeuge, push: so lange stößt man sich ab, tuck: Füße im Flug angezogen, reach: so früh strecken sich die Beine zum Boden,
## soft_from: ab diesem Falltempo (m/s) federt man, depth: Tiefe je m/s darüber, give und rise: hinunter und wieder hoch.
const LEAP := {"dip": 0.13, "push": 0.2, "tuck": 0.27, "tuck_run": 0.2, "split": 0.75, "reach": 0.24, "toes": 0.55,
	"arms_back": 0.7, "arms_up": 1.7, "follow": 13.0, "sprint": 4.5,
	"soft_from": 1.4, "depth": 0.05, "deepest": 0.36, "give": 0.1, "rise": 0.22, "camera": 0.35}
## Man trägt immer genau eine Verpackungseinheit. Mit jeder Stufe Tragegurt geht man mit ihr in der Hand so viel schneller.
const LADEN_STEP := 0.15
## Haltungen beim Tragen (siehe HoldPose), die erste passende gilt. Passt, wenn die Form stimmt ([] = jede), höchstens most
## Packungen mit zusammen höchstens kg und wide m Breite je Packung.
## height: Höhe des Bodens der Ware, gap: Abstand vor der Körpermitte, side: Versatz nach rechts (m). left, right: wo die Hand
## liegt (griff, seite, kante, unten, mitte, oben; &"" = frei). lean: Oberkörper zurück (rad), sway: Nachschwanken, bob: Wippen je Schritt.
const HOLDS: Array[Dictionary] = [
	{"id": &"kiste", "forms": ["obst"], "most": 2, "kg": 40.0, "wide": 1.0, "height": 0.95, "gap": 0.325, "side": 0.0, "left": &"griff", "right": &"griff", "lean": 0.0, "sway": 1.0, "bob": 1.0},
	{"id": &"kisten", "forms": ["obst"], "most": 99, "kg": 999.0, "wide": 1.0, "height": 0.95, "gap": 0.325, "side": 0.0, "left": &"griff", "right": &"griff", "lean": 0.1, "sway": 1.6, "bob": 1.5},
	{"id": &"kasten", "forms": ["kasten"], "most": 2, "kg": 45.0, "wide": 1.0, "height": 0.9, "gap": 0.24, "side": 0.0, "left": &"griff", "right": &"griff", "lean": 0.05, "sway": 1.0, "bob": 1.2},
	{"id": &"unterarme", "forms": ["sack"], "most": 2, "kg": 60.0, "wide": 1.0, "height": 1.04, "gap": 0.2, "side": 0.0, "left": &"unten", "right": &"unten", "lean": 0.08, "sway": 0.8, "bob": 1.4},
	{"id": &"locker", "forms": [], "most": 1, "kg": 7.0, "wide": 0.42, "height": 1.04, "gap": 0.32, "side": 0.12, "left": &"", "right": &"mitte", "lean": 0.0, "sway": 0.6, "bob": 0.7},
	{"id": &"seitlich", "forms": [], "most": 1, "kg": 13.0, "wide": 1.0, "height": 0.95, "gap": 0.24, "side": 0.0, "left": &"kante", "right": &"kante", "lean": 0.0, "sway": 0.8, "bob": 1.0},
	{"id": &"gestapelt", "forms": [], "most": 1, "kg": 21.0, "wide": 1.0, "height": 0.94, "gap": 0.22, "side": 0.0, "left": &"kante", "right": &"seite", "lean": 0.04, "sway": 1.0, "bob": 1.1},
	{"id": &"brust", "forms": [], "most": 999, "kg": 9999.0, "wide": 9.0, "height": 0.9, "gap": 0.19, "side": 0.0, "left": &"kante", "right": &"kante", "lean": 0.11, "sway": 1.8, "bob": 1.7},
]
## Höher (m über dem Boden) ragt die Ware nicht: Obstkisten hängen dafür tiefer, höchstens bis HOLD_LOWEST, und man greift eine
## höhere Lage. Regalware wird kleiner gezeigt (HoldPose.MOST_HIGH).
const HOLD_TOP := 1.5
const HOLD_LOWEST := 0.5
## Darf es eng werden, rückt die Haltung so schnell nach (1/s), etwa wenn eine Packung dazukommt.
const HOLD_EASE := 9.0
## Bücken: Unter dieser Höhe (m) geht man in die Knie, so weit bei Dingen am Boden und so schnell wieder hoch (1/s).
const STOOP_FROM := 0.75
const STOOP_MOST := 0.75
const STOOP_EASE := 7.0
## Rennen: so viel schneller, so viele Sekunden am Stück, so lange zum Verschnaufen.
const SPRINT := 1.4
const BREATH := 6.0
const RECOVER := 5.0
## Ducken: Höhe der Kapsel (m), Augen so viel tiefer im Ducken und im Rutschen, Anteil am Gehtempo, Dauer hinunter und hinauf (s).
const CROUCH_HEIGHT := 1.15
const CROUCH_EYE := 0.7
const SLIDE_EYE := 0.95
const CROUCH_PACE := 0.5
const CROUCH_TIME := 0.18
## So schnell folgen die Augen (1/s): sonst, und mit ruhigem Bild.
const EYE_EASE := Vector2(14.0, 8.0)
## Rutschen: Wer rennt und duckt, kommt mit SLIDE_RISE (m/s²) auf sein Renntempo mal SLIDE_PUSH, aber nie über SLIDE_MOST (m/s),
## das Höchsttempo des Fahrrads mit allen Ausbauten. Rennt man selbst schneller, bleibt es beim Renntempo.
## Den Schubs gibt es erst nach so viel Zeit am Boden wieder (SLIDE_FRESH, s). Davor rutscht man auch, nur ohne Gewinn.
const SLIDE_PUSH := 1.1
const SLIDE_RISE := 60.0
const SLIDE_MOST := 8.7
const SLIDE_FRESH := 1.5
## So stark bremst der Boden (m/s²), darunter (m/s) ist Schluss. Rund 4 m in 0,9 s.
const SLIDE_DRAG := 5.5
const SLIDE_END := 2.0
## In einer Lache bremst er nur so viel davon, höchstens so lange (s).
const SLIDE_WET := 0.3
const SLIDE_LONGEST := 2.5
## So stark lenkt man dabei (rad/s), und so lange dauert der Wechsel in die Haltung (s).
const SLIDE_STEER := 1.4
const SLIDE_TIME := 0.15
## So lange (s) gilt ein Druck auf Ducken noch, wenn man erst danach losrennt.
const SLIDE_EARLY := 0.3

# --- Fahrzeuge: Preis, Höchsttempo vor und zurück, Beschleunigung, Bremse; dazu wie stark sie ohne Gas
# ausrollen (coasting, klein = weit), wie weit und wie schnell sie einschlagen (Grad, Grad je Sekunde)
# und wie viel Querbeschleunigung sie halten (grip, klein = bei Tempo nur weite Kurven) ---

## Wie stark sich Fahrzeuge in Kurven zurücknehmen: 0 = gar nicht (weite Bögen wie früher), 0.5 = Zwischenstufe, 1 = voll.
const CURVE_SLOW := 1.0
## So viele Sekunden dauert es von geradeaus bis zur vollen Zurücknahme.
const CURVE_TIME := 0.5
## „curve“: So viel vom Höchsttempo bleibt bei vollem Einschlag und Vollgas; der Antrieb nimmt sich in Kurven selbst zurück.
const BICYCLE := {"forward": 6.4, "reverse": 0.9, "acceleration": 2.6, "braking": 6.0,
	"coasting": 0.55, "steer": 48.0, "steer_speed": 130.0, "grip": 4.6, "curve": 0.8}
const HAND_JACK := {"price": 500, "forward": 1.6, "reverse": 1.1, "acceleration": 2.6, "braking": 5.0,
	"coasting": 2.6, "steer": 84.0, "steer_speed": 70.0, "grip": 3.4, "curve": 1.0}
## Gehen an der Hand-Ameise. push und pull: Stand neben den Griffen, wenn man zur Gabel schaut und beide Hände nimmt oder mit
## einer Hand hinter sich zieht. pace: So schnell (m/s) holt man die Deichsel ein, ab close Meter greift man zu, tilt neigt sie
## (rad/s). look: Ab diesem Kosinus des Blicks dreht sich der Körper um, mit turn rad/s. body: Platz, den man dabei braucht.
## reach: kürzester und längster Abstand der Person vom Gelenk (m); dazwischen bewegt sie sich frei, darüber zieht sie, darunter
## schiebt sie. nimble: So viel flotter als das Gerät setzt sie an. guide: Wie kräftig die Gabel beim Schieben dorthin lenkt, wohin
## man geht, swaps: Ab diesem Winkel zur Deichsel zieht die andere Hand (rad), twists: So weit dreht sich der Körper höchstens aus
## ihr heraus, low: Steiler steht sie beim Ziehen nie (rad). beside: So dicht kommt man mit steiler Deichsel vor dem Gerät vorbei (m), squeezes: und so dicht, wenn es sonst nicht weitergeht, gives_up: Kommt man so lange
## nicht herum (s), schiebt man. grazes: So tief darf der Rollkopf
## beim Schwenken etwas berühren (m). sideways: Hängt das Gerät
## und will man wenigstens so weit zur Seite (0 bis 1), geht man um den Griff herum statt gegen den Zug an. begins und stays: ab welchem Kosinus zur Deichsel man schiebt und bis zu welchem zur Gabel es dabei bleibt. round: wie schnell man dafür um die Deichsel herumgeht, straight: Bis zu diesem Winkel (Bogenmaß) hilft das Andocken.
## figure: So viel Platz braucht die Figur ringsum (Halbmesser, m); aside: höchstens so weit rückt sie dafür zur Seite (m).
const HAND_WALK := {"push": Vector3(0, 0, -0.42), "pull": Vector3(-0.16, 0, -0.32), "pace": 2.8, "near_time": 1.5, "near_steer": 0.5, "near_room": 0.7, "grab": 0.3, "near_tilt": 0.8, "figure": 0.35, "aside": 0.75, "close": 0.45, "tilt": 3.5, "look": 0.25,
	"turn": 7.0, "body": Vector3(0.4, 1.6, 0.36), "reach": Vector2(1.18, 1.48), "nimble": 2.4, "guide": 1.8, "round": 1.1, "straight": 0.35, "swaps": 1.2, "twists": 0.4, "low": 1.24, "beside": 1.0, "squeezes": 0.72, "gives_up": 0.4, "grazes": 0.02, "sideways": 0.25, "begins": 0.6, "stays": 0.1}
## Haltung an der Deichsel nach den Referenzvideos (echte Hand-Ameisen, abgelesen auf etwa 10° genau). beside: So weit neben der
## Deichsel geht man beim Ziehen mit einer Hand (m), sidles: so schnell rückt man dorthin (m/s), hurries: so schnell höchstens das Personal (m/s), tight: so weit höchstens steht es beim Rangieren neben seinem Platz (m), gap: kleinster und größter Abstand der Körpermitte vom Griff, dann der größte mit beiden Händen vorn und hinter dem Rücken (m), lifts: So viel steiler (rad) hält man sie beim Handwechsel, lowest: Tiefer hält man sie nie (rad), outward: So stark führt es einen vom Griff weg nach außen (m), foresees: So weit schaut man voraus, ob neben der Deichsel Platz bleibt (m), raised: Steiler als das (rad) muss sie stehen, damit die zweite Hand dazukommt. backs: Erst geht man so weit
## rückwärts, mit beiden Händen und Blick zum Gerät (m), höchstens mit back_pace (m/s), slow: und immer, solange man langsamer geht (m/s). arms: So weit steht man dabei vom Griff
## entfernt (m). waits: So lange nach dem Anhalten (s) dreht man sich zum Gerät, steps_in: und geht so schnell (m/s) heran, bis man
## stands Meter vom Gelenk entfernt steht; der Griff liegt dann knapp über der Taille. turns: so weich (rad/s²) dreht man sich um, turn: höchstens so schnell (rad/s), settles: und so schnell geht die Haltung über (Anteil je s).
## tilt: So schnell heben und senken die Hände die Deichsel (rad/s). overlap: In der Mitte vor
## dem Griff halten beide Hände, wenn man die Seite wechselt (m), nach puts_up
## Sekunden mit dem Arm auf der falschen Seite. lowered: Erst wenn die Deichsel so weit gesunken ist (rad), dreht man sich um. joins: Ab diesem Winkel zum Griff greift die zweite Hand zu (rad). steep: Steiler wird die
## Deichsel in den Händen nie (rad), sonst läge der Griff über den Schultern; näher als close (m) am Gelenk führt man sie so vor der Brust.
## Abgeleitet, in den Videos nicht zu sehen: Rennen, schwere Last, Rampe, Fahrt unter die Palette, Zusammenstoß.
const HAND_POSE := {"beside": 0.35, "sidles": 0.7, "hurries": 1.6, "tight": 0.12, "gap": Vector4(0.32, 0.48, 0.44, 0.34), "lifts": 0.12, "lowest": 1.25, "outward": 0.05, "foresees": 0.6, "raised": 1.15, "backs": 0.7, "back_pace": 1.1, "slow": 0.6, "arms": 0.52, "waits": 0.5, "steps_in": 0.5, "stands": 1.32,
	"turns": 20.0, "turn": 3.4, "settles": 1.6, "tilt": 1.2, "overlap": 0.15, "joins": 0.8, "steep": 0.78, "lowered": 0.85, "close": 1.12, "puts_up": 0.3}
## Rennen mit der Hand-Ameise: so viel schneller als Gehen.
const HAND_RUN := 1.2
const PALLET_JACK := {"price": 1500, "forward": 3.6, "reverse": 2.2, "acceleration": 2.4, "braking": 5.0,
	"coasting": 2.1, "steer": 78.0, "steer_speed": 170.0, "grip": 3.4, "curve": 0.65}
## Lange Ameise: trägt zwei Paletten und liegt in allem zwischen Ameise und BT. Die Schere hebt bis TWIN_LIFT Meter.
const TWIN_JACK := {"price": 3500, "forward": 4.3, "reverse": 2.6, "acceleration": 1.9, "braking": 4.2,
	"coasting": 2.1, "steer": 78.0, "steer_speed": 140.0, "grip": 3.4, "curve": 0.62}
const TWIN_LIFT := 0.8
## BT mit Quersitz: schwerer und ruhiger als die Ameise, trägt drei Paletten. Freigabe und Kachel: Planner.ITEMS.
const LONG_JACK := {"price": 6000, "forward": 5.0, "reverse": 3.0, "acceleration": 1.5, "braking": 3.4,
	"coasting": 2.1, "steer": 78.0, "steer_speed": 100.0, "grip": 3.4, "curve": 0.6}
const FORKLIFT := {"price": 4000, "forward": 4.4, "reverse": 3.4, "acceleration": 1.9, "braking": 4.6,
	"coasting": 1.3, "steer": 70.0, "steer_speed": 125.0, "grip": 2.9, "curve": 0.58}
## Der Einlagerer (Stower). speed in m/s, turn in Grad je Sekunde, beide ohne Ausbauten. rest: Sekunden zwischen zwei Paletten.
## patience: So lange wartet er vor einem Hindernis. keep_off: So nah an der Palette steht man, wenn man sie selbst nehmen will.
## around: So weit neben dem Wareneingang (m) holt er auch, was jemand verschoben hat.
## So viel Luft (m) lassen Stapler seitlich und nach vorn zu jedem, der zu Fuß ist. Sonst warten sie.
const STOWER_KEEPS := 0.7
const STOWER := {"speed": 2.2, "turn": 100.0, "rest": 1.5, "patience": 4.0, "keep_off": 2.2, "around": 5.0}
## Anteil vom Tempo mit ganz gehobener Gabel; was die Ladung ausmacht, steht unter LOAD_*.
const RAISED_PACE := 0.45
## Die Handbremse greift so viel stärker, das Lenkrad geht so viel schneller zurück als hinein.
const HARD_BRAKE := 1.5
const STEER_BACK := 1.35
## So lange (s) braucht das Lenkrad bis zu seinem vollen Lenktempo und wieder heraus: klein = zackig, groß = weich.
const STEER_SOFT := 0.07
## Fahrschalter unter dem Daumen: Wege von der Mitte bis zum Anschlag je Sekunde beim Drücken und beim Zurückfedern (Tastatur;
## Trigger und Stick geben den Winkel direkt vor), und wie weit er dabei sichtbar dreht.
const THUMB_PUSH := 6.0
const THUMB_BACK := 9.0
const THUMB_TURN := deg_to_rad(34.0)
## So schnell (s) geht der linke Daumen zur Taste für Gabel oder Hupe, und so lange (s) bleibt er mindestens darauf.
const THUMB_TIME := 0.13
const THUMB_STAY := 0.3
## So viel von der Drehung der Griffe machen die Schultern mit, und wie weit höchstens (rad).
const BODY_TURNS := 0.7
const BODY_TURN_MOST := deg_to_rad(24.0)
## Dabei beugt er sich so viel vor, bezogen auf die Drehung.
const BODY_BOWS := 0.4
## Umdrehungen der Lenkkurbel von geradeaus bis zum Anschlag, am BT und am Gabelstapler.
const CRANK_TURNS := 1.25
## So weit gehen Pedale und Gabelhebel (rad).
const PEDAL_DOWN := deg_to_rad(21.0)
const LEVER_TILT := deg_to_rad(16.0)
## Helligkeit der Leuchte im Fußraum des BT.
const FOOT_LIGHT := 0.7
## Wie weit die Handrücken am Lenkgriff nach oben gedreht sind (0 = genau nach außen), und welcher Anteil vom Einschlag
## des Antriebsrads am Griff zu sehen ist.
const HAND_TILT := 0.85
const TILLER_TURN := 1.3
## So lange (s) braucht eine Hand zum Umgreifen, und so weit (m) öffnet sie sich dabei.
const REGRIP_TIME := 0.24
const REGRIP_OPEN := 0.035
## Handgelenk, gilt für jede Hand jeder Figur (WorkerRig._place_hand). Härteste Grenzen (rad): Beugen und Strecken, zur
## Daumenseite, zur Kleinfingerseite. Verdreht wird nie das Gelenk, sondern der Unterarm.
const WRIST_BEND := deg_to_rad(60.0)
const WRIST_THUMB := deg_to_rad(20.0)
const WRIST_LITTLE := deg_to_rad(30.0)
## Ab hier weicht die Hand schon am Griff aus: rollt um das Rohr und liegt schräger darauf, höchstens so weit.
const WRIST_FREE := Vector2(0.35, 0.15)
const WRIST_ROLL := Vector2(1.3, 0.5)
## So schnell (Bogenmaß je Sekunde) drehen sich Ellbogen, Unterarm und Handgelenk höchstens, und so weit ein Unterarm insgesamt.
const ARM_TURNS := 6.0
const ARM_TWISTS := 3.6
## So schnell greift eine Hand zu und lässt los (Anteil je Sekunde).
const HAND_REACHES := 3.0
## So schnell drehen sich Oberarm, Unterarm und Hand dabei höchstens (Bogenmaß je s).
const ARM_SWEEPS := 12.0
## Hält die Hand schon fest, gilt so viel mal mehr, damit sie nicht vom Griff rutscht.
const ARM_HOLDS := 2.5
## So stark (m) zieht es den Ellbogen nach unten außen, weg vom Körper, statt in Verlängerung der Hand.
const ELBOW_OUT := 0.1
## So viel Abstand hält er vom Oberkörper: 1 = berührt ihn.
const ELBOW_ROOM := 1.35
## So viel (m) fehlt einem Arm am Griff immer bis ganz gestreckt; so weit davor beginnt die Schulter nachzugeben.
const ARM_SLACK := 0.015
const SHOULDER_SOFT := 0.04
## Hängt der Arm nach hinten, etwa beim Ziehen, zeigt der Ellbogen immer hierhin: x nach außen, z nach hinten. Ganz gilt das,
## wenn die Hand so weit (Anteil des Wegs von der Schulter) hinter der Schulter ist wie y, ab x beginnt es.
const ELBOW_BEHIND := Vector3(0.8, 0.0, -0.6)
const ELBOW_BACK := Vector2(-0.25, 0.1)
## So weit zeigt der Ellbogen mindestens nach außen (Anteil seiner Richtung).
const ELBOW_LEAST := 0.45
## Anteil der Drehung des Unterarms, den der Oberarm übernimmt, damit der Ärmel sich nicht einschnürt.
const ARM_SHARE := 0.4
## Scheuersaugmaschine: schwerfällig. Wendekreis über den Einschlag (Grad), Saugbreite und Tank in m und l.
## Ladung: ab so viel Kilo ist sie voll zu spüren, und was dann vom leeren Fahrzeug übrig bleibt.
const LOAD_FULL := 450.0
const LOAD_CRATE := 12.0
const LOAD_SPEED := Vector2(0.96, 0.8)
const LOAD_START := 0.7
const LOAD_BRAKE := 0.68
const LOAD_GRIP := 0.85
const SCRUBBER := {"forward": 1.7, "reverse": 0.9, "acceleration": 1.0, "braking": 2.6, "steer": 34.0, "breadth": 0.95, "tank": 60.0,
		"use": 0.03, "drain": 25.0}
## So viel Halt nimmt die rutschigste Flüssigkeit Fahrzeugen beim Bremsen und Lenken; 0 schaltet es ab.
const SPILL_SLIP := 0.45
## Umweg, den das Personal um eine Lache in Kauf nimmt: ein nasses Feld zählt so viel wie so viele trockene.
const SPILL_DETOUR := 8.0
## So viel Hallenschmutz kommt in einer Minute zurück (Anteil), nachdem gewischt wurde.
const DIRT_RETURNS := 0.02
## So schnell heben und senken die Gabeln.
const FORK_SPEED := 0.75
## Stapler: höchster Hub (m) und so viel Luft bleibt darüber bis unters Dach, für eine volle Palette.
const FORK_TOP := 9.5
const FORK_AIR := 2.3
## Auf langen Hüben wird die Gabel des Staplers schneller: Endtempo (m/s), Anlauf (m/s²), erst nach so viel Sekunden Taste.
## Kurz vor der gewählten Ebene bremst sie wieder ab: höchstens Restweg mal FORK_EASE, nie langsamer als FORK_SPEED.
const FORK_FAST := 1.8
const FORK_GAIN := 1.6
const FORK_FINE := 0.5
const FORK_EASE := 2.4

# --- Ausbauten ---

## Bereiche des Ausbaubaums, in dieser Reihenfolge. words: Suchwörter deutsch und englisch, sie werden nie angezeigt.
const AREAS := {
	&"team": {"name": "Team", "words": "personal leute kollegen staff crew people"},
	&"geschaeft": {"name": "Geschäft", "words": "geld verdienst business money"},
	&"halle": {"name": "Halle", "words": "gebäude lager building warehouse"},
	&"mobil": {"name": "Mobilität", "words": "laufen gehen fuß rad mobility walk foot"},
	&"ameise": {"name": "Ameise", "words": "hubwagen fahrzeug pallet jack vehicle"},
	&"stapler": {"name": "Stapler", "words": "gabelstapler fahrzeug forklift vehicle"},
	&"bt": {"name": "BT", "words": "quersitz niederhubwagen fahrzeug drei paletten rider truck vehicle"},
}
# --- Bereiche der Halle, Rollen und Löhne ---

## Bereiche, die durch Investitionen dazukommen. Lage und Maße stehen in Areas. Gekauft wie ein Ausbau (game.buy_upgrade),
## „Sonstige ab“ gehört zu Gang 1. Gleiche Felder wie UPGRADES, aber nicht im Ausbaubaum, sondern im Hallenplan.
const ZONES := {
	&"gang": {"name": "Gang", "base": 400, "growth": 20.0, "max": 2, "level": 1, "levels": [1, 9]},
	&"obst": {"name": "Obst", "base": 1800, "growth": 1.0, "max": 1, "level": 3, "needs": {&"gang": 1}},
	&"ladestation": {"name": "Ladestation", "base": 1200, "growth": 4.0, "max": 3, "level": 4},
	&"presse": {"name": "Pappresse", "base": 4000, "growth": 1.0, "max": 1, "level": 6},
	&"aktuell": {"name": "Aktuell", "base": 6000, "growth": 1.0, "max": 1, "level": 8, "needs": {&"obst": 1}},
	&"kuehle": {"name": "Kühle", "base": 14000, "growth": 3.0, "max": 3, "level": 11, "needs": {&"gang": 2}},
	&"rolltor": {"name": "Rolltor", "base": 14000, "growth": 1.0, "max": 1, "level": 12, "needs": {&"kuehle": 1}},
}
## Kühlware bringt so viel mal Verkaufspreis. Dafür ist der Kühlbereich-Spezialist der teuerste.
const COOL_PAY := 1.8
## Kühlware je Ausbaustufe der Kühle. Sie steht nicht in GOODS_LEVELS: Ohne Kühle gibt es sie nicht.
## Weitere nennt ihre Ausbaustufe selbst (scripts/goods/, „cool“).
const COOL_GOODS: Array[Array] = [[&"frischmilch", &"butter", &"kaese"], [&"joghurt", &"tiefkuehlpizza"], [&"eis"]]
## Dieser Teil der Regalaufträge ist reine Kühlware, sobald es die Kühle gibt, und so gemischt.
const COOL_SHARE := 0.3
const COOL_STAGE := {"kinds": Vector2i(2, 3), "shapes": 1, "same": 6}
## Aktionsware: Mit dem Bereich „Aktuell“ zahlt die heute gefragte Ware so viel mehr Zuschlag.
const PROMO_PAY := 1.6
## Die Pappresse macht aus dem Karton jeder leeren Palette so viel Anteil am üblichen Verdienst eines Auftrags zu Geld.
const PRESS_PAY := 0.06
## „Ladung sichern“: so viel mehr Querkraft hält ein Stapel je Stufe aus, auf jedem Gerät.
const HOLD_STEP := 0.12
## Mit dem Rolltor hält der BT nicht mehr an: So viel schneller sind seine Fahrten.
const GATE_PACE := 1.3

## Rollen fürs Personal. base, growth, max, level: Einstellung wie bei einem Ausbau, je Rolle für sich gezählt.
## share: Lohn je Arbeitstag als Anteil dessen, was eine Kraft mit Ameise bei voller Auslastung am Tag einbringt. So bleibt der
## Lohn über das ganze Spiel gleich spürbar und nie ein Festbetrag, der am Anfang erdrückt und später egal ist.
## pace: Tempo beim Kommissionieren gegenüber der Ameise, pallets: Paletten auf einmal.
## „personal“ ist der Kommissionierer mit Ameise: So heißt er in alten Spielständen.
const ROLES := {
	&"kommi_hand": {"name": "Kommissionierer · Hand-Ameise", "base": 400, "growth": 1.7, "max": 4, "level": 2, "share": 0.10, "pace": 0.6, "pallets": 1},
	&"personal": {"name": "Kommissionierer · Ameise", "base": 900, "growth": 1.75, "max": 8, "level": 3, "share": 0.20, "pace": 1.0, "pallets": 1},
	&"kommi_doppel": {"name": "Kommissionierer · Lange Ameise", "base": 6000, "growth": 1.7, "max": 6, "level": 8, "share": 0.32, "pace": 1.6, "pallets": 2},
	&"fahrer_stapler": {"name": "Gabelstaplerfahrer", "base": 2200, "growth": 1.8, "max": 4, "level": 5, "share": 0.18, "pace": 0.0, "pallets": 1},
	&"fahrer_bt": {"name": "BT-Fahrer", "base": 3500, "growth": 1.8, "max": 4, "level": 6, "needs": {&"gang": 1}, "share": 0.18, "pace": 0.0, "pallets": 3},
	&"kuehl_profi": {"name": "Kühlbereich-Spezialist", "base": 20000, "growth": 2.0, "max": 4, "level": 11, "needs": {&"kuehle": 1}, "share": 0.40, "pace": 1.0, "pallets": 1},
}
## Wie viele Kommissionierer mit Ameise jede Stelle der Kette versorgen kann. self: was der Spieler nebenher schafft, solange
## niemand dafür da ist. Die knappste Stelle bestimmt den Durchsatz, und jede ist einmal die knappste.
const CHAIN := {
	&"stapler": {"self": 2.0, &"fahrer_stapler": 3.0},
	&"bt": {"self": 2.0, &"fahrer_bt": 4.0, &"rolltor": 2.0},
	&"platz": {"self": 1.0, &"gang": 5.0, &"obst": 2.0, &"aktuell": 2.0},
}
## Einteilung des Personals (Staffing): je Rolle, wie die Oberfläche sie nennt, ihr Gerät und was sie übernehmen kann.
## Die Reihenfolge der Aufgaben ist der Vorrang: Wer keine feste Aufgabe hat, macht zuerst die erste.
const STAFF := {
	&"kommi_hand": {"role": &"kommissionierer", "device": &"hand", "tasks": [&"packen"]},
	&"personal": {"role": &"kommissionierer", "device": &"bt", "tasks": [&"packen"]},
	&"kommi_doppel": {"role": &"kommissionierer", "device": &"lange_ameise", "tasks": [&"packen"]},
	&"fahrer_stapler": {"role": &"stapler", "device": &"stapler", "tasks": [&"nachstellen", &"einlagern"]},
	&"fahrer_bt": {"role": &"bt", "device": &"langer_bt", "tasks": [&"annahme", &"verladen"]},
	&"kuehl_profi": {"role": &"kuehle", "device": &"bt", "tasks": [&"packen"]},
}
## Geräte fürs Personal, einzeln gekauft: rund die Hälfte der ersten Einstellung. Wer eingestellt wird, bringt seines mit.
## So viel kostet es, wenn bei einem Wechsel, der sonst nichts kostet, nur das Gerät fehlt.
const STAFF_GEAR := {&"hand": 200, &"bt": 450, &"lange_ameise": 3000, &"langer_bt": 1750, &"stapler": 1100}
## Umteilen in eine teurere Rolle kostet einmalig den Aufpreis zur direkten Einstellung, Gerät inklusive
## (Staffing.price_to, Progress.switch_price). false: Umteilen kostet nie etwas, nur ein fehlendes Gerät wird gekauft.
const STAFF_SWITCH_PAYS := true
## Tempo eines Packers, dem das Gerät fehlt, gegenüber dem Kommissionierer mit Ameise.
const STAFF_ON_FOOT := 0.4

## Der Lohn nimmt höchstens diesen Teil der Kasse. Der Rest ist erlassen: keine Schulden, niemand kündigt, keine Sackgasse.
const WAGES_MOST := 0.2

# --- Warenfluss: Kette, Phasen und Engpass (scripts/game/flow.gd) ---

## Phasen des Spiels. Eine Phase ist erreicht, sobald die davor erreicht ist und eine ihrer Investitionen gekauft wurde:
## Ausbau, Bereich oder Rolle mit der nötigen Anzahl. Sie geht nie zurück. Erst ab Phase 2 gilt die Kette mit
## Greifplatz unten und Reserve oben, ab Phase 3 stellt das Personal am Versandstellplatz ab.
const PHASES := [
	{"name": "Tutorial", "needs": {}},
	{"name": "Gang 1", "needs": {&"gang": 1}},
	{"name": "Erste Mitarbeiter", "needs": {&"kommi_hand": 1, &"personal": 1, &"kommi_doppel": 1, &"fahrer_stapler": 1, &"fahrer_bt": 1}},
	{"name": "Lagerwachstum", "needs": {&"gang": 2, &"obst": 1, &"aktuell": 1, &"kuehle": 1}},
	{"name": "Automatisierung", "needs": {&"leitstand": 1}},
]
## So lange muss an einer Station etwas warten, bevor sie als Engpass gilt (s).
const FLOW_WAIT := 20.0
## So lange muss ein neuer Engpass bestehen, bevor er gemeldet wird (s). Ein gelöster verschwindet doppelt so träge.
const FLOW_SETTLE := 4.0
## Fahrer, die noch niemand mit Körper fährt: Zeit fürs Aufnehmen und Absetzen je Palette (s) ...
const FLOW_HANDLING := {&"annahme": 8.0, &"einlagern": 14.0, &"nachstellen": 12.0, &"verladen": 8.0}
## ... und ihr Tempo auf dem Weg hin und zurück (m/s). Der BT nimmt drei Paletten je Fahrt, siehe ROLES.
const FLOW_SPEED := {&"stapler": 2.2, &"bt": 2.6}
## Ab Phase 5 stellt die Nachschubsteuerung schon nach, wenn unten weniger als dieser Teil einer Palette liegt.
const FLOW_AHEAD := 0.5
## Leere Paletten am Stapel zu Beginn.
const EMPTIES := 20

## Ein Ausbau kostet base * growth^Stufe und wird ab der Lagerstufe `level` angeboten.
## needs: Vorgänger und ihre nötige Stufe, alle müssen erfüllt sein; am ersten hängt er im Baum.
## rival: Entweder-oder. Wer das eine hat, bekommt das andere erst am nächsten Standort. Steht bei beiden.
## Mit RIVALS = false gilt kein Entweder-oder mehr, und beide sind zu haben.
## Neue Knoten müssen spürbar sein: lieber drei große Schritte als zehn kleine.
const RIVALS := true
const UPGRADES := {
	# Team
	&"personal": {"name": "Kommissionierer", "area": &"team", "base": 900, "growth": 1.75, "max": 8, "level": 3,
			"words": "einstellen leute mitarbeiter hire staff picker"},
	&"schulung": {"name": "Schulung", "area": &"team", "base": 800, "growth": 1.65, "max": 12, "level": 4, "needs": {&"personal": 1},
			"words": "lernen schneller personal training faster staff"},
	&"einkaeufer": {"name": "Einkäufer", "area": &"team", "base": 2500, "growth": 1.0, "max": 1, "level": 5,
			"words": "bestellen ware automatisch buyer order goods automatic"},
	&"ansporn": {"name": "Teamgeist", "area": &"team", "base": 700, "growth": 2.5, "max": 2, "level": 9, "needs": {&"personal": 1},
			"words": "anspornen motivation schneller cheer boost spirit"},
	# Geschäft
	&"vertraege": {"name": "Bessere Verträge", "area": &"geschaeft", "base": 220, "growth": 1.45, "max": 30, "level": 1,
			"words": "erlös geld preis contracts money pay"},
	&"auftraege": {"name": "Mehr Kunden", "area": &"geschaeft", "base": 300, "growth": 1.55, "max": 10, "level": 2, "needs": {&"vertraege": 1},
			"words": "aufträge bestellungen orders customers"},
	&"einkauf": {"name": "Mengenrabatt", "area": &"geschaeft", "base": 500, "growth": 1.6, "max": 10, "level": 3, "needs": {&"vertraege": 1},
			"words": "einkauf billiger ware sparen discount cheaper goods buy"},
	&"serie": {"name": "Guter Lauf", "area": &"geschaeft", "base": 600, "growth": 2.0, "max": 3, "level": 8, "needs": {&"vertraege": 2},
			"words": "serie bonus länger streak combo longer"},
	# Halle
	&"tor": {"name": "Express-Tor", "area": &"halle", "base": 2500, "growth": 1.0, "max": 1, "level": 4,
			"words": "wa 3 ausgang verladen gate dock door"},
	&"fluegel": {"name": "Zweite Halle", "area": &"halle", "base": 12000, "growth": 1.9, "max": 5, "level": 12, "needs": {&"tor": 1},
			"words": "anbau geld nebenbei wing building income"},
	&"solar": {"name": "Solardach", "area": &"halle", "base": 20000, "growth": 1.9, "max": 10, "level": 16, "needs": {&"tor": 1},
			"words": "strom dach geld nebenbei solar roof power income"},
	&"bahn": {"name": "Förderbahn", "area": &"halle", "base": 60000, "growth": 1.25, "max": 20, "level": 20, "needs": {&"tor": 1, &"einkaeufer": 1},
			"words": "band kisten decke geld nebenbei conveyor belt crates income"},
	# Mobilität
	&"schuhe": {"name": "Leichte Schuhe", "area": &"mobil", "base": 180, "growth": 1.55, "max": 8, "level": 1,
			"words": "gehen laufen tempo schneller shoes walk speed faster"},
	&"tragen": {"name": "Tragegurt", "area": &"mobil", "base": 400, "growth": 2.6, "max": 3, "level": 2,
			"words": "kisten gehen schneller last carry crates walk faster load"},
	&"sprint": {"name": "Sprinter", "area": &"mobil", "base": 500, "growth": 2.5, "max": 2, "level": 7, "needs": {&"schuhe": 2}, "rival": &"ausdauer",
			"words": "rennen schneller tempo run sprint fast"},
	&"ausdauer": {"name": "Langer Atem", "area": &"mobil", "base": 500, "growth": 2.5, "max": 2, "level": 7, "needs": {&"schuhe": 2}, "rival": &"sprint",
			"words": "ausdauer rennen länger luft stamina breath run longer"},
	&"rad_tempo": {"name": "Schnelles Rad", "area": &"mobil", "base": 250, "growth": 2.0, "max": 3, "level": 5, "needs": {&"schuhe": 1},
			"words": "fahrrad e-bike tempo schneller bike bicycle speed fast"},
	&"rutschen": {"name": "Weiter rutschen", "area": &"mobil", "base": 400, "growth": 2.5, "max": 2, "level": 8, "needs": {&"schuhe": 1},
			"words": "rutschen ducken gleiten slide crouch glide"},
	&"griff": {"name": "Flinke Hände", "area": &"mobil", "base": 400, "growth": 2.0, "max": 3, "level": 6, "needs": {&"tragen": 1},
			"words": "packen greifen reichweite weiter kisten hands grab pack reach"},
	# Ameise
	&"ameise_tempo": {"name": "Flotte Ameise", "area": &"ameise", "base": 600, "growth": 2.0, "max": 3, "level": 4,
			"words": "motor tempo schneller fahren antrieb speed fast drive engine"},
	&"ameise_hub": {"name": "Schneller Hub", "area": &"ameise", "base": 500, "growth": 2.0, "max": 3, "level": 6, "needs": {&"ameise_tempo": 1},
			"words": "heben senken gabel hydraulik lift fork hydraulics"},
	&"leitstand": {"name": "Leitstand", "area": &"team", "base": 14000, "growth": 1.0, "max": 1, "level": 13, "needs": {&"einkaeufer": 1},
			"words": "automatisierung automatik nachschub anfordern stapler control room automation refill"},
	&"sichern": {"name": "Ladung sichern", "area": &"team", "base": 2500, "growth": 2.5, "max": 3, "level": 9, "needs": {&"schulung": 1},
			"words": "gurt spannen folie halt kippen rutschen secure load strap wrap"},
	# Bequemlichkeit, kein Zeitgewinn: Gemessen dauert ein Auftrag mit Stufe 1 und 3 so lang wie ohne, man steigt nur seltener auf.
	# Darum je Stufe etwa zweieinhalb Minuten Einkommen, so viel wie Schuhe oder Antrieb.
	&"ruf": {"name": "Ameise auf Ruf", "area": &"ameise", "base": 1200, "growth": 1.0, "max": 3, "level": 7, "needs": {&"ameise_tempo": 1},
			"prices": [1200, 5000, 25000], "levels": [7, 12, 17], "words": "rufen kommt von allein folgen call summon follow"},
	&"ameise_antritt": {"name": "Starker Antritt", "area": &"ameise", "base": 1200, "growth": 2.5, "max": 2, "level": 10, "needs": {&"ameise_tempo": 2},
			"rival": &"ameise_kurve", "words": "beschleunigen bremsen anfahren acceleration brake start"},
	&"ameise_kurve": {"name": "Enge Kurven", "area": &"ameise", "base": 1200, "growth": 2.5, "max": 2, "level": 10, "needs": {&"ameise_tempo": 2},
			"rival": &"ameise_antritt", "words": "wendekreis lenken wendig turning circle steer nimble"},
	# Stapler
	&"stapler_tempo": {"name": "Flotter Stapler", "area": &"stapler", "base": 600, "growth": 2.0, "max": 3, "level": 6,
			"words": "motor tempo schneller fahren antrieb speed fast drive engine"},
	&"stapler_hub": {"name": "Staplerhub", "area": &"stapler", "base": 500, "growth": 2.0, "max": 3, "level": 7,
			"words": "heben senken gabel hydraulik mast lift fork hydraulics"},
	&"stapler_last": {"name": "Ruhige Last", "area": &"stapler", "base": 1500, "growth": 2.5, "max": 2, "level": 11, "needs": {&"stapler_tempo": 2},
			"rival": &"stapler_kurve", "words": "schwer beladen palette heavy load loaded"},
	&"stapler_kurve": {"name": "Enge Wendung", "area": &"stapler", "base": 1500, "growth": 2.5, "max": 2, "level": 11, "needs": {&"stapler_tempo": 2},
			"rival": &"stapler_last", "words": "kurven wendekreis lenken turning circle steer nimble"},
	# BT
	&"bt_tempo": {"name": "Flotter BT", "area": &"bt", "base": 1200, "growth": 2.0, "max": 3, "level": 10,
			"words": "motor tempo schneller fahren antrieb speed fast drive engine"},
	&"bt_hub": {"name": "BT-Hub", "area": &"bt", "base": 1000, "growth": 2.0, "max": 3, "level": 12,
			"words": "heben senken gabel hydraulik lift fork hydraulics"},
	&"bt_zug": {"name": "Zugkraft", "area": &"bt", "base": 2500, "growth": 2.5, "max": 2, "level": 14, "needs": {&"bt_tempo": 1},
			"rival": &"bt_bremse", "words": "beschleunigen anfahren beladen drei paletten torque pull heavy load"},
	&"bt_bremse": {"name": "Starke Bremse", "area": &"bt", "base": 2500, "growth": 2.5, "max": 2, "level": 14, "needs": {&"bt_tempo": 1},
			"rival": &"bt_zug", "words": "bremsen anhalten kürzer brake stop shorter"},
}
## So hießen Ausbauten früher, als eine Stufe für alle Fahrzeuge galt: [neue Ausbauten, alte Stufen je neuer].
## Progress.from_save rechnet um und rundet auf, damit nichts schwächer wird.
const OLD_UPGRADES := {
	&"antrieb": [[&"ameise_tempo", &"stapler_tempo", &"bt_tempo", &"rad_tempo"], 2.0],
	&"hydraulik": [[&"ameise_hub", &"stapler_hub", &"bt_hub"], 2.0],
	&"einlagerer": [[&"fahrer_stapler"], 1.0],
}
## Was jede Stufe eines Ausbaus bringt. Die ersten drei wirken mit jeder Stufe als Faktor auf das
## Ergebnis der vorigen, die übrigen zählen einfach zusammen.
const CONTRACT_STEP := 1.12
const INTERVAL_STEP := 0.8
const TRAINING_STEP := 0.9
const WALK_STEP := 0.07
const DRIVE_STEP := 0.12
const FORK_STEP := 0.4
## Antritt (Beschleunigung) und Bremse der Ameise, Bremse des BT.
const START_STEP := 0.35
const BRAKE_STEP := 0.25
const BT_BRAKE_STEP := 0.4
## Enge Kurven: mehr Halt, und so viel weniger bremst der volle Einschlag.
const GRIP_STEP := 0.25
const CURVE_STEP := 0.35
## Ruhige Last und Zugkraft: So viel weniger ist schwere Ladung zu spüren. Mit zwei Stufen fährt es sich fast wie leer.
const LOAD_EASE := 0.4
## Rennen: so viel schneller, oder so viel länger am Stück.
const SPRINT_STEP := 0.2
const BREATH_STEP := 0.6
## Weiter rutschen: so viel weiter.
const SLIDE_STEP := 0.4
## Flinke Hände: so viele Meter weiter reicht man beim Nehmen und Ablegen.
const ARM_STEP := 0.4
## Teamgeist: so viele Sekunden länger hält Anspornen. Guter Lauf: so viele Sekunden länger hält die Serie.
const BOOST_STEP := 15.0
const STREAK_LONGER := 40.0
const DISCOUNT_STEP := 0.04
## Geld ohne Aufträge, Euro je Sekunde und Stufe.
const WING_INCOME := 2.0
const SOLAR_INCOME := 1.5
const BELT_INCOME := 2.0

# --- Ameise auf Ruf, je Stufe ---

## So weit weg hört er den Ruf (m), und so schnell kommt er, als Anteil des Höchsttempos. Selbst fahren bleibt schneller.
const CALL_REACH: Array[float] = [30.0, 400.0, 400.0]
const CALL_PACE: Array[float] = [0.6, 0.85, 0.9]
## So weit neben einem hält die Palette (m).
const CALL_BESIDE := 1.45
## So viele Meter Umweg ist es ihm je Längsseite wert, dass man zum Packen herankommt und kein Regal davor steht.
const CALL_SIDES := 3.0
## Kam er beim Mitfahren nicht durch, wartet er so lange (s), bis er es wieder versucht.
const CALL_REST := 8.0
## Letzte Stufe: Erst wenn man so weit von der Palette weg ist (m), und das so lange (s), fährt er nach.
const CALL_FOLLOW := 4.5
## Fährt er zur nächsten Ware voraus, stellt er sich schon ab diesem Abstand (m) um: Jeder Griff wird kürzer.
const CALL_CLOSE := 2.6
const CALL_PATIENCE := 0.4
## Querbeschleunigung in Kurven (m/s²): wenig, damit kein guter Stapel kippt. Läuft man so weit weiter (m), sucht er neu.
const CALL_LEAN := 1.2
## So kräftig bremst er vor einem Halt (m/s²).
const CALL_BRAKE := 1.3
const CALL_AGAIN := 2.5
## So oft sucht er einen anderen Weg, bevor er stehen bleibt.
const CALL_TRIES := 4

# --- Personal ---

## Sekunden je Auftrag für jemanden ohne Schulung.
const WORK_TIME := 80.0
## Gehtempo ohne Eile (m/s), mit Ware in der Hand der Anteil davon, und um so viel geht jeder anders als der andere.
const CREW_WALK := 1.45
const CREW_LADEN := 0.9
const CREW_OWN_PACE := 0.07
## Schneller geht im Team niemand (m/s).
const CREW_HURRY := 2.3
## So kommt man in Gang (m/s²), und so schnell dreht man sich höchstens (rad/s).
const CREW_START := 4.0
const CREW_TURN := 4.2
## Schneller (rad/s) dreht sich auch beim flottesten Packen niemand, sonst wirkt es ruckartig. CrewWatch meldet ab 7.
const CREW_TURN_MOST := 6.0
## Halbe Breite des Körpers beim Gehen (Meter), und ab diesem Abstand zur Ecke geht es schon in den nächsten Abschnitt.
const CREW_BODY := 0.23
const CREW_CORNER := 0.5
## Fahrzeuge: ab dieser Entfernung im Blick (Meter), so viel Abstand hält man, so schnell springt man weg (m/s, m/s²).
const CREW_SEES := 6.0
const CREW_CLEARANCE := 0.3
const CREW_DODGE := 3.0
const CREW_DODGE_START := 14.0
## Umwege: So viel länger zählt ein Meter neben Regal oder Wand und einer dort, wo etwas im Weg steht.
const CREW_WALL_DETOUR := 1.8
const CREW_BLOCK_DETOUR := 40.0
## So viel länger als die Luftlinie ist ein Weg im Schnitt.
const CREW_DETOUR := 1.25
## So oft sucht man einen anderen Weg, bevor man sich mit dem Platz begnügt.
const CREW_TRIES := 4
## Kommt man der Ware so viele Sekunden nicht näher, gibt man sie frei und plant neu.
const CREW_GIVES_UP := 20.0
## Sekunden für hinlangen, anheben, absetzen, loslassen, nach Grip.Phase.
const CREW_GRIP: Array[float] = [1.0, 0.45, 0.55, 0.6, 0.25]
## So lange (s) braucht das Personal je Obstkiste, wenn die Palette daneben steht. Danach richten sich Handgriffe und Drehen.
const CREW_CRATE := 2.0
## So lange (s) dauerte dasselbe, bevor Greifen und Drehen ineinander übergingen, gemessen.
const CREW_CRATE_EASY := 3.5
## Ab so viel vom Anheben dreht man sich bei Obst schon weiter, und bis zu diesem Winkel (rad) setzt man schon an.
const CREW_TURNS_ON := 0.45
const CREW_LEANS_IN := 0.8
## Schneller (m/s) schwingt niemand eine Kiste vom Stapel in den Arm oder zurück.
const CREW_CRATE_PACE := 5.0
## So weit auseinander (m) greifen die Hände höchstens.
const CREW_SPAN := 0.62
## So nah (m) tritt man an eine Palette heran, von ihrem Rand.
const CREW_BESIDE := 0.36
## Bis zu dieser Höhe (m) nimmt man Ware von Hand, darüber braucht es den Stapler.
const CREW_REACH := 0.5
## Geübte gehen höchstens so viel schneller.
const CREW_BRISK := 1.25
## Ab so viel Zeit auf einmal (s) wird vorgespult statt gegangen.
const CREW_SKIPS := 1.0
## Unter dieser Nummer melden sich BT-Fahrer bei der Kette (Flow), damit sie niemand mit Packern verwechselt.
const HAULER_NUMBER := 1000
## So schnell geht das Personal beim Wenden um die Deichsel (m/s).
const CREW_AT_THE_DRAWBAR := 1.6
## So schnell kommt sie heran, wenn es eng wird (Anteil je Sekunde), und so schnell schwenkt sie die Deichsel (Bogenmaß je Sekunde).
const CREW_CLOSES_IN := 2.0
const CREW_STEERS := 1.0
## So lange (s) darf jemand mitten in der Arbeit nicht vorankommen, dann setzt er neu an.
const CREW_STALLS := 25.0
## So lange (s) darf ein Packer nichts auf seine Palette bringen und der Ware nicht näher kommen, obwohl sie da ist. Dann
## plant er neu: erst ein anderer Halteplatz, dann zu Fuß.
const CREW_REPLANS := 45.0
## So lange (s) darf ein BT-Fahrer seinem Ziel nicht näher kommen. Dann setzt er neu an, beim zweiten Mal bringt er die Palette
## zurück und nimmt eine andere.
const HAULER_REPLANS := 30.0
## So viele Paletten holt er höchstens auf einmal aus dem Wareneingang, solange fertige Aufträge auf ihn warten.
const HAULER_HURRIES := 2
## Und so oft fährt er dafür, bevor der nächste fertige Auftrag drankommt.
const HAULER_FETCHES_BETWEEN := 1
## So lange (s) fährt man um etwas herum, das einem im Weg stand, und lässt eine Palette liegen, die nicht wegzubringen war.
const CREW_SHUNS := 30.0
## Warten zwei so lange (s) aufeinander und näher als so viele Meter, weicht einer, höchstens alle so viele Sekunden.
const CREW_JAM := {"after": 6.0, "near": 9.0, "rest": 10.0, "away": 6.0, "pause": 4.0}
## Abstand (m) zwischen zwei Halteplätzen an der Ware.
const CREW_STAND_GAP := 1.7
## So schnell (m/s) schwenkt sie dort beim Drehen höchstens mit.
const CREW_SWINGS := 2.4
## So viel (m) dichter geht das Personal an der steilen Deichsel, wenn es eng ist.
const CREW_DRAWBAR_NEAR := 0.1
## So lange überlegt jemand, wenn es nicht weitergeht (s).
const CREW_THINKS := 1.0
## Auf- und Absteigen (s).
const CREW_CLIMB := 0.6
## Fahren: pace = Teil des Höchsttempos, turn = Grad/s, ahead = so weit voraus (m) zielt man in die Kurve, patience = Sekunden
## vor einem Hindernis bis zum nächsten Weg, tries = so viele Wege, bis man aufgibt,
## wedged = so lange probiert er zu drehen, bevor er sich Platz verschafft, jam = nach so vielen Sekunden Stillstand lassen sich Kollegen gegenseitig durch.
const CREW_DRIVE := {"pace": 0.75, "turn": 95.0, "ahead": 0.7, "patience": 2.0, "tries": 12, "jam": 15.0, "wedged": 0.4}
## So viel später als der Vordermann geht jeder nach der Ansage oder zur Pause los (Sekunden).
const CREW_STAGGER := 0.3
## Näher als so viele Meter sieht man das Team auch von draußen, etwa durch die Glastür.
const CREW_SEEN := 6.0
## Ab wie viel Erfahrung eine Arbeitskraft Stufe 2, 3, 4 … hat, und wie viel schneller jede Stufe macht.
const SKILL_STEPS: Array[int] = [3, 8, 16, 28, 45, 70, 105, 155, 230]
const SKILL_PACE := 0.08
## Angespornt arbeitet man so lange mit diesem Tempo; danach braucht es eine Weile, bis es wieder zieht.
const BOOST := 25.0
const BOOST_REST := 35.0
const BOOST_PACE := 2.0

# --- Stufen und dauerhafte Boni ---

## Erfahrung für die zweite Lagerstufe; jede weitere braucht so viel mal mehr.
const XP_FIRST := 200.0
const XP_GROWTH := 1.6
## Aufschlag auf alle Erlöse je Lagerstufe, je Meilensteinstufe und je Stern.
const LEVEL_BONUS := 0.05
const TIER_BONUS := 0.02
const STAR_BONUS := 0.25
## Umsatz für den ersten Stern. Für n Sterne braucht es über alle Standorte n hoch STAR_POWER mal so viel.
const STAR_PRICE := 1100000.0
const STAR_POWER := 3.0
## Früher kosteten n Sterne n² mal so viel. Damit rechnen ältere Spielstände um, was ihre Sterne wert sind.
const OLD_STAR_PRICE := 120000.0
## Ab welcher Lagerstufe man umziehen kann.
const MOVE_LEVEL := 15
## Warenkunde: ab so vielen verkauften Kisten steigt eine Sorte auf. Jede Stufe hebt ihren Preis.
const GOOD_STEPS: Array[int] = [80, 240, 560, 1200, 2400, 4800, 9600, 19200, 38400]
const GOOD_BONUS := 0.1
## Fahrpraxis: Meter mit Palette auf der Gabel, je Fahrzeug gezählt.
const PRACTICE_STEPS: Array[int] = [60, 160, 360, 750, 1500, 3000, 6000, 12000, 24000]
const PRACTICE_BONUS := 0.05
## Lohn der Aufgaben: ein durchschnittlicher Auftrag, mal `worth` aus der Liste in progress.gd.
const TASK_ORDER := 150.0
## Mit jeder Runde durch die Liste wird das Pensum größer, bis zum Doppelten.
const TASK_GROWTH := 0.25

# --- Paketrunde ---

const PARCEL_COUNT := 5
const PARCEL_TIME := 70.0
const PARCEL_PAUSE := Vector2(110.0, 190.0)
const PARCEL_PAY := 15.0
## Mit dem Fahrrad eingesammelt gibt es das Mehrfache.
const PARCEL_BIKE := 2.0
## Prämie für die ganze Runde, in Päckchen gerechnet.
const PARCEL_FULL := 5.0
## Jede so vielte Runde liegt draußen auf dem Hof: weitere Wege, mehr Zeit, mehr Lohn.
const PARCEL_YARD_EVERY := 3
const PARCEL_YARD_TIME := 95.0
const PARCEL_YARD_PAY := 1.5

# --- Abwechslung: Besonderheiten von Aufträgen und Tagen (die Tabellen stehen in variety.gd) ---

## So viele Sekunden dauert ein Tag nach eigener Uhr, solange kein Arbeitstag ihn vorgibt.
const VARIETY_DAY := 600.0
## Nach höchstens so vielen Tagen steht wieder einer zur Wahl, den man noch nicht kennt, solange es welche gibt.
const NEW_DAY_LATEST := 4
## In den ersten Wochen, solange noch viele unbekannt sind, schon nach so vielen.
const NEW_DAY_EARLY := {"until": 45, "latest": 3}
## Anteil der neuen Aufträge mit einer Besonderheit, und wie viele davon höchstens zugleich offen sind.
const QUIRK_SHARE := 0.4
const QUIRK_MOST := 2
## So viele der besonderen Aufträge haben die Eigenheit des Standorts (siehe Variety.PLACES).
const PLACE_SHARE := 0.5
## So oft kommt die schwerste Fassung, die man schon kann, und so oft zwei Besonderheiten auf einmal.
const QUIRK_TOP := 0.65
const QUIRK_PAIRS := 0.35
## Seltene Kunden (Rarities): ab so vielen selbst verladenen Aufträgen, dann nach je so vielen der nächste.
const RARE_AFTER := 60
const RARE_EVERY := 8
## Aus so vielen, bei denen am meisten fehlt, wird gelost.
const RARE_CHOICE := 6
## Faktor auf den ganzen Lohn je Stempel: Bronze, Silber, Gold.
const RARE_PAY: Array[float] = [1.5, 2.0, 3.0]
## Tagesrekorde (DayRecords): Marken für Bronze, Silber und Gold, je nachdem, was der Tag zählt.
const RECORD_OWN: Array[int] = [3, 5, 8]
const RECORD_CLEAN: Array[int] = [2, 4, 6]
const RECORD_QUIRKS: Array[int] = [2, 3, 5]
## Doppeltage: zwei besondere Tage auf einmal. Ab diesem Tag, dann alle so viele Tage ein neuer. Gut 200 Paare passen zusammen.
const TWIN_AFTER := 88
const TWIN_EVERY := 4
## An den Tagen dazwischen steht mit dieser Wahrscheinlichkeit einer zur Wahl, dem noch Marken fehlen.
const TWIN_AGAIN := 0.5
## Wer eine Marke zum ersten Mal erreicht, bekommt diesen Anteil vom Verdienst des Tages.
const RECORD_PAY: Array[float] = [0.1, 0.2, 0.4]
## So oft muss eine Fassung gelingen, bis die nächstschwerere dazukommt.
const QUIRK_GRADES: Array[int] = [3, 7, 13, 22]
## So lange lässt das Personal einen besonderen Auftrag für dich liegen.
const QUIRK_HOLD := 240.0
## Verlangt wird höchstens diese Stufe (ab 0). Alles darüber ist Kür: Es bringt mehr, wer es lässt, verliert nichts.
const QUIRK_MUST := 2
## Kür gibt es erst nach so vielen selbst verladenen Aufträgen, bei normalem Tempo etwa ab der sechsten Stunde.
const BRAVURA_AFTER := 150
## Fristen je Stufe in Sekunden, aus Läufen von tools/play_first_order.gd mit typ= abgeleitet.
## Doppelfuhre, Abstand der beiden Paletten: ruhig 125–141, normal 82–100, geübt 59–65; steht die zweite fertig
## neben dem Tor, 21–23. Darunter geht es nur mit beiden zugleich auf dem BT.
const PAIR_TIMES: Array[float] = [140.0, 100.0, 65.0, 35.0, 15.0]
## Abholfenster, so lange nach dem Abholer war man da: ruhig 65–154, normal 0–85, geübt meist unter 30.
const WINDOW_TIMES: Array[float] = [120.0, 75.0, 45.0, 25.0, 12.0]
## Das Ziel dahinter, als Anteil der Zeit, die der angenommene Spielertyp für einen Auftrag braucht (siehe
## CurveModel.PLAYERS): Die erste Stufe lässt Normalen Luft, die letzte verlangt von Geübten Vorbereitung.
const DEADLINE_EASY := 1.25
const DEADLINE_HARD := 0.25
## Nach so vielen Sekunden kommt der Abholer.
const WINDOW_WAIT := Vector2(100.0, 170.0)
## Heimfahrt, siehe Drive. Geschwindigkeiten in m/s: Ort, Landstraße, Baustelle, Einfahrt, Trecker, Stau.
const DRIVE_TOWN := 13.9
const DRIVE_LAND := 22.0
const DRIVE_WORKS := 8.5
const DRIVE_YARD := 3.5
const DRIVE_TRACTOR := 9.0
const DRIVE_JAM := 4.5
## Meter im Gewerbegebiet, über Land und im Ort.
const DRIVE_LENGTHS := Vector3(120.0, 300.0, 150.0)
## m/s²: Gas, volle Bremse, Ausrollen ohne Gas, Ausrollen vor einem Schild.
const DRIVE_GAS := 2.8
const DRIVE_BRAKE := 6.5
const DRIVE_ROLL := 1.1
const DRIVE_COAST := 1.8
## So schnell geht das Bremspedal durch, in ganzen Wegen je Sekunde. Antippen bremst also sanft.
const DRIVE_PEDAL := 0.5
## Bis zu dieser Verzögerung bleibt die Fahrt ruhig; darüber kostet jedes m/s² je Sekunde DRIVE_JOLT.
const DRIVE_COMFORT := 2.6
const DRIVE_JOLT := 0.09
## Ab hier bremst das Auto selbst, höchstens so stark.
const DRIVE_HELP := 3.6
const DRIVE_HELP_MOST := 9.0
## Sekunden Gelb, Rot (von, bis) und geschlossene Schranke.
const DRIVE_YELLOW := 2.0
const DRIVE_RED := Vector2(3.5, 6.0)
const DRIVE_TRAIN := 9.0
## Ab dieser Ruhe gibt es einen Zuschlag auf die Einnahmen des Tages, mindestens so viel Euro.
const DRIVE_CALM := 0.7
const DRIVE_BONUS := 0.02
const DRIVE_BONUS_LEAST := 10
## Unterwegs entschieden: Tempo auf dem Feldweg, Halt am Stand, so lange fährt ein Vorgelassener heraus,
## und so viel vom Tagesverdienst bringt eine nette Geste.
const DRIVE_TRACK := 11.0
const DRIVE_STAND := 3.5
const DRIVE_LET := 2.0
const DRIVE_KIND := 0.01
## So lange vorher schlägt der Wegweiser den Auftrag vor: etwa so lange, wie man zum Packen braucht.
const WINDOW_LEAD := 60.0

# --- Goldener Auftrag und Automat (Golden, Wardrobe, Wearables) ---

## Der erste kommt nach so vielen selbst verladenen Paletten, danach liegen so viele Tage dazwischen (von, bis).
const GOLDEN_AFTER := 8
const GOLDEN_PAUSE := Vector2i(2, 3)
## Zu diesem Teil der Schicht kommt er (von, bis).
const GOLDEN_WHEN := Vector2(0.05, 0.35)
## So viele Paletten mehr als der größte gewöhnliche Auftrag der Lagerstufe, höchstens LANE_ROOM.
const GOLDEN_MORE := 2
## Länger als so viele Sekunden (gut anderthalb Schichten) soll keiner dauern: Wer langsamer packt, bekommt weniger Paletten,
## aber nie unter GOLDEN_LEAST. Reicht es auch dafür nicht, kommt noch keiner.
const GOLDEN_LONGEST := 960.0
const GOLDEN_LEAST := 3
## Zuschlag auf den Grundlohn jeder Palette, solange die gute Zeit läuft; ohne Serie, Ansporn und seltene Kunden gerechnet.
const GOLDEN_PAY := 0.5
## Gute Zeit je Palette: das eigene gemerkte Tempo, aber nur in diesen Grenzen, dazu der Weg zur nächsten. Ohne gemerktes Tempo gilt z.
const GOLDEN_PACE := Vector3(60.0, 280.0, 150.0)
const GOLDEN_WAY := 40.0
## Zugabe auf das gemerkte Tempo: Einlagern und Umwege zählt es nicht mit. Im Langlauf brauchte der normale Bot 160 bis 180 s je Palette bei Tempo 100 bis 125.
const GOLDEN_SPARE := 1.25
const GOLDEN_COINS := 1
## Chance je Stufe: Karton, Holz, Kupfer, Silber, Gold. Was man schon hat, kommt nicht mehr.
const WEAR_CHANCES: Array[float] = [0.48, 0.27, 0.15, 0.075, 0.025]
## Fundkiste: So lange kommt die Kiste und geht auf, so lange läuft das Band.
const DRAW_CRATE_TIME := 1.9
const DRAW_TIME := 7.0
## Karten bis zur gezogenen. Mehr heißt schneller.
const DRAW_CARDS := 44
## Bremskurve: 1 läuft gleichmäßig, je größer, desto länger kriecht das Band am Ende.
const DRAW_BRAKE := 3.0
## Beim ruhigen Bild steht das Band gleich, so lange bis zum Ergebnis.
const DRAW_SHORT := 0.6

# --- Regen ---

## Wann der erste Schauer kommt, Pause danach und Dauer.
const RAIN_FIRST := Vector2(150, 260)
const RAIN_PAUSE := Vector2(280, 520)
const RAIN_LENGTH := Vector2(75, 125)
## Solange es richtig regnet, zahlt jeder Auftrag mehr.
const RAIN_PAY := 1.25

# --- Arbeitstag ---

## Uhrzeiten in Minuten seit Mitternacht: Man steht am Auto, Schichtbeginn, letzter neuer Auftrag, Feierabend.
const DAY_ARRIVE := 5 * 60 + 45
const DAY_START := 6 * 60
const DAY_LAST_ORDER := 14 * 60 + 30
const DAY_END := 15 * 60
## Bis dahin führt der Wegweiser noch durch angefangene eigene Arbeit, danach zur Stempeluhr. Sie bleibt über Nacht stehen.
const DAY_OVERTIME := 16 * 60 + 30
## Wer überzieht, für den bleibt die Uhr hier stehen.
const DAY_LATEST := 18 * 60
## So viele Sekunden dauert die Schicht von DAY_START bis DAY_END.
const DAY_LENGTH := 600.0
## So viele Sekunden braucht die Uhr am Morgen vom Auto bis zum Schichtbeginn.
const DAY_MORNING := 45.0
## Nach dem Stempeln kommt der erste neue Auftrag des Tages so bald.
const DAY_FIRST_ORDER := 4.0
## Taste so lange halten, um den Weg am Morgen oder zum Auto zu überspringen.
const DAY_SKIP := 0.7

# --- Rundgang mit Matze (scripts/day/tutorial.gd) ---

## Hauptschalter: Führt er im ersten neuen Spiel durchs Lager?
const TUTORIAL := true
## Schwerpunkt am ersten Tag; die Ansage entfällt, solange er führt.
const TUTORIAL_FOCUS := &"sorgfalt"
## Zeitdruck im ersten Auftrag: Er eilt so viele Sekunden, ab da, wo man die Hand-Ameise nimmt. Geübte brauchen knapp die Hälfte.
## Wer es nicht schafft, bekommt den gewöhnlichen Lohn, 0 = kein Zeitdruck.
const TUTORIAL_TIME := 360.0
## So viele Kisten hat er dann höchstens, aus zwei Sorten: Man trägt sie einzeln.
const TUTORIAL_CRATES := 12
## Sein Tempo in m/s: gemütlich vorneweg, wenn man ihm auf den Fersen ist (schneller als der Spieler geht), und wenn man ihn überholt hat.
const TUTORIAL_PACE: Array[float] = [2.2, 5.2, 3.9]
## Bei so vielen Metern Abstand geht er am schnellsten und ab so vielen gemütlich. So bleibt er vor einem und nie im Bild kleben.
const TUTORIAL_LEAD := Vector2(2.6, 5.0)
## So weit lässt er einen zurückfallen, bevor er stehen bleibt, und so nah muss man dann wieder heran sein.
const TUTORIAL_GAP := Vector2(9.0, 6.0)
## Sekunden ohne Fortschritt bis zum ersten Meckern, dann jedes Mal um so viel länger, höchstens so lang.
const TUTORIAL_PATIENCE := Vector3(11.0, 1.35, 40.0)
## Ab so vielen Metern ruft er einen zurück.
const TUTORIAL_FAR := 20.0
## Jeden wievielten Tag er später in der Kantine sitzt.
const TUTORIAL_VISITS := 3
## In die Planung von oben kommt man nur aus der Halle. So weit (m) um sie herum zählt noch dazu, im Norden der Ladehof.
const PLAN_ONLY_IN_HALL := true
const PLAN_AROUND := 2.5
const PLAN_YARD := 16.0
## Tagesziel zur Ansage: so viel vom Vortag muss es werden, und so viel vom Verdienst des Tages gibt es dafür dazu.
const DAY_GOAL_SHARE := 0.9
const DAY_GOAL_BONUS := 0.1
## Wette an der Pinnwand, ab diesem Tag: So viel vom Verdienst des Tages bringt sie, so viel kostet sie. So viele eigene Aufträge mindestens.
const BET_FROM := 2
const BET_WIN := 0.1
const BET_LOSS := 0.05
const BET_OWN := 3
## Zwischen diesen Uhrzeiten geht in die Kantine, wer gerade nichts zu tun hat.
const DAY_LUNCH := Vector2(11 * 60 + 30, 12 * 60 + 15)
## Werfen: Bis x (m/s) übersteht eine Obstkiste jeden Aufprall, ab y keinen, dazwischen steigt die Gefahr gleichmäßig.
const CRATE_BREAK := Vector2(4.5, 8.5)
## Auf der Palette zählt sie, wenn sie so nah (m) am nächsten Platz und so aufrecht liegen bleibt.
const LAND_SIDE := 0.2
const LAND_TILT := deg_to_rad(12.0)
## Kommt eine Kiste geflogen, tritt das Personal ihr aus dem Weg: So weit (s) sieht es voraus.
const DODGE_AHEAD := 0.35
## So laut ist es in der Kantine: sonst und zur Mittagszeit.
const CANTEEN_LEVEL := Vector2(0.16, 0.5)
## Kleine Vorfälle (Incidents): Uhrzeiten, zu denen reihum einer beginnt, so viele Minuten wartet er, so lange
## wirkt er nach. Dank in Geld ist ein Teil vom Verdienst des Vortags.
const INCIDENT_STARTS: Array[float] = [8 * 60.0, 13 * 60.0, 9 * 60.0 + 15]
const INCIDENT_WAITS := 105.0
const INCIDENT_LASTS := 120.0
const INCIDENT_THANKS := 0.03
const INCIDENT_THANKS_LEAST := 15
