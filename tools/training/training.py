"""Trainiert das Personal. Abbrechen und neu starten ist jederzeit erlaubt, es geht dort weiter, wo es aufhörte.

  python tools/training/training.py messen  --ordner <Ablage> --godot <Programm>            Fälle je Stunde
  python tools/training/training.py zucht   --ordner <Ablage> --godot <Programm> --generationen 30
  python tools/training/training.py zufall  --ordner <Ablage> --godot <Programm> --anzahl 100
  python tools/training/training.py pruefen --ordner <Ablage> --godot <Programm>

Erwartet stellwerte.json, faelle.json und bausteine.json neben diesem Skript. Die sechs langen Läufe und der Film
gehören zusätzlich zur Endprüfung und laufen über check_packing.gd.
"""
import argparse
import json
import os
import subprocess
import sys
import time

import bewertung
import endpruefung
import faelle
import rechner
import zucht

HERE = os.path.dirname(os.path.abspath(__file__))
PROJECT = os.path.dirname(os.path.dirname(HERE))


def read(path, default=None):
    if default is not None and not os.path.exists(path):
        return default
    with open(path, encoding="utf-8") as file:
        return json.load(file)


def write(path, thing):
    with open(path + ".neu", "w", encoding="utf-8") as file:
        json.dump(thing, file, ensure_ascii=False, indent=1)
    os.replace(path + ".neu", path)


def state_of(project):
    """Welcher Stand gerechnet wird. Mit offenen Änderungen wären alte Ergebnisse nicht mehr vergleichbar."""
    git = lambda *words: subprocess.run(["git", "-C", project, *words], capture_output=True, text=True, check=True).stdout.strip()
    if git("status", "--porcelain", "--untracked-files=no"):
        sys.exit("Offene Änderungen im Spiel. Erst einchecken, sonst passen die Ergebnisse nicht zum Stand.")
    return git("rev-parse", "HEAD")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("was", choices=("messen", "zucht", "zufall", "pruefen"))
    parser.add_argument("--ordner", required=True)
    parser.add_argument("--godot", required=True)
    parser.add_argument("--saat", type=int, default=1)
    parser.add_argument("--laeufe", type=int, default=rechner.MOST_RUNS)
    parser.add_argument("--generationen", type=int, default=30)
    parser.add_argument("--anzahl", type=int, default=100)
    args = parser.parse_args()
    os.makedirs(args.ordner, exist_ok=True)
    space = zucht.Space(read(os.path.join(HERE, "stellwerte.json")))
    # Gefundene Zufallsfälle bleiben in der Ablage, bis jemand sie in faelle.json übernimmt.
    found_path = os.path.join(args.ordner, "gefunden.json")
    found = read(found_path, [])
    training, hidden = faelle.split(read(os.path.join(HERE, "faelle.json")))
    best_path = os.path.join(args.ordner, "bester.json")
    computer = rechner.Computer(rechner.Log(os.path.join(args.ordner, "protokoll.jsonl")),
                                rechner.Godot(args.godot, PROJECT, args.ordner), state_of(PROJECT), args.laeufe)
    if args.was == "messen":
        rng, began = faelle.rng_for(args.saat, "messen"), time.monotonic()
        # Neue Saaten, sonst käme alles aus dem Protokoll.
        jobs = [{"fall": rng.choice(training), "saat": rng.randrange(faelle.HIDDEN_SEEDS), "werte": space.today()} for _ in range(args.anzahl)]
        computer.ask(jobs)
        spent = time.monotonic() - began
        print("%d Fälle in %.0f s, %.0f je Stunde" % (computer.computed, spent, computer.computed * 3600 / spent))
    elif args.was == "zucht":
        breeding = zucht.Breeding(space, training, computer, args.saat)
        for _ in range(args.generationen):
            write(best_path, breeding.step())
    elif args.was == "zufall":
        blocks = read(os.path.join(HERE, "bausteine.json"))
        values = read(best_path, space.today())
        for at in range(args.anzahl):
            rng = faelle.rng_for(args.saat, "zufall", at)
            case, seed = faelle.invent(blocks, rng), rng.randrange(faelle.HIDDEN_SEEDS)
            fails = lambda one: bewertung.faults(computer.ask([{"fall": one, "saat": seed, "werte": values}])[0]) > 0
            if fails(case):
                small = faelle.shrink(case, blocks, fails)
                if small["name"] not in [entry["fall"]["name"] for entry in found]:
                    found.append({"fall": small, "saat": seed})
                    write(found_path, found)
                    print("Fehler gefunden: %s, Saat %d" % (small["name"], seed))
    else:
        result = endpruefung.compare(computer, space.today(), read(best_path), hidden, args.saat)
        write(os.path.join(args.ordner, "endpruefung.json"), result)
        print(json.dumps(result, ensure_ascii=False, indent=1))
        sys.exit(0 if result["uebernehmen"] else 1)


if __name__ == "__main__":
    main()
