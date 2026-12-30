class_name PackModels
extends RefCounted
## Baut die Handelsverpackungen aus Packs: wenige Bauformen, ein Material, ein Bild mit allen Aufdrucken.
## Neue Packung: Zeile in Packs.CATALOG, Zeile in LOOKS, dann tools/pack_prints.gd laufen lassen.
##   form   karton, regalkarton (vorn ausgeschnitten), tablett, folie, sechser (bedruckte Folie um Runde),
##          weinkarton, kasten, sack
##   item   was darin steckt: dose, glas, flasche, rolle, block, beutel, flakon, eier, becher
##   grid   Stück nebeneinander, übereinander, hintereinander
##   board  Farbe von Pappe oder Kasten; paper, accent Farben des Aufdrucks; tint Inhalt; cap Deckel
##   low    Höhe des Ausschnitts bzw. des Randes als Anteil der Höhe
##   motif  Bild auf dem Aufdruck, siehe tools/pack_prints.gd

const KRAFT := Color(0.74, 0.56, 0.37)
const WHITE := Color(0.93, 0.93, 0.91)
## Stoffe, stehen in der Deckkraft der Punktfarbe (siehe pack.gdshader).
const BOARD := 1.0
const PAPER := 0.8
const FILM := 0.6
const GLASS := 0.4
const METAL := 0.2

## Marken sind frei erfunden.
const LOOKS := {
	&"spaghetti": {"form": "folie", "item": "block", "grid": Vector3i(5, 4, 1), "paper": Color(0.1, 0.2, 0.48), "accent": Color(0.96, 0.78, 0.3), "motif": "spaghetti", "brand": "Nudelwicht", "note": "20 × 500 g"},
	&"penne": {"form": "regalkarton", "item": "beutel", "grid": Vector3i(4, 1, 3), "low": 0.42, "board": KRAFT, "paper": Color(0.74, 0.12, 0.1), "accent": Color(0.98, 0.82, 0.4), "motif": "penne", "brand": "Nudelwicht", "note": "12 × 500 g"},
	&"spiralnudeln": {"form": "karton", "board": Color(0.12, 0.42, 0.24), "accent": Color(0.98, 0.82, 0.4), "motif": "spirale", "brand": "Nudelwicht", "note": "12 × 500 g"},
	&"reis": {"form": "folie", "item": "block", "grid": Vector3i(2, 1, 5), "paper": Color(0.93, 0.9, 0.8), "accent": Color(0.1, 0.45, 0.3), "motif": "reis", "brand": "Körnlinde", "note": "10 × 1 kg"},
	&"mehl": {"form": "folie", "item": "block", "grid": Vector3i(4, 1, 3), "paper": Color(0.94, 0.92, 0.86), "accent": Color(0.8, 0.28, 0.12), "motif": "aehre", "brand": "Staubmüllerin", "note": "12 × 1 kg"},
	&"zucker": {"form": "folie", "item": "block", "grid": Vector3i(5, 1, 2), "paper": Color(0.93, 0.95, 0.97), "accent": Color(0.12, 0.4, 0.78), "motif": "wuerfel", "brand": "Rübenzahm", "note": "10 × 1 kg"},
	&"salz": {"form": "folie", "item": "block", "grid": Vector3i(4, 1, 2), "paper": Color(0.1, 0.34, 0.62), "accent": Color(0.95, 0.95, 0.95), "motif": "kristall", "brand": "Schollensalz", "note": "8 × 1 kg"},
	&"haferflocken": {"form": "regalkarton", "item": "block", "grid": Vector3i(5, 1, 2), "low": 0.35, "board": KRAFT, "paper": Color(0.2, 0.42, 0.66), "accent": Color(0.95, 0.85, 0.62), "motif": "aehre", "brand": "Körnlinde", "note": "10 × 500 g"},
	&"muesli": {"form": "regalkarton", "item": "block", "grid": Vector3i(4, 1, 2), "low": 0.4, "board": Color(0.88, 0.5, 0.14), "paper": Color(0.95, 0.9, 0.78), "accent": Color(0.78, 0.2, 0.24), "motif": "schale", "brand": "Löffelglück", "note": "8 × 700 g"},
	&"cornflakes": {"form": "karton", "board": Color(0.95, 0.76, 0.16), "accent": Color(0.8, 0.16, 0.1), "motif": "schale", "brand": "Löffelglück", "note": "14 × 375 g"},
	&"marmelade": {"form": "tablett", "item": "glas", "grid": Vector3i(4, 2, 2), "low": 0.2, "board": KRAFT, "paper": Color(0.96, 0.93, 0.86), "accent": Color(0.76, 0.08, 0.14), "tint": Color(0.5, 0.03, 0.05), "cap": Color(0.82, 0.12, 0.14), "motif": "beere", "brand": "Mus & Muße", "note": "16 × 450 g"},
	&"nusscreme": {"form": "tablett", "item": "glas", "grid": Vector3i(4, 1, 3), "low": 0.3, "board": WHITE, "paper": Color(0.95, 0.88, 0.74), "accent": Color(0.36, 0.17, 0.07), "tint": Color(0.17, 0.07, 0.03), "cap": Color(0.95, 0.94, 0.9), "motif": "nuss", "brand": "Haselfritz", "note": "12 × 400 g"},
	&"tomaten": {"form": "tablett", "item": "dose", "grid": Vector3i(4, 1, 3), "low": 0.3, "board": KRAFT, "paper": Color(0.78, 0.1, 0.07), "accent": Color(0.98, 0.93, 0.82), "motif": "tomate", "brand": "Dosenfroh", "note": "12 × 400 g"},
	&"mais": {"form": "tablett", "item": "dose", "grid": Vector3i(4, 2, 3), "low": 0.2, "board": KRAFT, "paper": Color(0.1, 0.42, 0.2), "accent": Color(0.99, 0.82, 0.18), "motif": "mais", "brand": "Dosenfroh", "note": "24 × 300 g"},
	&"erbsen": {"form": "tablett", "item": "dose", "grid": Vector3i(3, 1, 2), "low": 0.3, "board": WHITE, "paper": Color(0.6, 0.76, 0.3), "accent": Color(0.93, 0.42, 0.1), "motif": "erbsen", "brand": "Dosenfroh", "note": "6 × 800 g"},
	&"ravioli": {"form": "tablett", "item": "dose", "grid": Vector3i(3, 2, 2), "low": 0.18, "board": KRAFT, "paper": Color(0.93, 0.62, 0.12), "accent": Color(0.7, 0.08, 0.06), "motif": "ravioli", "brand": "Kellenkuno", "note": "12 × 800 g"},
	&"thunfisch": {"form": "tablett", "item": "dose", "grid": Vector3i(4, 3, 3), "low": 0.28, "board": Color(0.12, 0.3, 0.52), "paper": Color(0.1, 0.48, 0.7), "accent": Color(0.97, 0.95, 0.9), "motif": "fisch", "brand": "Kapitän Gräte", "note": "36 × 195 g"},
	&"gurkenglas": {"form": "tablett", "item": "glas", "grid": Vector3i(3, 1, 2), "low": 0.22, "board": KRAFT, "paper": Color(0.95, 0.94, 0.84), "accent": Color(0.2, 0.42, 0.12), "tint": Color(0.24, 0.32, 0.07), "cap": Color(0.14, 0.4, 0.16), "motif": "gurke", "brand": "Gurkentrude", "note": "6 × 670 g"},
	&"nudelsosse": {"form": "tablett", "item": "glas", "grid": Vector3i(4, 1, 3), "low": 0.26, "board": KRAFT, "paper": Color(0.13, 0.13, 0.13), "accent": Color(0.9, 0.28, 0.12), "tint": Color(0.6, 0.08, 0.02), "cap": Color(0.12, 0.12, 0.12), "motif": "tomate", "brand": "Kellenkuno", "note": "12 × 400 g"},
	&"ketchup": {"form": "regalkarton", "item": "flakon", "grid": Vector3i(4, 1, 3), "low": 0.4, "board": Color(0.76, 0.1, 0.08), "paper": Color(0.97, 0.94, 0.86), "accent": Color(0.78, 0.09, 0.07), "tint": Color(0.7, 0.05, 0.03), "cap": Color(0.95, 0.95, 0.93), "motif": "tomate", "brand": "Klecksi", "note": "12 × 500 ml"},
	&"oel": {"form": "tablett", "item": "flasche", "grid": Vector3i(5, 1, 3), "low": 0.24, "board": KRAFT, "paper": Color(0.98, 0.86, 0.22), "accent": Color(0.16, 0.38, 0.14), "tint": Color(0.86, 0.62, 0.08), "cap": Color(0.95, 0.8, 0.1), "motif": "sonnenblume", "brand": "Ölfink", "note": "15 × 1 l"},
	&"essig": {"form": "tablett", "item": "flasche", "grid": Vector3i(3, 1, 2), "low": 0.24, "board": WHITE, "paper": Color(0.94, 0.9, 0.78), "accent": Color(0.5, 0.14, 0.2), "tint": Color(0.62, 0.4, 0.16), "cap": Color(0.5, 0.1, 0.14), "motif": "traube", "brand": "Saure Sofie", "note": "6 × 750 ml"},
	&"wasser": {"form": "sechser", "item": "flasche", "grid": Vector3i(3, 1, 2), "paper": Color(0.2, 0.56, 0.84), "accent": Color(0.96, 0.98, 1.0), "tint": Color(0.62, 0.8, 0.9), "cap": Color(0.1, 0.3, 0.7), "motif": "tropfen", "brand": "Gluckerich", "note": "6 × 1,5 l"},
	&"orangenlimo": {"form": "sechser", "item": "flasche", "grid": Vector3i(3, 1, 2), "paper": Color(0.96, 0.5, 0.06), "accent": Color(1.0, 0.95, 0.8), "tint": Color(0.95, 0.45, 0.05), "cap": Color(0.1, 0.5, 0.2), "motif": "orange", "brand": "Prickelpeter", "note": "6 × 1,5 l"},
	&"cola": {"form": "sechser", "item": "flasche", "grid": Vector3i(3, 1, 2), "paper": Color(0.16, 0.12, 0.3), "accent": Color(0.98, 0.76, 0.2), "tint": Color(0.05, 0.02, 0.015), "cap": Color(0.95, 0.72, 0.15), "motif": "blasen", "brand": "Prickelpeter", "note": "6 × 1,5 l"},
	&"energydrink": {"form": "tablett", "item": "dose", "grid": Vector3i(6, 1, 4), "low": 0.26, "board": Color(0.1, 0.1, 0.11), "paper": Color(0.09, 0.1, 0.1), "accent": Color(0.55, 0.95, 0.2), "motif": "blitz", "brand": "Wachmacherix", "note": "24 × 250 ml"},
	&"wasserkasten": {"form": "kasten", "item": "flasche", "grid": Vector3i(4, 1, 3), "low": 0.5, "board": Color(0.08, 0.36, 0.64), "paper": Color(0.94, 0.96, 0.97), "accent": Color(0.95, 0.97, 1.0), "tint": Color(0.5, 0.72, 0.72), "cap": Color(0.85, 0.87, 0.9), "motif": "tropfen", "brand": "Gluckerich", "note": "12 × 0,7 l"},
	&"orangensaft": {"form": "folie", "item": "block", "grid": Vector3i(4, 1, 2), "paper": Color(0.98, 0.66, 0.1), "accent": Color(0.16, 0.45, 0.16), "motif": "orange", "brand": "Saftmops", "note": "8 × 1 l"},
	&"apfelsaft": {"form": "folie", "item": "block", "grid": Vector3i(4, 1, 2), "paper": Color(0.62, 0.78, 0.24), "accent": Color(0.75, 0.1, 0.1), "motif": "apfel", "brand": "Saftmops", "note": "8 × 1 l"},
	&"milch": {"form": "tablett", "item": "block", "grid": Vector3i(4, 1, 3), "low": 0.28, "board": WHITE, "paper": Color(0.95, 0.96, 0.98), "accent": Color(0.14, 0.4, 0.75), "motif": "kuh", "brand": "Kuhnigunde", "note": "12 × 1 l"},
	&"eier": {"form": "tablett", "item": "eier", "grid": Vector3i(2, 3, 3), "low": 0.2, "board": KRAFT, "paper": Color(0.94, 0.88, 0.5), "accent": Color(0.6, 0.28, 0.1), "tint": Color(0.46, 0.47, 0.45), "motif": "ei", "brand": "Gackerliese", "note": "18 × 10 Stück"},
	&"joghurt": {"form": "tablett", "item": "becher", "grid": Vector3i(4, 2, 4), "low": 0.2, "board": WHITE, "paper": Color(0.97, 0.95, 0.96), "accent": Color(0.86, 0.16, 0.36), "cap": Color(0.93, 0.42, 0.56), "motif": "beere", "brand": "Cremelda", "note": "32 × 150 g"},
	&"butter": {"form": "regalkarton", "item": "block", "grid": Vector3i(4, 2, 5), "low": 0.5, "board": Color(0.98, 0.8, 0.2), "paper": Color(0.99, 0.9, 0.5), "accent": Color(0.08, 0.32, 0.6), "motif": "butter", "brand": "Streichfried", "note": "40 × 250 g"},
	&"kaese": {"form": "karton", "board": Color(0.96, 0.62, 0.12), "accent": Color(0.7, 0.14, 0.08), "motif": "kaese", "brand": "Löcherich", "note": "24 × 400 g"},
	&"frischmilch": {"form": "kasten", "item": "flasche", "grid": Vector3i(4, 1, 3), "low": 0.42, "board": Color(0.3, 0.62, 0.86), "paper": Color(0.3, 0.66, 0.3), "accent": Color(0.98, 0.98, 0.96), "tint": Color(0.95, 0.95, 0.92), "cap": Color(0.16, 0.55, 0.2), "motif": "kuh", "brand": "Kuhnigunde", "note": "12 × 1 l"},
	&"tiefkuehlpizza": {"form": "karton", "board": Color(0.1, 0.34, 0.22), "accent": Color(0.95, 0.9, 0.78), "motif": "pizza", "brand": "Ofenfritz", "note": "10 × 380 g"},
	&"eis": {"form": "tablett", "item": "becher", "grid": Vector3i(3, 2, 2), "low": 0.16, "board": Color(0.62, 0.86, 0.94), "paper": Color(0.7, 0.9, 0.96), "accent": Color(0.93, 0.36, 0.56), "cap": Color(0.98, 0.95, 0.86), "motif": "eis", "brand": "Schleckmatz", "note": "12 × 900 ml"},
	&"bierkasten": {"form": "kasten", "item": "flasche", "grid": Vector3i(5, 1, 4), "low": 0.6, "board": Color(0.52, 0.09, 0.08), "paper": Color(0.94, 0.9, 0.78), "accent": Color(0.97, 0.85, 0.5), "tint": Color(0.16, 0.06, 0.015), "cap": Color(0.85, 0.7, 0.3), "motif": "hopfen", "brand": "Hopfenkauz", "note": "20 × 0,5 l"},
	&"bierdosen": {"form": "tablett", "item": "dose", "grid": Vector3i(6, 1, 4), "low": 0.24, "board": KRAFT, "paper": Color(0.92, 0.9, 0.84), "accent": Color(0.12, 0.34, 0.2), "motif": "hopfen", "brand": "Hopfenkauz", "note": "24 × 0,5 l"},
	&"rotwein": {"form": "weinkarton", "item": "flasche", "grid": Vector3i(3, 1, 2), "board": WHITE, "accent": Color(0.48, 0.05, 0.13), "tint": Color(0.03, 0.05, 0.02), "cap": Color(0.45, 0.04, 0.1), "motif": "traube", "brand": "Rebentraut", "note": "6 × 0,75 l"},
	&"weisswein": {"form": "weinkarton", "item": "flasche", "grid": Vector3i(3, 1, 2), "board": WHITE, "accent": Color(0.42, 0.54, 0.12), "tint": Color(0.36, 0.44, 0.14), "cap": Color(0.75, 0.62, 0.25), "motif": "traube", "brand": "Rebentraut", "note": "6 × 0,75 l"},
	&"rosewein": {"form": "weinkarton", "item": "flasche", "grid": Vector3i(3, 1, 2), "board": WHITE, "accent": Color(0.88, 0.42, 0.46), "tint": Color(0.85, 0.42, 0.36), "cap": Color(0.9, 0.6, 0.6), "motif": "traube", "brand": "Rebentraut", "note": "6 × 0,75 l"},
	&"sekt": {"form": "karton", "board": Color(0.07, 0.13, 0.1), "accent": Color(0.86, 0.7, 0.34), "motif": "blasen", "brand": "Perlinde", "note": "6 × 0,75 l"},
	&"kaffee": {"form": "folie", "item": "block", "grid": Vector3i(4, 1, 3), "paper": Color(0.32, 0.05, 0.07), "accent": Color(0.92, 0.75, 0.42), "motif": "bohne", "brand": "Tante Röstig", "note": "12 × 500 g"},
	&"kaffeebohnen": {"form": "regalkarton", "item": "beutel", "grid": Vector3i(3, 1, 3), "low": 0.38, "board": Color(0.2, 0.12, 0.08), "paper": Color(0.1, 0.1, 0.1), "accent": Color(0.85, 0.55, 0.2), "motif": "bohne", "brand": "Tante Röstig", "note": "9 × 1 kg"},
	&"tee": {"form": "regalkarton", "item": "block", "grid": Vector3i(4, 2, 1), "low": 0.35, "board": KRAFT, "paper": Color(0.36, 0.56, 0.3), "accent": Color(0.97, 0.94, 0.8), "motif": "tasse", "brand": "Kannenkauz", "note": "8 × 25 Beutel"},
	&"kekse": {"form": "regalkarton", "item": "block", "grid": Vector3i(5, 1, 2), "low": 0.4, "board": Color(0.95, 0.8, 0.34), "paper": Color(0.95, 0.78, 0.24), "accent": Color(0.6, 0.12, 0.1), "motif": "keks", "brand": "Bröselbodo", "note": "18 × 200 g"},
	&"schokolade": {"form": "regalkarton", "item": "block", "grid": Vector3i(2, 1, 9), "low": 0.45, "board": Color(0.36, 0.16, 0.44), "paper": Color(0.44, 0.2, 0.1), "accent": Color(0.97, 0.88, 0.7), "motif": "schokolade", "brand": "Schmelzliese", "note": "40 × 100 g"},
	&"fruchtgummi": {"form": "regalkarton", "item": "beutel", "grid": Vector3i(3, 1, 4), "low": 0.42, "board": Color(0.93, 0.36, 0.5), "paper": Color(0.98, 0.9, 0.4), "accent": Color(0.86, 0.14, 0.3), "motif": "stern", "brand": "Zappelzoo", "note": "24 × 200 g"},
	&"chips": {"form": "karton", "board": KRAFT, "accent": Color(0.8, 0.12, 0.08), "motif": "chips", "brand": "Knusperkarl", "note": "14 × 175 g"},
	&"salzstangen": {"form": "regalkarton", "item": "beutel", "grid": Vector3i(5, 1, 2), "low": 0.36, "board": WHITE, "paper": Color(0.12, 0.36, 0.6), "accent": Color(0.94, 0.74, 0.4), "motif": "stangen", "brand": "Knusperkarl", "note": "10 × 250 g"},
	&"toastbrot": {"form": "kasten", "item": "beutel", "grid": Vector3i(5, 1, 2), "low": 0.62, "board": Color(0.12, 0.38, 0.3), "paper": Color(0.97, 0.78, 0.36), "accent": Color(0.62, 0.24, 0.08), "motif": "brot", "brand": "Krustian", "note": "10 × 750 g"},
	&"knaeckebrot": {"form": "karton", "board": Color(0.78, 0.64, 0.44), "accent": Color(0.14, 0.3, 0.5), "motif": "aehre", "brand": "Krustian", "note": "12 × 250 g"},
	&"toilettenpapier": {"form": "sechser", "item": "rolle", "grid": Vector3i(6, 1, 4), "band": Vector2(0.14, 0.86), "layers": 4, "paper": Color(0.62, 0.8, 0.93), "accent": Color(0.16, 0.36, 0.7), "tint": Color(0.95, 0.95, 0.94), "motif": "schaf", "brand": "Flauschgustav", "note": "8 × 10 Rollen"},
	&"kuechenrolle": {"form": "sechser", "item": "rolle", "grid": Vector3i(4, 1, 3), "band": Vector2(0.18, 0.78), "layers": 2, "paper": Color(0.98, 0.85, 0.42), "accent": Color(0.82, 0.24, 0.16), "tint": Color(0.95, 0.95, 0.94), "motif": "blume", "brand": "Wischhelga", "note": "24 Rollen"},
	&"taschentuecher": {"form": "karton", "board": Color(0.86, 0.92, 0.96), "accent": Color(0.2, 0.5, 0.66), "motif": "blume", "brand": "Schnupfine", "note": "28 × 15 Päckchen"},
	&"waschpulver": {"form": "karton", "board": Color(0.1, 0.36, 0.72), "accent": Color(0.98, 0.84, 0.2), "motif": "blasen", "brand": "Schaumbold", "note": "2 × 6,5 kg"},
	&"fluessigwaschmittel": {"form": "regalkarton", "item": "flakon", "grid": Vector3i(3, 1, 2), "low": 0.32, "board": KRAFT, "paper": Color(0.95, 0.97, 0.99), "accent": Color(0.55, 0.2, 0.62), "tint": Color(0.4, 0.14, 0.56), "cap": Color(0.96, 0.8, 0.2), "motif": "blasen", "brand": "Schaumbold", "note": "6 × 2 l"},
	&"spuelmittel": {"form": "regalkarton", "item": "flakon", "grid": Vector3i(5, 1, 3), "low": 0.36, "board": WHITE, "paper": Color(0.96, 0.97, 0.9), "accent": Color(0.1, 0.5, 0.3), "tint": Color(0.3, 0.75, 0.25), "cap": Color(0.95, 0.95, 0.95), "motif": "tropfen", "brand": "Tellerhannes", "note": "15 × 500 ml"},
	&"muellbeutel": {"form": "karton", "board": Color(0.26, 0.28, 0.3), "accent": Color(0.95, 0.52, 0.1), "motif": "tonne", "brand": "Tonnentoni", "note": "30 × 20 Stück"},
	&"windeln": {"form": "folie", "item": "beutel", "grid": Vector3i(3, 1, 1), "paper": Color(0.4, 0.76, 0.72), "accent": Color(0.99, 0.95, 0.85), "motif": "ente", "brand": "Windelwicht", "note": "3 × 56 Stück"},
	&"shampoo": {"form": "tablett", "item": "flakon", "grid": Vector3i(5, 1, 3), "low": 0.24, "board": WHITE, "paper": Color(0.98, 0.95, 0.96), "accent": Color(0.75, 0.2, 0.45), "tint": Color(0.86, 0.45, 0.62), "cap": Color(0.96, 0.9, 0.92), "motif": "blume", "brand": "Lockenlotte", "note": "15 × 300 ml"},
	&"zahnpasta": {"form": "karton", "board": Color(0.94, 0.96, 0.97), "accent": Color(0.08, 0.6, 0.62), "motif": "kristall", "brand": "Beißblank", "note": "24 × 75 ml"},
	&"hundefutter": {"form": "sack", "paper": Color(0.78, 0.4, 0.12), "accent": Color(0.98, 0.92, 0.78), "motif": "pfote", "brand": "Wedelwolf", "note": "10 kg"},
	&"katzenfutter": {"form": "tablett", "item": "dose", "grid": Vector3i(4, 2, 3), "low": 0.2, "board": KRAFT, "paper": Color(0.5, 0.22, 0.56), "accent": Color(0.98, 0.84, 0.5), "motif": "pfote", "brand": "Schnurrbertha", "note": "24 × 400 g"},
	&"katzenstreu": {"form": "sack", "paper": Color(0.88, 0.9, 0.92), "accent": Color(0.14, 0.52, 0.4), "motif": "pfote", "brand": "Schnurrbertha", "note": "10 l"},
	&"akkuschrauber": {"form": "karton", "board": Color(0.13, 0.14, 0.15), "accent": Color(0.98, 0.72, 0.08), "motif": "schrauber", "brand": "Werkelwolf", "note": "4 Stück"},
	&"pfannen": {"form": "karton", "board": KRAFT, "accent": Color(0.13, 0.13, 0.14), "motif": "pfanne", "brand": "Brutzelbert", "note": "6 Stück"},
	&"gummistiefel": {"form": "karton", "board": Color(0.72, 0.8, 0.3), "accent": Color(0.1, 0.3, 0.24), "motif": "stiefel", "brand": "Matschmeister", "note": "8 Paar"},
}
## Aussehen für Packungen, die noch keine eigene Zeile haben.
const PLAIN := {"form": "karton", "board": KRAFT, "accent": Color(0.2, 0.2, 0.2), "motif": "", "brand": "", "note": ""}

## Bild mit allen Aufdrucken: je Packung ein Feld aus CELL Punkten, das letzte Feld ist weiß.
const PRINTS := "res://assets/textures/packs.png"
## Ansichten für die Ferne aus tools/pack_faces.gd: je Packung vorn, hinten, Seite, oben.
const FACES := "res://assets/textures/pack_faces.png"
const FACE_COLUMNS := 16
const FACE_CELL := 128
const CELL := 512
const COLUMNS := 8
## Bereiche eines Feldes: Vorderseite, Schmalseite, Etikett und Oberseite des einzelnen Produkts.
const REGIONS := {
	"front": Rect2(0, 0, 512, 288),
	"side": Rect2(0, 288, 200, 224),
	"label": Rect2(200, 288, 216, 224),
	"top": Rect2(416, 288, 96, 224),
}
## Rand, den die Grobstufen der Textur nicht zeigen sollen.
const INSET := 3.0
## Rundung an den Kanten von Pappe
const SOFT := 0.004
const TAPE := Color(0.7, 0.58, 0.38)

static var _far := {}
static var _far_material: StandardMaterial3D
## Schadensstufen nach einem Sturz oder Wurf.
enum Damage { WHOLE, DENTED, TORN, BURST }
## Wie ein Stoff nachgibt: dent = Tiefe der Beule, fold = Knicke, sag = wie weit er geplatzt zusammensackt,
## gap = Breite des Risses, fill = was darin zu sehen ist (0 dunkles Inneres, 1 heller Inhalt wie Streu).
const GIVE := {
	"karton": {"dent": 1.0, "fold": 1.0, "sag": 0.2, "gap": 1.0, "fill": 0.0},
	"regalkarton": {"dent": 0.9, "fold": 1.0, "sag": 0.18, "gap": 1.0, "fill": 0.0},
	"tablett": {"dent": 0.8, "fold": 0.6, "sag": 0.14, "gap": 0.9, "fill": 0.0},
	"weinkarton": {"dent": 0.8, "fold": 1.0, "sag": 0.16, "gap": 1.1, "fill": 0.0},
	"folie": {"dent": 0.9, "fold": 0.2, "sag": 0.16, "gap": 0.8, "fill": 0.3},
	"sechser": {"dent": 1.0, "fold": 0.2, "sag": 0.16, "gap": 0.8, "fill": 0.3},
	"kasten": {"dent": 0.45, "fold": 0.0, "sag": 0.06, "gap": 0.14, "fill": 0.0},
	"sack": {"dent": 1.0, "fold": 0.0, "sag": 0.3, "gap": 1.3, "fill": 1.0},
}

static var _meshes := {}
static var _material: ShaderMaterial

## Breite und Höhe je Bereich in Metern, damit der Aufdruck unverzerrt gemalt werden kann.
var panels := {}
var _geo := Geo.new()
var _look: Dictionary
var _cell := 0
var _crushed := false
var _stage := Damage.WHOLE


static func mesh(id: StringName, size: Vector3, crushed := false) -> ArrayMesh:
	var key := [id, size, crushed]
	if not _meshes.has(key):
		_meshes[key] = PackModels.new().build(id, size, crushed)
	return _meshes[key]


## Nach einem Sturz: derselbe Körper mit Schaden, siehe Damage. Jede Stufe wird nur einmal gebaut, das Material ist dasselbe.
static func damaged(id: StringName, size: Vector3, stage: Damage) -> ArrayMesh:
	if stage == Damage.WHOLE:
		return mesh(id, size)
	var key := [id, size, "s%d" % stage]
	if not _meshes.has(key):
		_meshes[key] = break_up(id, size, stage).call()
	return _meshes[key]


static func knows(id: StringName, size: Vector3, stage: Damage) -> bool:
	return _meshes.has([id, size, "s%d" % stage])


static func keep(id: StringName, size: Vector3, stage: Damage, made: ArrayMesh) -> void:
	_meshes[[id, size, "s%d" % stage]] = made


## Die Arbeit am beschädigten Modell. Sie geht vom fertigen heilen aus, greift auf nichts Gemeinsames zu und darf
## deshalb auch in einem anderen Faden laufen: Sie dauert bis zu 50 ms.
static func break_up(id: StringName, size: Vector3, stage: Damage) -> Callable:
	var models := PackModels.new()
	models._stage = stage
	models._pick(id)
	var part := models._part()
	# Ganz kopieren: Sonst verbeult es die gemerkten Punkte des heilen Modells mit.
	var whole: Array = (Geo.parts(mesh(id, size))[0] as Array).duplicate(true)
	part.points = whole[Mesh.ARRAY_VERTEX]
	part.normals = whole[Mesh.ARRAY_NORMAL]
	part.uvs = whole[Mesh.ARRAY_TEX_UV]
	if whole[Mesh.ARRAY_COLOR] != null:
		part.colors = whole[Mesh.ARRAY_COLOR]
	if whole[Mesh.ARRAY_TEX_UV2] != null:
		part.marks = whole[Mesh.ARRAY_TEX_UV2]
	part.indices = whole[Mesh.ARRAY_INDEX]
	return func() -> ArrayMesh:
		models._break(size)
		return models._geo.mesh_with_lods()


static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = load("res://assets/shaders/pack.gdshader")
		_material.set_shader_parameter("prints", load(PRINTS))
		_material.set_shader_parameter("stains", load("res://assets/textures/floor_stains.jpg"))
	return _material


## Die Packung als Kasten aus fünf Bildern, für die Ferne.
static func far_mesh(id: StringName, size: Vector3) -> ArrayMesh:
	if _far.has(id):
		return _far[id]
	if _far_material == null:
		_far_material = StandardMaterial3D.new()
		_far_material.albedo_texture = load(FACES)
		_far_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_far_material.roughness = 0.8
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var index := PackedInt32Array()
	var first := LOOKS.keys().find(id) * 4
	# Bild, Blickrichtung aus dem Bild heraus, rechts im Bild
	for face: Array in [[0, Vector3.BACK, Vector3.RIGHT], [1, Vector3.FORWARD, Vector3.LEFT], [2, Vector3.RIGHT, Vector3.FORWARD],
			[2, Vector3.LEFT, Vector3.BACK], [3, Vector3.UP, Vector3.RIGHT]]:
		var out: Vector3 = face[1]
		var right: Vector3 = face[2]
		var up := out.cross(right)
		var cell: int = first + face[0]
		var base := points.size()
		for corner: Vector2 in [Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			points.append((out + right * corner.x + up * corner.y) * size / 2 + Vector3.UP * size.y / 2)
			normals.append(out)
			uvs.append((Vector2(cell % FACE_COLUMNS, cell / FACE_COLUMNS) + Vector2(0.5, 0.5) + Vector2(corner.x, -corner.y) * 0.48) / FACE_COLUMNS)
		index.append_array([base, base + 1, base + 2, base, base + 2, base + 3])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = index
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	result.surface_set_material(0, _far_material)
	_far[id] = result
	return result


static func rows() -> int:
	return ceili((LOOKS.size() + 1.0) / COLUMNS)


## Ändert sich das, muss tools/pack_prints.gd neu laufen.
static func print_key() -> String:
	return var_to_str(LOOKS.keys().map(func(id: StringName) -> Array:
		var look: Dictionary = LOOKS[id]
		return [id, Packs.CATALOG[id].title, Packs.CATALOG[id].size, look])).md5_text()


func build(id: StringName, size: Vector3, crushed := false) -> ArrayMesh:
	_pick(id)
	_crushed = crushed
	match _look.form:
		"karton": _carton(size)
		"regalkarton": _open_box(size, 1.0)
		"tablett": _open_box(size, _look.low)
		"folie": _items(size, Vector3.ZERO, FILM)
		"sechser": _wrapped(size)
		"weinkarton": _wine_box(size)
		"kasten": _bottle_crate(size)
		"sack": _sack(size)
		"umkarton": _case(size, BOARD, SOFT)
		"umtray": _case(size, FILM, SOFT * 1.5)
		"umfolie": _case(size, FILM, SOFT * 3.0)
		"umkasten": _case(size, PAPER, SOFT * 1.5)
		"umsack": _case(size, FILM, 0.045)
	_fit(size)
	if crushed:
		_geo.bend(_crush.bind(size))
	return _geo.mesh_with_lods()


## Die Kennung eines Umkartons: Die Ware mit CASE dahinter ist die geschlossene Umverpackung, mit CASE_FAR ihr Kasten für die Ferne.
const CASE := "#"
const CASE_FAR := "#~"
## So viel vom Bild jeder Seite nimmt der Aufdruck höchstens ein, Breite und Höhe.
const CASE_PRINT := Vector2(0.88, 0.62)
const CASE_HOLE := Vector2(0.1, 0.028)
static var _aspects := {}


func _pick(id: StringName) -> void:
	var good := StringName(String(id).get_slice(CASE, 0))
	_look = LOOKS.get(good, PLAIN)
	_cell = LOOKS.keys().find(good)
	if String(id).contains(CASE):
		_look = _look.duplicate()
		var hull: String = Packs.case_of(good).hull
		_look.form = "um" + hull
		_look.merge({"plain": id.ends_with(CASE_FAR), "panels": _panels_of(good)})


## Wie breit und hoch die Aufdrucke auf der einzelnen Packung sind: Auf dem Umkarton stehen sie im selben Verhältnis.
static func _panels_of(good: StringName) -> Dictionary:
	if not _aspects.has(good):
		var models := PackModels.new()
		models.build(good, Packs.CATALOG[good].size)
		_aspects[good] = models.panels
	return _aspects[good]


## Geschlossene Umverpackung mit der Marke auf allen vier Seiten: Karton mit Klebeband und Grifflöchern, Tray unter Folie,
## Folienpack oder Kunststoffkasten mit Deckelrand.
func _case(size: Vector3, stuff: float, soft: float) -> void:
	const OUT := 0.0008
	var plain: bool = _look.plain
	var hull: String = _look.form
	var color: Color = _look.get("board", _look.get("paper", KRAFT))
	if hull in ["umfolie", "umsack"]:
		color = _look.get("paper", color)
	elif hull == "umtray":
		color = (_look.get("paper", color) as Color).lerp(_look.get("accent", color), 0.35)
	var box := size - Vector3(OUT * 2, 0.008 if hull == "umsack" else OUT, OUT * 2)
	_body(box, Vector3(0, box.y / 2, 0), {}, color, stuff, 0.0 if plain else soft, "", 5 if _crushed else 0)
	var foot := 0.0
	var head := size.y
	match hull:
		"umtray":
			# Die Ware steht in einem niedrigen Tray.
			foot = minf(size.y * 0.2, 0.07)
			_belt(size, 0.0, foot, _look.get("board", KRAFT), BOARD)
		"umkasten":
			var rim := minf(size.y * 0.12, 0.05)
			head -= rim
			foot = rim * 0.6
			_belt(size, head, size.y, color * 0.8, PAPER)
			_belt(size, 0.0, foot, color * 0.8, PAPER)
		"umsack":
			# Zugenähter Rand oben.
			_body(Vector3(size.x * 0.9, 0.012, 0.03), Vector3(0, size.y - 0.006, 0), {}, _look.accent, PAPER)
		"umkarton":
			var tape := minf(0.03, size.z * 0.1)
			var x := size.x / 2 - soft
			_quad([Vector3(-x, size.y, tape), Vector3(-x, size.y, -tape), Vector3(x, size.y, -tape), Vector3(x, size.y, tape)], "", TAPE, FILM)
	var region := _print_region(Vector2(size.x, head - foot))
	for turn in 4:
		var way := Basis(Vector3.UP, turn * PI / 2)
		var wide := size.x if turn % 2 == 0 else size.z
		var out := (size.z if turn % 2 == 0 else size.x) / 2
		var hole := turn % 2 == 1 and hull in ["umkarton", "umkasten"] and head - foot > 0.16
		var room := head - foot - (CASE_HOLE.y * 2.5 if hole else 0.0)
		var middle := foot + room / 2
		if region != "":
			var panel: Vector2 = _look.panels[region]
			var part := panel * minf(wide * CASE_PRINT.x / panel.x, room * (CASE_PRINT.y if region == "label" else 0.8) / panel.y)
			_sign(way, Vector3(0, middle, out), part, region, color, stuff if region == "front" else PAPER)
		if hole:
			_sign(way, Vector3(0, head - CASE_HOLE.y * 1.6, out), CASE_HOLE, "", Color(0.05, 0.04, 0.03), PAPER)


## Der Aufdruck, der auf dieser Seite am größten wirkt; der schmale Streifen eines Trays bleibt klein.
func _print_region(face: Vector2) -> String:
	var best := ""
	var most := 0.0
	for region: String in ["front", "label"]:
		if _look.panels.has(region):
			var panel: Vector2 = _look.panels[region]
			var part := panel * minf(face.x / panel.x, face.y / panel.y)
			if part.x * part.y > most * 1.1:
				most = part.x * part.y
				best = region
	return best


## Flaches Bild auf einer Seite: at ist seine Mitte, vorn heraus z.
func _sign(way: Basis, at: Vector3, part: Vector2, region: String, tint: Color, stuff: float) -> void:
	var corners: Array[Vector3] = []
	for corner: Vector2 in [Vector2(-0.5, -0.5), Vector2(-0.5, 0.5), Vector2(0.5, 0.5), Vector2(0.5, -0.5)]:
		corners.append(way * (at + Vector3(corner.x * part.x, corner.y * part.y, 0)))
	_quad(corners, region, tint, stuff)


## Streifen rings um den Kasten.
func _belt(size: Vector3, from: float, to: float, tint: Color, stuff: float) -> void:
	for turn in 4:
		_sign(Basis(Vector3.UP, turn * PI / 2), Vector3(0, (from + to) / 2, (size.z if turn % 2 == 0 else size.x) / 2),
				Vector2(size.x if turn % 2 == 0 else size.z, to - from), "", tint, stuff)


## Schaden an der vorderen oberen Ecke, je nach Stoff: Pappe knickt und reißt faserig auf, Folie dehnt sich weiter
## und reißt an der Kante entlang, ein Sack sackt zusammen und wird am Bauch aufgeschlitzt.
func _break(size: Vector3) -> void:
	var part := _part()
	var soft: Dictionary = GIVE.get(_look.form.trim_prefix("um"), GIVE.karton)
	var least := minf(size.x, minf(size.y, size.z))
	var side := 1.0 if posmod(_cell, 2) == 0 else -1.0
	var corner := Vector3(side * size.x / 2, size.y, size.z / 2)
	var radius: float = least * [0.0, 0.75, 0.95, 1.1][_stage]
	var push: Vector3 = Vector3(-side * 0.55, -0.75, -0.6) * least * float(soft.dent) * [0.0, 0.3, 0.42, 0.5][_stage]
	var zone := AABB(corner - Vector3.ONE * radius, Vector3.ONE * radius * 2.0)
	Geo._split(part, maxf(radius / 5.5, 0.022), zone)
	if _stage == Damage.BURST:
		_geo.bend(_burst.bind(size, float(soft.sag)))
	# Der Riss läuft von der Ecke die Kante hinunter und quer über die Vorderseite.
	var from := corner
	var to := Vector3(side * size.x * 0.5, size.y * 0.35, size.z / 2)
	var over := Vector3(-side * size.x * (0.05 if _stage == Damage.TORN else 0.32), size.y * 0.92, size.z / 2)
	var sack: bool = _look.form in ["sack", "umsack"]
	if sack:
		Geo._split(part, 0.045, AABB(Vector3(-size.x * 0.25, size.y * 0.5, -size.z * 0.3), Vector3(size.x * 0.65, size.y, size.z * 0.6)))
		from = Vector3(side * size.x * 0.3, size.y, size.z * 0.12)
		to = Vector3(-side * size.x * 0.1, size.y, -size.z * 0.1)
		over = from
	var width := least * float(soft.gap) * (0.16 if _stage == Damage.TORN else 0.3)
	part.marks.resize(part.points.size())
	var rest := part.points.duplicate()
	for i in part.points.size():
		var at := rest[i]
		var give := pow(maxf(1.0 - at.distance_squared_to(corner) / (radius * radius), 0.0), 1.5)
		# Kein glatter Trichter: Pappe faltet sich in Stufen.
		give *= 1.0 + 0.22 * sin(at.x * 90.0 + at.y * 60.0) * float(soft.fold)
		part.points[i] = at + push * give
		if give > 0.0:
			part.normals[i] = (part.normals[i] + push.normalized() * give * 0.9).normalized()
		if _stage >= Damage.TORN:
			if sack and at.y > size.y * 0.4:
				at.y = size.y
			var away := minf(_off_line(at, from, to), _off_line(at, from, over))
			part.marks[i] = Vector2(clampf(1.0 - away / (width * 3.0), 0.0, 1.0), float(soft.fill))


static func _off_line(at: Vector3, from: Vector3, to: Vector3) -> float:
	return at.distance_to(Geometry3D.get_closest_point_to_segment(at, from, to))


## Geplatzt: sackt zusammen, die Seiten quellen, der Deckel steht schief.
static func _burst(at: Vector3, size: Vector3, sag: float) -> Vector3:
	var t := at.y / size.y
	var u := at.x / size.x * 2.0
	var v := at.z / size.z * 2.0
	var bulge := 1.0 + 0.09 * sin(t * PI) + 0.015 * sin(t * 17.0 + u * 4.0)
	return Vector3(at.x * bulge, at.y * (1.0 - t * sag * (0.7 + 0.2 * u + 0.25 * maxf(1.0 - v * v, 0.0))), at.z * bulge)


## Zieht das Modell auf den letzten halben Millimeter genau auf das Maß aus dem Katalog.
func _fit(size: Vector3) -> void:
	var part := _part()
	var box := AABB(part.points[0], Vector3.ZERO)
	for point in part.points:
		box = box.expand(point)
	var scale := size / box.size
	part.points = Transform3D(Basis.from_scale(scale), Vector3(-size.x / 2, 0, -size.z / 2) - box.position * scale) * part.points


## Zusammengesackt: oben eingedrückt, eine Ecke tiefer, die Seiten beulen aus.
static func _crush(at: Vector3, size: Vector3) -> Vector3:
	var u := at.x / size.x * 2.0
	var v := at.z / size.z * 2.0
	var t := at.y / size.y
	var sag := 0.2 + 0.09 * u + 0.05 * v + 0.09 * maxf(1.0 - u * u, 0.0) * maxf(1.0 - v * v, 0.0)
	var bulge := 1.0 + 0.05 * sin(t * PI) + 0.014 * sin(t * 19.0 + u * 3.0)
	return Vector3(at.x * bulge + 0.05 * size.y * t * t, at.y * (1.0 - sag * t), at.z * bulge)


func _part() -> Geo.Part:
	if not _geo._surfaces.has(material()):
		_geo._surfaces[material()] = Geo.Part.new()
	return _geo._surfaces[material()]


## Ort im Bild: at läuft im Bereich von links oben (0, 0) nach rechts unten (1, 1). Leerer Bereich: weiß.
func _uv(region: String, at := Vector2(0.5, 0.5)) -> Vector2:
	var cell := _cell if region != "" and _cell >= 0 else LOOKS.size()
	var area: Rect2 = (REGIONS[region] as Rect2).grow(-INSET) if region != "" and _cell >= 0 else Rect2(200, 200, 100, 100)
	var pixel := Vector2(cell % COLUMNS, cell / COLUMNS) * CELL + area.position + at * area.size
	return pixel / Vector2(COLUMNS * CELL, rows() * CELL)


func _ink(region: String, tint: Color, stuff: float) -> Color:
	var color := Color.WHITE if region != "" and _cell >= 0 else tint.srgb_to_linear()
	color.a = stuff
	return color


func _point(at: Vector3, normal: Vector3, uv: Vector2, color: Color) -> void:
	var part := _part()
	part.points.append(at)
	part.normals.append(normal)
	part.uvs.append(uv)
	part.colors.append(color)


## Ebenes Viereck: corners von links unten im Uhrzeigersinn, von außen gesehen. spots: Orte im Bereich.
func _quad(corners: Array[Vector3], region: String, tint: Color, stuff: float, spots: Array[Vector2] = [Vector2(0, 1), Vector2(0, 0), Vector2(1, 0), Vector2(1, 1)]) -> void:
	var normal := (corners[2] - corners[0]).cross(corners[1] - corners[0]).normalized()
	var part := _part()
	var base := part.points.size()
	for i in 4:
		_point(corners[i], normal, _uv(region, spots[i]), _ink(region, tint, stuff))
	part.indices.append_array([base, base + 1, base + 2, base, base + 2, base + 3])


func _note_panel(region: String, size: Vector2) -> void:
	if region != "" and not panels.has(region):
		panels[region] = size


## Quader mit gerundeten Kanten. regions und hide nennen Seiten: v vorn, h hinten, l, r, o, u.
## cuts teilt große Flächen, damit sie sich verformen lassen.
func _body(size: Vector3, at: Vector3, regions: Dictionary, tint: Color, stuff: float, soft := 0.0, hide := "", cuts := 0, warp := Callable()) -> void:
	const SIDES := {
		"v": [Vector3.BACK, Vector3.RIGHT, Vector3.UP], "h": [Vector3.FORWARD, Vector3.LEFT, Vector3.UP],
		"r": [Vector3.RIGHT, Vector3.FORWARD, Vector3.UP], "l": [Vector3.LEFT, Vector3.BACK, Vector3.UP],
		"o": [Vector3.UP, Vector3.RIGHT, Vector3.FORWARD], "u": [Vector3.DOWN, Vector3.RIGHT, Vector3.BACK],
	}
	var half := size / 2.0
	var inner := (half - Vector3.ONE * soft).max(Vector3.ZERO)
	var part := _part()
	for side: String in SIDES:
		if hide.contains(side):
			continue
		var out: Vector3 = SIDES[side][0]
		var right: Vector3 = SIDES[side][1]
		var up: Vector3 = SIDES[side][2]
		var wide := absf(right.dot(half))
		var high := absf(up.dot(half))
		var columns := _steps(wide, soft, cuts)
		var lines := _steps(high, soft, cuts)
		var region: String = regions.get(side, "")
		_note_panel(region, Vector2(wide, high) * 2.0)
		var base := part.points.size()
		var color := _ink(region, tint, stuff)
		for b in lines:
			for a in columns:
				var spot := out * out.abs().dot(half) + right * a + up * b
				var core := spot.clamp(-inner, inner)
				var normal := (spot - core).normalized() if soft > 0.0 else out
				var place := core + normal * soft if soft > 0.0 else spot
				if warp.is_valid():
					place = warp.call(place, half)
				_point(at + place, normal, _uv(region, Vector2((a / wide + 1.0) / 2.0, (1.0 - b / high) / 2.0)), color)
		var row := columns.size()
		for j in lines.size() - 1:
			for i in row - 1:
				var corner := base + j * row + i
				part.indices.append_array([corner, corner + row, corner + row + 1, corner, corner + row + 1, corner + 1])


static func _steps(half: float, soft: float, cuts: int) -> PackedFloat32Array:
	var inner := half - soft
	var result := PackedFloat32Array([-half]) if soft > 0.0 else PackedFloat32Array()
	for i in cuts + 2:
		result.append(lerpf(-inner, inner, i / (cuts + 1.0)))
	if soft > 0.0:
		result.append(half)
	return result


## Drehkörper aus Ringen: [Radius unten, Höhe unten, Radius oben, Höhe oben, Farbe, Stoff, Bereich].
## Der Aufdruck läuft zweimal herum.
func _lathe(at: Vector3, rings: Array, segments := 12) -> void:
	var part := _part()
	var half := segments / 2
	for ring: Array in rings:
		var region: String = ring[6] if ring.size() > 6 else ""
		_note_panel(region, Vector2(PI * ring[0], ring[3] - ring[1]))
		var color := _ink(region, ring[4], ring[5])
		var slope := Vector2(ring[3] - ring[1], ring[0] - ring[2]).normalized()
		for turn in 2:
			var base := part.points.size()
			for i in half + 1:
				var angle := (float(i) / half - 0.5 + turn) * PI
				var out := Vector3(sin(angle), 0, cos(angle))
				var normal := out * slope.x + Vector3.UP * slope.y
				for end in 2:
					_point(at + out * ring[end * 2] + Vector3.UP * ring[end * 2 + 1], normal, _uv(region, Vector2(float(i) / half, 1.0 - end)), color)
			for i in half:
				var corner := base + i * 2
				if ring[2] == 0.0:
					part.indices.append_array([corner, corner + 1, corner + 2])
				else:
					part.indices.append_array([corner, corner + 1, corner + 3, corner, corner + 3, corner + 2])


## Stellt die Produkte in ihr Raster. Was niemand sieht, wird weggelassen.
func _items(room: Vector3, at: Vector3, stuff: float, from := 0.0) -> void:
	if not _look.has("item"):
		return
	var grid: Vector3i = _look.grid
	var cell := room / Vector3(grid)
	for y in grid.y:
		for z in grid.z:
			for x in grid.x:
				var hide := ""
				hide += "" if x == 0 else "l"
				hide += "" if x == grid.x - 1 else "r"
				hide += "" if z == 0 else "h"
				hide += "" if z == grid.z - 1 else "v"
				hide += "" if y == grid.y - 1 else "o"
				hide += "u" if y > 0 or at.y > 0.0 else ""
				var inside := hide.contains("lrhv")
				if inside and y < grid.y - 1:
					continue
				var foot := at + Vector3((x + 0.5) * cell.x - room.x / 2, y * cell.y, (z + 0.5) * cell.z - room.z / 2)
				_item(cell, foot, hide, maxf(from, 0.55 if inside else 0.0), stuff)


func _item(cell: Vector3, foot: Vector3, hide: String, from: float, stuff: float) -> void:
	var h := cell.y
	var r := minf(cell.x, cell.z) / 2.0
	var paper: Color = _look.get("paper", WHITE)
	var tint: Color = _look.get("tint", paper)
	var cap: Color = _look.get("cap", WHITE)
	var middle := foot + Vector3(0, h / 2, 0)
	var rings := []
	# Zwischen Beuteln und Flakons sieht man hindurch, nur der Boden fehlt.
	var below := "u" if hide.contains("u") else ""
	match _look.item:
		"dose":
			var tin := Color(0.78, 0.79, 0.8)
			rings = [[r * 0.99, 0.0, r * 0.99, h * 0.96, tint, stuff, "label"], [r * 0.99, h * 0.96, r * 0.93, h, tin, METAL], [r * 0.93, h, r * 0.9, h - 0.003, tin * 0.6, METAL], [r * 0.9, h - 0.003, 0.0, h - 0.003, tin, METAL]]
		"glas":
			rings = [[r * 0.98, 0.0, r * 0.98, h * 0.16, tint, GLASS], [r * 0.985, h * 0.16, r * 0.985, h * 0.68, tint, PAPER, "label"], [r * 0.98, h * 0.68, r * 0.78, h * 0.82, tint, GLASS], [r * 0.84, h * 0.82, r * 0.84, h, cap, METAL], [r * 0.84, h, 0.0, h, cap, METAL]]
		"flasche":
			rings = [[r * 0.97, 0.0, r * 0.97, h * 0.2, tint, GLASS], [r * 0.98, h * 0.2, r * 0.98, h * 0.5, tint, PAPER, "label"], [r * 0.97, h * 0.5, r * 0.9, h * 0.62, tint, GLASS], [r * 0.9, h * 0.62, r * 0.34, h * 0.8, tint, GLASS], [r * 0.34, h * 0.8, r * 0.32, h * 0.91, tint, GLASS], [r * 0.38, h * 0.91, r * 0.38, h, cap, PAPER], [r * 0.38, h, 0.0, h, cap, PAPER]]
		"becher":
			rings = [[r * 0.76, 0.0, r * 0.94, h * 0.86, tint, PAPER, "label"], [r * 0.99, h * 0.86, r * 0.99, h * 0.97, cap, PAPER], [r * 0.99, h * 0.97, 0.0, h * 0.985, cap, PAPER]]
		"rolle":
			var layer: float = h / _look.layers
			for i: int in _look.layers:
				rings.append([r, layer * i, r, layer * (i + 0.97), tint, PAPER])
			rings.append_array([[r, h, r * 0.4, h, tint, PAPER], [r * 0.4, h, r * 0.38, h - 0.03, KRAFT * 0.7, BOARD], [r * 0.38, h - 0.03, 0.0, h - 0.03, Color(0.1, 0.09, 0.08), BOARD]])
		"block":
			_body(cell, middle, {"v": "label", "h": "label", "l": "label", "r": "label", "o": "top"}, paper, stuff, 0.0, hide)
		"beutel":
			_body(cell * Vector3(0.99, 1, 0.99), middle, {"v": "label", "h": "label"}, paper, FILM, minf(cell.x, cell.z) * 0.24, below, 0, _bag)
		"flakon":
			_body(Vector3(cell.x * 0.92, h * 0.8, cell.z * 0.8), foot + Vector3(0, h * 0.4, 0), {"v": "label", "h": "label"}, tint, FILM, minf(cell.x, cell.z) * 0.22, below)
			rings = [[r * 0.42, h * 0.78, r * 0.36, h, cap, PAPER], [r * 0.36, h, 0.0, h, cap, PAPER]]
			from = 0.0
		"eier":
			var top := not hide.contains("o")
			var tall := h * (0.8 if top else 0.99)
			_body(Vector3(cell.x * 0.98, tall, cell.z * 0.96), foot + Vector3(0, tall / 2, 0), {"v": "label", "h": "label"}, tint, BOARD, 0.006, "u" if top else "uo")
			if top:
				for i in 10:
					var dome := foot + Vector3((i % 5 - 2) * cell.x * 0.185, h * 0.78, (i / 5 - 0.5) * cell.z * 0.44)
					_lathe(dome, [[cell.x * 0.085, 0.0, cell.x * 0.06, h * 0.17, tint, BOARD], [cell.x * 0.06, h * 0.17, 0.0, h * 0.22, tint, BOARD]], 8)
	rings = rings.filter(func(ring: Array) -> bool: return maxf(ring[1], ring[3]) > from * h)
	if hide.contains("o") and _look.item != "rolle":
		# Unter der nächsten Lage sieht man nur den Mantel.
		rings = rings.filter(func(ring: Array) -> bool: return ring[2] > 0.0)
	_lathe(foot, rings, 10 if _look.item in ["flasche", "rolle"] else 12)


## Oben zusammengedrückt und unten voll.
static func _bag(at: Vector3, half: Vector3) -> Vector3:
	var t := (at.y / half.y + 1.0) / 2.0
	return Vector3(at.x * (1.0 - 0.1 * t), at.y, at.z * (1.0 - 0.45 * t * t))


func _carton(size: Vector3) -> void:
	const LIFT := 0.0006
	var high := size.y - LIFT
	_body(Vector3(size.x, high, size.z), Vector3(0, high / 2, 0), {"v": "front", "h": "front", "l": "side", "r": "side"}, _look.board, BOARD, SOFT, "", 5 if _crushed else 0)
	# Klebeband über dem Stoß, ein Stück um die Kante herum
	var x := size.x / 2 - SOFT
	var tape := minf(0.024, size.z * 0.12)
	_quad([Vector3(-x, size.y, tape), Vector3(-x, size.y, -tape), Vector3(x, size.y, -tape), Vector3(x, size.y, tape)], "", TAPE, FILM)


## Offener Karton mit Ware darin. back: Höhe der Rückwand als Anteil; vorn gilt look.low.
func _open_box(size: Vector3, back: float) -> void:
	const FLOOR := 0.003
	var w := size.x / 2
	var d := size.z / 2
	var low: float = size.y * _look.low
	var high := size.y * back
	var board: Color = _look.board
	var dark := board * 0.55
	_note_panel("front", Vector2(size.x, low))
	_note_panel("side", Vector2(size.z, high))
	_quad([Vector3(-w, 0, d), Vector3(-w, low, d), Vector3(w, low, d), Vector3(w, 0, d)], "front", board, BOARD)
	_quad([Vector3(w, 0, d - 0.003), Vector3(w, low, d - 0.003), Vector3(-w, low, d - 0.003), Vector3(-w, 0, d - 0.003)], "", dark, BOARD)
	_quad([Vector3(w, 0, -d), Vector3(w, high, -d), Vector3(-w, high, -d), Vector3(-w, 0, -d)], "front" if back < 1.0 else "", board, BOARD)
	_quad([Vector3(-w, 0, -d + 0.003), Vector3(-w, high, -d + 0.003), Vector3(w, high, -d + 0.003), Vector3(w, 0, -d + 0.003)], "", dark, BOARD)
	_quad([Vector3(-w, 0, -d), Vector3(-w, 0, d), Vector3(w, 0, d), Vector3(w, 0, -d)], "", board, BOARD)
	# Seiten: vorn niedrig, dann schräg hoch zur Rückwand
	var knee := d * 0.35
	for side: float in [-1.0, 1.0]:
		var ways: Array = [[d, low, knee, high], [knee, high, -d, high]]
		for way: Array in ways:
			for skin in 2:
				var x := side * (w - skin * 0.003)
				var corners: Array[Vector3] = [Vector3(x, 0, way[0]), Vector3(x, way[1], way[0]), Vector3(x, way[3], way[2]), Vector3(x, 0, way[2])]
				var spots: Array[Vector2] = []
				for corner in corners:
					spots.append(Vector2(0.5 - side * corner.z / size.z, 1.0 - corner.y / high))
				if (side < 0.0) != (skin == 1):
					corners = [corners[3], corners[2], corners[1], corners[0]]
					spots = [spots[3], spots[2], spots[1], spots[0]]
				_quad(corners, "side" if skin == 0 else "", board if skin == 0 else dark, BOARD, spots)
	var room := Vector3(size.x - 0.008, size.y * (1.0 if back < 1.0 else 0.965) - FLOOR, size.z - 0.008)
	_items(room, Vector3(0, FLOOR, 0), FILM if _look.form == "tablett" else PAPER)


## Runde Ware, von bedruckter Schrumpffolie zusammengehalten.
func _wrapped(size: Vector3) -> void:
	# Etwas schmaler, sonst flimmern Folie und Ware ineinander.
	_items(size * Vector3(0.985, 1, 0.985), Vector3.ZERO, PAPER)
	var grid: Vector3i = _look.grid
	var r := minf(size.x / grid.x, size.z / grid.z) / 2.0
	var band: Vector2 = _look.get("band", Vector2(0.06, 0.56)) * size.y
	var w := size.x / 2 - r
	var d := size.z / 2 - r
	_note_panel("front", Vector2(w * 2 + r, band.y - band.x))
	_note_panel("side", Vector2(d * 2 + r, band.y - band.x))
	# Umriss mit runden Ecken; jede Seite reicht bis zur Mitte der Ecke.
	const TURNS := 3
	for side in 4:
		var region := "front" if side % 2 == 0 else "side"
		var out := Basis(Vector3.UP, side * PI / 2)
		var wide := w if side % 2 == 0 else d
		var deep := d if side % 2 == 0 else w
		var spots: Array[Vector3] = []
		for end: float in [-1.0, 1.0]:
			for i in TURNS + 1:
				var angle := end * PI / 4 * (1.0 - float(i) / TURNS if end < 0.0 else float(i) / TURNS)
				spots.append(Vector3(end * wide, 0, deep) + Vector3(sin(angle), 0, cos(angle)) * r)
		var part := _part()
		var base := part.points.size()
		var reach := spots[-1].x
		for i in spots.size():
			var middle := Vector3(-wide if i <= TURNS else wide, 0, deep)
			for end in 2:
				# Oben und unten legt sich die Folie an.
				_point(out * (spots[i] + Vector3.UP * band[end]), out * (spots[i] - middle).normalized(), _uv(region, Vector2((spots[i].x / reach + 1.0) / 2.0, 1.0 - end)), _ink(region, _look.paper, FILM))
		for i in spots.size() - 1:
			var corner := base + i * 2
			part.indices.append_array([corner, corner + 1, corner + 3, corner, corner + 3, corner + 2])
	# Zwischen den Rundungen spannt sich die Folie oben zu.
	var y := band.y - 0.004
	_quad([Vector3(-w - r * 0.6, y, d + r * 0.6), Vector3(-w - r * 0.6, y, -d - r * 0.6), Vector3(w + r * 0.6, y, -d - r * 0.6), Vector3(w + r * 0.6, y, d + r * 0.6)], "", _look.paper * 0.7, FILM)


## Weißer Karton für sechs Flaschen: vorn und hinten oben in der Mitte ein halbrunder Ausschnitt.
func _wine_box(size: Vector3) -> void:
	const STEPS := 12
	const DEEP := 0.014
	var w := size.x / 2
	var d := size.z / 2
	var h := size.y
	var r := size.x * 0.36
	var board: Color = _look.board
	_note_panel("front", Vector2(size.x, h))
	_body(size, Vector3(0, h / 2, 0), {"l": "side", "r": "side"}, board, BOARD, 0.0, "vh", 3 if _crushed else 0)
	for side: float in [1.0, -1.0]:
		var spots := PackedVector2Array([Vector2(-w, h)])
		for i in STEPS + 1:
			var angle := PI * (1.0 - float(i) / STEPS)
			spots.append(Vector2(cos(angle) * r, h - sin(angle) * r))
		spots.append(Vector2(w, h))
		for i in spots.size() - 1:
			var a := spots[i]
			var b := spots[i + 1]
			if a.x == b.x:
				continue
			var corners: Array[Vector3] = [Vector3(a.x, 0, d), Vector3(a.x, a.y, d), Vector3(b.x, b.y, d), Vector3(b.x, 0, d)]
			var uvs: Array[Vector2] = []
			for corner in corners:
				uvs.append(Vector2(corner.x / size.x + 0.5, 1.0 - corner.y / h))
			for j in 4:
				corners[j] *= Vector3(side, 1, side)
			_quad(corners, "front", board, BOARD, uvs)
			# Schnittkante der Pappe
			if i > 0 and i < spots.size() - 2:
				_quad([corners[1], corners[1] - Vector3(0, 0, side * DEEP * 0.3), corners[2] - Vector3(0, 0, side * DEEP * 0.3), corners[2]], "", KRAFT, BOARD)
	# Trennwand, damit man nicht hindurchsieht
	var dark := KRAFT * 0.45
	var top := h * (0.8 if _crushed else 1.0)
	for side: float in [1.0, -1.0]:
		_quad([Vector3(-w * side, h - r * 1.2, 0), Vector3(-w * side, top, 0), Vector3(w * side, top, 0), Vector3(w * side, h - r * 1.2, 0)], "", dark, BOARD)
	_items(Vector3(size.x, h * 0.985, size.z) - Vector3(DEEP, 0, DEEP), Vector3.ZERO, PAPER, 0.62)


## Kunststoffkasten: geschlossener Sockel, vier Eckpfosten, Griffrand.
func _bottle_crate(size: Vector3) -> void:
	const WALL := 0.012
	var low: float = size.y * _look.low
	var rim := size.y * 0.13
	var board: Color = _look.board
	var w := size.x / 2 - WALL / 2
	var d := size.z / 2 - WALL / 2
	for side: float in [-1.0, 1.0]:
		_body(Vector3(size.x, low, WALL), Vector3(0, low / 2, side * d), {"v": "front"} if side > 0.0 else {"h": "front"}, board, PAPER)
		_body(Vector3(WALL, low, size.z - WALL * 2), Vector3(side * w, low / 2, 0), {"r": "side"} if side > 0.0 else {"l": "side"}, board, PAPER)
		_body(Vector3(size.x, rim, WALL), Vector3(0, size.y - rim / 2, side * d), {}, board, PAPER, 0.003)
		_body(Vector3(WALL, rim, size.z - WALL * 2), Vector3(side * w, size.y - rim / 2, 0), {}, board, PAPER)
		for end: float in [-1.0, 1.0]:
			_body(Vector3(0.045, size.y - low - rim, WALL), Vector3(side * (size.x / 2 - 0.0225), (size.y + low - rim) / 2, end * d), {}, board, PAPER, 0.0, "ou")
			_body(Vector3(WALL, size.y - low - rim, 0.045), Vector3(side * w, (size.y + low - rim) / 2, end * (size.z / 2 - 0.0225)), {}, board, PAPER, 0.0, "ou")
	_quad([Vector3(-w, 0.006, d), Vector3(-w, 0.006, -d), Vector3(w, 0.006, -d), Vector3(w, 0.006, d)], "", board * 0.6, PAPER)
	_quad([Vector3(-w, 0, -d), Vector3(-w, 0, d), Vector3(w, 0, d), Vector3(w, 0, -d)], "", board, PAPER)
	_items(Vector3(size.x - WALL * 2, size.y * 0.93, size.z - WALL * 2), Vector3(0, 0.007, 0), PAPER, 0.45)


## Liegender Sack mit Naht an beiden Enden, der Aufdruck liegt oben.
func _sack(size: Vector3) -> void:
	var fin := 0.022
	var body := Vector3(size.x, size.y, size.z - fin * 2)
	_body(body, Vector3(0, size.y / 2, 0), {"o": "front", "u": "front"}, _look.paper, FILM, 0.02, "", 5, func(at: Vector3, half: Vector3) -> Vector3:
		var u := absf(at.x / half.x)
		var v := absf(at.z / half.z)
		var full := lerpf(0.16, 1.0, sqrt(maxf(1.0 - pow(v, 5.0), 0.0))) * lerpf(0.5, 1.0, sqrt(maxf(1.0 - pow(u, 6.0), 0.0)))
		# Unten liegt er platt auf, die Füllung zeichnet sich in flachen Beulen ab.
		var lump := 1.0 - 0.05 * absf(sin(at.x * 31.0) * sin(at.z * 23.0 + 1.0))
		return Vector3(at.x * (1.0 - 0.07 * pow(v, 4.0)), (at.y + half.y) * full * lump - half.y, at.z))
	for side: float in [-1.0, 1.0]:
		_body(Vector3(size.x * 0.92, 0.004, fin * 1.6), Vector3(0, size.y * 0.08, side * (size.z / 2 - fin * 0.8)), {}, _look.accent, PAPER)
