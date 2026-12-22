class_name QrCodeGenerator
extends RefCounted
## Pure-GDScript ISO/IEC 18004 QR Code Version 2-L (25x25, Byte mode, up to 32 ASCII bytes).
## Generates crisp scannable ImageTexture QR codes for LAN ip:port sharing with zero plugins.

const SIZE := 25
const DATA_CODEWORDS := 34
const EC_CODEWORDS := 10
const RS_GEN_10 := [1, 216, 194, 159, 111, 199, 94, 95, 113, 157, 193]
const FMT_L_MASK0 := 0x77C4


static func make_texture(text: String, module_px: int = 8, quiet_modules: int = 3) -> ImageTexture:
	var modules := encode_v2_l(text)
	var dim := (SIZE + quiet_modules * 2) * module_px
	var img := Image.create(dim, dim, false, Image.FORMAT_RGB8)
	img.fill(Color.WHITE)
	var ink := Color(0.06, 0.07, 0.11, 1.0)
	for r in range(SIZE):
		for c in range(SIZE):
			if int(modules[r * SIZE + c]) == 1:
				var px := (c + quiet_modules) * module_px
				var py := (r + quiet_modules) * module_px
				img.fill_rect(Rect2i(px, py, module_px, module_px), ink)
	return ImageTexture.create_from_image(img)


static func encode_v2_l(text: String) -> PackedByteArray:
	var raw := text.to_utf8_buffer()
	if raw.size() > 32:
		raw = raw.slice(0, 32)

	# Build bit stream: Byte mode (0100) + 8-bit length + bytes + terminator + padding
	var bits: Array[int] = []
	_append_bits(bits, 0b0100, 4)
	_append_bits(bits, raw.size(), 8)
	for b in raw:
		_append_bits(bits, int(b), 8)
	var max_bits := DATA_CODEWORDS * 8
	for _i in range(mini(4, max_bits - bits.size())):
		bits.append(0)
	while bits.size() % 8 != 0:
		bits.append(0)

	var data: Array[int] = []
	for i in range(0, bits.size(), 8):
		var v := 0
		for j in range(8):
			v = (v << 1) | int(bits[i + j])
		data.append(v)

	var pad_idx := 0
	while data.size() < DATA_CODEWORDS:
		data.append(0xEC if (pad_idx % 2 == 0) else 0x11)
		pad_idx += 1

	var ec := _rs_encode(data)
	var codewords: Array[int] = []
	codewords.append_array(data)
	codewords.append_array(ec)

	var stream: Array[int] = []
	for cw in codewords:
		_append_bits(stream, cw, 8)
	# Version 2 has 7 remainder bits
	for _r in range(7):
		stream.append(0)

	var mat := PackedByteArray()
	mat.resize(SIZE * SIZE)
	var reserved := PackedByteArray()
	reserved.resize(SIZE * SIZE)
	mat.fill(0)
	reserved.fill(0)

	# Finder patterns (top-left, top-right, bottom-left) + separators
	_place_finder(mat, reserved, 0, 0)
	_place_finder(mat, reserved, 0, SIZE - 7)
	_place_finder(mat, reserved, SIZE - 7, 0)

	# Alignment pattern at (18, 18) for Version 2
	_place_alignment(mat, reserved, 18, 18)

	# Timing patterns
	for i in range(8, SIZE - 8):
		var val := 1 if (i % 2 == 0) else 0
		_set_mod(mat, reserved, 6, i, val)
		_set_mod(mat, reserved, i, 6, val)

	# Dark module
	_set_mod(mat, reserved, 4 * 2 + 9, 8, 1)

	# Reserve format info areas
	for i in range(9):
		if i != 6:
			reserved[8 * SIZE + i] = 1
			reserved[i * SIZE + 8] = 1
	for i in range(8):
		reserved[8 * SIZE + (SIZE - 1 - i)] = 1
	for i in range(7):
		reserved[(SIZE - 1 - i) * SIZE + 8] = 1

	# Zig-zag data placement + Mask 0 ((r + c) % 2 == 0)
	var bit_idx := 0
	var upward := true
	var col := SIZE - 1
	while col > 0:
		if col == 6:
			col -= 1
		for step in range(SIZE):
			var row := (SIZE - 1 - step) if upward else step
			for dx: int in [0, -1]:
				var cc: int = col + dx
				var idx: int = row * SIZE + cc
				if int(reserved[idx]) == 1:
					continue
				var bval := int(stream[bit_idx]) if bit_idx < stream.size() else 0
				bit_idx += 1
				if (row + cc) % 2 == 0:
					bval ^= 1
				mat[idx] = bval
		upward = not upward
		col -= 2

	# Place 15-bit format information (ECC=L, Mask=0)
	for i in range(15):
		var fbit := (FMT_L_MASK0 >> i) & 1
		if i < 6:
			mat[i * SIZE + 8] = fbit
		elif i < 8:
			mat[(i + 1) * SIZE + 8] = fbit
		else:
			mat[(SIZE - 15 + i) * SIZE + 8] = fbit

		if i < 8:
			mat[8 * SIZE + (SIZE - 1 - i)] = fbit
		elif i < 9:
			mat[8 * SIZE + 7] = fbit
		else:
			mat[8 * SIZE + (14 - i)] = fbit

	return mat


static func _append_bits(out: Array[int], val: int, count: int) -> void:
	for i in range(count - 1, -1, -1):
		out.append((val >> i) & 1)


static func _gf_mul(a: int, b: int) -> int:
	var p := 0
	var aa := a
	var bb := b
	for _i in range(8):
		if (bb & 1) != 0:
			p ^= aa
		var hi := aa & 0x80
		aa = (aa << 1) & 0xFF
		if hi != 0:
			aa ^= 0x1D
		bb >>= 1
	return p


static func _rs_encode(data: Array[int]) -> Array[int]:
	var buf: Array[int] = []
	buf.resize(data.size() + EC_CODEWORDS)
	buf.fill(0)
	for i in range(data.size()):
		buf[i] = data[i]
	for i in range(data.size()):
		var coef := buf[i]
		if coef != 0:
			for j in range(1, RS_GEN_10.size()):
				buf[i + j] ^= _gf_mul(int(RS_GEN_10[j]), coef)
	var ec: Array[int] = []
	for i in range(EC_CODEWORDS):
		ec.append(buf[data.size() + i])
	return ec


static func _set_mod(mat: PackedByteArray, reserved: PackedByteArray, r: int, c: int, val: int) -> void:
	if r < 0 or r >= SIZE or c < 0 or c >= SIZE:
		return
	var idx := r * SIZE + c
	mat[idx] = val
	reserved[idx] = 1


static func _place_finder(mat: PackedByteArray, reserved: PackedByteArray, top_r: int, left_c: int) -> void:
	for dr in range(-1, 8):
		for dc in range(-1, 8):
			var r := top_r + dr
			var c := left_c + dc
			if r < 0 or r >= SIZE or c < 0 or c >= SIZE:
				continue
			var on_border := (dr == 0 or dr == 6 or dc == 0 or dc == 6) and dr >= 0 and dr <= 6 and dc >= 0 and dc <= 6
			var in_center := (dr >= 2 and dr <= 4 and dc >= 2 and dc <= 4)
			var val := 1 if (on_border or in_center) else 0
			_set_mod(mat, reserved, r, c, val)


static func _place_alignment(mat: PackedByteArray, reserved: PackedByteArray, center_r: int, center_c: int) -> void:
	for dr in range(-2, 3):
		for dc in range(-2, 3):
			var d := maxi(absi(dr), absi(dc))
			var val := 1 if (d == 2 or d == 0) else 0
			_set_mod(mat, reserved, center_r + dr, center_c + dc, val)
