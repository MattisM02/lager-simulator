class_name NetPack
extends RefCounted
## Packt Werte in Bytes und zurück. Bewusst nicht var_to_bytes: Hier gibt es keine Objekte, und kaputte Bytes
## ergeben still ein „ungültig“ statt eines Fehlers der Engine.

enum { NIL, NO, YES, INT, F32, F64, TEXT, NAME, V2, V3, T3, TINT, LIST, MAP, BYTES, INTS, FLOATS, V2I }

const DEEPEST := 12
const LONGEST_TEXT := 4096
const LONGEST_NAME := 64

var _data: PackedByteArray
var _at := 0
var _ok := true


static func pack(value: Variant) -> PackedByteArray:
	var out := StreamPeerBuffer.new()
	_write(out, value, 0)
	return out.data_array


## [gelungen, Wert]. Übrige Bytes am Ende gelten auch als kaputt.
static func unpack(data: PackedByteArray) -> Array:
	var reader := NetPack.new()
	reader._data = data
	var value: Variant = reader._read(0)
	return [true, value] if reader._ok and reader._at == data.size() else [false, null]


## Passen die Werte zu diesen Typen, und sind alle Zahlen endlich? Für alles, was ein Gast schickt.
static func fits(values: Variant, types: Array) -> bool:
	if not values is Array or values.size() != types.size():
		return false
	for i in types.size():
		if typeof(values[i]) != types[i]:
			return false
		var value: Variant = values[i]
		if (value is float or value is Vector3 or value is Transform3D) and not _is_sane(value):
			return false
		if value is PackedFloat32Array:
			for number: float in value:
				if not _is_sane(number):
					return false
	return true


static func _is_sane(value: Variant) -> bool:
	return is_finite(value) if value is float else value.is_finite()


static func _write(out: StreamPeerBuffer, value: Variant, depth: int) -> void:
	assert(depth <= DEEPEST)
	match typeof(value):
		TYPE_NIL:
			out.put_u8(NIL)
		TYPE_BOOL:
			out.put_u8(YES if value else NO)
		TYPE_INT:
			out.put_u8(INT)
			_write_int(out, value)
		TYPE_FLOAT:
			# Halb so lang, wenn dabei nichts verloren geht.
			var short: bool = PackedFloat32Array([value])[0] == value
			out.put_u8(F32 if short else F64)
			if short:
				out.put_float(value)
			else:
				out.put_double(value)
		TYPE_STRING, TYPE_STRING_NAME:
			out.put_u8(TEXT if value is String else NAME)
			var bytes := str(value).to_utf8_buffer()
			_write_count(out, bytes.size())
			out.put_data(bytes)
		TYPE_VECTOR2:
			out.put_u8(V2)
			_write_floats(out, [value.x, value.y])
		TYPE_VECTOR2I:
			out.put_u8(V2I)
			_write_int(out, value.x)
			_write_int(out, value.y)
		TYPE_VECTOR3:
			out.put_u8(V3)
			_write_floats(out, [value.x, value.y, value.z])
		TYPE_TRANSFORM3D:
			out.put_u8(T3)
			for part: Vector3 in [value.basis.x, value.basis.y, value.basis.z, value.origin]:
				_write_floats(out, [part.x, part.y, part.z])
		TYPE_COLOR:
			out.put_u8(TINT)
			out.put_u32(value.to_rgba32())
		TYPE_ARRAY:
			out.put_u8(LIST)
			_write_count(out, value.size())
			for each: Variant in value:
				_write(out, each, depth + 1)
		TYPE_DICTIONARY:
			out.put_u8(MAP)
			_write_count(out, value.size())
			for key: Variant in value:
				_write(out, key, depth + 1)
				_write(out, value[key], depth + 1)
		TYPE_PACKED_BYTE_ARRAY:
			out.put_u8(BYTES)
			_write_count(out, value.size())
			out.put_data(value)
		TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_FLOAT32_ARRAY:
			out.put_u8(INTS if value is PackedInt32Array else FLOATS)
			_write_count(out, value.size())
			out.put_data(value.to_byte_array())
		_:
			push_error("Geht nicht über die Leitung: %s" % type_string(typeof(value)))
			out.put_u8(NIL)


static func _write_floats(out: StreamPeerBuffer, values: Array) -> void:
	for value: float in values:
		out.put_float(value)


static func _write_count(out: StreamPeerBuffer, count: int) -> void:
	while count >= 128:
		out.put_u8(count & 127 | 128)
		count >>= 7
	out.put_u8(count)


## Kleine Beträge kurz: das Vorzeichen im letzten Bit, dann sieben Bit je Byte.
static func _write_int(out: StreamPeerBuffer, value: int) -> void:
	if absi(value) >= 1 << 60 or value == -9223372036854775808:
		out.put_u8(255)
		out.put_64(value)
		return
	var rest := value * 2 if value >= 0 else -value * 2 - 1
	var bytes: Array[int] = []
	while rest > 0:
		bytes.append(rest & 255)
		rest >>= 8
	out.put_u8(bytes.size())
	for byte in bytes:
		out.put_u8(byte)


func _fail() -> Variant:
	_ok = false
	return null


func _has(count: int) -> bool:
	if _ok and count >= 0 and _at + count <= _data.size():
		return true
	_ok = false
	return false


func _byte() -> int:
	if not _has(1):
		return 0
	_at += 1
	return _data[_at - 1]


func _float() -> float:
	if not _has(4):
		return 0.0
	_at += 4
	return _data.decode_float(_at - 4)


func _vector() -> Vector3:
	return Vector3(_float(), _float(), _float())


func _count() -> int:
	var result := 0
	for i in 4:
		var byte := _byte()
		result |= (byte & 127) << (7 * i)
		if byte < 128:
			return result
	_ok = false
	return 0


func _int() -> int:
	var size := _byte()
	if size == 255:
		if not _has(8):
			return 0
		_at += 8
		return _data.decode_s64(_at - 8)
	if size > 8 or not _has(size):
		_ok = false
		return 0
	var rest := 0
	for i in size:
		rest |= _data[_at + i] << (8 * i)
	_at += size
	return rest >> 1 if rest & 1 == 0 else -((rest + 1) >> 1)


func _text(longest: int) -> String:
	var size := _count()
	if size > longest or not _has(size):
		_ok = false
		return ""
	var bytes := _data.slice(_at, _at + size)
	_at += size
	if not _is_text(bytes):
		_ok = false
		return ""
	return bytes.get_string_from_utf8()


## Sauberes UTF-8 ohne Steuerzeichen? Sonst schriebe die Engine einen Fehler ins Protokoll.
static func _is_text(bytes: PackedByteArray) -> bool:
	var i := 0
	while i < bytes.size():
		var byte := bytes[i]
		var more := 0 if byte < 0x80 else 1 if byte >= 0xC2 and byte < 0xE0 else 2 if byte >= 0xE0 and byte < 0xF0 else 3 if byte >= 0xF0 and byte < 0xF5 else -1
		if more < 0 or i + more >= bytes.size() or byte < 32 and byte != 10 and byte != 9:
			return false
		var point := byte if more == 0 else byte & (0x3F >> more)
		for k in more:
			if bytes[i + 1 + k] & 0xC0 != 0x80:
				return false
			point = point << 6 | bytes[i + 1 + k] & 0x3F
		if point < [0, 0x80, 0x800, 0x10000][more] or point > 0x10FFFF or point >= 0xD800 and point < 0xE000:
			return false
		i += more + 1
	return true


func _read(depth: int) -> Variant:
	if depth > DEEPEST or not _ok:
		return _fail()
	match _byte():
		NIL:
			return null
		NO:
			return false
		YES:
			return true
		INT:
			return _int()
		F32:
			return _float()
		F64:
			if not _has(8):
				return 0.0
			_at += 8
			return _data.decode_double(_at - 8)
		TEXT:
			return _text(LONGEST_TEXT)
		NAME:
			return StringName(_text(LONGEST_NAME))
		V2:
			return Vector2(_float(), _float())
		V2I:
			return Vector2i(_int(), _int())
		V3:
			return _vector()
		T3:
			return Transform3D(_vector(), _vector(), _vector(), _vector())
		TINT:
			if not _has(4):
				return null
			_at += 4
			return Color.hex(_data.decode_u32(_at - 4))
		LIST:
			var count := _count()
			# Jeder Eintrag braucht mindestens ein Byte: Erfundene Längen fallen hier auf.
			if not _has(count):
				return null
			var list := []
			for i in count:
				list.append(_read(depth + 1))
				if not _ok:
					return null
			return list
		MAP:
			var count := _count()
			if not _has(count * 2):
				return null
			var map := {}
			for i in count:
				var key: Variant = _read(depth + 1)
				map[key] = _read(depth + 1)
				if not _ok:
					return null
			return map
		BYTES:
			var count := _count()
			if not _has(count):
				return null
			_at += count
			return _data.slice(_at - count, _at)
		INTS:
			var count := _count() * 4
			if not _has(count):
				return null
			_at += count
			return _data.slice(_at - count, _at).to_int32_array()
		FLOATS:
			var count := _count() * 4
			if not _has(count):
				return null
			_at += count
			return _data.slice(_at - count, _at).to_float32_array()
	return _fail()
