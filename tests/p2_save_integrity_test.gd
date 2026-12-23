extends SceneTree
## Engine-side fixtures for canonical v6 save envelopes and integrity verification.

var checks: int = 0
var failures: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var payload := {
		"version": 6,
		"health": 87.5,
		"inventory": {"z_item": 2, "a_item": 1},
		"player_position": [1.25, 0.0, -9.5]
	}
	var canonical_a: String = SaveManager._canonical_json({"z": 2, "a": {"y": 2, "x": 1}})
	var canonical_b: String = SaveManager._canonical_json({"a": {"x": 1, "y": 2}, "z": 2})
	_check(canonical_a == canonical_b, "Canonical JSON sorts nested dictionary keys independent of insertion order")
	_check(canonical_a == "{\"a\":{\"x\":1,\"y\":2},\"z\":2}", "Canonical JSON emits compact deterministic UTF-8 JSON")
	_check(SaveManager._canonical_json(NAN).is_empty(), "Canonical JSON rejects non-finite floating point values")

	var artifact: Dictionary = SaveManager._build_integrity_envelope(payload)
	_check(not artifact.is_empty(), "Valid v6 payload produces an integrity envelope")
	var serialized: String = str(artifact.get("serialized", ""))
	var envelope: Variant = JSON.parse_string(serialized)
	_check(envelope is Dictionary and envelope.size() == 10, "Envelope includes fixed header, record hash and manifest root")
	_check(str(envelope.get("record_sha256", "")).length() == 64 and str(envelope.get("manifest_root", "")).length() == 64, "Record and manifest digests are SHA-256 hex values")
	var decoded: Variant = SaveManager._decode_save_artifact(serialized)
	_check(decoded == payload, "Verified envelope round-trips the exact canonical payload")

	_check(SaveManager._decode_save_artifact(serialized + "\n") == null, "Noncanonical envelope whitespace is rejected")
	var extra_field: Dictionary = envelope.duplicate(true)
	extra_field["unexpected"] = true
	_check(SaveManager._decode_save_artifact(JSON.stringify(extra_field)) == null, "Unknown envelope fields are rejected")

	var changed_record: Dictionary = envelope.duplicate(true)
	changed_record["record_bytes"] = str(changed_record["record_bytes"]) + " "
	_check(SaveManager._decode_save_artifact(SaveManager._canonical_json(changed_record)) == null, "Record byte tampering is rejected")
	var changed_root: Dictionary = envelope.duplicate(true)
	changed_root["manifest_root"] = "0".repeat(64)
	_check(SaveManager._decode_save_artifact(SaveManager._canonical_json(changed_root)) == null, "Manifest root tampering is rejected")
	var changed_length: Dictionary = envelope.duplicate(true)
	changed_length["record_length"] = int(changed_length["record_length"]) + 1
	_check(SaveManager._decode_save_artifact(SaveManager._canonical_json(changed_length)) == null, "Record byte-length mismatch is rejected")
	var changed_schema: Dictionary = envelope.duplicate(true)
	changed_schema["record_schema_version"] = 5
	_check(SaveManager._decode_save_artifact(SaveManager._canonical_json(changed_schema)) == null, "Unsupported envelope record schema is rejected")

	var legacy_payload := {"version": 6, "health": 100.0}
	_check(SaveManager._decode_save_artifact(JSON.stringify(legacy_payload)) == legacy_payload, "Legacy unwrapped save payload remains readable for migration compatibility")

	print("P2 save integrity checks: %d passed, %d failed" % [checks - failures, failures])
	quit(1 if failures > 0 else 0)


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
