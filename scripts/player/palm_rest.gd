class_name PalmRest
extends Node3D
## Stelle, an der eine Hand flach an der Ware liegt (siehe WorkerRig). Der Ursprung liegt auf der Oberfläche,
## y zeigt von der Ware zum Handrücken, -z dorthin, wohin die Finger zeigen. Gegenstück für Rohre: HandGrip.

## So weit krümmen sich die Finger (rad): 0 = flach angelegt, 0,8 = um einen Griff.
var bend := 0.0
