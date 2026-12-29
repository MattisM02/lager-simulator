# Zusammen spielen

## Bestandsaufnahme
Wo der Zustand liegt und was am einen Spieler hing.

| Teil | Zustand | Problem für mehrere |
| --- | --- | --- |
| `game.gd` | Geld, Aufträge, Fortschritt, Ziele, Lohn | rechnet jedes Bild selbst, darf nur beim Host laufen |
| `store.gd`, `pallet.gd` | Paletten in den Fächern, Kisten je Palette | gut: einfache Listen, Gruppe `pallets` |
| `player.gd` | Kisten in der Hand, Fahrzeug, Blick | Eingabe, Figur und Handgriff in einer Klasse |
| `vehicle.gd` | Lage, Tempo, Gabel, Ladung, Fahrer | liest Tasten, sobald jemand am Steuer sitzt |
| `guide.gd` | rechnet aus der Welt den nächsten Schritt | kannte nur einen Träger und ein Fahrzeug |
| Kamera, HUD, Planung | nur Anzeige | bleibt je Person, Planung ist Sache des Hosts |
| Pause, Titelbild | halten den ganzen Baum an | im Mehrspieler läuft die Welt weiter |
| `spielstand.dat` | gehört zum Lager | nur der Host schreibt, ein Gast nie |

## Aufbau
- **Host führt.** Er tastet die Gruppen zehnmal je Sekunde ab und schickt nur, was sich geändert hat. Fremde Teile müssen dafür nichts melden.
- **Gast läuft selbst.** Eigene Figur und eigenes Fahrzeug ohne Verzögerung. Handgriffe passieren sofort und gehen als Wunsch an den Host. Sagt er nein, gilt sein Stand.
- **Host prüft:** Reichweite, Menge, Besitz, freies Steuer, Tempo. Zu viele oder unbrauchbare Pakete beenden die Leitung. Objekte werden nie gelesen, nur einfache Werte (`net_pack.gd`).
- **Austauschbar:** `Transport` (heute ENet, im Test eine Leitung im Programm) und `Finder` (heute lokales Netz, dazu eine Vermittlung).
- **Stellwerte** alle in `net_rules.gd`.

## Was wann synchron ist
1. **Runde 1:** Laufen, Tragen, Fahren, Kisten, Paletten, Verladen, Geld, Aufträge, liegende Kisten. Gesperrt für Gäste: Planung, Laden, Ausbau, Leitstand, Personal, Stempeluhr, Scheuersaugmaschine, Scherben und Pfützen, Päckchen.
2. **Runde 2, Lager:** Stapelspiel, Einsturz, Bruch, Scherben und Pfützen, Werfen, Haufen einzeln aufheben, BT auf Ruf für jeden. Der Host rechnet Physik und Einsturz; ein Gast sieht seinen eigenen Wurf gleich und übernimmt danach den Ort vom Host. Auf eine Auftragspalette kommt nie mehr als bestellt, auch wenn zwei im selben Augenblick abstellen. Der Tag und die Besprechung laufen beim Host, Gäste sehen das Ergebnis.
3. **Runde 2, Stimme:** aus der Figur, mit Entfernung und Wänden.
4. Wiederverbinden, zeigen und markieren, Emotes.
5. Arbeitstag und Besprechung zusammen, Reinigen, Personal, Laden.
6. Belohnung je Person, Schwierigkeit nach Spielerzahl.

## Offen beim nächsten Hereinholen von testversion
- Westen und Helme mit Nummer aus dem Grafik-Zweig: in `RemotePlayer.equip` nach jedem `equip()` `_avatar.mark_player(nummer)`, Namensschild und Liste mit `PlayerLook.of(nummer).vest`. `NetRules.COLORS` entfällt.

## Übers Internet: drei Wege
Im lokalen Netz reicht der Code allein. Draußen muss jemand den Code kennen und beiden die Adresse nennen, und viele Router lassen eine direkte Verbindung nicht zu. Preise nachgesehen am 28.12.2026.

| | Eigener kleiner Server | WebRTC mit STUN/TURN | Steam |
| --- | --- | --- | --- |
| Kosten | ab 5,99 € im Monat ohne MwSt. mit IPv4 (Hetzner CX23, 20 TB Verkehr dabei) | STUN frei, TURN bei Cloudflare 1.000 GB im Monat frei, dann 0,05 $ je GB. Dazu eine kleine Vermittlung | 100 $ einmal je Spiel, wird ab 1.000 $ Umsatz verrechnet |
| Aufwand | klein: Vermittlung ist gebaut, Weiterleitung für strenge Router fehlt | mittel: Erweiterung von Godot (WebRTC) und neue Leitung | mittel bis groß: Steamworks-Erweiterung, Konto, neue Leitung |
| Vorteil | sechs Ziffern bleiben, unabhängig von einem Laden, alles in eigener Hand | kommt durch fast jeden Router, kaum laufende Kosten | Einladen über Freunde, Weiterleitung im Netz von Valve verbirgt Adressen |
| Nachteil | Server pflegen, fällt er aus, geht nur lokales Netz. Ohne Weiterleitung kommt nicht jeder durch | fremder Dienst, Zugangsdaten müssen kurzlebig vom Server kommen | nur mit Steam, Veröffentlichung dort nötig |

Vorschlag: eigener kleiner Server, solange das Spiel nicht auf Steam ist. Kommt es dorthin, wird Steam eine zweite Leitung neben dem Code.

Quellen: [Hetzner](https://www.hetzner.com/cloud/), [Cloudflare](https://developers.cloudflare.com/realtime/turn/faq/), [Steam-Gebühr](https://partner.steamgames.com/doc/gettingstarted/appfee), [Steam-Weiterleitung](https://partner.steamgames.com/doc/features/multiplayer/steamdatagramrelay)
