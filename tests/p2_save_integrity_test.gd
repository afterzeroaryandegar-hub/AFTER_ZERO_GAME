extends SceneTree
class_name P2SaveIntegrityTestLoop
## Engine-side fixtures for canonical v6/v7 save envelopes and migration verification.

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
	var parsed_numeric_payload: Variant = JSON.parse_string("{\"version\":6.0,\"inventory\":{\"water\":2.0},\"health\":87.5}")
	var normalized_numeric_payload: Variant = save_manager_autoload._normalize_parsed_json_numbers(parsed_numeric_payload)
	_check(typeof(normalized_numeric_payload["version"]) == TYPE_INT and typeof(normalized_numeric_payload["inventory"]["water"]) == TYPE_INT and typeof(normalized_numeric_payload["health"]) == TYPE_FLOAT, "Parsed JSON restores integer fields while preserving fractional values")
	_check(
		save_manager_autoload._normalize_json_numeric_tokens("{\"version\":6.0,\"label\":\"value 6.0\",\"health\":87.5}")
		== "{\"version\":6,\"label\":\"value 6.0\",\"health\":87.5}",
		"Canonical numeric normalization preserves string contents and fractional values"
	)

	var artifact: Dictionary = save_manager_autoload._build_integrity_envelope(payload)
	_check(not artifact.is_empty(), "Valid v6 payload produces an integrity envelope")
	var serialized: String = str(artifact.get("serialized", ""))
	var envelope: Variant = JSON.parse_string(serialized)
	_check(envelope is Dictionary and envelope.size() == 10, "Envelope includes fixed header, record hash and manifest root")
	_check(str(envelope.get("record_sha256", "")).length() == 64 and str(envelope.get("manifest_root", "")).length() == 64, "Record and manifest digests are SHA-256 hex values")
	var decoded: Variant = save_manager_autoload._decode_save_artifact(serialized)
	_check_payload_match("Verified envelope round-trips the exact canonical payload", payload, decoded)

	# Godot JSON may represent whole-number tokens as floats in legacy artifacts.
	# Accept integral numeric metadata without weakening hash, length, or schema checks.
	var integral_float_envelope: Dictionary = envelope.duplicate(true)
	integral_float_envelope["envelope_version"] = 1.0
	integral_float_envelope["record_schema_version"] = 6.0
	integral_float_envelope["record_revision"] = 0.0
	integral_float_envelope["record_length"] = float(str(integral_float_envelope["record_bytes"]).to_utf8_buffer().size())
	var float_metadata_text: String = save_manager_autoload._canonical_json(integral_float_envelope)
	_check(save_manager_autoload._decode_save_artifact(float_metadata_text) is Dictionary, "Integral floating-point envelope metadata remains readable")
	var fractional_metadata: Dictionary = integral_float_envelope.duplicate(true)
	fractional_metadata["record_revision"] = 0.5
	_check(save_manager_autoload._decode_save_artifact(save_manager_autoload._canonical_json(fractional_metadata)) == null, "Fractional envelope metadata remains rejected")
	var legacy_float_version: Dictionary = {
		"version": 1.0,
		"health": 100.0,
		"hunger": 100.0,
		"thirst": 100.0,
		"player_position": [0.0, 0.0, 0.0]
	}
	_check(save_manager_autoload._is_compatible_payload(legacy_float_version), "Legacy payloads with whole-number float versions remain valid")
	var float_version_artifact: Dictionary = save_manager_autoload._build_integrity_envelope({"version": 6.0, "health": 100.0})
	_check(not float_version_artifact.is_empty(), "Integral floating-point legacy version can be enveloped")
	if not float_version_artifact.is_empty():
		var float_version_decoded: Variant = save_manager_autoload._decode_save_artifact(str(float_version_artifact["serialized"]))
		_check(float_version_decoded is Dictionary and float(float_version_decoded.get("version", -1)) == 6.0, "Envelope payload with an integral floating-point version remains readable")
	var fractional_version_artifact: Dictionary = save_manager_autoload._build_integrity_envelope({"version": 6.5})
	_check(fractional_version_artifact.is_empty(), "Fractional schema versions cannot be enveloped")
	_check(not save_manager_autoload._is_integral_number(6.5), "Fractional save versions are not treated as integers")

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


	# Preserve readability of older canonical records that encoded integral float
	# fields with a decimal token before Godot's parser normalized their Variants.
	var legacy_record_text: String = "{\"health\":100.0,\"version\":6}"
	var legacy_record_bytes: PackedByteArray = legacy_record_text.to_utf8_buffer()
	var legacy_record_hash: String = save_manager_autoload._sha256_hex(legacy_record_bytes)
	var legacy_inventory := {
		"record_type": "session_snapshot",
		"stable_record_key": "active_session",
		"schema_version": 6,
		"byte_length": legacy_record_bytes.size(),
		"revision": 0,
		"sha256": legacy_record_hash
	}
	var legacy_manifest := {
		"format": "AFZERO_SAVE_ENVELOPE",
		"envelope_version": 1,
		"records": [legacy_inventory]
	}
	var legacy_root: String = save_manager_autoload._sha256_hex(save_manager_autoload._canonical_json(legacy_manifest).to_utf8_buffer())
	var legacy_envelope := {
		"format": "AFZERO_SAVE_ENVELOPE",
		"envelope_version": 1,
		"record_type": "session_snapshot",
		"record_key": "active_session",
		"record_schema_version": 6,
		"record_revision": 0,
		"record_length": legacy_record_bytes.size(),
		"record_sha256": legacy_record_hash,
		"manifest_root": legacy_root,
		"record_bytes": legacy_record_text
	}
	var legacy_envelope_text: String = save_manager_autoload._canonical_json(legacy_envelope)
	_check(save_manager_autoload._decode_save_artifact(legacy_envelope_text) is Dictionary, "Previously serialized v6 envelopes with integral float tokens remain readable")

	var legacy_payload := {"version": 6, "health": 100.0}
	var legacy_decoded: Variant = save_manager_autoload._decode_save_artifact(JSON.stringify(legacy_payload))
	_check_payload_match("Legacy unwrapped v6 save payload remains readable for migration compatibility", legacy_payload, legacy_decoded)
	var legacy_v6_envelope: Dictionary = save_manager_autoload._build_integrity_envelope(legacy_payload)
	_check(not legacy_v6_envelope.is_empty(), "Legacy v6 integrity envelope can be constructed")
	if not legacy_v6_envelope.is_empty():
		var legacy_v6_decoded: Variant = save_manager_autoload._decode_save_artifact(str(legacy_v6_envelope["serialized"]))
		_check_payload_match("Previously written v6 integrity envelopes remain readable", legacy_payload, legacy_v6_decoded)

	var migrated_v7: Dictionary = save_manager_autoload._migrate_to_v7({"version": 6, "health": 100.0})
	_check(int(migrated_v7.get("version", -1)) == 7 and str(migrated_v7.get("p2_world_snapshot", "missing")) == "", "v6-to-v7 migration adds an explicitly empty P2 world record")
	var legacy_v1_to_v7: Dictionary = save_manager_autoload._migrate_to_v7({
		"version": 1,
		"health": 80.0,
		"hunger": 55.0,
		"thirst": 60.0,
		"player_position": [1.0, 0.0, 2.0]
	})
	_check(
		int(legacy_v1_to_v7.get("version", -1)) == 7
		and str(legacy_v1_to_v7.get("p2_world_snapshot", "missing")) == ""
		and save_manager_autoload._is_compatible_payload(legacy_v1_to_v7),
		"End-to-end v1-to-v7 migration preserves legacy fields and produces a fully valid current payload"
	)

	var payload_v7 := payload.duplicate(true)
	payload_v7["version"] = 7
	payload_v7["p2_world_snapshot"] = ""
	var artifact_v7: Dictionary = save_manager_autoload._build_integrity_envelope(payload_v7)
	_check(not artifact_v7.is_empty(), "Valid v7 payload produces an integrity envelope")
	if not artifact_v7.is_empty():
		var decoded_v7: Variant = save_manager_autoload._decode_save_artifact(str(artifact_v7["serialized"]))
		_check_payload_match("New v7 envelopes preserve the P2 world snapshot field", payload_v7, decoded_v7)

	print("P2 save integrity checks: %d passed, %d failed" % [checks - failures, failures])
	quit(1 if failures > 0 else 0)


func _check_payload_match(label: String, expected: Variant, actual: Variant) -> void:
	var equivalent: bool = save_manager_autoload._canonical_json(actual) == save_manager_autoload._canonical_json(expected)
	if not equivalent:
		push_warning(
			"DIAGNOSTIC %s: expected_type=%d actual_type=%d expected_json=%s actual_json=%s"
			% [label, typeof(expected), typeof(actual), JSON.stringify(expected), JSON.stringify(actual)]
		)
	_check(equivalent, label)


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
