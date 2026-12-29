// Reicht die Nachrichten einer Runde zwischen Host und Gästen weiter. Was darin steht, liest der Dienst nicht, speichert es nicht
// und schreibt es nicht mit. Gemerkt werden nur offene Codes, ihr Schlüssel und die Zahl der Nachrichten von heute.
//
// Leitungen (WebSocket):
//   /hosten?v=<Version>[&code=<Wunsch>][&key=<Schlüssel>]   der Host; mit Schlüssel holt er sich nach einem Abriss seinen Code zurück
//   /runde/<Code>?v=<Version>                                ein Gast
// Text vom Dienst: {t:"offen",code,key} {t:"da"} {t:"kommt",n} {t:"geht",n,ende}. Text vom Host: {t:"raus",n}.
// Binär vom Host: je Gast [Nummer u8][Länge u32 le][Inhalt], beim Gast kommt nur Inhalt an. Vom Gast: Inhalt, beim Host mit [Nummer u8] davor.
// Geht etwas nicht, kommt {t:"zu",grund}, danach schließt die Leitung. Wer das hört, legt selbst auf.
import { DurableObject } from "cloudflare:workers";
import * as R from "./regeln.js";

const ABGELEHNT = 4000;

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    // Das Spiel schickt nie einen Origin, Webseiten immer.
    if (request.headers.get("Upgrade") !== "websocket" || request.headers.has("Origin")) return new Response(null, { status: 404 });
    const version = url.searchParams.get("v") ?? "";
    const hostet = url.pathname === "/hosten";
    const code = hostet ? (url.searchParams.get("code") ?? "") : (url.pathname.match(/^\/runde\/(\d{6})$/)?.[1] ?? "");
    if ((!hostet && !code) || !version || version.length > 40) return new Response(null, { status: 404 });
    try {
      const anschluss = netz(request.headers.get("CF-Connecting-IP") ?? "");
      const { success } = await (hostet ? env.HOSTEN : env.BEITRETEN).limit({ key: anschluss });
      if (!success) return abgelehnt("oft");
      if (!hostet) return await env.RUNDE.getByName(code).fetch(request);
      const platz = await env.WACHE.getByName("wache", { locationHint: "weur" }).platz(code, url.searchParams.get("key") ?? "");
      if (platz.grund) return abgelehnt(platz.grund);
      const weiter = new URL(`/hosten?v=${encodeURIComponent(version)}&code=${platz.code}&key=${platz.key}`, url);
      return await env.RUNDE.getByName(platz.code).fetch(new Request(weiter, request));
    } catch (fehler) {
      return abgelehnt(/free tier|exceeded/i.test(String(fehler)) ? "ausgelastet" : "stoerung");
    }
  },
};

// Bei IPv6 hat ein Anschluss ein ganzes /64 für sich.
function netz(adresse) {
  if (!adresse.includes(":")) return adresse;
  const [vorn, hinten] = adresse.split("::");
  const a = vorn.split(":");
  const b = hinten === undefined ? [] : hinten.split(":");
  return [...a, ...Array(Math.max(8 - a.length - b.length, 0)).fill("0"), ...b].slice(0, 4).join(":");
}

function abgelehnt(grund) {
  const [aussen, innen] = Object.values(new WebSocketPair());
  innen.accept();
  schliessen(innen, grund);
  return new Response(null, { status: 101, webSocket: aussen });
}

// Eine offene Runde. Schläft, solange nichts kommt: Wer dabei ist, steht an den Leitungen selbst.
export class Runde extends DurableObject {
  vorrat = new Map();
  gegangen = new WeakSet();
  gezaehlt = 0;

  async fetch(request) {
    const url = new URL(request.url);
    return url.pathname === "/hosten" ? this.oeffnen(url.searchParams) : this.beitreten(url.searchParams);
  }

  host() {
    return this.ctx.getWebSockets("host").find((ws) => ws.readyState === WebSocket.OPEN && !wer(ws).ersetzt);
  }

  gaeste() {
    return this.ctx.getWebSockets("gast").filter((ws) => ws.readyState === WebSocket.OPEN);
  }

  async oeffnen(frage) {
    const [aussen, innen] = Object.values(new WebSocketPair());
    const alt = this.host();
    if (alt) {
      // Der Host ist schneller zurück, als sein Abriss auffiel.
      alt.serializeAttachment({ ...wer(alt), ersetzt: true });
      schliessen(alt, "ersetzt");
      for (const gast of this.gaeste()) schliessen(gast, "weg");
    }
    this.ctx.acceptWebSocket(innen, ["host"]);
    const jetzt = Date.now();
    innen.serializeAttachment({ n: 0, v: frage.get("v"), code: frage.get("code"), naechste: 1, seit: jetzt, allein: jetzt });
    innen.send(JSON.stringify({ t: "offen", code: frage.get("code"), key: frage.get("key") }));
    await this.ctx.storage.setAlarm(jetzt + R.NACHSEHEN);
    return new Response(null, { status: 101, webSocket: aussen });
  }

  beitreten(frage) {
    const host = this.host();
    if (!host) return abgelehnt("code");
    const runde = wer(host);
    const gaeste = this.gaeste();
    if (runde.v !== frage.get("v")) return abgelehnt("version");
    if (gaeste.length >= R.GAESTE) return abgelehnt("voll");
    const [aussen, innen] = Object.values(new WebSocketPair());
    this.ctx.acceptWebSocket(innen, ["gast"]);
    const vergeben = new Set(gaeste.map((ws) => wer(ws).n));
    let n = runde.naechste;
    while (vergeben.has(n)) n = (n % 250) + 1;
    innen.serializeAttachment({ n });
    host.serializeAttachment({ ...runde, naechste: (n % 250) + 1, allein: 0 });
    innen.send('{"t":"da"}');
    host.send(JSON.stringify({ t: "kommt", n }));
    return new Response(null, { status: 101, webSocket: aussen });
  }

  async webSocketMessage(ws, inhalt) {
    const { n, ersetzt } = wer(ws);
    if (ersetzt || ws.readyState !== WebSocket.OPEN) return;
    const laenge = typeof inhalt === "string" ? inhalt.length : inhalt.byteLength;
    if (!this.darf(ws, laenge, n === 0 ? R.HOST : R.GAST)) return schliessen(ws, "viel");
    if (++this.gezaehlt >= R.MELDEN) await this.melden();
    if (typeof inhalt === "string") {
      if (n === 0) this.befehl(inhalt);
      return;
    }
    if (n === 0) {
      this.verteilen(ws, new Uint8Array(inhalt));
      return;
    }
    const host = this.host();
    if (!host) return;
    const brief = new Uint8Array(laenge + 1);
    brief[0] = n;
    brief.set(new Uint8Array(inhalt), 1);
    senden(host, brief);
  }

  verteilen(ws, brief) {
    const an = new Map(this.gaeste().map((gast) => [wer(gast).n, gast]));
    const zahlen = new DataView(brief.buffer, brief.byteOffset, brief.byteLength);
    for (let i = 0; i < brief.length; ) {
      const ende = i + 5 <= brief.length ? i + 5 + zahlen.getUint32(i + 1, true) : Infinity;
      if (ende > brief.length) return schliessen(ws, "viel");
      const gast = an.get(brief[i]);
      if (gast) senden(gast, brief.subarray(i + 5, ende));
      i = ende;
    }
  }

  befehl(text) {
    try {
      const { t, n } = JSON.parse(text);
      if (t === "raus") for (const gast of this.gaeste()) if (wer(gast).n === n) schliessen(gast, "raus");
    } catch {}
  }

  // Zwei Eimer je Leitung, die sich mit der Zeit füllen: Nachrichten und Bytes.
  darf(ws, laenge, regel) {
    const jetzt = Date.now();
    const v = this.vorrat.get(ws) ?? { zahl: R.TAKT.vorrat, bytes: regel.vorrat, um: jetzt };
    const s = (jetzt - v.um) / 1000;
    v.zahl = Math.min(v.zahl + s * R.TAKT.rate, R.TAKT.vorrat) - 1;
    v.bytes = Math.min(v.bytes + s * regel.rate, regel.vorrat) - laenge;
    v.um = jetzt;
    this.vorrat.set(ws, v);
    return laenge <= regel.einzeln && v.zahl >= 0 && v.bytes >= 0;
  }

  // shortcut: Was seit der letzten Meldung gezählt wurde, geht verloren, wenn die Runde dazwischen einschläft; höchstens MELDEN.
  async melden() {
    const zahl = this.gezaehlt;
    this.gezaehlt = 0;
    if (zahl && !(await this.env.WACHE.getByName("wache").verbraucht(zahl))) await this.beenden("ausgelastet");
  }

  async beenden(grund) {
    const host = this.host();
    if (!host) return;
    const { code } = wer(host);
    host.serializeAttachment({ ...wer(host), ersetzt: true });
    schliessen(host, grund);
    for (const gast of this.gaeste()) schliessen(gast, grund);
    await this.ctx.storage.deleteAlarm();
    await this.env.WACHE.getByName("wache").frei(code);
  }

  async webSocketClose(ws, code, grund) {
    // Ohne eigenes close() bleibt die Leitung halb offen.
    schliessen(ws, "");
    await this.weg(ws, code === 1000 && grund === "ende");
  }

  async webSocketError(ws) {
    await this.weg(ws, false);
  }

  async weg(ws, ende) {
    this.vorrat.delete(ws);
    const { n, code, ersetzt } = wer(ws);
    if (ersetzt || this.gegangen.has(ws)) return;
    this.gegangen.add(ws);
    if (n !== 0) {
      const host = this.host();
      if (!host) return;
      if (!this.gaeste().some((gast) => gast !== ws)) host.serializeAttachment({ ...wer(host), allein: Date.now() });
      senden(host, JSON.stringify({ t: "geht", n, ende }));
      return;
    }
    for (const gast of this.gaeste()) schliessen(gast, ende ? "ende" : "weg");
    await this.melden();
    await this.ctx.storage.deleteAlarm();
    const wache = this.env.WACHE.getByName("wache");
    await (ende ? wache.frei(code) : wache.halten(code, R.HALTEN));
  }

  async alarm() {
    const host = this.host();
    if (!host) return;
    const { code, seit, allein } = wer(host);
    const jetzt = Date.now();
    if (jetzt - seit > R.HOECHSTENS || (allein && jetzt - allein > R.ALLEIN)) return this.beenden("leer");
    await this.env.WACHE.getByName("wache").halten(code, R.NACHSEHEN * 3);
    await this.ctx.storage.setAlarm(jetzt + R.NACHSEHEN);
  }
}

const wer = (ws) => ws.deserializeAttachment() ?? {};

function senden(ws, inhalt) {
  try {
    ws.send(inhalt);
  } catch {}
}

function schliessen(ws, grund) {
  try {
    if (grund) ws.send(JSON.stringify({ t: "zu", grund }));
    ws.close(ABGELEHNT, grund);
  } catch {}
}

// Die eine Stelle, die alle offenen Codes und den Verbrauch des Tages kennt.
export class Wache extends DurableObject {
  async platz(wunsch, key) {
    const jetzt = Date.now();
    const runden = await this.ctx.storage.list({ prefix: "r" });
    for (const [name, runde] of runden) {
      if (runde.bis < jetzt) {
        runden.delete(name);
        await this.ctx.storage.delete(name);
      }
    }
    if ((await this.heute()).zahl >= R.NACHRICHTEN) return { grund: "ausgelastet" };
    const alt = runden.get("r" + wunsch);
    let code = wunsch;
    if (!alt || !key || alt.key !== key) {
      if (runden.size >= R.RUNDEN) return { grund: "besetzt" };
      while (!/^\d{6}$/.test(code) || runden.has("r" + code)) code = zufall();
      key = crypto.randomUUID();
    }
    await this.ctx.storage.put("r" + code, { key, bis: jetzt + R.NACHSEHEN * 3 });
    return { code, key };
  }

  async frei(code) {
    await this.ctx.storage.delete("r" + code);
  }

  async halten(code, dauer) {
    const runde = await this.ctx.storage.get("r" + code);
    if (runde) await this.ctx.storage.put("r" + code, { ...runde, bis: Date.now() + dauer });
  }

  async heute() {
    const tag = new Date().toISOString().slice(0, 10);
    const stand = await this.ctx.storage.get("heute");
    return stand?.tag === tag ? stand : { tag, zahl: 0 };
  }

  // false: Für heute reicht es.
  async verbraucht(zahl) {
    const stand = await this.heute();
    stand.zahl += zahl;
    await this.ctx.storage.put("heute", stand);
    return stand.zahl < R.NACHRICHTEN;
  }
}

function zufall() {
  const zahl = new Uint32Array(1);
  do crypto.getRandomValues(zahl);
  while (zahl[0] >= 4_294_000_000);
  return String(zahl[0] % 1_000_000).padStart(6, "0");
}
