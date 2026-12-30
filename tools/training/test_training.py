"""python -m unittest discover -s tools/training. Rechnet mit einem künstlichen Spiel, braucht kein Godot."""
import json
import os
import random
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bewertung
import endpruefung
import faelle
import rechner
import zucht

TABLE = {"abstand": {"heute": 1.0, "unten": 0.0, "oben": 4.0}, "geduld": {"heute": 2, "unten": 1, "oben": 9, "schritt": 1}}
CASES = [{"name": "fall%d" % at, "dauer": 60} for at in range(40)]
BLOCKS = {"felder": {"dauer": [30, 90], "packer": [1, 6], "voll": [False, True]},
          "dinge": {"palette": {"bei": {"ort": [0, 0, 5, 5]}}, "karton": {"bei": {"ort": [0, 0, 5, 5]}}},
          "ereignisse": {"spieler_steht": {"bei": {"ort": [0, 0, 5, 5]}}}}


def game(jobs, place):
    """Am besten bei Abstand 3 und Geduld 6. Unter 0,5 Abstand geht jemand durch einen anderen durch."""
    for job in jobs:
        values, noise = job["werte"], random.Random(job["saat"]).random()
        far = abs(values["abstand"] - 3.0) + abs(values["geduld"] - 6)
        yield job["id"], {"verstoesse": [{"art": "durchdringen"}] if values["abstand"] < 0.5 else [],
                          "laengster_stau_s": 10 * far + noise, "einheiten": 20, "rucke": far}


class Training(unittest.TestCase):
    def setUp(self):
        self.folder = tempfile.TemporaryDirectory()
        self.addCleanup(self.folder.cleanup)
        self.path = os.path.join(self.folder.name, "protokoll.jsonl")

    def computer(self, play=game, runs=2):
        return rechner.Computer(rechner.Log(self.path), play, "stand", runs)

    def lines(self):
        with open(self.path, encoding="utf-8") as file:
            return file.readlines()

    def breeding(self, computer, seed=1):
        return zucht.Breeding(zucht.Space(TABLE), faelle.split(CASES)[0], computer, seed, tell=lambda _text: None)

    def test_becomes_better(self):
        breeding = self.breeding(self.computer())
        for _ in range(15):
            best = breeding.step()
        self.assertLess(abs(best["abstand"] - 3.0) + abs(best["geduld"] - 6), 1.5)

    def test_continues_where_it_stopped(self):
        whole = self.breeding(self.computer())
        straight = [whole.step() for _ in range(5)]
        lines = self.lines()
        # Mitten in einer Zeile abgebrochen.
        with open(self.path, "w", encoding="utf-8") as file:
            file.writelines(lines[:len(lines) // 2] + [lines[-1][:30]])
        computer = self.computer(runs=1)
        again = self.breeding(computer)
        self.assertEqual([again.step() for _ in range(5)], straight)
        self.assertLess(computer.computed, len(lines))
        self.assertEqual(len(rechner.Log(self.path).known), len(lines))

    def test_hidden_cases_stay_hidden(self):
        training, hidden = faelle.split(CASES)
        self.assertTrue(training and hidden)
        with self.assertRaises(ValueError):
            zucht.Breeding(zucht.Space(TABLE), CASES, self.computer(), 1)
        self.breeding(self.computer()).step()
        names = {faelle.name_of(case) for case in hidden}
        for line in self.lines():
            entry = json.loads(line)
            self.assertNotIn(entry["fall"]["name"], names)
            self.assertLess(entry["saat"], faelle.HIDDEN_SEEDS)

    def test_faults_outweigh_everything(self):
        today = {"laengster_stau_s": 60, "einheiten": 5}
        fast = {"laengster_stau_s": 0, "einheiten": 50, "verstoesse": [{"art": "durchdringen"}]}
        self.assertLess(bewertung.grade([today], [today]), bewertung.grade([fast], [today]))

    def test_haste_does_not_pay(self):
        today = {"laengster_stau_s": 5, "einheiten": 20, "rucke": 4}
        hasty = dict(today, einheiten=40, rucke=12)
        self.assertLess(bewertung.grade([today], [today]), bewertung.grade([hasty], [today]))
        self.assertGreaterEqual(bewertung.grade([hasty], [today])[3], 1.0)

    def test_worst_case_counts(self):
        today = [{"laengster_stau_s": 20}] * 10
        even = [{"laengster_stau_s": 20}] * 10
        one_bad = [{"laengster_stau_s": 9}] * 9 + [{"laengster_stau_s": 119}]
        self.assertLess(bewertung.grade(even, today), bewertung.grade(one_bad, today))

    def test_a_crash_is_a_fault(self):
        def falls_over(jobs, place):
            for job in jobs:
                if job["fall"]["name"] == "fall3":
                    return
                yield from game([job], place)
        jobs = [{"fall": case, "saat": 1, "werte": {"abstand": 1.0, "geduld": 2}} for case in CASES[:6]]
        faults = [bewertung.faults(answer) for answer in self.computer(falls_over).ask(jobs)]
        self.assertEqual(faults, [0, 0, 0, 1, 0, 0])

    def test_a_dead_game_is_no_result(self):
        jobs = [{"fall": case, "saat": 1, "werte": {}} for case in CASES[:6]]
        with self.assertRaises(RuntimeError):
            self.computer(lambda jobs, place: iter(())).ask(jobs)
        self.assertFalse(os.path.exists(self.path))

    def test_never_more_than_two_runs(self):
        with self.assertRaises(ValueError):
            self.computer(runs=3)

    def test_shrinks_to_the_cause(self):
        fails = lambda case: case["packer"] >= 3 and any(thing["art"] == "palette" for thing in case["dinge"])
        rng = faelle.rng_for("klein")
        case = next(case for case in (faelle.invent(BLOCKS, rng) for _ in range(500)) if fails(case) and len(case["dinge"]) > 1)
        small = faelle.shrink(case, BLOCKS, fails)
        self.assertTrue(fails(small))
        self.assertEqual((len(small["dinge"]), small["ereignisse"], small["dauer"], small["voll"]), (1, [], 30, False))

    def test_invents_the_same_again(self):
        make = lambda: [faelle.invent(BLOCKS, faelle.rng_for(1, at)) for at in range(20)]
        self.assertEqual(make(), make())
        self.assertGreater(len({case["name"] for case in make()}), 15)

    def test_values_stay_inside(self):
        space, rng = zucht.Space(TABLE), random.Random(1)
        for _ in range(500):
            child = space.child([space.today()], 2.0, rng)
            for name, rule in TABLE.items():
                self.assertTrue(rule["unten"] <= child[name] <= rule["oben"])
            self.assertIsInstance(child["geduld"], int)

    def test_only_a_clear_winner_is_taken(self):
        hidden = faelle.split(CASES)[1]
        check = lambda winner: endpruefung.compare(self.computer(), zucht.Space(TABLE).today(), winner, hidden, 1)
        self.assertTrue(check({"abstand": 3.0, "geduld": 6})["uebernehmen"])
        self.assertFalse(check(zucht.Space(TABLE).today())["uebernehmen"])
        self.assertFalse(check({"abstand": 0.4, "geduld": 6})["uebernehmen"])
        self.assertTrue(check({"abstand": 1.0, "geduld": 1})["schlechter"])


if __name__ == "__main__":
    unittest.main()
