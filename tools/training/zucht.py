"""Die Zucht: heutiger Stand und bisher Bester bleiben immer dabei, der Rest entsteht durch Mischen und kleine Änderungen."""
import bewertung
import faelle

LADDER = (0.34, 1.0)  # Nach diesem Anteil der Fälle scheiden die aus, die schon mehr falsch machen als heute.


class Space:
    """Die Stellwerte mit Grenzen. Gerechnet wird in 0 bis 1, damit Meter und Sekunden gleich viel zählen."""

    def __init__(self, table):
        for name, rule in table.items():
            if not rule["unten"] <= rule["heute"] <= rule["oben"] or rule["unten"] == rule["oben"]:
                raise ValueError("%s: heute liegt nicht zwischen unten und oben" % name)
        self.table = dict(sorted(table.items()))

    def today(self):
        return {name: rule["heute"] for name, rule in self.table.items()}

    def fit(self, name, part):
        rule = self.table[name]
        value = rule["unten"] + min(1.0, max(0.0, part)) * (rule["oben"] - rule["unten"])
        step = rule.get("schritt", 0)
        if not step:
            return round(value, 4)
        value = min(rule["oben"], rule["unten"] + round((value - rule["unten"]) / step) * step)
        return int(value) if isinstance(step, int) else round(value, 4)

    def part(self, name, value):
        rule = self.table[name]
        return (value - rule["unten"]) / (rule["oben"] - rule["unten"])

    def child(self, parents, strength, rng):
        one, two = rng.choice(parents), rng.choice(parents)
        child = dict(rng.choice((one, two)))
        for name in self.table:
            if rng.random() < 0.3:
                child[name] = two[name]
        # Nur wenige Werte auf einmal, sonst weiß niemand, was geholfen hat.
        touched = [name for name in self.table if rng.random() < max(0.15, 2.0 / len(self.table))] or [rng.choice(list(self.table))]
        for name in touched:
            new = self.fit(name, self.part(name, child[name]) + rng.gauss(0.0, strength))
            step = self.table[name].get("schritt", 0)
            if step and new == child[name]:
                new = self.fit(name, self.part(name, child[name]) + rng.choice((-1, 1)) * step / (self.table[name]["oben"] - self.table[name]["unten"]))
            child[name] = new
        return child


class Breeding:
    def __init__(self, space, cases, computer, seed, size=10, parents=4, cases_each=20, tell=print):
        self.space, self.computer, self.seed, self.tell = space, computer, seed, tell
        self.size, self.parent_count, self.cases_each = size, parents, cases_each
        if any(faelle.is_hidden(case) for case in cases):
            raise ValueError("Verborgene Fälle gehören nicht ins Training")
        self.draw = faelle.Draw(cases)
        self.best = space.today()
        self.parents = [self.best]
        self.strength = 0.15
        self.generation = 0

    def step(self):
        rng = faelle.rng_for(self.seed, "generation", self.generation)
        today = self.space.today()
        flock = [today] if self.best == today else [today, self.best]
        while len(flock) < self.size:
            child = self.space.child(self.parents + [self.best], self.strength, rng)
            if child not in flock:
                flock.append(child)
        jobs = [(case, rng.randrange(faelle.HIDDEN_SEEDS)) for case in self.draw.pull(self.cases_each, rng)]
        results = {at: [] for at in range(len(flock))}
        alive = list(range(len(flock)))
        for rung in LADDER:
            part = jobs[len(results[0]):max(1, round(len(jobs) * rung))]
            asked = [(at, case, seed) for case, seed in part for at in alive]
            answers = self.computer.ask([{"fall": case, "saat": seed, "werte": flock[at]} for at, case, seed in asked])
            for (at, _case, _seed), answer in zip(asked, answers):
                results[at].append(answer)
            wrong = {at: sum(map(bewertung.faults, results[at])) for at in alive}
            alive = [at for at in alive if at < 2 and flock[at] in (today, self.best) or wrong[at] <= wrong[0]]
        for (case, _seed), answer in zip(jobs, results[0]):
            self.draw.learn(case, min(4.0, bewertung.faults(answer) + answer.get("laengster_stau_s", 0.0) / 20.0))
        grades = {at: bewertung.grade(results[at], results[0]) for at in alive}
        # Bei Gleichstand gewinnt, wer schon länger da ist.
        ranked = sorted(alive, key=lambda at: (grades[at], at))
        old = flock.index(self.best)
        better = grades[ranked[0]] < grades[old]
        # Bringt es etwas, darf es mutiger werden, sonst vorsichtiger.
        self.strength = min(0.3, self.strength * 1.2) if better else max(0.03, self.strength * 0.9)
        self.best = flock[ranked[0]]
        self.parents = [flock[at] for at in ranked[:self.parent_count]]
        self.generation += 1
        self.tell("Generation %d: %d von %d noch dabei, bester %s, heute %s, Schrittweite %.2f, neu gerechnet %d" % (
            self.generation, len(alive), len(flock), grades[ranked[0]], grades[0], self.strength, self.computer.computed))
        return self.best
