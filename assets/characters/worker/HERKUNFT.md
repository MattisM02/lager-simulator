# Herkunft

Figur `Construction_Male_07` und Bewegungen aus [Microsoft Rocketbox](https://github.com/microsoft/Microsoft-Rocketbox)
(MIT-Lizenz, siehe `LICENSE.md`; der Lizenztext muss dabeibleiben).

`worker_animations.res` entsteht mit `tools/bake_worker.gd` (idle, sit) und `tools/bake_gaits.gd` (alle Gangarten) aus
diesen Dateien des Originals:

| Bewegung | Original |
|---|---|
| idle | m_idle_neutral_01.max.fbx |
| walk | m_walk_neutral.max.fbx |
| run | m_run_neutral.max.fbx |
| walk_calm, walk_easy | m_walk_neutral_01.max.fbx, m_walk_neutral_02.max.fbx |
| walk_broad, walk_brisk | m_walk_cool_02.max.fbx, m_walk_fast_01.max.fbx |
| walk_f, walk_f_easy, walk_f_brisk | f_walk_neutral.max.fbx, f_walk_neutral_02.max.fbx, f_walk_fast_01.max.fbx |
| run_f | f_run_neutral.max.fbx |
| sprint, sprint_f | m_run_fast_01.max.fbx, f_run_fast_01.max.fbx |
| sit | m_sit_chair_idle_neutral_01.max.fbx |

Das Personal ist aus weiteren Rocketbox-Figuren zusammengesetzt (gleiche Lizenz). `parts/` und `woman.scn` entstehen
mit `tools/bake_people.gd`, danach rundet `tools/refine_people.gd` die Netze. Die Bilder haben 2048 Bildpunkte,
Relief (`_normal`, außer m107) und Glanz (`_gloss`, im Original `_specular`) der Köpfe 1024 (`tools/head_textures.py`):

| Kürzel | Original | Teile |
|---|---|---|
| f101 | Construction_Female_01 | Körper, Kopf, Helm, Skelett |
| m108 | Construction_Male_08 | Körper, Kopf |
| m101, m102, m105 | Construction_Male_02, _03, _06 | Kopf |
| sf003, sf004 | Military_Female_01, _02 | Kopf |
| f170 | Security_Female_01 | Kopf |

`m107_head_bare.jpg`, `m101_head_bare.jpg`, `m102_head_bare.jpg` und `f170_head_bare.jpg` sind dieselben Bilder ohne den hineingemalten Helmschatten, für Köpfe ohne Helm
(`tools/helmet_shadow.py`).

Die Bilder `_head_scalp.jpg` sind dieselben Köpfe ohne gemaltes Haar: Kopfhaut, Schläfen und Nacken mit Haut gefüllt, für Frisuren aus Strähnen und für Glatzen
(`tools/scalp.py`).
