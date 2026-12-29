// Schlechte Leitung zum Proben: node test/leitung.js <von> <nach> <Verzug je Richtung, ms> <Verlust, %>
// TCP verliert nichts, es stockt: Ein verlorenes Paket hält alles dahinter auf, bis es noch einmal kommt.
import { connect, createServer } from "node:net";

const [von, nach, verzug, verlust] = process.argv.slice(2).map(Number);
const NOCHMAL = 200 + 2 * verzug;

function traege(ein, aus) {
  let frei = 0;
  const schlange = [];
  ein.on("data", (teil) => {
    const stockt = Math.random() * 100 < verlust ? NOCHMAL : 0;
    frei = Math.max(frei, Date.now() + verzug + stockt);
    schlange.push(teil);
    // Aus der Schlange: Zeitgeber mit gleichem Ziel halten die Reihenfolge nicht sicher ein.
    setTimeout(() => aus.writable && aus.write(schlange.shift()), frei - Date.now());
  });
  ein.on("close", () => setTimeout(() => aus.destroy(), Math.max(frei - Date.now(), 0) + 5));
  ein.on("error", () => {});
}

createServer({ noDelay: true }, (a) => {
  const b = connect({ port: nach, host: "127.0.0.1", noDelay: true });
  traege(a, b);
  traege(b, a);
}).listen(von, "127.0.0.1", () => console.log("bereit"));
