class_name P2SeedRng
extends RefCounted
## Canonical AFTER ZERO seed parsing, domain-separated RNG streams and world-grid math.

const RNG_DERIVATION_VERSION: int = 1
const U32_MASK: int = 0xFFFFFFFF
const U32_RANGE: int = 4_294_967_296
const INVALID_COORDINATE: int = 0x7FFFFFFFFFFFFFFF


static func parse_seed(seed_hex: String) -> PackedByteArray:
	if seed_hex.length() != 32 or seed_hex != seed_hex.to_lower():
		return PackedByteArray()
	var bytes := PackedByteArray()
	for index in range(0, seed_hex.length(), 2):
		var pair: String = seed_hex.substr(index, 2)
		if not _is_lower_hex_pair(pair):
			return PackedByteArray()
		bytes.append(pair.hex_to_int())
	return bytes if bytes.size() == 16 else PackedByteArray()


static func derive_stream(
	world_seed_hex: String,
	generator_version: String,
	content_catalog_version: String,
	subsystem_key: String,
	region_key: String = ""
) -> Dictionary:
	var seed_bytes: PackedByteArray = parse_seed(world_seed_hex)
	if seed_bytes.size() != 16 or generator_version.is_empty() or content_catalog_version.is_empty() or subsystem_key.is_empty():
		return {}
	var canonical := PackedByteArray()
	_append_field(canonical, "AFTER_ZERO".to_utf8_buffer())
	_append_field(canonical, "P2_RNG_STREAM".to_utf8_buffer())
	_append_field(canonical, _u32_be(RNG_DERIVATION_VERSION))
	_append_field(canonical, seed_bytes)
	_append_field(canonical, generator_version.to_utf8_buffer())
	_append_field(canonical, content_catalog_version.to_utf8_buffer())
	_append_field(canonical, subsystem_key.to_utf8_buffer())
	_append_field(canonical, region_key.to_utf8_buffer())

	var hasher := HashingContext.new()
	if hasher.start(HashingContext.HASH_SHA256) != OK or hasher.update(canonical) != OK:
		return {}
	var digest: PackedByteArray = hasher.finish()
	if digest.size() != 32:
		return {}
	var state := _state_from_digest(digest, 0)
	if _is_zero_state(state):
		state = _state_from_digest(digest, 16)
	if _is_zero_state(state):
		return {}
	return {
		"derivation_version": RNG_DERIVATION_VERSION,
		"digest": digest.hex_encode(),
		"state": state
	}


static func next_u32(stream: Dictionary) -> int:
	if not _is_valid_stream(stream):
		return -1
	var state: Array = stream["state"]
	var result: int = (_rotl32((int(state[1]) * 5) & U32_MASK, 7) * 9) & U32_MASK
	var t: int = (int(state[1]) << 9) & U32_MASK
	state[2] = int(state[2]) ^ int(state[0])
	state[3] = int(state[3]) ^ int(state[1])
	state[1] = int(state[1]) ^ int(state[2])
	state[0] = int(state[0]) ^ int(state[3])
	state[2] = int(state[2]) ^ t
	state[3] = _rotl32(int(state[3]), 11)
	for index in range(4):
		state[index] = int(state[index]) & U32_MASK
	stream["state"] = state
	return result


static func bounded_int(stream: Dictionary, bound: int) -> int:
	if bound <= 0 or bound > U32_RANGE or not _is_valid_stream(stream):
		return -1
	var accepted_limit: int = U32_RANGE - (U32_RANGE % bound)
	while true:
		var sample: int = next_u32(stream)
		if sample < 0:
			return -1
		if sample < accepted_limit:
			return sample % bound
	return -1


static func weighted_choice(stream: Dictionary, candidates: Array) -> String:
	if not _is_valid_stream(stream) or candidates.is_empty():
		return ""
	var sorted: Array = candidates.duplicate(true)
	var seen_ids: Dictionary = {}
	var total_weight: int = 0
	for candidate in sorted:
		if not (candidate is Dictionary):
			return ""
		var identity: String = str(candidate.get("id", ""))
		var weight: Variant = candidate.get("weight", null)
		if identity.is_empty() or seen_ids.has(identity) or typeof(weight) != TYPE_INT or int(weight) <= 0:
			return ""
		seen_ids[identity] = true
		var weight_value: int = int(weight)
		if total_weight > 0x7FFFFFFFFFFFFFFF - weight_value:
			return ""
		total_weight += weight_value
	if total_weight > U32_RANGE:
		return ""
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a["id"]) < str(b["id"])
	)
	var roll: int = bounded_int(stream, total_weight)
	if roll < 0:
		return ""
	var cumulative: int = 0
	for candidate in sorted:
		cumulative += int(candidate["weight"])
		if roll < cumulative:
			return str(candidate["id"])
	return ""


static func chunk_coordinate(value: float, chunk_size: float, origin: float = 0.0) -> int:
	if not is_finite(value) or not is_finite(chunk_size) or not is_finite(origin) or chunk_size <= 0.0:
		return INVALID_COORDINATE
	return floori((value - origin) / chunk_size)


static func local_coordinate(value: float, chunk_size: float, chunk_index: int, origin: float = 0.0) -> float:
	if not is_finite(value) or not is_finite(chunk_size) or not is_finite(origin) or chunk_size <= 0.0:
		return NAN
	return (value - origin) - float(chunk_index) * chunk_size


static func _is_lower_hex_pair(value: String) -> bool:
	if value.length() != 2:
		return false
	for index in range(2):
		var code: int = value.unicode_at(index)
		if not ((code >= 48 and code <= 57) or (code >= 97 and code <= 102)):
			return false
	return true


static func _append_field(target: PackedByteArray, field: PackedByteArray) -> void:
	target.append_array(_u32_be(field.size()))
	target.append_array(field)


static func _u32_be(value: int) -> PackedByteArray:
	return PackedByteArray([
		(value >> 24) & 0xFF,
		(value >> 16) & 0xFF,
		(value >> 8) & 0xFF,
		value & 0xFF
	])


static func _state_from_digest(digest: PackedByteArray, offset: int) -> Array[int]:
	var state: Array[int] = []
	for word_index in range(4):
		var base: int = offset + word_index * 4
		var word: int = (
			(int(digest[base]) << 24)
			| (int(digest[base + 1]) << 16)
			| (int(digest[base + 2]) << 8)
			| int(digest[base + 3])
		) & U32_MASK
		state.append(word)
	return state


static func _is_zero_state(state: Array) -> bool:
	if state.size() != 4:
		return true
	for word in state:
		if int(word) != 0:
			return false
	return true


static func _is_valid_stream(stream: Dictionary) -> bool:
	if int(stream.get("derivation_version", -1)) != RNG_DERIVATION_VERSION:
		return false
	var state: Variant = stream.get("state", null)
	if not (state is Array) or state.size() != 4:
		return false
	for word in state:
		if typeof(word) != TYPE_INT or int(word) < 0 or int(word) > U32_MASK:
			return false
	return not _is_zero_state(state)


static func _rotl32(value: int, shift: int) -> int:
	var word: int = value & U32_MASK
	return ((word << shift) | (word >> (32 - shift))) & U32_MASK
