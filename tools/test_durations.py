"""Schreibt tests/durations.json aus den Protokollen eines grünen CI-Laufs. Danach verteilt tests/run_tests.gd die Teile.

    python tools/test_durations.py <Nummer des Laufs>      (braucht gh mit Zugriff auf das Repo)
"""
import json
import re
import subprocess
import sys
from datetime import datetime
from pathlib import Path

LINE = re.compile(r"(\d{4}-\d\d-\d\dT[\d:]+\.\d{6})\d*Z (.*)")
TEST = re.compile(r"(?:ok|ROT)\s+(\S+ :: \S+)")
# Kürzeres steht nicht in der Liste, siehe USUAL_SECONDS in run_tests.gd.
SHORTEST = 1.0


def gh(*args):
    return subprocess.run(["gh", *args], capture_output=True, text=True, encoding="utf-8", check=True).stdout


times = {}
for job in json.loads(gh("run", "view", sys.argv[1], "--json", "jobs"))["jobs"]:
    if not job["name"].startswith("teil"):
        continue
    before = None
    for line in gh("run", "view", "--job", str(job["databaseId"]), "--log").splitlines():
        found = LINE.search(line)
        if not found:
            continue
        now = datetime.fromisoformat(found[1])
        test = TEST.match(found[2])
        if test and before:
            times[test[1]] = round((now - before).total_seconds(), 1)
        if test or "run_tests.gd" in found[2]:
            before = now
if not times:
    sys.exit("Keine Tests in diesem Lauf gefunden.")
long = {name: spent for name, spent in sorted(times.items()) if spent >= SHORTEST}
target = Path(__file__).parent.parent / "tests" / "durations.json"
target.write_text(json.dumps(long, indent="\t", ensure_ascii=False) + "\n", encoding="utf-8", newline="\n")
rest = [spent for spent in times.values() if spent < SHORTEST]
print(f"{len(times)} Tests, {sum(times.values()):.0f} s, davon {len(long)} in der Liste, die übrigen im Mittel {sum(rest) / max(len(rest), 1):.2f} s")
