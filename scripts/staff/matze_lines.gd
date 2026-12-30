class_name MatzeLines
extends RefCounted
## Alles, was Matze sagt: was zu tun ist, in ein bis vier Wörtern. Keine Witze, kein Lob; unfreundlich ist er mit dem Körper,
## siehe Tutorial. Ein neuer Satz ist ein neuer Eintrag hier und in translations/en/tutorial.po.

const POOLS := {
	&"empfang": ["Mitkommen."],
	&"kantine": ["Kantine."],
	&"umkleide": ["Umziehen."],
	&"uhr": ["Stempeln."],
	&"wareneingang": ["Wareneingang."],
	&"ameise": ["Ameise. Aufsteigen."],
	# Statt "ameise", wenn das Gerät eine Deichsel zum Mitgehen hat
	&"handameise": ["Deichsel nehmen."],
	&"palette": ["Palette. Gerade rein."],
	&"anheben": ["Anheben."],
	&"packen": ["Ware holen."],
	&"stapeln": ["Stapeln."],
	# Im Zeigen auf den Versandstellplatz: Dorthin kommt Fertiges, sobald ein BT-Fahrer es abholt
	&"versand": ["Versand. Später."],
	&"verladen": ["Verladen."],
	&"gang": ["Gang 1 kaufen."],
	# Der erste Lohn ist da
	&"fertig": ["Gut. Arbeiten."],
	# Man trödelt
	&"warten": ["Weiter.", "Los."],
	# Man läuft weg
	&"fern": ["Hierher.", "Zurück."],
	# Falsche Ware in der Hand
	&"falsch": ["Falsch."],
	# Man läuft in ihn hinein
	&"rempeln": ["Abstand."],
	# Man fährt an ihn heran
	&"fuesse": ["Bremsen."],
	# Angestoßen
	&"anstoss": ["Langsam."],
	# Ware ist umgefallen
	&"bruch": ["Aufräumen."],
	# Übersprungen
	&"ende": ["Dann arbeiten."],
	# Der Rundgang noch einmal
	&"wieder": ["Nochmal."],
	# Später in der Kantine
	&"spaeter": ["Arbeiten."],
}

var _last := ""


## Nie zweimal hintereinander dasselbe, wo es eine Wahl gibt.
func pick(pool: StringName) -> String:
	var all: Array = POOLS[pool].filter(func(text: String) -> bool: return text != _last or POOLS[pool].size() == 1)
	_last = all.pick_random()
	return _last
