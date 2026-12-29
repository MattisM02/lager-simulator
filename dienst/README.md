# Online-Dienst

Reicht Nachrichten zwischen Host und Gästen weiter. Speichert nichts außer dem Zähler für den Tag und den offenen Codes.

## Veröffentlichen
Braucht Node und ein kostenloses Konto bei Cloudflare. Eine Karte ist nicht nötig, bitte keinen Bezahlplan wählen.

1. In diesem Ordner: `npm install`
2. `npx wrangler login` öffnet den Browser, dort zustimmen
3. `npx wrangler deploy`. Beim ersten Mal fragt es nach einem Namen für die workers.dev-Adresse. Er ist öffentlich, also keinen echten Namen nehmen
4. Die angezeigte Adresse mit `wss://` statt `https://` in `scripts/net/net_rules.gd` bei `RELAY` eintragen

## Entfernen
`npx wrangler delete` löscht den Dienst samt Zähler, `npx wrangler logout` meldet diesen Rechner ab.

## Proben
`npm run lokal` startet ihn nur auf diesem Rechner, `npm test` prüft ihn. Alle Grenzen stehen in `src/regeln.js`.
