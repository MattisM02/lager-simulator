"""Lässt Fälle im Spiel rechnen und merkt sich jedes Ergebnis.

Jedes Ergebnis steht als Zeile im Protokoll. Dieselbe Frage (Stand, Fall, Saat, Werte) wird nie zweimal gerechnet.
Darum lässt sich ein Training jederzeit abbrechen: Neu gestartet spielt es dieselben Schritte aus dem Protokoll nach.
"""
import hashlib
import json
import os
import queue
import subprocess
import tempfile
import threading
import time

LEAST_PRIORITY = 0x40  # IDLE_PRIORITY_CLASS, gibt es nur unter Windows
MOST_RUNS = 2
BATCH = 8


def short(thing) -> str:
    return hashlib.sha1(json.dumps(thing, sort_keys=True, ensure_ascii=False).encode()).hexdigest()[:16]


class Log:
    def __init__(self, path):
        self.path = path
        self.known = {}
        self._lock = threading.Lock()
        if os.path.exists(path):
            with open(path, encoding="utf-8") as file:
                for line in file:
                    try:
                        entry = json.loads(line)
                    except ValueError:
                        continue  # Die letzte Zeile, wenn mitten im Schreiben Schluss war.
                    self.known[entry["id"]] = entry["ergebnis"]

    def add(self, key, job, result):
        with self._lock:
            self.known[key] = result
            with open(self.path, "a", encoding="utf-8") as file:
                # Eine halbe Zeile vom letzten Abbruch darf diese hier nicht verderben.
                if file.tell() and not _ends_clean(self.path):
                    file.write("\n")
                file.write(json.dumps({"id": key, "fall": job["fall"], "saat": job["saat"], "werte": job["werte"], "ergebnis": result},
                                      ensure_ascii=False) + "\n")


def _ends_clean(path):
    with open(path, "rb") as file:
        file.seek(-1, os.SEEK_END)
        return file.read(1) == b"\n"


class Computer:
    """play(jobs, place) rechnet einen Stapel und liefert je fertigem Fall (id, Ergebnis). state: Commit des Spiels."""

    def __init__(self, log, play, state, runs=MOST_RUNS):
        if not 1 <= runs <= MOST_RUNS:
            raise ValueError("höchstens %d Läufe gleichzeitig" % MOST_RUNS)
        self.log, self.play, self.state, self.runs = log, play, state, runs
        self.computed = 0

    def key(self, job):
        return short([self.state, job["fall"], job["saat"], job["werte"]])

    def ask(self, jobs):
        """Ergebnisse in der Reihenfolge der Fragen, gleich wie die Läufe dazwischen fertig wurden."""
        keys = [self.key(job) for job in jobs]
        open_jobs = {key: job for key, job in zip(keys, jobs) if key not in self.log.known}
        waiting = queue.Queue()
        todo = [dict(job, id=key) for key, job in open_jobs.items()]
        for at in range(0, len(todo), BATCH):
            waiting.put(todo[at:at + BATCH])
        errors = []

        def work(place):
            while not errors:
                try:
                    batch = waiting.get_nowait()
                except queue.Empty:
                    return
                try:
                    self._batch(batch, open_jobs, place)
                except Exception as error:  # Im Hauptfaden wieder werfen, sonst geht er verloren.
                    errors.append(error)

        threads = [threading.Thread(target=work, args=(place,)) for place in range(self.runs)]
        for thread in threads:
            thread.start()
        for thread in threads:
            thread.join()
        if errors:
            raise errors[0]
        return [self.log.known[key] for key in keys]

    def _batch(self, batch, open_jobs, place):
        fallen, played = [], 0
        while batch:
            done = set()
            for key, result in self.play(batch, place):
                self.log.add(key, open_jobs[key], result)
                self.computed += 1
                done.add(key)
            played += len(done)
            batch = [job for job in batch if job["id"] not in done]
            if batch:
                # Der erste ohne Ergebnis hat den Lauf umgeworfen. Das ist ein Befund, kein Grund aufzuhören.
                fallen.append(batch.pop(0)["id"])
        if len(fallen) > 1 and not played:
            raise RuntimeError("Kein einziger Fall kam zurück. Startet das Spiel überhaupt? Siehe letzter_lauf.txt")
        for key in fallen:
            self.log.add(key, open_jobs[key], crash())
            self.computed += 1


def crash():
    return {"verstoesse": [{"art": "absturz"}], "laengster_stau_s": 0.0, "einheiten": 0}


class Godot:
    """Spielt Stapel im echten Spiel. Jeder Platz hat sein eigenes APPDATA, der Spielstand des Nutzers bleibt unberührt."""

    def __init__(self, program, project, folder, script="res://tools/training/spiele_faelle.gd", per_case=240.0):
        self.program, self.project, self.folder, self.script, self.per_case = program, project, folder, script, per_case

    def __call__(self, jobs, place):
        home = os.path.join(self.folder, "appdata%d" % place)
        os.makedirs(home, exist_ok=True)
        handle, path = tempfile.mkstemp(suffix=".json", dir=home)
        with os.fdopen(handle, "w", encoding="utf-8") as file:
            json.dump(jobs, file, ensure_ascii=False)
        out = path + "l"
        error_log = open(os.path.join(home, "letzter_lauf.txt"), "w", encoding="utf-8")
        run = subprocess.Popen(
            [self.program, "--headless", "--audio-driver", "Dummy", "--fixed-fps", "60", "--path", self.project, "-s", self.script, "--",
             "auftraege=" + path, "ausgabe=" + out],
            stdout=error_log, stderr=subprocess.STDOUT, env=dict(os.environ, APPDATA=home),
            creationflags=LEAST_PRIORITY if os.name == "nt" else 0)
        seen, since = 0, time.monotonic()
        try:
            while True:
                ended = run.poll() is not None
                lines = _whole_lines(out)
                for line in lines[seen:]:
                    entry = json.loads(line)
                    since = time.monotonic()
                    yield entry.pop("id"), entry
                seen = len(lines)
                if ended:
                    return
                if time.monotonic() - since > self.per_case:
                    return
                time.sleep(0.5)
        finally:
            _end(run)
            error_log.close()
            for old in (path, out):
                if os.path.exists(old):
                    os.remove(old)


def _whole_lines(path):
    if not os.path.exists(path):
        return []
    with open(path, encoding="utf-8") as file:
        text = file.read()
    return text[:text.rfind("\n") + 1].splitlines()


def _end(run):
    """Nur den eigenen Lauf, samt dem Fenster, das die Konsolenfassung von Godot startet."""
    if run.poll() is None:
        if os.name == "nt":
            subprocess.run(["taskkill", "/F", "/T", "/PID", str(run.pid)], capture_output=True)
        else:
            run.kill()
    run.wait()
