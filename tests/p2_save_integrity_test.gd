extends SceneTree
class_name P2SaveIntegrityTestLoop
## Engine-side fixtures for canonical v6/v7/v8 save envelopes and migration verification.

var checks: int = 0
var failures: int = 0

var save_manager_autoload: Variant


func _initialize() -> void:
	save_manager_autoload = root.get_node("SaveManager")
	call_deferred("_run")


func _run() -> void:
	var payload := {
		"version": 6,
		"health": 87.5,
		"inventory": {"z_item": 2, "a_item": 1},
		"player_position": [1.25, 0.0, -9.5]
	}
	var canonical_a: String = save_manager_autoload._canonical_json({"z": 2, "a": {"y": 2, "x": 1}})
	var canonical_b: String = save_manager_autoload._canonical_json({"a": {"x": 1, "y": 2}, "z": 2})
	_check(canonical_a == canonical_b, "Canonical JSON sorts nested dictionary keys independent of insertion order")
	_check(canonical_a == "{\"a\":{\"x\":1,\"y\":2},\"z\":2}", "Canonical JSON emits compact deterministic UTF-8 JSON")
	_check(save_manager_autoload._canonical_json(NAN).is_empty(), "Canonical JSON rejects non-finite floating point values")
	var large_exact_integer: int = 9_223_372_036_854_775_000
	var integer_document: String = "{\"large\":" + str(large_exact_integer) + ",\"fraction\":1.25,\"text\":\"42\"}"
	var parsed_numbers: Variant = save_manager_autoload._parse_json_preserving_integers(integer_document)
	_check(
		parsed_numbers is Dictionary
		and typeof(parsed_numbers.get("large", null)) == TYPE_INT
		and int(parsed_numbers["large"]) == large_exact_integer
		and typeof(parsed_numbers.get("fraction", null)) == TYPE_FLOAT
		and str(parsed_numbers.get("text", "")) == "42",
		"Save JSON parser preserves signed 64-bit integers without coercing floats or numeric strings"
	)
	_check(
		save_manager_autoload._canonical_json({"large": large_exact_integer}) == "{\"large\":" + str(large_exact_integer) + "}",
		"Canonical save JSON emits signed 64-bit integers without float precision loss"
	)

	var artifact: Dictionary = save_manager_autoload._build_integrity_envelope(payload)
	_check(not artifact.is_empty(), "Valid v6 payload produces an integrity envelope")
	var serialized: String = str(artifact.get("serialized", ""))
	var envelope: Variant = JSON.parse_string(serialized)
	_check(envelope is Dictionary and envelope.size() == 10, "Envelope includes fixed header, record hash and manifest root")
	_check(str(envelope.get("record_sha256", "")).length() == 64 and str(envelope.get("manifest_root", "")).length() == 64, "Record and manifest digests are SHA-256 hex values")
	var decoded: Variant = save_manager_autoload._decode_save_artifact(serialized)
	_check_payload_match("Verified envelope round-trips the exact canonical payload", payload, decoded)

	# Float parsing and re-serialization may choose a shorter decimal spelling
	# while preserving the numeric value. Hash/length verification must still
	# allow the original authenticated record to decode.
	var float_precision_payload := {
		"version": 8,
		"health": 100.0,
		"thirst": 99.99944444444445,
		"player_position": [0.0, 0.017277777194976807, 0.0],
		"pending_simulation_usec": 0,
		"simulation_time_usec": 1_000_000,
		"simulation_step_remainder_usec": 796_972
	}
	var float_precision_artifact: Dictionary = save_manager_autoload._build_integrity_envelope(float_precision_payload)
	var float_precision_decoded: Variant = save_manager_autoload._decode_save_artifact(str(float_precision_artifact.get("serialized", "")))
	_check_payload_match("Hash-verified save accepts valid floats whose JSON decimal spelling changes after parsing", float_precision_payload, float_precision_decoded)

	_check(save_manager_autoload._decode_save_artifact(serialized + "\n") == null, "Noncanonical envelope whitespace is rejected")
	var extra_field: Dictionary = envelope.duplicate(true)
	extra_field["unexpected"] = true
	_check(save_manager_autoload._decode_save_artifact(JSON.stringify(extra_field)) == null, "Unknown envelope fields are rejected")

	var changed_record: Dictionary = envelope.duplicate(true)
	changed_record["record_bytes"] = str(changed_record["record_bytes"]) + " "
	_check(save_manager_autoload._decode_save_artifact(save_manager_autoload._canonical_json(changed_record)) == null, "Record byte tampering is rejected")
	var changed_root: Dictionary = envelope.duplicate(true)
	changed_root["manifest_root"] = "0".repeat(64)
	_check(save_manager_autoload._decode_save_artifact(save_manager_autoload._canonical_json(changed_root)) == null, "Manifest root tampering is rejected")
	var changed_length: Dictionary = envelope.duplicate(true)
	changed_length["record_length"] = int(changed_length["record_length"]) + 1
	_check(save_manager_autoload._decode_save_artifact(save_manager_autoload._canonical_json(changed_length)) == null, "Record byte-length mismatch is rejected")
	var changed_schema: Dictionary = envelope.duplicate(true)
	changed_schema["record_schema_version"] = 5
	_check(save_manager_autoload._decode_save_artifact(save_manager_autoload._canonical_json(changed_schema)) == null, "Unsupported envelope record schema is rejected")

	var legacy_payload := {"version": 6, "health": 100.0}
	var legacy_decoded: Variant = save_manager_autoload._decode_save_artifact(JSON.stringify(legacy_payload))
	_check_payload_match("Legacy unwrapped v6 save payload remains readable for migration compatibility", legacy_payload, legacy_decoded)
	var legacy_v6_envelope: Dictionary = save_manager_autoload._build_integrity_envelope(legacy_payload)
	_check(not legacy_v6_envelope.is_empty(), "Legacy v6 integrity envelope can be constructed")
	if not legacy_v6_envelope.is_empty():
		var legacy_v6_decoded: Variant = save_manager_autoload._decode_save_artifact(str(legacy_v6_envelope["serialized"]))
		_check_payload_match("Previously written v6 integrity envelopes remain readable", legacy_payload, legacy_v6_decoded)

	# Construct an envelope using the previous JSON.stringify-based canonical
	# encoding so backward compatibility is tested against the real old format.
	var legacy_record_text: String = save_manager_autoload._legacy_canonical_json(legacy_payload)
	var legacy_record_bytes: PackedByteArray = legacy_record_text.to_utf8_buffer()
	var legacy_record_hash: String = save_manager_autoload._sha256_hex(legacy_record_bytes)
	var legacy_inventory_entry := {
		"record_type": "session_snapshot",
		"stable_record_key": "active_session",
		"schema_version": 6,
		"byte_length": legacy_record_bytes.size(),
		"revision": 0,
		"sha256": legacy_record_hash
	}
	var legacy_manifest_header := {
		"format": "AFZERO_SAVE_ENVELOPE",
		"envelope_version": 1,
		"records": [legacy_inventory_entry]
	}
	var legacy_manifest_root: String = save_manager_autoload._sha256_hex(
		save_manager_autoload._legacy_canonical_json(legacy_manifest_header).to_utf8_buffer()
	)
	var legacy_envelope := {
		"format": "AFZERO_SAVE_ENVELOPE",
		"envelope_version": 1,
		"record_type": "session_snapshot",
		"record_key": "active_session",
		"record_schema_version": 6,
		"record_revision": 0,
		"record_length": legacy_record_bytes.size(),
		"record_sha256": legacy_record_hash,
		"manifest_root": legacy_manifest_root,
		"record_bytes": legacy_record_text
	}
	var legacy_serialized: String = save_manager_autoload._legacy_canonical_json(legacy_envelope)
	var legacy_format_decoded: Variant = save_manager_autoload._decode_save_artifact(legacy_serialized)
	_check_payload_match("Previously written JSON.stringify-based v6 envelopes remain readable", legacy_payload, legacy_format_decoded)

	var migrated_v7: Dictionary = save_manager_autoload._migrate_to_v7({"version": 6, "health": 100.0})
	_check(int(migrated_v7.get("version", -1)) == 7 and str(migrated_v7.get("p2_world_snapshot", "missing")) == "", "v6-to-v7 migration adds an explicitly empty P2 world record")

	var legacy_v1_to_v8: Dictionary = save_manager_autoload._migrate_to_v8({
		"version": 1,
		"health": 80.0,
		"hunger": 55.0,
		"thirst": 60.0,
		"player_position": [1.0, 0.0, 2.0]
	})
	_check(
		int(legacy_v1_to_v8.get("version", -1)) == 8
		and str(legacy_v1_to_v8.get("p2_world_snapshot", "missing")) == ""
		and int(legacy_v1_to_v8.get("pending_simulation_usec", -1)) == 0
		and save_manager_autoload._is_compatible_payload(legacy_v1_to_v8),
		"End-to-end v1-to-v8 migration preserves legacy fields and initializes an empty clock backlog"
	)

	var legacy_v7_with_world := {"version": 7, "p2_world_snapshot": "preserve-this-world", "health": 100.0}
	var migrated_v7_to_v8: Dictionary = save_manager_autoload._migrate_to_v8(legacy_v7_with_world)
	_check(
		int(migrated_v7_to_v8.get("version", -1)) == 8
		and str(migrated_v7_to_v8.get("p2_world_snapshot", "")) == "preserve-this-world"
		and int(migrated_v7_to_v8.get("pending_simulation_usec", -1)) == 0,
		"v7-to-v8 migration preserves the existing P2 world snapshot and adds zero backlog"
	)

	var invalid_missing_backlog: Dictionary = legacy_v1_to_v8.duplicate(true)
	invalid_missing_backlog.erase("pending_simulation_usec")
	_check(not save_manager_autoload._is_compatible_payload(invalid_missing_backlog), "v8 validator rejects a missing pending simulation field")
	var invalid_fractional_backlog: Dictionary = legacy_v1_to_v8.duplicate(true)
	invalid_fractional_backlog["pending_simulation_usec"] = 1
	_check(not save_manager_autoload._is_compatible_payload(invalid_fractional_backlog), "v8 validator rejects a pending backlog that is not a whole-step multiple")
	var invalid_negative_backlog: Dictionary = legacy_v1_to_v8.duplicate(true)
	invalid_negative_backlog["pending_simulation_usec"] = -1_000_000
	_check(not save_manager_autoload._is_compatible_payload(invalid_negative_backlog), "v8 validator rejects a negative pending backlog")
	var invalid_overflowing_clock: Dictionary = legacy_v1_to_v8.duplicate(true)
	invalid_overflowing_clock["simulation_time_usec"] = 854_000_000
	invalid_overflowing_clock["pending_simulation_usec"] = 9_223_372_036_000_000_000
	invalid_overflowing_clock["simulation_step_remainder_usec"] = 999_999
	_check(not save_manager_autoload._is_compatible_payload(invalid_overflowing_clock), "v8 validator rejects an effective clock total beyond signed 64-bit capacity")

	var payload_v7 := payload.duplicate(true)
	payload_v7["version"] = 7
	payload_v7["p2_world_snapshot"] = ""
	var artifact_v7: Dictionary = save_manager_autoload._build_integrity_envelope(payload_v7)
	_check(not artifact_v7.is_empty(), "Legacy v7 payload still produces an integrity envelope")
	if not artifact_v7.is_empty():
		var decoded_v7: Variant = save_manager_autoload._decode_save_artifact(str(artifact_v7["serialized"]))
		_check_payload_match("Legacy v7 envelopes remain readable", payload_v7, decoded_v7)

	var payload_v8: Dictionary = legacy_v1_to_v8.duplicate(true)
	payload_v8["pending_simulation_usec"] = 6_000_000
	_check(save_manager_autoload._is_compatible_payload(payload_v8), "v8 validator accepts a valid nonzero whole-step backlog")
	var artifact_v8: Dictionary = save_manager_autoload._build_integrity_envelope(payload_v8)
	_check(not artifact_v8.is_empty(), "Valid v8 payload produces an integrity envelope")
	if not artifact_v8.is_empty():
		var decoded_v8: Variant = save_manager_autoload._decode_save_artifact(str(artifact_v8["serialized"]))
		_check_payload_match("New v8 envelopes preserve the pending simulation backlog field", payload_v8, decoded_v8)

	print("P2 save integrity checks: %d passed, %d failed" % [checks - failures, failures])
	quit(1 if failures > 0 else 0)


func _check_payload_match(label: String, expected: Variant, actual: Variant) -> void:
	if actual != expected:
		push_warning(
			"DIAGNOSTIC %s: expected_type=%d actual_type=%d expected_json=%s actual_json=%s"
			% [label, typeof(expected), typeof(actual), JSON.stringify(expected), JSON.stringify(actual)]
		)
	_check(actual == expected, label)


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
