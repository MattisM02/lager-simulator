"""Fälle: welche dem Training verborgen bleiben, wie neue entstehen und wie ein gefundener Fehler klein wird."""
import copy
import hashlib
import random

HIDDEN_PART = 5
HIDDEN_SEEDS = 10000


def name_of(case):
    return case if isinstance(case, str) else case["name"]


def is_hidden(case):
    """Rund ein Fünftel, nach dem Namen. So bleibt die Aufteilung gleich, wenn neue Fälle dazukommen."""
    return int(hashlib.sha1(name_of(case).encode()).hexdigest(), 16) % HIDDEN_PART == 0


def split(cases):
    return [case for case in cases if not is_hidden(case)], [case for case in cases if is_hidden(case)]


class Draw:
    """Zieht Fälle für eine Generation. Schwere kommen öfter, jeder kommt aber immer wieder vor."""

    def __init__(self, cases):
        self.cases = sorted(cases, key=name_of)
        self.trouble = {name_of(case): 1.0 for case in cases}

    def learn(self, case, trouble):
        name = name_of(case)
        self.trouble[name] = 0.7 * self.trouble[name] + 0.3 * trouble

    def pull(self, count, rng):
        """Verschiedene Fälle, die schwersten zuerst: Wer ausscheidet, scheidet dann früh aus."""
        # Efraimidis und Spirakis: gewichtet ziehen, ohne zurückzulegen.
        ranked = sorted(self.cases, key=lambda case: rng.random() ** (1.0 / (0.25 + self.trouble[name_of(case)])), reverse=True)
        return sorted(ranked[:count], key=lambda case: (-self.trouble[name_of(case)], name_of(case)))


def _value(rule, rng):
    """Eine Regel: [unten, oben] für Zahlen (ganz, wenn beide ganz sind), {"ort": [x0, z0, x1, z1]} oder {"aus": [...]}."""
    if isinstance(rule, dict):
        if "ort" in rule:
            x0, z0, x1, z1 = rule["ort"]
            return [round(rng.uniform(x0, x1), 2), round(rng.uniform(z0, z1), 2)]
        return rng.choice(rule["aus"])
    low, high = rule
    if isinstance(low, bool):
        return rng.random() < 0.5
    return rng.randint(low, high) if isinstance(low, int) and isinstance(high, int) else round(rng.uniform(low, high), 2)


def _part(kinds, rng):
    kind = rng.choice(sorted(kinds))
    return {"art": kind, **{field: _value(rule, rng) for field, rule in sorted(kinds[kind].items())}}


def invent(blocks, rng, most=6):
    """Ein neuer Fall aus den erlaubten Bausteinen. Meist weniges auf einmal, manchmal alles."""
    case = {field: _value(rule, rng) for field, rule in sorted(blocks["felder"].items())}
    count = min(most, 1 + int(rng.expovariate(0.6)))
    case["dinge"], case["ereignisse"] = [], []
    for i in range(count):
        kinds = [group for group in ("dinge", "ereignisse") if blocks.get(group)]
        group = rng.choice(kinds)
        case[group].append(_part(blocks[group], rng))
    for event in case["ereignisse"]:
        event.setdefault("zeit", rng.randint(1, max(1, int(case.get("dauer", 60) * 0.6))))
    case["ereignisse"].sort(key=lambda event: event["zeit"])
    return named(case)


def named(case, before="zufall"):
    case = {key: value for key, value in case.items() if key != "name"}
    text = repr(sorted((key, repr(value)) for key, value in case.items()))
    return {"name": "%s_%s" % (before, hashlib.sha1(text.encode()).hexdigest()[:10]), **case}


def shrink(case, blocks, still_fails, most=60):
    """Macht einen Fall kleiner, solange der Fehler bleibt: erst Teile weg, dann Zahlen herunter."""
    best, tries = copy.deepcopy(case), 0
    changed = True
    while changed:
        changed = False
        for smaller in _smaller(best, blocks):
            if tries >= most:
                return named(best, "gefunden")
            tries += 1
            if still_fails(named(smaller)):
                best, changed = smaller, True
                break
    return named(best, "gefunden")


def _smaller(case, blocks):
    for group in ("dinge", "ereignisse"):
        parts = case.get(group, [])
        if len(parts) > 2:
            half = len(parts) // 2
            yield {**case, group: parts[half:]}
            yield {**case, group: parts[:half]}
        for at in range(len(parts)):
            yield {**case, group: parts[:at] + parts[at + 1:]}
    for field, rule in sorted(blocks["felder"].items()):
        if isinstance(rule, dict) or field not in case:
            continue
        low = rule[0]
        if isinstance(low, bool):
            if case[field]:
                yield {**case, field: False}
        elif case[field] > low:
            half = low + (case[field] - low) / 2
            half = int(half) if isinstance(low, int) else round(half, 2)
            for value in dict.fromkeys((low, half)):
                yield {**case, field: value}


def rng_for(*words):
    """Eigener Zufall je Zweck. So ändert ein zusätzlicher Wurf an einer Stelle nichts an den anderen."""
    return random.Random("/".join(str(word) for word in words))
