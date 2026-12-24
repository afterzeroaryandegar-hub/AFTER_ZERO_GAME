class_name P2RegionAggregateStore
extends RefCounted
## Opaque domain-owned distant-region aggregates; P2 validates the envelope, not gameplay semantics.

const DOMAIN_NAMESPACES: Array[String] = ["p3.zombie_ecology", "p4.community"]

var world_id: String = ""
var aggregates: Dictionary = {}


func _init(initial_world_id: String = "") -> void:
	world_id = initial_world_id


func commit(candidate: Dictionary, expected_revision: int) -> Dictionary:
	if expected_revision < 0:
		return _failure("INVALID_EXPECTED_REGION_REVISION")
	var validation: Dictionary = validate_aggregate(candidate, world_id)
	if not validation.get("ok", false):
		return validation
	var identity: String = _identity(candidate)
	var current: Dictionary = aggregates.get(identity, {})
	var current_revision: int = int(current.get("revision", 0))
	if expected_revision != current_revision:
		return _failure("REGION_AGGREGATE_REVISION_CONFLICT", [str(candidate["region_id"])])
	if int(candidate["revision"]) != expected_revision + 1:
		return _failure("REGION_AGGREGATE_REVISION_NOT_NEXT", [str(candidate["region_id"])])
	if int(candidate["last_simulation_time_usec"]) < int(current.get("last_simulation_time_usec", 0)):
		return _failure("REGION_AGGREGATE_TIME_REGRESSION", [str(candidate["region_id"])])
	aggregates[identity] = candidate.duplicate(true)
	return {"ok": true, "aggregate": aggregates[identity].duplicate(true)}


func get_aggregate(domain_namespace: String, region_id: String) -> Dictionary:
	var identity: String = _identity({"domain_namespace": domain_namespace, "region_id": region_id})
	return aggregates[identity].duplicate(true) if aggregates.has(identity) else {}


func snapshot_records() -> Dictionary:
	var records: Array = []
	var identities: Array = aggregates.keys()
	for identity in identities:
		if typeof(identity) != TYPE_STRING:
			return _failure("INVALID_REGION_AGGREGATE_STATE")
	identities.sort()
	for identity in identities:
		var record: Variant = aggregates[identity]
		if not (record is Dictionary) or not validate_aggregate(record, world_id).get("ok", false) or _identity(record) != identity:
			return _failure("INVALID_REGION_AGGREGATE_STATE")
		records.append(record.duplicate(true))
	return {"ok": true, "records": records}


static func seal_aggregate(record: Dictionary) -> Dictionary:
	var candidate: Dictionary = record.duplicate(true)
	candidate.erase("integrity_hash")
	var canonical: String = _canonical_json(candidate)
	if canonical.is_empty():
		return _failure("INVALID_REGION_AGGREGATE")
	candidate["integrity_hash"] = _sha256_hex(canonical.to_utf8_buffer())
	return candidate if not candidate["integrity_hash"].is_empty() else _failure("REGION_AGGREGATE_HASH_FAILED")


static func validate_aggregate(record: Dictionary, expected_world_id: String = "") -> Dictionary:
	for field in ["world_id", "domain_namespace", "region_id"]:
		if typeof(record.get(field, null)) != TYPE_STRING or str(record[field]).is_empty():
			return _failure("INVALID_REGION_AGGREGATE_IDENTITY", [field])
	if not expected_world_id.is_empty() and str(record["world_id"]) != expected_world_id:
		return _failure("REGION_AGGREGATE_WORLD_MISMATCH")
	if not DOMAIN_NAMESPACES.has(str(record["domain_namespace"])):
		return _failure("UNKNOWN_REGION_AGGREGATE_DOMAIN")
	for field in ["aggregate_schema_version", "revision", "last_simulation_time_usec"]:
		if typeof(record.get(field, null)) != TYPE_INT or int(record[field]) < (1 if field == "aggregate_schema_version" else 0):
			return _failure("INVALID_REGION_AGGREGATE_VERSION_OR_REVISION", [field])
	if not (record.get("payload", null) is Dictionary):
		return _failure("INVALID_REGION_AGGREGATE_PAYLOAD")
	var base: Dictionary = record.duplicate(true)
	if typeof(base.get("integrity_hash", null)) != TYPE_STRING:
		return _failure("REGION_AGGREGATE_INTEGRITY_MISMATCH")
	var digest: String = str(base.get("integrity_hash", ""))
	base.erase("integrity_hash")
	var canonical: String = _canonical_json(base)
	if canonical.is_empty() or digest.length() != 64 or _sha256_hex(canonical.to_utf8_buffer()) != digest:
		return _failure("REGION_AGGREGATE_INTEGRITY_MISMATCH")
	return {"ok": true, "error": "", "refs": []}


static func restore_records(records: Array, expected_world_id: String) -> Dictionary:
	var store := P2RegionAggregateStore.new(expected_world_id)
	var prior_identity: String = ""
	for record in records:
		if not (record is Dictionary) or not validate_aggregate(record, expected_world_id).get("ok", false):
			return _failure("INVALID_STORED_REGION_AGGREGATE")
		var identity: String = _identity(record)
		if not prior_identity.is_empty() and identity <= prior_identity:
			return _failure("NONCANONICAL_REGION_AGGREGATE_ORDER")
		prior_identity = identity
		store.aggregates[identity] = record.duplicate(true)
	return {"ok": true, "store": store}


static func _identity(record: Dictionary) -> String:
	return _canonical_json([str(record.get("domain_namespace", "")), str(record.get("region_id", ""))])


static func _canonical_json(value: Variant) -> String:
	match typeof(value):
		TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_STRING:
			return JSON.stringify(value)
		TYPE_FLOAT:
			return JSON.stringify(value) if is_finite(float(value)) else ""
		TYPE_ARRAY:
			var parts: PackedStringArray = PackedStringArray()
			for item in value:
				var encoded: String = _canonical_json(item)
				if encoded.is_empty():
					return ""
				parts.append(encoded)
			return "[" + ",".join(parts) + "]"
		TYPE_DICTIONARY:
			var keys: Array = value.keys()
			for key in keys:
				if typeof(key) != TYPE_STRING:
					return ""
			keys.sort()
			var members: PackedStringArray = PackedStringArray()
			for key in keys:
				var encoded: String = _canonical_json(value[key])
				if encoded.is_empty():
					return ""
				members.append(JSON.stringify(str(key)) + ":" + encoded)
			return "{" + ",".join(members) + "}"
		_:
			return ""


static func _sha256_hex(bytes: PackedByteArray) -> String:
	var hasher := HashingContext.new()
	if hasher.start(HashingContext.HASH_SHA256) != OK or hasher.update(bytes) != OK:
		return ""
	var digest: PackedByteArray = hasher.finish()
	return digest.hex_encode() if digest.size() == 32 else ""


static func _failure(code: String, refs: Array = []) -> Dictionary:
	return {"ok": false, "error": code, "refs": refs}
