"""Was ein gutes Verhalten ist, in dieser Reihenfolge: nichts Unmögliches, nie lange stehen, flüssig, dann erst schnell.

Alles wird je Fall mit dem heutigen Stand verglichen. 1.0 heißt genauso gut wie heute, kleiner ist besser.
"""
# Was Bewegung unnatürlich macht, und wie viel davon schon ohne Belang ist.
SMOOTH = {"rucke": 2.0, "richtungswechsel": 3.0, "rangieren": 2.0, "zittern": 1.0, "leerlauf_s": 5.0, "umweg": 0.3}
# So viele Sekunden Stillstand fallen niemandem auf. Darunter zählt kein Unterschied.
STALL_EASE = 5.0
# Unterschiede unter dieser Größe gelten als gleich, dann entscheidet die nächste Stufe.
STEP_SOLID = 0.05
STEP_SMOOTH = 0.03
# Der schlechteste Teil der Fälle zählt für die Solidität, nicht der Durchschnitt.
WORST_PART = 0.2


def faults(result):
    return len(result.get("verstoesse", [])) + int(result.get("offene_auftraege", 0))


def solid(result, today):
    return (result.get("laengster_stau_s", 0.0) + STALL_EASE) / (today.get("laengster_stau_s", 0.0) + STALL_EASE)


def smooth(result, today):
    parts = [(result.get(name, 0.0) + ease) / (today.get(name, 0.0) + ease) for name, ease in SMOOTH.items()]
    return sum(parts) / len(parts)


def slow(result, today):
    return (today.get("einheiten", 0) + 5.0) / (result.get("einheiten", 0) + 5.0)


def worst(values, part=WORST_PART):
    count = max(1, round(len(values) * part))
    return sum(sorted(values, reverse=True)[:count]) / count


def mean(values):
    return sum(values) / len(values)


def grade(results, today):
    """Zum Sortieren, kleiner ist besser. Eine spätere Stufe entscheidet nur, wenn die davor gleich sind."""
    pairs = list(zip(results, today))
    stalls = [solid(*pair) for pair in pairs]
    motion = [smooth(*pair) for pair in pairs]
    pace = mean([slow(*pair) for pair in pairs])
    # Schneller, aber unnatürlicher als heute: Das Tempo zählt dann nicht.
    if mean(motion) > 1.0 + STEP_SMOOTH:
        pace = max(pace, 1.0)
    solidity = 0.5 * worst(stalls) + 0.5 * mean(stalls)
    return (sum(faults(result) for result in results), round(solidity / STEP_SOLID), round(mean(motion) / STEP_SMOOTH), round(pace, 4))
