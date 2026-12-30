"""Heute gegen Sieger auf Fällen und Saaten, die das Training nie gesehen hat."""
import bewertung
import faelle

# Ab hier ist ein einzelner Fall schlechter als heute, nicht nur anders.
WORSE_STALL_S = 10.0
WORSE_SMOOTH = 1.25


def compare(computer, today, winner, hidden, seed, seeds_each=5):
    rng = faelle.rng_for(seed, "endpruefung")
    jobs = [(case, faelle.HIDDEN_SEEDS + rng.randrange(10 ** 6)) for case in hidden for _ in range(seeds_each)]
    answers = computer.ask([{"fall": case, "saat": number, "werte": values} for case, number in jobs for values in (today, winner)])
    old, new = answers[0::2], answers[1::2]
    worse = []
    for (case, number), before, after in zip(jobs, old, new):
        why = []
        if bewertung.faults(after) > bewertung.faults(before):
            why.append("mehr Verstöße")
        if after.get("laengster_stau_s", 0.0) > before.get("laengster_stau_s", 0.0) + WORSE_STALL_S:
            why.append("steht länger")
        if bewertung.smooth(after, before) > WORSE_SMOOTH:
            why.append("unruhiger")
        if why:
            worse.append({"fall": faelle.name_of(case), "saat": number, "warum": why})
    grades = {"heute": bewertung.grade(old, old), "sieger": bewertung.grade(new, old)}
    # „Klar besser“ heißt eine ganze Stufe, nicht nur ein paar Einheiten mehr.
    clearly = grades["sieger"][:3] < grades["heute"][:3]
    left = sum(map(bewertung.faults, new))
    return {"uebernehmen": clearly and not worse and not left, "klar_besser": clearly, "verstoesse_sieger": left,
            "schlechter": worse, "noten": grades, "laeufe": len(jobs)}
