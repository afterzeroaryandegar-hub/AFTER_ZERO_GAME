extends SceneTree
class_name P2SeedRngTestLoop
## Engine-side conformance fixtures for the P2 seed/RNG/coordinate contract.

var failures: int = 0
var checks: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var seed_hex: String = "00000000000000000000000000000001"
	_check(P2SeedRng.parse_seed(seed_hex).size() == 16, "Canonical 128-bit seed decodes to 16 bytes")
	var uppercase_seed_hex: String = "ABCDEF00000000000000000000000001"
	_check(P2SeedRng.parse_seed(uppercase_seed_hex).is_empty(), "Uppercase seed text is rejected as noncanonical")
	_check(P2SeedRng.parse_seed("0001").is_empty(), "Short seed text is rejected")

	_check(P2SeedRng.parse_seed("0000000000000000000000000000000g").is_empty(), "Non-hexadecimal seed text is rejected")
	_check(P2SeedRng.next_u32({"derivation_version": 1, "state": [0, 0, 0, 0]}) == -1, "All-zero xoshiro state is rejected")

	var stream: Dictionary = P2SeedRng.derive_stream(seed_hex, "generator_v1", "catalog_v1", "district_macro", "region_root")
	_check(str(stream.get("digest", "")) == "c98ab19b114a027cb7a4f265d85945b0a276c17b8a132a0a3a28a49ee0a2e983", "Canonical SHA-256 stream digest matches the normative vector")
	_check(stream.get("state", []) == [0xC98AB19B, 0x114A027C, 0xB7A4F265, 0xD85945B0], "xoshiro128** initial state matches the normative vector")
	var expected: Array[int] = [0x0137E783, 0x4FC1EDC6, 0x6691CA3E, 0x3704BC35, 0x32CCD8B3, 0x93C3704F, 0xEDE1B608, 0x011B2E41]
	var actual: Array[int] = []
	for index in range(expected.size()):
		actual.append(P2SeedRng.next_u32(stream))
	_check(actual == expected, "First eight xoshiro128** outputs match the normative vector")

	var district_stream: Dictionary = P2SeedRng.derive_stream(seed_hex, "generator_v1", "catalog_v1", "district_macro")
	var district_stream_reference: Dictionary = P2SeedRng.derive_stream(seed_hex, "generator_v1", "catalog_v1", "district_macro")
	var unrelated_stream: Dictionary = P2SeedRng.derive_stream(seed_hex, "generator_v1", "catalog_v1", "loot_distribution")
	for index in range(64):
		P2SeedRng.next_u32(unrelated_stream)
	_check(district_stream["state"] == district_stream_reference["state"], "Subsystem draw counts do not perturb independent streams")
	_check(district_stream["digest"] != unrelated_stream["digest"], "Different subsystem keys derive independent stream states")

	var weighted_a: Dictionary = P2SeedRng.derive_stream(seed_hex, "generator_v1", "catalog_v1", "weighted_test")
	var bounded_stream: Dictionary = P2SeedRng.derive_stream(seed_hex, "generator_v1", "catalog_v1", "bounded_test")
	var bounded_values_valid: bool = true
	for index in range(256):
		var value: int = P2SeedRng.bounded_int(bounded_stream, 17)
		if value < 0 or value >= 17:
			bounded_values_valid = false
	_check(bounded_values_valid, "Rejection-sampled bounded integers remain within the requested interval")
	_check(P2SeedRng.bounded_int(bounded_stream, 0) == -1, "Invalid bounded integer range is rejected")

	_check(P2SeedRng.weighted_choice(weighted_a, [{"id": "duplicate", "weight": 1}, {"id": "duplicate", "weight": 2}]).is_empty(), "Weighted choice rejects duplicate stable IDs")
	_check(P2SeedRng.chunk_coordinate(0.0, 0.0) == P2SeedRng.INVALID_COORDINATE, "Invalid chunk dimensions return the explicit invalid-coordinate sentinel")

	var candidates_a: Array = [{"id": "alpha", "weight": 2}, {"id": "beta", "weight": 3}, {"id": "gamma", "weight": 5}]
	var candidates_b: Array = [{"id": "gamma", "weight": 5}, {"id": "alpha", "weight": 2}, {"id": "beta", "weight": 3}]
	var weighted_b: Dictionary = P2SeedRng.derive_stream(seed_hex, "generator_v1", "catalog_v1", "weighted_test")
	_check(P2SeedRng.weighted_choice(weighted_a, candidates_a) == P2SeedRng.weighted_choice(weighted_b, candidates_b), "Weighted choice is independent of candidate insertion order")

	_check(P2SeedRng.chunk_coordinate(-0.1, 10.0) == -1, "Negative fractional coordinate uses mathematical floor")
	_check(P2SeedRng.chunk_coordinate(-10.0, 10.0) == -1, "Negative exact boundary belongs to the negative-side half-open cell")
	_check(P2SeedRng.chunk_coordinate(-10.1, 10.0) == -2, "Negative coordinate below boundary maps symmetrically")
	_check(P2SeedRng.chunk_coordinate(10.0, 10.0) == 1, "Positive exact boundary maps to the positive-side cell")
	_check(is_equal_approx(P2SeedRng.local_coordinate(-0.1, 10.0, -1), 9.9), "Local coordinate derives from the same world-global origin")

	print("P2 seed/RNG checks: %d passed, %d failed" % [checks - failures, failures])
	quit(1 if failures > 0 else 0)


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
