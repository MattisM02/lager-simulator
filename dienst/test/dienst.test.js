// Prüft den Dienst auf diesem Rechner (wrangler dev), mit kleineren Grenzen. Kein Konto, kein Netz nach draußen.
import { after, before, test } from "node:test";
import assert from "node:assert/strict";
import { spawn, spawnSync } from "node:child_process";
import { cpSync, mkdirSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { join } from "node:path";

const HIER = fileURLToPath(new URL("..", import.meta.url));
const PROBE = join(HIER, ".wrangler", "probe");
const PORT = 8791;
const AN = `ws://127.0.0.1:${PORT}`;
let dienst;

before(async () => {
  rmSync(PROBE, { recursive: true, force: true });
  mkdirSync(PROBE, { recursive: true });
  cpSync(join(HIER, "src"), join(PROBE, "src"), { recursive: true });
  const regeln = readFileSync(join(HIER, "src/regeln.js"), "utf8")
    .replace(/RUNDEN = \d+/, "RUNDEN = 4").replace(/NACHRICHTEN = [\d_]+/, "NACHRICHTEN = 400").replace(/MELDEN = [\d_]+/, "MELDEN = 20");
  writeFileSync(join(PROBE, "src/regeln.js"), regeln);
  const plan = readFileSync(join(HIER, "wrangler.jsonc"), "utf8").replace('"limit": 6', '"limit": 14').replace('"limit": 20', '"limit": 25');
  writeFileSync(join(PROBE, "wrangler.jsonc"), plan);
  dienst = spawn(process.execPath, [join(HIER, "node_modules/wrangler/bin/wrangler.js"), "dev", "--local", "--ip", "127.0.0.1", "--port", String(PORT)],
    { cwd: PROBE, env: { ...process.env, WRANGLER_SEND_METRICS: "false", CI: "1" }, stdio: ["ignore", "pipe", "pipe"] });
  await new Promise((fertig, fehler) => {
    let text = "";
    const lesen = (teil) => { text += teil; if (/Ready on/.test(text)) fertig(); };
    dienst.stdout.on("data", lesen);
    dienst.stderr.on("data", lesen);
    dienst.on("exit", () => fehler(new Error(text)));
    setTimeout(() => fehler(new Error(text)), 60_000).unref();
  });
});

after(() => {
  if (process.platform === "win32") spawnSync("taskkill", ["/pid", String(dienst.pid), "/T", "/F"]);
  else dienst.kill("SIGINT");
});

class Leitung {
  post = [];
  ende = null;
  constructor(weg) {
    this.ws = new WebSocket(AN + weg);
    this.ws.binaryType = "arraybuffer";
    this.ws.onmessage = ({ data }) => {
      this.post.push(typeof data === "string" ? JSON.parse(data) : [...new Uint8Array(data)]);
      if (this.post.at(-1).t !== "zu") return;
      this.ende = [4000, this.post.at(-1).grund];
      this.ws.close();
    };
    this.ws.onclose = ({ code, reason }) => { this.ende ??= [code, reason]; };
    this.ws.onerror = () => {};
  }
  async bis(pruefung, was) {
    for (let i = 0; i < 300; i++) {
      const fund = pruefung(this);
      if (fund) return fund;
      await new Promise((r) => setTimeout(r, 10));
    }
    assert.fail(`${was}: ${JSON.stringify([this.post.slice(-5), this.ende])}`);
  }
  text(t) { return this.bis((l) => l.post.find((p) => p.t === t), t); }
  grund(grund) { return this.bis((l) => l.ende && l.ende[1] === grund && l.ende, `Ende ${grund}`); }
}

const brief = (n, ...inhalt) => [n, inhalt.length, 0, 0, 0, ...inhalt];
async function runde(v = "8 1") {
  const host = new Leitung(`/hosten?v=${v}`);
  const { code, key } = await host.text("offen");
  assert.match(code, /^\d{6}$/);
  return { host, code, key };
}

test("Nachrichten gehen hin und her, jeder bekommt nur seine", async () => {
  const { host, code } = await runde();
  const [a, b] = [new Leitung(`/runde/${code}?v=8 1`), new Leitung(`/runde/${code}?v=8 1`)];
  await a.text("da");
  await b.text("da");
  await host.bis((l) => l.post.filter((p) => p.t === "kommt").length === 2, "beide da");
  a.ws.send(new Uint8Array([7, 7]));
  const von = (await host.bis((l) => l.post.find(Array.isArray), "Brief"));
  assert.deepEqual(von.slice(1), [7, 7]);
  const anderer = host.post.filter((p) => p.t === "kommt").map((p) => p.n).find((n) => n !== von[0]);
  host.ws.send(new Uint8Array([...brief(von[0], 1, 2), ...brief(anderer, 3), ...brief(99, 4)]));
  assert.deepEqual(await a.bis((l) => l.post.find(Array.isArray), "a"), [1, 2]);
  assert.deepEqual(await b.bis((l) => l.post.find(Array.isArray), "b"), [3]);
  host.ws.send(JSON.stringify({ t: "raus", n: von[0] }));
  await a.grund("raus");
  b.ws.close(1000, "ende");
  await host.bis((l) => l.post.find((p) => p.t === "geht" && p.n === anderer && p.ende), "geht");
  host.ws.close(1000, "ende");
  await host.bis((l) => l.ende, "zu");
  await new Leitung(`/runde/${code}?v=8 1`).grund("code");
});

test("Falscher Code, andere Version, volle Runde", async () => {
  const { host, code } = await runde();
  await new Leitung(`/runde/${code === "111111" ? "222222" : "111111"}?v=8 1`).grund("code");
  await new Leitung(`/runde/${code}?v=7 1`).grund("version");
  const gaeste = [1, 2, 3].map(() => new Leitung(`/runde/${code}?v=8 1`));
  for (const gast of gaeste) await gast.text("da");
  await new Leitung(`/runde/${code}?v=8 1`).grund("voll");
  host.ws.close(1000, "ende");
  for (const gast of gaeste) await gast.grund("ende");
});

test("Webseiten und Unsinn kommen nicht hinein", async () => {
  for (const weg of ["/", "/hosten", "/runde/12345?v=1", "/runde/abcdef?v=1"]) assert.equal((await fetch(`http://127.0.0.1:${PORT}${weg}`)).status, 404);
  const { host } = await runde();
  host.ws.send(new Uint8Array([1, 255, 255, 255, 255, 0]));
  await host.grund("viel");
});

test("Nach einem Abriss gibt es den Code nur mit Schlüssel zurück", async () => {
  const { host, code, key } = await runde();
  const gast = new Leitung(`/runde/${code}?v=8 1`);
  await gast.text("da");
  host.ws.close(4999, "abriss");
  await gast.grund("weg");
  const fremder = new Leitung(`/hosten?v=8 1&code=${code}`);
  assert.notEqual((await fremder.text("offen")).code, code);
  const wieder = new Leitung(`/hosten?v=8 1&code=${code}&key=${key}`);
  assert.equal((await wieder.text("offen")).code, code);
  await new Leitung(`/runde/${code}?v=8 1`).text("da");
  for (const ws of [fremder.ws, wieder.ws]) ws.close(1000, "ende");
  await wieder.bis((l) => l.ende, "zu");
});

test("Nur so viele Runden zugleich", async () => {
  await new Promise((r) => setTimeout(r, 300));
  // Die vierte ist die hinausgeworfene von oben: Ihr Code wartet noch auf sie.
  const offen = [await runde(), await runde(), await runde()];
  await new Leitung("/hosten?v=8 1").grund("besetzt");
  for (const { host } of offen) host.ws.close(1000, "ende");
  for (const { host } of offen) await host.bis((l) => l.ende, "zu");
  await new Promise((r) => setTimeout(r, 300));
});

test("Tagesgrenze beendet die Runde sauber und lässt keine neue zu", async () => {
  const { host, code } = await runde();
  const gast = new Leitung(`/runde/${code}?v=8 1`);
  await gast.text("da");
  for (let i = 0; i < 450 && !host.ende; i++) {
    gast.ws.readyState === 1 && gast.ws.send(new Uint8Array([1]));
    host.ws.readyState === 1 && host.ws.send(new Uint8Array(brief(1, 1)));
    await new Promise((r) => setTimeout(r, 34));
  }
  await host.grund("ausgelastet");
  await gast.grund("ausgelastet");
  await new Leitung("/hosten?v=8 1").grund("ausgelastet");
});

test("Wer zu oft fragt, wartet", async () => {
  const gruende = [];
  for (let i = 0; i < 30; i++) {
    const l = new Leitung("/runde/000001?v=8 1");
    await l.bis((x) => x.ende, "Antwort");
    gruende.push(l.ende[1]);
  }
  assert.ok(gruende.includes("oft"), String(gruende));
});
