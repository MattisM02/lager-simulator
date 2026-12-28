# Herkunft der Geräusche

Alle Aufnahmen stehen unter **Creative Commons 0 (CC0 1.0)**: frei nutzbar und weiterzugeben, auch ohne Namensnennung.
Sie stammen von [Freesound](https://freesound.org), geladen aus dem Datensatz
[FSD50K](https://zenodo.org/records/4060432) (Fonseca u. a., Zusammenstellung CC BY 4.0). Die Lizenz jeder einzelnen
Aufnahme ist die Angabe in dessen Metadaten (`dev_clips_info_FSD50K.json`, `eval_clips_info_FSD50K.json`).

Alles andere (Kunststoffkörper, Bretter, Motortöne, Hupe, Luft, Öl) ist selbst berechnet.
`python tools/make_sounds.py <Ordner mit den Aufnahmen als Nummer.wav>` baut alle Dateien neu; was mit welcher Aufnahme
geschieht, steht dort in der Funktion mit dem Namen des Geräuschs.

Bearbeitet ist jede: geschnitten, gefiltert, in der Tonhöhe verschoben, geschichtet, auf gleiche Lautheit gebracht.
Lautstärken und Reichweiten im Spiel: Tabellen oben in `scripts/lib/noises.gd`.

## Dateien

`_1`, `_2` … sind Varianten desselben Geräuschs.

| Datei | Aufnahmen (Nummern unten) | Anteil Synthese |
|---|---|---|
| beep.ogg | 196567 | – |
| belt.ogg | 232882 | – |
| brake_1 … _3.wav | 386402 | Synthese mit etwas Aufnahme |
| carton_1 … _6.wav | 215472, 215473, 215476, 334214 | dazu ausschwingender Körper oder Körnung |
| clank_1 … _3.wav | 340494, 386402 | dazu ausschwingender Körper oder Körnung |
| collapse_1 … _2.wav | 159645, 215472, 215476, 253337, 386222, 386223, 386224, 386226, 401619, 426266 | dazu ausschwingender Körper oder Körnung |
| crate_1 … _5.wav | 215476, 426266 | dazu ausschwingender Körper oder Körnung |
| crate_put_1 … _6.wav | 215476, 426266 | dazu ausschwingender Körper oder Körnung |
| crate_wood_1 … _4.wav | 215476, 386226, 426266 | dazu ausschwingender Körper oder Körnung |
| creak_1 … _4.wav | 159645, 215476, 386222, 386223, 386224, 386226 | dazu ausschwingender Körper oder Körnung |
| diesel.ogg | 370189 | Aufnahme, Zündfolge synthetisch |
| fan.ogg | 362431 | Aufnahme im Takt der Flügel moduliert |
| far_1 … _6.wav | 153362, 215476, 386172, 386173, 386222, 386223, 386224, 386226, 414820, 415333 | dazu ausschwingender Körper oder Körnung |
| far_beep_1 … _2.wav | 340707 | – |
| film_1 … _4.wav | 431211, 431213 | – |
| fork.ogg | 327900 | – |
| freewheel.ogg | 433861 | – |
| glass_1 … _5.wav | 215476, 253337, 377987 | – |
| hall.ogg | 362431, 413566 | Aufnahmen, Netzbrummen synthetisch |
| hiss_1 … _2.wav | 386402, 398077 | Synthese (Luftstoß) mit Aufnahme |
| honk_1 … _2.wav | 164626 | Synthese (Zweiklang) mit etwas Aufnahme |
| horn.ogg | 420716 | – |
| impact_1 … _4.wav | 340494, 386218, 54850 | dazu ausschwingender Körper oder Körnung |
| jet.ogg | 189446 | – |
| joint_1 … _6.wav | 105055, 386218 | dazu ausschwingender Körper oder Körnung |
| motor.ogg | 329611 | Aufnahme mit synthetischem Motorton |
| pallet_down_1 … _5.wav | 386222, 386223, 386224, 386226, 431902 | dazu ausschwingender Körper oder Körnung |
| pallet_rack_1 … _4.wav | 340494, 386222, 386223, 386224, 386226 | dazu ausschwingender Körper oder Körnung |
| pallet_up_1 … _4.wav | 159645, 340494, 386222, 386223, 386224, 386226 | dazu ausschwingender Körper oder Körnung |
| rain.ogg | 427549 | – |
| rain_roof.ogg | 420469 | – |
| road.ogg | 3184 | – |
| roll.ogg | 105053, 105059 | – |
| roll_out.ogg | 105059, 262603 | – |
| shutter_1 … _2.wav | 153362, 334683, 340494, 383828, 403546 | – |
| sink.ogg | – | nur Synthese: gefiltertes Rauschen |
| squeal.ogg | 128317, 128331 | – |
| step_1 … _8.wav | 166509, 32635, 32638, 32639, 32642, 32643, 32644, 32646 | dazu ausschwingender Körper oder Körnung |
| step_out_1 … _6.wav | 166509, 32635, 32638, 32639, 32642, 32643, 32644, 32646, 431902 | dazu ausschwingender Körper oder Körnung |
| train.ogg | 434714 | – |
| whirr.ogg | 329611 | Aufnahme mit synthetischem Motorton |
| wood_1 … _5.wav | 386222, 386223, 386224, 386226 | dazu ausschwingender Körper oder Körnung |

## Aufnahmen

| Nummer | Titel | Urheber | Lizenz |
|---|---|---|---|
| [3184](https://freesound.org/s/3184/) | PassingDieselCar.wav | Pingel | CC0 1.0 |
| [32635](https://freesound.org/s/32635/) | Step 1.wav | carrigsound | CC0 1.0 |
| [32638](https://freesound.org/s/32638/) | Step 12.wav | carrigsound | CC0 1.0 |
| [32639](https://freesound.org/s/32639/) | Step 2.wav | carrigsound | CC0 1.0 |
| [32642](https://freesound.org/s/32642/) | Step 5.wav | carrigsound | CC0 1.0 |
| [32643](https://freesound.org/s/32643/) | Step 6.wav | carrigsound | CC0 1.0 |
| [32644](https://freesound.org/s/32644/) | Step 7.wav | carrigsound | CC0 1.0 |
| [32646](https://freesound.org/s/32646/) | Step 9.wav | carrigsound | CC0 1.0 |
| [54850](https://freesound.org/s/54850/) | Rubber Metal Wood Impact Collision Bang | qubodup | CC0 1.0 |
| [105053](https://freesound.org/s/105053/) | Skateboard_Fahren_Kurz.wav | mbezzola | CC0 1.0 |
| [105055](https://freesound.org/s/105055/) | Skateboard_Geraeusch_I.wav | mbezzola | CC0 1.0 |
| [105059](https://freesound.org/s/105059/) | Skateboard_Geraeusch_IX.wav | mbezzola | CC0 1.0 |
| [128317](https://freesound.org/s/128317/) | Yogamat.16.wav | Plexant | CC0 1.0 |
| [128331](https://freesound.org/s/128331/) | Yogamat.7.wav | Plexant | CC0 1.0 |
| [153362](https://freesound.org/s/153362/) | 020_emergency_gate_closing.wav | Lau7 | CC0 1.0 |
| [159645](https://freesound.org/s/159645/) | CHAIR,_WOODEN_SQUEAKS2.wav | rightpurdy | CC0 1.0 |
| [164626](https://freesound.org/s/164626/) | Car_horn_mid.wav | Adam_N | CC0 1.0 |
| [166509](https://freesound.org/s/166509/) | concrete footstep 1 | Yoyodaman234 | CC0 1.0 |
| [189446](https://freesound.org/s/189446/) | Jet Plane Flyby.flac | qubodup | CC0 1.0 |
| [196567](https://freesound.org/s/196567/) | truck backup beeps | tambascot | CC0 1.0 |
| [215472](https://freesound.org/s/215472/) | CardboardBoxes_04.wav | JoeNovice | CC0 1.0 |
| [215473](https://freesound.org/s/215473/) | CardboardBoxes_03.wav | JoeNovice | CC0 1.0 |
| [215476](https://freesound.org/s/215476/) | CardboardBoxes_05.wav | JoeNovice | CC0 1.0 |
| [232882](https://freesound.org/s/232882/) | cardboard_factory_machine-014.wav | lagezon | CC0 1.0 |
| [253337](https://freesound.org/s/253337/) | Wine bottles clinking on a concrete floor | jmayoff | CC0 1.0 |
| [262603](https://freesound.org/s/262603/) | Bike Tire on Cement.wav | EricTuten | CC0 1.0 |
| [327900](https://freesound.org/s/327900/) | Animation Rostrum 001.WAV | cartoonrob | CC0 1.0 |
| [329611](https://freesound.org/s/329611/) | Driver widow up - Suzuki.wav | LOVEBURD | CC0 1.0 |
| [334214](https://freesound.org/s/334214/) | Cardboard Box with Tape | Sethroph | CC0 1.0 |
| [334683](https://freesound.org/s/334683/) | Metal Shed Door Close 1 | Yoyodaman234 | CC0 1.0 |
| [340494](https://freesound.org/s/340494/) | Steel_Sheet_Hitting.wav | mickyman5000 | CC0 1.0 |
| [340707](https://freesound.org/s/340707/) | Forklift_Engine_Turning_Reverse_Mode.wav | mickyman5000 | CC0 1.0 |
| [362431](https://freesound.org/s/362431/) | basement Pravdi st. 24 160928_0260.wav | AlexanderChe | CC0 1.0 |
| [370189](https://freesound.org/s/370189/) | Stationary truck.wav | 238310 | CC0 1.0 |
| [377987](https://freesound.org/s/377987/) | Glass bottles in the box.WAV | 13GPanska_Gorbusinova_Anna | CC0 1.0 |
| [383828](https://freesound.org/s/383828/) | Opening Old Garage Door | deleted_user_7146007 | CC0 1.0 |
| [386172](https://freesound.org/s/386172/) | Chain pulley 750kg - Pulled up 1 short | ldezem | CC0 1.0 |
| [386173](https://freesound.org/s/386173/) | Chain pulley 750kg - Pulled down 1 short | ldezem | CC0 1.0 |
| [386218](https://freesound.org/s/386218/) | Steel - Combination drop short | ldezem | CC0 1.0 |
| [386222](https://freesound.org/s/386222/) | Wood - Chopping 4 | ldezem | CC0 1.0 |
| [386223](https://freesound.org/s/386223/) | Wood - Chopping 1 | ldezem | CC0 1.0 |
| [386224](https://freesound.org/s/386224/) | Wood - Chopping 1 snappy | ldezem | CC0 1.0 |
| [386226](https://freesound.org/s/386226/) | Wood - Steel on Wood 1 | ldezem | CC0 1.0 |
| [386402](https://freesound.org/s/386402/) | Tool-case - Close | ldezem | CC0 1.0 |
| [398077](https://freesound.org/s/398077/) | Steam.wav | SukritSen | CC0 1.0 |
| [401619](https://freesound.org/s/401619/) | Bottle Smash | Roxis_Boy | CC0 1.0 |
| [403546](https://freesound.org/s/403546/) | Shutter_Open_Close.wav | LamaMakesMusic | CC0 1.0 |
| [413566](https://freesound.org/s/413566/) | Refrigerator Hum | p0lter | CC0 1.0 |
| [414820](https://freesound.org/s/414820/) | Opening Garage.mp3 | bokal | CC0 1.0 |
| [415333](https://freesound.org/s/415333/) | bang.wav | harleto | CC0 1.0 |
| [420469](https://freesound.org/s/420469/) | Rain.wav | glitterglass | CC0 1.0 |
| [420716](https://freesound.org/s/420716/) | ship horn very close | tierrafilm@gmail.com | CC0 1.0 |
| [426266](https://freesound.org/s/426266/) | Plastic Drawers Opening.m4a | Clurky | CC0 1.0 |
| [427549](https://freesound.org/s/427549/) | Rain knocking on the window sill - downpour .wav | crazyadamos | CC0 1.0 |
| [431211](https://freesound.org/s/431211/) | sound ripping plastic wrap - homemade.wav | buzzatsea | CC0 1.0 |
| [431213](https://freesound.org/s/431213/) | sounds wrapping something with plastic wrap - homemade.wav | buzzatsea | CC0 1.0 |
| [431902](https://freesound.org/s/431902/) | Footsteps on concrete | callumgrgbrrgbrvb | CC0 1.0 |
| [433861](https://freesound.org/s/433861/) | Bicycle - rear hub ratchet clicking.wav | jodybruchon | CC0 1.0 |
| [434714](https://freesound.org/s/434714/) | distant_train.wav | goinon | CC0 1.0 |
