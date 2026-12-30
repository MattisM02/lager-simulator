# Herkunft der Geräusche

Alle Aufnahmen stammen aus dem frei herunterladbaren Datensatz [FSD50K](https://zenodo.org/records/4060432)
(Fonseca, Favory, Pons, Font, Serra: „FSD50K: an Open Dataset of Human-Labeled Sound Events“), einzeln geladen vom Spiegel
[Fhrozen/FSD50k](https://huggingface.co/datasets/Fhrozen/FSD50k). Ursprünglich lagen sie auf Freesound.

**Lizenz der Aufnahmen:** Creative Commons 0 ([CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/)), frei nutzbar und
weiterzugeben. **Diese Angabe stammt aus den Metadaten des Datensatzes** (`dev_clips_info_FSD50K.json` und
`eval_clips_info_FSD50K.json` in [FSD50K.metadata.zip](https://zenodo.org/records/4060432/files/FSD50K.metadata.zip), je Aufnahme
das Feld `license`). Auf den einzelnen Freesound-Seiten wurde sie nicht nachgeprüft.

**Lizenz des Datensatzes als Sammlung:** [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/), siehe Datei `LICENSE-DATASET` in
[FSD50K.doc.zip](https://zenodo.org/records/4060432/files/FSD50K.doc.zip). Verändert wurde alles, siehe unten.

Alles andere (Kunststoffkörper, Bretter, Motortöne, Hupe, Luft, Öl) ist selbst berechnet.
`python tools/make_sounds.py <Ordner mit den Aufnahmen als Nummer.wav>` baut alle Dateien neu; was mit welcher Aufnahme
geschieht, steht dort in der Funktion mit dem Namen des Geräuschs.

Bearbeitet ist jede: geschnitten, gefiltert, in der Tonhöhe verschoben, geschichtet, auf gleiche Lautheit gebracht.
Lautstärken und Reichweiten im Spiel: Tabellen oben in `scripts/lib/noises.gd`.

## Dateien

`_1`, `_2` … sind Varianten desselben Geräuschs.

| Datei | Aufnahmen (Nummern unten) | Anteil Synthese |
|---|---|---|
| agree_1 … _4.ogg | – | ganz synthetisch, keine echten Stimmen |
| beep.ogg | 196567 | – |
| belt.ogg | 232882 | – |
| bin_glass_1 … _3.ogg | 164539, 194698, 331925, 331927, 378321, 427390 | dazu einzeln gesetzte Splitter |
| bin_throw_1 … _4.ogg | 215476, 427390 | – |
| bird_1 … _6.ogg | 394851, 427040 | – |
| blinker.ogg | 414763 | – |
| bottle_break_1 … _5.wav | 127543, 164539, 194698, 331925, 331927, 378285, 378321, 389804, 401619 | dazu synthetischer Schwall und einzeln gesetzte Splitter |
| brake_1 … _3.wav | 386402 | Synthese mit etwas Aufnahme |
| bt_brake_1 … _3.ogg | 340494, 386218, 386402 | – |
| bt_empty.ogg | 340494, 386218 | – |
| bt_fork_1 … _4.ogg | 340494, 386218 | – |
| bt_heavy.ogg | 386222, 386223, 386224, 386226, 398683 | – |
| bt_honk_1 … _2.ogg | – | – |
| bt_joint_1 … _4.wav | 54850, 105055 | – |
| bt_motor.ogg | 133751, 364866 | – |
| bt_off_1 … _2.ogg | 386402 | – |
| bt_on_1 … _2.ogg | 340686, 386402, 433669 | – |
| bt_pedal_1 … _3.wav | 32635, 32638, 32639, 32642, 32643, 32644, 32646, 166509, 386402 | dazu ein leiser Stoß |
| bt_pump.ogg | 327900, 340686 | – |
| bt_roll.ogg | 105053, 105059, 398683 | – |
| bt_seat_1 … _2.ogg | 371023, 386402, 400385 | – |
| bt_step_1 … _4.ogg | 421134, 421141, 421147 | – |
| bt_thud_1 … _4.ogg | 215472, 215473, 386222, 386223, 386224, 386226, 426266 | – |
| bustle.ogg | 105053, 215476, 260122, 260123, 386222, 386223, 386224, 386226, 426266, 431902 | aus eigenen Geräuschen und Schnipseln gesetzt |
| canteen.ogg | 105053, 105059, 214850, 260122, 260123 | – |
| car_door_1 … _3.ogg | 157257, 387983, 404300 | – |
| car_inside.ogg | 404975 | dazu synthetisches Reifenrauschen |
| car_start_1 … _2.ogg | 401558, 404299 | – |
| chair_1 … _3.ogg | 105055, 264154, 371023, 400385 | dazu synthetisches Polster |
| clank_1 … _3.ogg | 340494, 386402 | dazu ausschwingender Körper oder Körnung |
| clothes_1 … _3.ogg | 388477 | Rascheln synthetisch |
| coffee_1 … _2.ogg | 153290, 327900, 414763, 432775 | Pumpe synthetisch |
| collapse_1 … _2.ogg | 159645, 215472, 215476, 253337, 386222, 386223, 386224, 386226, 401619, 426266 | dazu ausschwingender Körper oder Körnung |
| crank.ogg | 410557 | dazu leises Rauschen |
| crate_1 … _5.wav | 215476, 426266 | dazu ausschwingender Körper oder Körnung |
| crate_put_1 … _6.wav | 215476, 426266 | dazu ausschwingender Körper oder Körnung |
| crate_wood_1 … _4.ogg | 215476, 386226, 426266 | dazu ausschwingender Körper oder Körnung |
| creak_1 … _4.ogg | 159645, 215476, 386222, 386223, 386224, 386226 | dazu ausschwingender Körper oder Körnung |
| crickets.ogg | 428679 | – |
| cubicle_bolt_1 … _3.ogg | 340494, 386402, 390858, 398919 | – |
| diesel.ogg | 370189 | Aufnahme, Zündfolge synthetisch |
| dock_plate_1 … _4.ogg | 54850, 340494, 386218 | – |
| dock_plate_big_1 … _4.ogg | 54850, 340494, 386218 | – |
| door_close_1 … _3.ogg | 394946, 424160, 428347 | – |
| door_closer.ogg | 406190 | – |
| door_open_1 … _3.ogg | 394946, 428347 | dazu synthetisches Dichtungsgeräusch |
| drip_1 … _6.wav | 418009, 418010 | – |
| drop_box_1 … _3.wav | 253337, 419471, 426266 | – |
| drop_cans_1 … _4.wav | 141680, 215472, 215473 | – |
| drop_carton_1 … _4.wav | 215472, 215473, 215476 | – |
| drop_crate_1 … _4.wav | 426266 | – |
| drop_glass_1 … _4.wav | 215472, 215473, 253337, 419471 | – |
| drop_pouch_1 … _3.wav | 178846, 400927 | – |
| drop_sack_1 … _3.wav | 178846 | – |
| drop_shrink_1 … _3.wav | 215476, 388572 | – |
| duck_1 … _3.ogg | 221650 | – |
| far_1 … _6.ogg | 153362, 215476, 386172, 386173, 386222, 386223, 386224, 386226, 414820, 415333 | dazu ausschwingender Körper oder Körnung |
| far_beep_1 … _2.ogg | 340707 | – |
| fizz_1 … _3.ogg | – | Zischen und Perlen synthetisch, darunter Wasser |
| flush_1 … _2.ogg | 202049, 386402, 389447 | – |
| fork.ogg | 327900 | – |
| fork_bump_1 … _4.ogg | 340494, 386222, 386223, 386224, 386226 | – |
| fork_button_1 … _3.wav | 215476, 249931 | – |
| fork_enter_1 … _3.ogg | 340494, 386222, 386223, 386224, 386226, 390858 | – |
| freewheel.ogg | 433861 | – |
| glass_door_1 … _3.ogg | 330276, 340494, 360497 | dazu schwingende Scheibe |
| gull_1 … _5.ogg | 174905, 331685 | – |
| hall.ogg | 362431, 413566 | Aufnahmen, Netzbrummen synthetisch |
| hand_dryer.ogg | 352266, 352271 | – |
| hand_dryer_stop_1 … _2.ogg | 352266, 352271 | – |
| hand_grip_1 … _4.wav | 215476 | Reiben synthetisch |
| handle_glass_1 … _3.ogg | 32635, 32638, 32639, 32642, 32643, 32644, 32646, 166509, 386402 | – |
| handle_steel_1 … _3.ogg | 386402, 429130 | – |
| handle_wood_1 … _3.ogg | 398919, 413272 | – |
| hanger_1 … _4.ogg | 386218, 390858 | – |
| hiss_1 … _2.ogg | 386402, 398077 | Synthese (Luftstoß) mit Aufnahme |
| hj_motor.ogg | 329611 | dazu leises Rauschen |
| hj_pump.ogg | 327900 | dazu leises Rauschen |
| hj_roll.ogg | 105053, 105059 | dazu leises Rauschen |
| honk_1 … _2.ogg | 164626 | Synthese (Zweiklang) mit etwas Aufnahme |
| horn.ogg | 420716 | – |
| impact_1 … _4.wav | 54850, 340494, 386218 | dazu ausschwingender Körper oder Körnung |
| jack_answer_1 … _2.ogg | – | ganz synthetisch |
| jack_drive.ogg | 105053, 329611 | dazu synthetischer Motorton |
| jack_stop_1 … _2.ogg | 386402 | dazu synthetischer Ton |
| jet.ogg | 189446 | – |
| joint_1 … _3.wav | 105055, 386218 | dazu ausschwingender Körper oder Körnung |
| jump_1 … _3.wav | 32635, 32638, 32639, 32642, 32643, 32644, 32646, 166509, 390858 | Stoff synthetisch |
| keys_1 … _4.ogg | 433669 | – |
| land_1 … _4.wav | 32635, 32638, 32639, 32642, 32643, 32644, 32646, 166509 | Stoff synthetisch |
| land_heavy_1 … _3.ogg | 215472, 215473, 386218 | Körper und Stoff synthetisch |
| land_load_1 … _3.ogg | 215476, 426266 | Kunststoff synthetisch |
| land_metal_1 … _3.ogg | 32635, 32638, 32639, 32642, 32643, 32644, 32646, 166509, 421134, 421141, 421147 | Dröhnen synthetisch |
| land_wood_1 … _3.ogg | 32635, 32638, 32639, 32642, 32643, 32644, 32646, 166509, 386222, 386223, 386224, 386226 | Holzkörper dazu synthetisch |
| layer_full_1 … _3.ogg | 215476 | dazu dumpfes Aufsetzen |
| light_switch_1 … _3.wav | 249931, 426266 | – |
| lights_on_1 … _2.ogg | 386402 | Brummen und Klicken synthetisch |
| load_sway.ogg | 13842, 215476 | – |
| locker_close_1 … _3.ogg | 209656, 386402 | dazu schwingendes Blech |
| locker_open_1 … _3.ogg | 209656, 386402 | dazu schwingendes Blech |
| matze_grumble_1 … _4.ogg | 403936 | – |
| matze_keys_1 … _3.ogg | 433669 | – |
| matze_sigh_1 … _3.ogg | 398944, 399641, 399642 | – |
| matze_tap_1 … _3.ogg | 32635, 32638, 32639, 32642, 32643, 32644, 32646, 166509 | – |
| matze_throat_1 … _3.ogg | 432377 | – |
| meeting.ogg | 32635, 32638, 32639, 32642, 32643, 32644, 32646, 166509, 260122, 260123 | kurze, dumpfe Schnipsel ohne verständliche Worte |
| motor.ogg | 329611 | Aufnahme mit synthetischem Motorton |
| office.ogg | 105053, 136251, 386222, 386223, 386224, 386226, 431902 | – |
| pallet_down_1 … _5.ogg | 386222, 386223, 386224, 386226, 431902 | dazu ausschwingender Körper oder Körnung |
| pallet_down_full_1 … _4.ogg | 215472, 215473, 386222, 386223, 386224, 386226, 426266 | – |
| pallet_drag.ogg | 325585, 390858 | – |
| pallet_rack_1 … _4.ogg | 340494, 386222, 386223, 386224, 386226 | dazu ausschwingender Körper oder Körnung |
| pallet_ram_1 … _4.ogg | 54850, 386222, 386223, 386224, 386226, 390858 | – |
| pallet_scrape.ogg | 221650, 390858 | – |
| pallet_up_1 … _4.ogg | 159645, 340494, 386222, 386223, 386224, 386226 | dazu ausschwingender Körper oder Körnung |
| pallet_up_full_1 … _3.ogg | 159645, 340494, 386222, 386223, 386224, 386226, 426266 | – |
| paper_towel_1 … _3.ogg | 215476, 390864, 397448 | – |
| passage.ogg | 105053, 386222, 386223, 386224, 386226, 398683 | – |
| punch_clock_1 … _3.ogg | 215476, 386226, 396467 | Ton synthetisch |
| put_box_1 … _5.wav | 416288, 426266 | dazu dumpfes Aufsetzen und Kunststoff |
| put_cans_1 … _5.wav | 215476, 398981 | dazu schwingende Blechböden |
| put_carton_1 … _5.wav | 215476 | dazu dumpfes Aufsetzen |
| put_empty_1 … _3.wav | 215476, 364734 | – |
| put_glass_1 … _4.wav | 215476, 253337, 419471 | – |
| put_pouch_1 … _3.wav | 388650, 400927 | – |
| put_rolls_1 … _5.wav | 388572 | fast ganz synthetisch, dazu etwas Folie |
| put_sack_1 … _3.wav | 388650, 409608 | dazu dumpfes Aufsetzen und Rieseln |
| put_shrink_1 … _3.wav | 13842, 388572 | dazu dumpfes Aufsetzen und PET |
| rain.ogg | 427549 | – |
| rain_car.ogg | 420469 | dazu einzelne synthetische Tropfen |
| rain_roof.ogg | 420469 | – |
| rattle.ogg | 426266 | dazu ausschwingender Körper |
| rattle_hit_1 … _5.wav | 426266 | dazu ausschwingender Körper |
| road.ogg | 3184 | – |
| roll.ogg | 105053, 105059 | – |
| roll_out.ogg | 105059, 262603 | – |
| roll_wet.ogg | 396488, 396489 | – |
| scrub_brush.ogg | 396489, 409608 | nur Schnitt und Drehtakt |
| scrub_key_1 … _2.ogg | 386402, 433669 | dazu brummendes Schütz |
| scrub_motor.ogg | 329611 | Heulen des Getriebes und Bürstenkohlen synthetisch |
| scrub_stop_1 … _2.ogg | 146200, 386774 | – |
| scrub_vac.ogg | 146200, 386774 | – |
| scrub_vac_wet.ogg | 146200, 386774 | – |
| shards_1 … _5.ogg | 164539, 194698, 331925, 331927, 378321 | aus einzelnen Splittern zufällig gesetzt |
| shift_bell_1 … _2.ogg | – | ganz synthetisch |
| shut_glass_1 … _3.ogg | 330276, 386402 | – |
| shut_steel_1 … _3.ogg | 386402, 406197, 429130 | – |
| shut_wood_1 … _3.ogg | 398919, 413272, 413274 | – |
| shutter_1 … _2.ogg | 153362, 334683, 340494, 383828, 403546 | – |
| sink.ogg | – | nur Synthese: gefiltertes Rauschen |
| slide.ogg | 221650 | – |
| slide_carton_1 … _3.wav | 364734 | – |
| slide_crate_1 … _3.wav | 188204 | – |
| slide_foil_1 … _3.wav | 388572 | – |
| slide_wet.ogg | 221650, 249911 | – |
| soap_1 … _3.ogg | 215476, 386402 | – |
| spill_1 … _3.ogg | 202529 | – |
| squeal.ogg | 128317, 128331 | – |
| squeegee_1 … _3.ogg | 249911, 340494, 386222, 386223, 386224, 386226 | – |
| staff_grab_1 … _4.wav | 13842, 215476 | – |
| staff_put_1 … _4.wav | 215476 | dazu ein leiser Stoß |
| stair_1 … _4.ogg | 32635, 32638, 32639, 32642, 32643, 32644, 32646, 166509, 421134, 421141, 421147 | dazu nachklingendes Geländer |
| step_1 … _8.wav | 32635, 32638, 32639, 32642, 32643, 32644, 32646, 166509 | dazu ausschwingender Körper oder Körnung |
| step_concrete_1 … _6.wav | 32635, 32638, 32639, 32642, 32643, 32644, 32646, 166509, 221650 | – |
| step_load_1 … _4.wav | 215476 | Reiben synthetisch, dazu ein leiser Stoß |
| step_out_1 … _6.wav | 32635, 32638, 32639, 32642, 32643, 32644, 32646, 166509, 431902 | dazu ausschwingender Körper oder Körnung |
| step_spill_1 … _6.ogg | 249911, 335760 | – |
| step_tile_1 … _6.wav | 32635, 32638, 32639, 32642, 32643, 32644, 32646, 138058, 166509 | – |
| step_wet_1 … _6.wav | 335760 | dazu synthetischer Spritzer |
| sweep_1 … _5.ogg | 164539, 194698, 331925, 331927, 378321, 409608 | Besenstrich aus Pinselstrichen, dazu Splitter |
| swing_glass_1 … _3.ogg | 360497, 429130 | – |
| swing_steel_1 … _3.ogg | 406197, 429130 | – |
| swing_wood_1 … _3.ogg | 413272, 429130 | – |
| tank_drain.ogg | 202529, 411761, 417992 | – |
| tap.ogg | 397252, 433886 | – |
| tap_turn_1 … _3.ogg | 340494, 386402 | – |
| thumb_click_1 … _3.wav | 414763, 426266 | – |
| thumb_spring_1 … _3.wav | 414763 | dazu leises Rauschen |
| tiller_grab_1 … _3.ogg | 215476, 386402, 390858 | – |
| tiller_up_1 … _3.ogg | 215476, 386402, 414763 | Gasfeder synthetisch |
| tj_pump.ogg | 327900, 398919 | dazu leises Rauschen |
| tj_sink.ogg | – | ganz synthetisch |
| tj_stop_1 … _3.ogg | 340494, 386218, 386402 | dazu ein leiser Stoß |
| train.ogg | 434714 | – |
| typing_1 … _3.ogg | 389512, 423648 | nur Schnitt |
| ui_branch_1.wav | 386402 | – |
| ui_buy_1.wav | 215476, 386226, 400115 | – |
| ui_close_1.wav | 215476, 386402 | – |
| ui_coin_1.wav | 400112, 400115 | – |
| ui_denied_1.wav | 386222, 386223, 386224, 386226 | – |
| ui_goal_1.wav | – | nur Synthese: Gong |
| ui_grip_1.wav | 426266 | Scannerton synthetisch |
| ui_learn_1.wav | 386402 | – |
| ui_level_1.wav | – | nur Synthese: Gong |
| ui_tick_1.wav | – | nur Synthese: Ratsche |
| ui_won_1_1.wav | – | nur Synthese: Gong |
| ui_won_2_1.wav | – | nur Synthese: Gong |
| ui_won_3_1.wav | – | nur Synthese: Gong |
| ui_won_4_1.wav | – | nur Synthese: Gong |
| ui_won_5_1.wav | – | nur Synthese: Gong |
| ui_open_1.wav | 215476, 386402 | – |
| ui_payout_1.wav | 215476, 400112, 400115 | Gong synthetisch |
| ui_payout_less_1.wav | 215476, 400112 | Ton synthetisch |
| ui_pick_1.wav | 215476 | – |
| ui_precise_1.wav | 340494 | Gong und Scannerton synthetisch |
| ui_ready_1.wav | 414763 | Ton synthetisch |
| ui_rush_1.wav | – | nur Synthese: Scannerton |
| vending_1 … _2.ogg | 250194, 414763 | – |
| water_cooler_1 … _2.ogg | 178846, 386402, 414077 | – |
| wc_fan.ogg | 406448 | – |
| wheel_spill_1 … _4.ogg | 249911, 396488 | – |
| whirr.ogg | 329611 | Aufnahme mit synthetischem Motorton |
| wind.ogg | 79253, 337692 | – |
| wipers.ogg | 349188 | Reiben synthetisch |
| wobble_1 … _4.wav | 13842, 215476 | Knarren synthetisch, dazu Reiben |
| wood_1 … _5.ogg | 386222, 386223, 386224, 386226 | dazu ausschwingender Körper oder Körnung |

## Aufnahmen

„Teil“ sagt, in welcher der beiden Metadaten-Dateien die Lizenz steht.

| Nummer | Titel | Urheber | Lizenz | Teil |
|---|---|---|---|---|
| [3184](https://freesound.org/s/3184/) | PassingDieselCar.wav | Pingel | CC0 1.0 | dev |
| [13842](https://freesound.org/s/13842/) | 1.wav | adcbicycle | CC0 1.0 | dev |
| [32635](https://freesound.org/s/32635/) | Step 1.wav | carrigsound | CC0 1.0 | dev |
| [32638](https://freesound.org/s/32638/) | Step 12.wav | carrigsound | CC0 1.0 | dev |
| [32639](https://freesound.org/s/32639/) | Step 2.wav | carrigsound | CC0 1.0 | dev |
| [32642](https://freesound.org/s/32642/) | Step 5.wav | carrigsound | CC0 1.0 | dev |
| [32643](https://freesound.org/s/32643/) | Step 6.wav | carrigsound | CC0 1.0 | dev |
| [32644](https://freesound.org/s/32644/) | Step 7.wav | carrigsound | CC0 1.0 | dev |
| [32646](https://freesound.org/s/32646/) | Step 9.wav | carrigsound | CC0 1.0 | dev |
| [54850](https://freesound.org/s/54850/) | Rubber Metal Wood Impact Collision Bang | qubodup | CC0 1.0 | dev |
| [79253](https://freesound.org/s/79253/) | Wind in Stanford Trees.wav | RoofDog | CC0 1.0 | dev |
| [105053](https://freesound.org/s/105053/) | Skateboard_Fahren_Kurz.wav | mbezzola | CC0 1.0 | dev |
| [105055](https://freesound.org/s/105055/) | Skateboard_Geraeusch_I.wav | mbezzola | CC0 1.0 | dev |
| [105059](https://freesound.org/s/105059/) | Skateboard_Geraeusch_IX.wav | mbezzola | CC0 1.0 | dev |
| [127543](https://freesound.org/s/127543/) | Glass-Hit.wav | romulofs | CC0 1.0 | dev |
| [128317](https://freesound.org/s/128317/) | Yogamat.16.wav | Plexant | CC0 1.0 | dev |
| [128331](https://freesound.org/s/128331/) | Yogamat.7.wav | Plexant | CC0 1.0 | dev |
| [133751](https://freesound.org/s/133751/) | electric car | wishniak | CC0 1.0 | dev |
| [136251](https://freesound.org/s/136251/) | Office Air-Con unit (Wind) | JaimeLopes | CC0 1.0 | dev |
| [138058](https://freesound.org/s/138058/) | walking_footsteps_tennis_shoes_tile_floor_4.wav | daboy291 | CC0 1.0 | dev |
| [141680](https://freesound.org/s/141680/) | Tins and Bottles being thrown into box_onto floor.aif | DJ Burnham | CC0 1.0 | dev |
| [146200](https://freesound.org/s/146200/) | Vacuum Cleaner.wav | brumbar | CC0 1.0 | dev |
| [153290](https://freesound.org/s/153290/) | Coffee machine steam | gerardcatala | CC0 1.0 | dev |
| [153362](https://freesound.org/s/153362/) | 020_emergency_gate_closing.wav | Lau7 | CC0 1.0 | dev |
| [157257](https://freesound.org/s/157257/) | autotuer1.wav | baujahr66 | CC0 1.0 | dev |
| [159645](https://freesound.org/s/159645/) | CHAIR,_WOODEN_SQUEAKS2.wav | rightpurdy | CC0 1.0 | dev |
| [164539](https://freesound.org/s/164539/) | Hammer and Bottle Smash FF197.aif | martinimeniscus | CC0 1.0 | dev |
| [164626](https://freesound.org/s/164626/) | Car_horn_mid.wav | Adam_N | CC0 1.0 | dev |
| [166509](https://freesound.org/s/166509/) | concrete footstep 1 | Yoyodaman234 | CC0 1.0 | dev |
| [174905](https://freesound.org/s/174905/) | 110728_01 (6) seagull.wav | toiletrolltube | CC0 1.0 | dev |
| [178846](https://freesound.org/s/178846/) | plasticsack.wav | j1987 | CC0 1.0 | dev |
| [188204](https://freesound.org/s/188204/) | Wooden chair, slide scrape on wood floor.wav | SpliceSound | CC0 1.0 | dev |
| [189446](https://freesound.org/s/189446/) | Jet Plane Flyby.flac | qubodup | CC0 1.0 | dev |
| [194698](https://freesound.org/s/194698/) | PieceofWoodonGlass01.wav | kingsrow | CC0 1.0 | dev |
| [196567](https://freesound.org/s/196567/) | truck backup beeps | tambascot | CC0 1.0 | dev |
| [202049](https://freesound.org/s/202049/) | Toilet Flushing | DeantheDinosauce | CC0 1.0 | dev |
| [202529](https://freesound.org/s/202529/) | Tap running | peridactyloptrix | CC0 1.0 | dev |
| [209656](https://freesound.org/s/209656/) | 20131203_Closing Locker _ZoomH2nXY.wav | Soundscape_Leuphana | CC0 1.0 | eval |
| [214850](https://freesound.org/s/214850/) | coffeeCupAndSpoon_01.wav | kikuchiyo | CC0 1.0 | dev |
| [215472](https://freesound.org/s/215472/) | CardboardBoxes_04.wav | JoeNovice | CC0 1.0 | dev |
| [215473](https://freesound.org/s/215473/) | CardboardBoxes_03.wav | JoeNovice | CC0 1.0 | dev |
| [215476](https://freesound.org/s/215476/) | CardboardBoxes_05.wav | JoeNovice | CC0 1.0 | dev |
| [221650](https://freesound.org/s/221650/) | Footstep Drag Indoors .wav | abbahoot | CC0 1.0 | dev |
| [232882](https://freesound.org/s/232882/) | cardboard_factory_machine-014.wav | lagezon | CC0 1.0 | dev |
| [249911](https://freesound.org/s/249911/) | footsteps in a water puddle | hintringer | CC0 1.0 | dev |
| [249931](https://freesound.org/s/249931/) | pressing a light toggle switch | hintringer | CC0 1.0 | dev |
| [250194](https://freesound.org/s/250194/) | Vending machine | Emma7073 | CC0 1.0 | dev |
| [253337](https://freesound.org/s/253337/) | Wine bottles clinking on a concrete floor | jmayoff | CC0 1.0 | dev |
| [260122](https://freesound.org/s/260122/) | Indoor adult murmur, medium group.wav | SpliceSound | CC0 1.0 | dev |
| [260123](https://freesound.org/s/260123/) | Indoor adult murmur, large group.wav | SpliceSound | CC0 1.0 | dev |
| [262603](https://freesound.org/s/262603/) | Bike Tire on Cement.wav | EricTuten | CC0 1.0 | dev |
| [264154](https://freesound.org/s/264154/) | creak8.wav | Reitanna | CC0 1.0 | dev |
| [325585](https://freesound.org/s/325585/) | Sliding Noise V2.wav | cbenci | CC0 1.0 | dev |
| [327900](https://freesound.org/s/327900/) | Animation Rostrum 001.WAV | cartoonrob | CC0 1.0 | eval |
| [329611](https://freesound.org/s/329611/) | Driver widow up - Suzuki.wav | LOVEBURD | CC0 1.0 | dev |
| [330276](https://freesound.org/s/330276/) | Door office slam 1.wav | Adam_N | CC0 1.0 | dev |
| [331685](https://freesound.org/s/331685/) | GullsChatter.wav | LouisDirector | CC0 1.0 | dev |
| [331925](https://freesound.org/s/331925/) | Bris-011.wav | Andre_Desartistes | CC0 1.0 | dev |
| [331927](https://freesound.org/s/331927/) | Bris-013.wav | Andre_Desartistes | CC0 1.0 | dev |
| [334683](https://freesound.org/s/334683/) | Metal Shed Door Close 1 | Yoyodaman234 | CC0 1.0 | dev |
| [335760](https://freesound.org/s/335760/) | wet_rubber_footsteps.wav | j1987 | CC0 1.0 | dev |
| [337692](https://freesound.org/s/337692/) | Soft Wind Blowing.wav | Aeonemi | CC0 1.0 | dev |
| [340494](https://freesound.org/s/340494/) | Steel_Sheet_Hitting.wav | mickyman5000 | CC0 1.0 | dev |
| [340686](https://freesound.org/s/340686/) | JCB_Hydraulic_Power_Steering.wav | mickyman5000 | CC0 1.0 | dev |
| [340707](https://freesound.org/s/340707/) | Forklift_Engine_Turning_Reverse_Mode.wav | mickyman5000 | CC0 1.0 | dev |
| [349188](https://freesound.org/s/349188/) | Car Windshield Wipers | weaveofk | CC0 1.0 | dev |
| [352266](https://freesound.org/s/352266/) | Hand Dryer 4 (no hand movement) .wav | 1chris.murray1 | CC0 1.0 | dev |
| [352271](https://freesound.org/s/352271/) | Hand Dryer 7 (hand movement) .wav | 1chris.murray1 | CC0 1.0 | dev |
| [360497](https://freesound.org/s/360497/) | Office door | chrillz3r | CC0 1.0 | dev |
| [362431](https://freesound.org/s/362431/) | basement Pravdi st. 24 160928_0260.wav | AlexanderChe | CC0 1.0 | dev |
| [364734](https://freesound.org/s/364734/) | handle-tear-cardboard-box.wav | newagesoup | CC0 1.0 | dev |
| [364866](https://freesound.org/s/364866/) | Japan_Tokyo_Train_Departing_Engine.wav | RutgerMuller | CC0 1.0 | dev |
| [370189](https://freesound.org/s/370189/) | Stationary truck.wav | 238310 | CC0 1.0 | dev |
| [371023](https://freesound.org/s/371023/) | Squeaking Chair.wav | theshuggie | CC0 1.0 | dev |
| [378285](https://freesound.org/s/378285/) | destruction of bottle.wav | 13GPanska_Langerova_Lucie | CC0 1.0 | dev |
| [378321](https://freesound.org/s/378321/) | broken_glass.wav | 13F_Panska_Tlolkova_Matilda | CC0 1.0 | dev |
| [383828](https://freesound.org/s/383828/) | Opening Old Garage Door | deleted_user_7146007 | CC0 1.0 | eval |
| [386172](https://freesound.org/s/386172/) | Chain pulley 750kg - Pulled up 1 short | ldezem | CC0 1.0 | dev |
| [386173](https://freesound.org/s/386173/) | Chain pulley 750kg - Pulled down 1 short | ldezem | CC0 1.0 | dev |
| [386218](https://freesound.org/s/386218/) | Steel - Combination drop short | ldezem | CC0 1.0 | dev |
| [386222](https://freesound.org/s/386222/) | Wood - Chopping 4 | ldezem | CC0 1.0 | dev |
| [386223](https://freesound.org/s/386223/) | Wood - Chopping 1 | ldezem | CC0 1.0 | dev |
| [386224](https://freesound.org/s/386224/) | Wood - Chopping 1 snappy | ldezem | CC0 1.0 | dev |
| [386226](https://freesound.org/s/386226/) | Wood - Steel on Wood 1 | ldezem | CC0 1.0 | dev |
| [386402](https://freesound.org/s/386402/) | Tool-case - Close | ldezem | CC0 1.0 | dev |
| [386774](https://freesound.org/s/386774/) | Hoover.wav | ken788 | CC0 1.0 | eval |
| [387983](https://freesound.org/s/387983/) | Car Door Open and Close 01.wav | DCPoke | CC0 1.0 | dev |
| [388477](https://freesound.org/s/388477/) | Zip Unzip.wav | bbrocer | CC0 1.0 | dev |
| [388572](https://freesound.org/s/388572/) | Crinkly Bag.wav | totalcult | CC0 1.0 | dev |
| [388650](https://freesound.org/s/388650/) | Kinder Shaker 02.wav | totalcult | CC0 1.0 | dev |
| [389447](https://freesound.org/s/389447/) | Bathroom_Flush.wav | lzmraul | CC0 1.0 | dev |
| [389512](https://freesound.org/s/389512/) | Keyboard Spacebar Hit | legoj15 | CC0 1.0 | dev |
| [389804](https://freesound.org/s/389804/) | Shattering Glass.wav | krnash | CC0 1.0 | dev |
| [390858](https://freesound.org/s/390858/) | RockScrape03.wav | nickyg11p | CC0 1.0 | dev |
| [390864](https://freesound.org/s/390864/) | PaperRipped03.wav | nickyg11p | CC0 1.0 | dev |
| [394851](https://freesound.org/s/394851/) | tlf-birds_singing_01.wav | islandan | CC0 1.0 | dev |
| [394946](https://freesound.org/s/394946/) | Closing outdoor | Areti18 | CC0 1.0 | dev |
| [396467](https://freesound.org/s/396467/) | Adding Machine Hand Crank | weaveofkev | CC0 1.0 | dev |
| [396488](https://freesound.org/s/396488/) | Cars driving on a wet road (3).MP3 | macdaddyno1 | CC0 1.0 | eval |
| [396489](https://freesound.org/s/396489/) | Cars driving on a wet road (2).MP3 | macdaddyno1 | CC0 1.0 | eval |
| [397252](https://freesound.org/s/397252/) | Ceramic Bathroom Sink On Off Quick Hand Rinse.wav | tsmzippy | CC0 1.0 | dev |
| [397448](https://freesound.org/s/397448/) | tear4.bi.wav | yotamorimoto | CC0 1.0 | dev |
| [398077](https://freesound.org/s/398077/) | Steam.wav | SukritSen | CC0 1.0 | dev |
| [398683](https://freesound.org/s/398683/) | Tram going over a bridge (recorded from below) | Dominik_W | CC0 1.0 | dev |
| [398919](https://freesound.org/s/398919/) | squeaky door hinge open and close | bowlingballout | CC0 1.0 | dev |
| [398944](https://freesound.org/s/398944/) | 151920_carroll27_exhale_mono.aif | carroll27 | CC0 1.0 | dev |
| [398981](https://freesound.org/s/398981/) | soda - can - crunch 04.wav | Anthousai | CC0 1.0 | dev |
| [399641](https://freesound.org/s/399641/) | Sigh #2.MP3 | SoundsForHim | CC0 1.0 | dev |
| [399642](https://freesound.org/s/399642/) | Sigh #1.MP3 | SoundsForHim | CC0 1.0 | dev |
| [400112](https://freesound.org/s/400112/) | Natural Metal Coin Sound 4.wav | shnur_ | CC0 1.0 | dev |
| [400115](https://freesound.org/s/400115/) | Natural Metal Coin Sound 1.wav | shnur_ | CC0 1.0 | dev |
| [400385](https://freesound.org/s/400385/) | Squeaking | ziglover | CC0 1.0 | dev |
| [400927](https://freesound.org/s/400927/) | Crackling of paper.mp3 | 150112 | CC0 1.0 | dev |
| [401558](https://freesound.org/s/401558/) | SFX_Car_Engine_Outside_Start.wav | GiocoSound | CC0 1.0 | dev |
| [401619](https://freesound.org/s/401619/) | Bottle Smash | Roxis_Boy | CC0 1.0 | dev |
| [403546](https://freesound.org/s/403546/) | Shutter_Open_Close.wav | LamaMakesMusic | CC0 1.0 | eval |
| [403936](https://freesound.org/s/403936/) | Sigh 1.mp3 | nikki bass | CC0 1.0 | dev |
| [404299](https://freesound.org/s/404299/) | car startup ignition.wav | NicoTech | CC0 1.0 | dev |
| [404300](https://freesound.org/s/404300/) | car door outside.wav | NicoTech | CC0 1.0 | dev |
| [404975](https://freesound.org/s/404975/) | auto truck van ride int driving high speed highway engine purr.flac | kyles | CC0 1.0 | dev |
| [406190](https://freesound.org/s/406190/) | door heavy sliding open close hotel balcony door with rubber insulation cracking roomy roof acoustic with vent noise Gaza 2016.wav | kyles | CC0 1.0 | dev |
| [406197](https://freesound.org/s/406197/) | door metal big heavy close kinda slam thud echo offmic.wav | kyles | CC0 1.0 | dev |
| [406448](https://freesound.org/s/406448/) | Fan.wav | kretopi | CC0 1.0 | dev |
| [409608](https://freesound.org/s/409608/) | Pincel en lienzo | Pipe98x | CC0 1.0 | dev |
| [410557](https://freesound.org/s/410557/) | Bycicle grears in reverse.wav | MichelleGrobler | CC0 1.0 | dev |
| [411761](https://freesound.org/s/411761/) | Water Bubbles and Gurgles | Jamsponge | CC0 1.0 | dev |
| [413272](https://freesound.org/s/413272/) | Door Close | Timmeh515 | CC0 1.0 | dev |
| [413274](https://freesound.org/s/413274/) | Door Slam | Timmeh515 | CC0 1.0 | dev |
| [413566](https://freesound.org/s/413566/) | Refrigerator Hum | p0lter | CC0 1.0 | dev |
| [414077](https://freesound.org/s/414077/) | Water To Glass | Maxyspb | CC0 1.0 | dev |
| [414763](https://freesound.org/s/414763/) | Click | michorvath | CC0 1.0 | dev |
| [414820](https://freesound.org/s/414820/) | Opening Garage.mp3 | bokal | CC0 1.0 | dev |
| [415333](https://freesound.org/s/415333/) | bang.wav | harleto | CC0 1.0 | dev |
| [416288](https://freesound.org/s/416288/) | Empty Beer Bottles Clinking, Clanking.wav | Fugeni | CC0 1.0 | dev |
| [417992](https://freesound.org/s/417992/) | Water splash, emptying a bucket 8 | wormer2 | CC0 1.0 | dev |
| [418009](https://freesound.org/s/418009/) | Dripping Faucet 2 | derjuli | CC0 1.0 | dev |
| [418010](https://freesound.org/s/418010/) | Dripping Faucet 1 | derjuli | CC0 1.0 | dev |
| [419471](https://freesound.org/s/419471/) | 15 - glass bottles.wav | 14G_Panska_Vagnerova_Adela | CC0 1.0 | dev |
| [420469](https://freesound.org/s/420469/) | Rain.wav | glitterglass | CC0 1.0 | dev |
| [420716](https://freesound.org/s/420716/) | ship horn very close | tierrafilm@gmail.com | CC0 1.0 | dev |
| [421134](https://freesound.org/s/421134/) | Footstep_Metal_1.wav | GiocoSound | CC0 1.0 | dev |
| [421141](https://freesound.org/s/421141/) | Jump_Metal_1.wav | GiocoSound | CC0 1.0 | dev |
| [421147](https://freesound.org/s/421147/) | Footstep_Metal_Crouch_1.wav | GiocoSound | CC0 1.0 | dev |
| [423648](https://freesound.org/s/423648/) | Mechanical Keyboard | greenvwbeetle | CC0 1.0 | dev |
| [424160](https://freesound.org/s/424160/) | door open close | mediagruppen | CC0 1.0 | dev |
| [426266](https://freesound.org/s/426266/) | Plastic Drawers Opening.m4a | Clurky | CC0 1.0 | dev |
| [427040](https://freesound.org/s/427040/) | Birds Chirping.wav | Lizardhood | CC0 1.0 | dev |
| [427390](https://freesound.org/s/427390/) | Plastic Trash Can | zembacraftworks | CC0 1.0 | dev |
| [427549](https://freesound.org/s/427549/) | Rain knocking on the window sill - downpour .wav | crazyadamos | CC0 1.0 | dev |
| [428347](https://freesound.org/s/428347/) | Closing Door slam | NicoTech | CC0 1.0 | dev |
| [428679](https://freesound.org/s/428679/) | Single cricket up close | ClaudeDebussy | CC0 1.0 | dev |
| [429130](https://freesound.org/s/429130/) | Spring Loaded Metal Door Creak Open Close 02 | leonelmail | CC0 1.0 | dev |
| [431902](https://freesound.org/s/431902/) | Footsteps on concrete | callumgrgbrrgbrvb | CC0 1.0 | dev |
| [432377](https://freesound.org/s/432377/) | CoughingFit.wav | Sam54123 | CC0 1.0 | dev |
| [432775](https://freesound.org/s/432775/) | Pouring coffee | Maajora | CC0 1.0 | dev |
| [433669](https://freesound.org/s/433669/) | Keys Fumble.wav | Spookytwigg | CC0 1.0 | dev |
| [433861](https://freesound.org/s/433861/) | Bicycle - rear hub ratchet clicking.wav | jodybruchon | CC0 1.0 | dev |
| [433886](https://freesound.org/s/433886/) | Kitchen sink - water being turned on and running.wav | jodybruchon | CC0 1.0 | dev |
| [434714](https://freesound.org/s/434714/) | distant_train.wav | goinon | CC0 1.0 | dev |
