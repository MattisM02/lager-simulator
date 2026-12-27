class_name Layers
## Kollisionsebenen (Bitmasken).

const WORLD := 1
const PLAYER := 2
const VEHICLE := 4
const GOODS := 8
const SOLID := WORLD | VEHICLE | GOODS

## Sichtebenen: Die Abendsonne lässt INDOOR aus, das Grundlicht wirft von SUN_SHIELD
## und TREES keinen Schatten.
const SUN_SHIELD := 4
const INDOOR := 16
const TREES := 32
