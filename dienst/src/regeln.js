// Alle Stellwerte des Dienstes.
export const RUNDEN = 40; // zugleich offen
export const GAESTE = 3; // je Runde, mit dem Host vier wie im Spiel (NetRules.MAX_PLAYERS)
export const NACHRICHTEN = 1_000_000; // am Tag, alle Runden zusammen; darüber sperrt Cloudflare irgendwann selbst
export const MELDEN = 5_000; // nach so vielen Nachrichten meldet eine Runde ihren Verbrauch
export const ALLEIN = 30 * 60_000; // so lange bleibt eine Runde ohne Gast offen
export const HOECHSTENS = 12 * 3_600_000; // so lange lebt eine Runde
export const NACHSEHEN = 5 * 60_000;
export const HALTEN = 180_000; // riss die Leitung des Hosts, wartet der Code so lange auf ihn (NetRules.KEEP_SEAT)
// Je Leitung: Nachrichten und Bytes je Sekunde, und wie viel auf einmal.
export const TAKT = { rate: 30, vorrat: 90 };
export const HOST = { rate: 400_000, vorrat: 6_000_000, einzeln: 2_000_000 };
export const GAST = { rate: 60_000, vorrat: 300_000, einzeln: 100_000 };
