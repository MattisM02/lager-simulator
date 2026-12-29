class_name VoiceCodec
extends RefCounted
## Packt Sprache auf ein Viertel: IMA-ADPCM, 4 Bit je Wert bei 16 kHz. Jeder Block trägt seinen Anfangsstand in sich,
## ein verlorenes Paket stört also nur sich selbst. Opus bräuchte ein Drittel davon, steckt aber nicht in Godot.

const RATE := 16000
## 20 ms
const BLOCK := 320
const HEAD := 3
const BYTES := HEAD + BLOCK / 2
const MOST_INDEX := 88
const MOVES: Array[int] = [-1, -1, -1, -1, 2, 4, 6, 8]

## Schrittweiten der Norm: jede ein Zehntel größer als die davor.
static var _steps := _make_steps()

var _index := 0
var _value := 0


static func _make_steps() -> PackedInt32Array:
	return PackedInt32Array([7, 8, 9, 10, 11, 12, 13, 14, 16, 17, 19, 21, 23, 25, 28, 31, 34, 37, 41, 45, 50, 55, 60, 66, 73, 80, 88, 97, 107, 118,
			130, 143, 157, 173, 190, 209, 230, 253, 279, 307, 337, 371, 408, 449, 494, 544, 598, 658, 724, 796, 876, 963, 1060, 1166, 1282, 1411,
			1552, 1707, 1878, 2066, 2272, 2499, 2749, 3024, 3327, 3660, 4026, 4428, 4871, 5358, 5894, 6484, 7132, 7845, 8630, 9493, 10442, 11487,
			12635, 13899, 15289, 16818, 18500, 20350, 22385, 24623, 27086, 29794, 32767])


## samples: genau BLOCK Werte von -1 bis 1.
func pack(samples: PackedFloat32Array) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(BYTES)
	out.encode_s16(0, _value)
	out[2] = _index
	var value := _value
	var index := _index
	var steps := _steps
	for i in BLOCK:
		var step := steps[index]
		var off := int(clampf(samples[i], -1.0, 1.0) * 32767.0) - value
		var nibble := 0
		if off < 0:
			nibble = 8
			off = -off
		var part := mini(off * 4 / step, 7)
		nibble |= part
		var move := (step >> 3) + (step if part & 4 else 0) + (step >> 1 if part & 2 else 0) + (step >> 2 if part & 1 else 0)
		value = clampi(value - move if nibble & 8 else value + move, -32768, 32767)
		index = clampi(index + MOVES[part], 0, MOST_INDEX)
		if i & 1:
			out[HEAD + (i >> 1)] |= nibble << 4
		else:
			out[HEAD + (i >> 1)] = nibble
	_value = value
	_index = index
	return out


## Leer, wenn es kein Block ist. Jeder Inhalt der richtigen Länge ergibt Töne im erlaubten Bereich.
static func unpack(data: PackedByteArray) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	if data.size() != BYTES:
		return out
	out.resize(BLOCK)
	var value := data.decode_s16(0)
	var index := mini(data[2], MOST_INDEX)
	var steps := _steps
	for i in BLOCK:
		var byte := data[HEAD + (i >> 1)]
		var nibble := byte >> 4 if i & 1 else byte & 15
		var part := nibble & 7
		var step := steps[index]
		var move := (step >> 3) + (step if part & 4 else 0) + (step >> 1 if part & 2 else 0) + (step >> 2 if part & 1 else 0)
		value = clampi(value - move if nibble & 8 else value + move, -32768, 32767)
		index = clampi(index + MOVES[part], 0, MOST_INDEX)
		out[i] = value / 32768.0
	return out
