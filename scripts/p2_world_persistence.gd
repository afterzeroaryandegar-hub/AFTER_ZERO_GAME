class_name P2WorldPersistence
extends RefCounted
## Canonical world snapshot with DB-10 record manifest, inside the DB-09 atomic SaveManager artifact.

const SNAPSHOT_SCHEMA_VERSION: int = 5
const RECORD_MANIFEST_SCHEMA_VERSION: int = 2
const TRANSACTION_RECEIPT_NAMESPACE: String = "p2.transaction_receipts"

var world_id: String = ""
var macro_model: Dictionary = {}
var district_region_catalog: Dictionary = {}
var optional_records: Dictionary = {}
var chunk_descriptors: Dictionary = {}
var chunk_deltas: Dictionary = {}
var entity_registry: Dictionary = {}
var entity_spatial_index: Dictionary = {}
var event_queue: P2WorldEventQueue = P2WorldEventQueue.new()
var region_aggregate_store: P2RegionAggregateStore = P2RegionAggregateStore.new()
var loaded_chunks: Dictionary = {}
var dirty_chunks: Dictionary = {}
var snapshot_revision: int = 0


func _init(initial_world_id: String = "", initial_macro_model: Dictionary = {}, initial_district_region_catalog: Dictionary = {}, initial_optional_records: Dictionary = {}) -> void:
	world_id = initial_world_id
	macro_model = initial_macro_model.duplicate(true)
	district_region_catalog = initial_district_region_catalog.duplicate(true)
	optional_records = initial_optional_records.duplicate(true)
	region_aggregate_store = P2RegionAggregateStore.new(initial_world_id)


func load_chunk(key: Dictionary, width: float, depth: float) -> Dictionary:
	if not _valid_key(key) or world_id.is_empty() or macro_model.is_empty():
		return _failure("INVALID_WORLD_OR_CHUNK_KEY")
	var identity: String = _key_string(key)
	var descriptor: Dictionary = {}
	if chunk_descriptors.has(identity):
		descriptor = chunk_descriptors[identity]
		var descriptor_validation: Dictionary = P2ChunkWorld.validate_chunk_descriptor(descriptor)
		if not descriptor_validation.get("ok", false):
			return descriptor_validation
		if float(descriptor.get("chunk_width", -1.0)) != width or float(descriptor.get("chunk_depth", -1.0)) != depth:
			return _failure("CHUNK_DIMENSION_MISMATCH", [identity])
	else:
		descriptor = P2ChunkWorld.generate_chunk_descriptor(macro_model, key, width, depth)
		if not descriptor.get("descriptor_hash", ""):
			return descriptor
		chunk_descriptors[identity] = descriptor
	if not chunk_deltas.has(identity):
		chunk_deltas[identity] = P2ChunkWorld.empty_chunk_delta(key)
	var effective: Dictionary = P2ChunkWorld.apply_chunk_delta(descriptor, chunk_deltas[identity])
	if effective.get("ok", false) == false and effective.has("error"):
		return effective
	loaded_chunks[identity] = true
	return effective


func commit_delta(key: Dictionary, candidate: Dictionary, expected_revision: int) -> Dictionary:
	if not _valid_key(key):
		return _failure("INVALID_CHUNK_KEY")
	var identity: String = _key_string(key)
	if not chunk_descriptors.has(identity):
		return _failure("CHUNK_DESCRIPTOR_NOT_REGISTERED")
	if not loaded_chunks.has(identity):
		return _failure("CHUNK_NOT_ACTIVE")
	var current: Dictionary = chunk_deltas.get(identity, P2ChunkWorld.empty_chunk_delta(key))
	var committed: Dictionary = P2ChunkWorld.commit_chunk_delta(current, candidate, expected_revision)
	if committed.has("ok") and not committed["ok"]:
		return committed
	chunk_deltas[identity] = committed
	dirty_chunks.erase(identity)
	snapshot_revision += 1
	return committed


func mark_chunk_dirty(key: Dictionary) -> bool:
	if not _valid_key(key):
		return false
	var identity: String = _key_string(key)
	if not loaded_chunks.has(identity):
		return false
	dirty_chunks[identity] = true
	return true



func capture_chunk_delta(key: Dictionary) -> Dictionary:
	if not _valid_key(key):
		return _failure("INVALID_CHUNK_KEY")
	var identity: String = _key_string(key)
	if not loaded_chunks.has(identity) or not chunk_deltas.has(identity):
		return _failure("CHUNK_NOT_ACTIVE")
	var delta: Dictionary = chunk_deltas[identity].duplicate(true)
	var validation: Dictionary = P2ChunkWorld.validate_chunk_delta(delta)
	if not validation.get("ok", false):
		return validation
	return {"ok": true, "delta": delta, "revision": int(delta.get("revision", -1))}


func unload_chunk(key: Dictionary) -> bool:
	if not _valid_key(key):
		return false
	var identity: String = _key_string(key)
	if not loaded_chunks.has(identity) or dirty_chunks.has(identity):
		return false
	loaded_chunks.erase(identity)
	return true



func update_entity_domain_payload(
	entity_id: String, expected_revision: int, payload_envelope: Dictionary,
	width: float, depth: float
) -> Dictionary:
	if entity_id.is_empty() or not entity_registry.has(entity_id):
		return _failure("UNKNOWN_ENTITY", [entity_id])
	if expected_revision < 0:
		return _failure("INVALID_EXPECTED_ENTITY_REVISION", [entity_id])
	var current: Dictionary = entity_registry[entity_id]
	if int(current.get("state_revision", -1)) != expected_revision:
		return _failure("ENTITY_REVISION_CONFLICT", [entity_id])
	if typeof(payload_envelope.get("namespace", null)) != TYPE_STRING or str(payload_envelope["namespace"]).is_empty():
		return _failure("INVALID_ENTITY_DOMAIN_PAYLOAD", [entity_id])
	if typeof(payload_envelope.get("schema_version", null)) != TYPE_INT or int(payload_envelope["schema_version"]) <= 0:
		return _failure("INVALID_ENTITY_DOMAIN_PAYLOAD", [entity_id])
	if not (payload_envelope.get("data", null) is Dictionary) or _canonical_json(payload_envelope).is_empty():
		return _failure("INVALID_ENTITY_DOMAIN_PAYLOAD", [entity_id])
	var candidate_registry: Dictionary = entity_registry.duplicate(true)
	var candidate_entity: Dictionary = candidate_registry[entity_id]
	candidate_entity["domain_payload"] = payload_envelope.duplicate(true)
	candidate_entity["state_revision"] = expected_revision + 1
	candidate_registry[entity_id] = candidate_entity
	var registry_validation: Dictionary = P2ChunkWorld.validate_entity_registry(candidate_registry, world_id)
	if not registry_validation.get("ok", false):
		return registry_validation
	var candidate_index: Dictionary = P2ChunkWorld.build_entity_spatial_index(candidate_registry, world_id, width, depth)
	if candidate_index.has("ok") and not candidate_index.get("ok", false):
		return candidate_index
	entity_registry = candidate_registry
	entity_spatial_index = candidate_index
	snapshot_revision += 1
	return {"ok": true, "entity_id": entity_id, "state_revision": expected_revision + 1}




func commit_composite_transaction(request: Dictionary) -> Dictionary:
	var required_fields: Array = [
		"world_id", "transaction_id", "expected_snapshot_revision",
		"chunk_width", "chunk_depth", "entity_updates",
		"optional_record_operations", "aggregate_updates", "outbox_events",
		"inbox_resolutions"
	]
	if not _transaction_has_exact_fields(request, required_fields, required_fields):
		return _failure("INVALID_TRANSACTION_REQUEST_FIELDS")
	if world_id.is_empty() or typeof(request["world_id"]) != TYPE_STRING or str(request["world_id"]) != world_id:
		return _failure("TRANSACTION_WORLD_MISMATCH")
	var transaction_id: String = str(request["transaction_id"])
	if transaction_id.is_empty() or typeof(request["transaction_id"]) != TYPE_STRING:
		return _failure("INVALID_TRANSACTION_ID")
	if typeof(request["expected_snapshot_revision"]) != TYPE_INT or int(request["expected_snapshot_revision"]) < 0:
		return _failure("INVALID_EXPECTED_SNAPSHOT_REVISION")
	var chunk_width: float = float(request["chunk_width"])
	var chunk_depth: float = float(request["chunk_depth"])
	if (typeof(request["chunk_width"]) != TYPE_INT and typeof(request["chunk_width"]) != TYPE_FLOAT) or (typeof(request["chunk_depth"]) != TYPE_INT and typeof(request["chunk_depth"]) != TYPE_FLOAT) or not is_finite(chunk_width) or not is_finite(chunk_depth) or chunk_width <= 0.0 or chunk_depth <= 0.0:
		return _failure("INVALID_TRANSACTION_CHUNK_DIMENSIONS")
	for field in ["entity_updates", "optional_record_operations", "aggregate_updates", "outbox_events", "inbox_resolutions"]:
		if not (request[field] is Array):
			return _failure("INVALID_TRANSACTION_OPERATION_LIST", [field])
	var canonical_request: String = _canonical_json(request)
	if canonical_request.is_empty():
		return _failure("NONCANONICAL_TRANSACTION_REQUEST")
	var request_hash: String = _sha256_hex(canonical_request.to_utf8_buffer())
	if request_hash.is_empty():
		return _failure("TRANSACTION_REQUEST_HASH_FAILED")
	var receipt_identity: String = _optional_record_identity(TRANSACTION_RECEIPT_NAMESPACE, transaction_id)
	if optional_records.has(receipt_identity):
		var stored_receipt_record: Variant = optional_records[receipt_identity]
		if not (stored_receipt_record is Dictionary):
			return _failure("TRANSACTION_RECEIPT_STORE_CONFLICT", [transaction_id])
		var stored_receipt: Variant = stored_receipt_record.get("payload", {})
		if str(stored_receipt_record.get("world_id", "")) != world_id or str(stored_receipt_record.get("domain_namespace", "")) != TRANSACTION_RECEIPT_NAMESPACE or str(stored_receipt_record.get("record_id", "")) != transaction_id or str(stored_receipt_record.get("record_type_id", "")) != "p2_transaction_receipt" or int(stored_receipt_record.get("schema_version", 0)) != 1 or int(stored_receipt_record.get("revision", 0)) != 1 or bool(stored_receipt_record.get("is_deleted", true)) or not (stored_receipt is Dictionary) or str(stored_receipt.get("transaction_id", "")) != transaction_id:
			return _failure("TRANSACTION_RECEIPT_STORE_CONFLICT", [transaction_id])
		if str(stored_receipt.get("request_hash", "")) != request_hash:
			return _failure("TRANSACTION_ID_CONTENT_CONFLICT", [transaction_id])
		return {
			"ok": true,
			"replayed": true,
			"receipt": stored_receipt.duplicate(true),
			"snapshot_revision": int(stored_receipt.get("committed_snapshot_revision", -1))
		}
	if int(request["expected_snapshot_revision"]) != snapshot_revision:
		return _failure("WORLD_SNAPSHOT_REVISION_CONFLICT", [str(snapshot_revision)])
	if not dirty_chunks.is_empty():
		return _failure("DIRTY_CHUNKS_BLOCK_TRANSACTION")
	var entity_updates: Array = request["entity_updates"]
	var optional_operations: Array = request["optional_record_operations"]
	var aggregate_updates: Array = request["aggregate_updates"]
	var outbox_events: Array = request["outbox_events"]
	var inbox_resolutions: Array = request["inbox_resolutions"]
	if entity_updates.is_empty() and optional_operations.is_empty() and aggregate_updates.is_empty() and outbox_events.is_empty() and inbox_resolutions.is_empty():
		return _failure("EMPTY_TRANSACTION")
	var candidate_entities: Dictionary = entity_registry.duplicate(true)
	var candidate_optional_records: Dictionary = optional_records.duplicate(true)
	var candidate_entity_index: Dictionary = entity_spatial_index.duplicate(true)
	var entity_targets: Dictionary = {}
	for operation in entity_updates:
		if not (operation is Dictionary) or not _transaction_has_exact_fields(
			operation, ["entity_id", "expected_revision", "payload_envelope"],
			["entity_id", "expected_revision", "payload_envelope"]
		):
			return _failure("INVALID_ENTITY_TRANSACTION_OPERATION")
		if typeof(operation["entity_id"]) != TYPE_STRING:
			return _failure("INVALID_ENTITY_TRANSACTION_OPERATION")
		var entity_id: String = str(operation["entity_id"])
		if entity_id.is_empty() or entity_targets.has(entity_id):
			return _failure("DUPLICATE_OR_INVALID_ENTITY_TARGET", [entity_id])
		entity_targets[entity_id] = true
		if not candidate_entities.has(entity_id):
			return _failure("UNKNOWN_ENTITY", [entity_id])
		if typeof(operation["expected_revision"]) != TYPE_INT or int(operation["expected_revision"]) < 0:
			return _failure("INVALID_EXPECTED_ENTITY_REVISION", [entity_id])
		var current_entity: Dictionary = candidate_entities[entity_id]
		var expected_entity_revision: int = int(operation["expected_revision"])
		if int(current_entity.get("state_revision", -1)) != expected_entity_revision:
			return _failure("ENTITY_REVISION_CONFLICT", [entity_id])
		var payload_envelope: Variant = operation["payload_envelope"]
		if not (payload_envelope is Dictionary) or typeof(payload_envelope.get("namespace", null)) != TYPE_STRING or str(payload_envelope.get("namespace", "")).is_empty():
			return _failure("INVALID_ENTITY_DOMAIN_PAYLOAD", [entity_id])
		if typeof(payload_envelope.get("schema_version", null)) != TYPE_INT or int(payload_envelope["schema_version"]) <= 0 or not (payload_envelope.get("data", null) is Dictionary) or _canonical_json(payload_envelope).is_empty():
			return _failure("INVALID_ENTITY_DOMAIN_PAYLOAD", [entity_id])
		var candidate_entity: Dictionary = current_entity.duplicate(true)
		candidate_entity["domain_payload"] = payload_envelope.duplicate(true)
		candidate_entity["state_revision"] = expected_entity_revision + 1
		candidate_entities[entity_id] = candidate_entity
	if not entity_updates.is_empty():
		var entity_validation: Dictionary = P2ChunkWorld.validate_entity_registry(candidate_entities, world_id)
		if not entity_validation.get("ok", false):
			return entity_validation
		candidate_entity_index = P2ChunkWorld.build_entity_spatial_index(candidate_entities, world_id, chunk_width, chunk_depth)
		if candidate_entity_index.has("ok") and not candidate_entity_index.get("ok", false):
			return candidate_entity_index
	var optional_targets: Dictionary = {}
	for operation in optional_operations:
		if not (operation is Dictionary) or typeof(operation.get("operation", null)) != TYPE_STRING:
			return _failure("INVALID_OPTIONAL_RECORD_TRANSACTION_OPERATION")
		var action: String = str(operation["operation"])
		var domain_namespace: String = ""
		var record_id: String = ""
		var identity: String = ""
		if action == "create":
			if not _transaction_has_exact_fields(operation, ["operation", "record"], ["operation", "record"]) or not (operation["record"] is Dictionary):
				return _failure("INVALID_OPTIONAL_RECORD_TRANSACTION_OPERATION")
			var record: Dictionary = operation["record"]
			for field in ["world_id", "domain_namespace", "record_id", "record_type_id", "schema_version", "payload"]:
				if not record.has(field):
					return _failure("INVALID_OPTIONAL_RECORD_IDENTITY", [field])
			if not _transaction_has_exact_fields(record, ["world_id", "domain_namespace", "record_id", "record_type_id", "schema_version", "payload"], ["world_id", "domain_namespace", "record_id", "record_type_id", "schema_version", "payload"]):
				return _failure("INVALID_OPTIONAL_RECORD_TRANSACTION_RECORD")
			if typeof(record["world_id"]) != TYPE_STRING or str(record["world_id"]) != world_id:
				return _failure("OPTIONAL_RECORD_WORLD_MISMATCH")
			domain_namespace = str(record["domain_namespace"])
			record_id = str(record["record_id"])
			if typeof(record["domain_namespace"]) != TYPE_STRING or str(record["domain_namespace"]).is_empty() or typeof(record["record_id"]) != TYPE_STRING or str(record["record_id"]).is_empty() or typeof(record["record_type_id"]) != TYPE_STRING or str(record["record_type_id"]).is_empty() or typeof(record["schema_version"]) != TYPE_INT or int(record["schema_version"]) < 1 or not (record["payload"] is Dictionary) or _canonical_json(record["payload"]).is_empty():
				return _failure("INVALID_OPTIONAL_RECORD_TRANSACTION_RECORD")
			identity = _optional_record_identity(domain_namespace, record_id)
			if optional_targets.has(identity):
				return _failure("DUPLICATE_OPTIONAL_RECORD_TARGET", [record_id])
			if domain_namespace == TRANSACTION_RECEIPT_NAMESPACE or candidate_optional_records.has(identity):
				return _failure("OPTIONAL_RECORD_ID_RESERVED", [record_id])
			var created_record: Dictionary = record.duplicate(true)
			created_record["revision"] = 1
			created_record["is_deleted"] = false
			candidate_optional_records[identity] = created_record
		elif action == "update" or action == "delete":
			var expected_fields: Array = ["operation", "domain_namespace", "record_id", "expected_revision"]
			if action == "update":
				expected_fields.append("payload")
			if not _transaction_has_exact_fields(operation, expected_fields, expected_fields):
				return _failure("INVALID_OPTIONAL_RECORD_TRANSACTION_OPERATION")
			domain_namespace = str(operation["domain_namespace"])
			record_id = str(operation["record_id"])
			if typeof(operation["domain_namespace"]) != TYPE_STRING or typeof(operation["record_id"]) != TYPE_STRING or domain_namespace.is_empty() or record_id.is_empty() or domain_namespace == TRANSACTION_RECEIPT_NAMESPACE or typeof(operation["expected_revision"]) != TYPE_INT or int(operation["expected_revision"]) < 1:
				return _failure("INVALID_OPTIONAL_RECORD_TRANSACTION_OPERATION")
			identity = _optional_record_identity(domain_namespace, record_id)
			if optional_targets.has(identity):
				return _failure("DUPLICATE_OPTIONAL_RECORD_TARGET", [record_id])
			if not candidate_optional_records.has(identity):
				return _failure("OPTIONAL_RECORD_NOT_FOUND", [record_id])
			var current_record: Dictionary = candidate_optional_records[identity]
			if int(current_record.get("revision", -1)) != int(operation["expected_revision"]):
				return _failure("OPTIONAL_RECORD_REVISION_CONFLICT", [record_id])
			if bool(current_record.get("is_deleted", false)):
				return _failure("OPTIONAL_RECORD_DELETED", [record_id])
			var next_record: Dictionary = current_record.duplicate(true)
			if action == "update":
				if not (operation["payload"] is Dictionary) or _canonical_json(operation["payload"]).is_empty():
					return _failure("INVALID_OPTIONAL_RECORD_PAYLOAD", [record_id])
				next_record["payload"] = operation["payload"].duplicate(true)
			else:
				next_record["is_deleted"] = true
			next_record["revision"] = int(operation["expected_revision"]) + 1
			candidate_optional_records[identity] = next_record
		else:
			return _failure("UNKNOWN_OPTIONAL_RECORD_OPERATION", [action])
		optional_targets[identity] = true
	if not _validate_optional_records(candidate_optional_records):
		return _failure("INVALID_OPTIONAL_RECORD_STATE")
	var aggregate_snapshot: Dictionary = region_aggregate_store.snapshot_records()
	if region_aggregate_store.world_id != world_id or not aggregate_snapshot.get("ok", false):
		return _failure("INVALID_REGION_AGGREGATE_STATE")
	var restored_aggregates: Dictionary = P2RegionAggregateStore.restore_records(aggregate_snapshot["records"], world_id)
	if not restored_aggregates.get("ok", false):
		return _failure("AGGREGATE_TRANSACTION_PREPARE_FAILED")
	var candidate_aggregate_store: P2RegionAggregateStore = restored_aggregates["store"]
	var aggregate_targets: Dictionary = {}
	for operation in aggregate_updates:
		if not (operation is Dictionary) or not _transaction_has_exact_fields(operation, ["record", "expected_revision"], ["record", "expected_revision"]) or not (operation["record"] is Dictionary) or typeof(operation["expected_revision"]) != TYPE_INT:
			return _failure("INVALID_AGGREGATE_TRANSACTION_OPERATION")
		var aggregate_record: Dictionary = operation["record"]
		var aggregate_identity: String = P2RegionAggregateStore._identity(aggregate_record)
		if aggregate_targets.has(aggregate_identity):
			return _failure("DUPLICATE_AGGREGATE_TARGET", [str(aggregate_record.get("region_id", ""))])
		aggregate_targets[aggregate_identity] = true
		var aggregate_result: Dictionary = candidate_aggregate_store.commit(aggregate_record, int(operation["expected_revision"]))
		if not aggregate_result.get("ok", false):
			return aggregate_result
	var queue_snapshot: Dictionary = event_queue.snapshot()
	if queue_snapshot.is_empty():
		return _failure("EVENT_QUEUE_TRANSACTION_PREPARE_FAILED")
	var restored_queue: Dictionary = P2WorldEventQueue.restore_snapshot(queue_snapshot)
	if not restored_queue.get("ok", false):
		return _failure("EVENT_QUEUE_TRANSACTION_PREPARE_FAILED")
	var candidate_queue: P2WorldEventQueue = restored_queue["queue"]
	var event_targets: Dictionary = {}
	for event in outbox_events:
		if not (event is Dictionary) or typeof(event.get("event_id", null)) != TYPE_STRING or str(event["event_id"]).is_empty():
			return _failure("INVALID_OUTBOX_EVENT")
		var event_id: String = str(event["event_id"])
		if event_targets.has(event_id):
			return _failure("DUPLICATE_OUTBOX_EVENT_TARGET", [event_id])
		event_targets[event_id] = true
		var outbox_event: Dictionary = event
		var scheduled: Dictionary = candidate_queue.schedule(outbox_event)
		if not scheduled.get("ok", false):
			return scheduled
		if not scheduled.get("created", false):
			return _failure("DUPLICATE_OUTBOX_EVENT", [event_id])
	var inbox_targets: Dictionary = {}
	for resolution in inbox_resolutions:
		if not (resolution is Dictionary) or not _transaction_has_exact_fields(
			resolution, ["consumer_id", "event_id", "resolution_id", "result_hash"],
			["consumer_id", "event_id", "resolution_id", "result_hash"]
		) or typeof(resolution["consumer_id"]) != TYPE_STRING or typeof(resolution["event_id"]) != TYPE_STRING or typeof(resolution["resolution_id"]) != TYPE_STRING or typeof(resolution["result_hash"]) != TYPE_STRING:
			return _failure("INVALID_INBOX_RESOLUTION_OPERATION")
		var inbox_key: String = _canonical_json([str(resolution["consumer_id"]), str(resolution["event_id"])])
		if inbox_targets.has(inbox_key):
			return _failure("DUPLICATE_INBOX_RESOLUTION_TARGET", [str(resolution["event_id"])])
		inbox_targets[inbox_key] = true
		var inbox_result: Dictionary = candidate_queue.record_inbox_receipt(
			str(resolution["consumer_id"]), str(resolution["event_id"]),
			str(resolution["resolution_id"]), str(resolution["result_hash"])
		)
		if not inbox_result.get("ok", false):
			return inbox_result
		if inbox_result.get("duplicate", false):
			return _failure("DUPLICATE_INBOX_RECEIPT", [str(resolution["event_id"])])
		var resolved: Dictionary = candidate_queue.acknowledge_resolution(str(resolution["event_id"]))
		if not resolved.get("ok", false):
			return resolved
	var candidate_aggregate_snapshot: Dictionary = candidate_aggregate_store.snapshot_records()
	var candidate_queue_snapshot: Dictionary = candidate_queue.snapshot()
	if not candidate_aggregate_snapshot.get("ok", false) or candidate_queue_snapshot.is_empty():
		return _failure("TRANSACTION_PARTICIPANT_VALIDATION_FAILED")
	for staged_event_id in candidate_queue.events:
		var staged_event_scope: Dictionary = candidate_queue.events[staged_event_id].get("scope", {})
		if staged_event_scope.has("world_id") and str(staged_event_scope["world_id"]) != world_id:
			return _failure("TRANSACTION_EVENT_WORLD_MISMATCH", [str(staged_event_id)])
	var candidate_state: Dictionary = {
		"entity_registry": candidate_entities,
		"optional_records": candidate_optional_records,
		"region_aggregates": candidate_aggregate_snapshot["records"],
		"event_queue": candidate_queue_snapshot
	}
	var canonical_state: String = _canonical_json(candidate_state)
	if canonical_state.is_empty():
		return _failure("NONCANONICAL_TRANSACTION_STATE")
	var next_snapshot_revision: int = snapshot_revision + 1
	var receipt: Dictionary = {
		"transaction_id": transaction_id,
		"request_hash": request_hash,
		"committed_snapshot_revision": next_snapshot_revision,
		"state_hash": _sha256_hex(canonical_state.to_utf8_buffer())
	}
	if str(receipt["state_hash"]).is_empty():
		return _failure("TRANSACTION_RECEIPT_HASH_FAILED")
	candidate_optional_records[receipt_identity] = {
		"world_id": world_id,
		"domain_namespace": TRANSACTION_RECEIPT_NAMESPACE,
		"record_id": transaction_id,
		"record_type_id": "p2_transaction_receipt",
		"schema_version": 1,
		"revision": 1,
		"is_deleted": false,
		"payload": receipt.duplicate(true)
	}
	if not _validate_optional_records(candidate_optional_records) or _canonical_json(candidate_optional_records).is_empty():
		return _failure("TRANSACTION_RECEIPT_VALIDATION_FAILED")
	# Publication is deliberately limited to synchronous reference swaps and one revision increment.
	entity_registry = candidate_entities
	entity_spatial_index = candidate_entity_index
	optional_records = candidate_optional_records
	region_aggregate_store = candidate_aggregate_store
	event_queue = candidate_queue
	snapshot_revision = next_snapshot_revision
	return {"ok": true, "replayed": false, "receipt": receipt, "snapshot_revision": snapshot_revision}


func _transaction_has_exact_fields(value: Dictionary, allowed: Array, required: Array) -> bool:
	for key in value.keys():
		if typeof(key) != TYPE_STRING or not allowed.has(key):
			return false
	for field in required:
		if not value.has(field):
			return false
	return true


func create_optional_record(record: Dictionary) -> Dictionary:
	if str(record.get("domain_namespace", "")) == TRANSACTION_RECEIPT_NAMESPACE:
		return _failure("OPTIONAL_RECORD_NAMESPACE_RESERVED")
	if world_id.is_empty():
		return _failure("INVALID_WORLD_ID")
	for field in ["world_id", "domain_namespace", "record_id", "record_type_id"]:
		if typeof(record.get(field, null)) != TYPE_STRING or str(record[field]).is_empty():
			return _failure("INVALID_OPTIONAL_RECORD_IDENTITY", [field])
	if str(record["world_id"]) != world_id:
		return _failure("OPTIONAL_RECORD_WORLD_MISMATCH")
	if typeof(record.get("schema_version", null)) != TYPE_INT or int(record["schema_version"]) <= 0:
		return _failure("INVALID_OPTIONAL_RECORD_SCHEMA_VERSION")
	if not (record.get("payload", null) is Dictionary) or _canonical_json(record["payload"]).is_empty():
		return _failure("INVALID_OPTIONAL_RECORD_PAYLOAD")
	if record.has("revision") or record.has("is_deleted"):
		return _failure("INVALID_OPTIONAL_RECORD_CREATE_STATE")
	var identity: String = _optional_record_identity(str(record["domain_namespace"]), str(record["record_id"]))
	if optional_records.has(identity):
		return _failure("OPTIONAL_RECORD_ID_RESERVED", [str(record["record_id"])])
	var candidate_record: Dictionary = record.duplicate(true)
	candidate_record["revision"] = 1
	candidate_record["is_deleted"] = false
	var candidate_records: Dictionary = optional_records.duplicate(true)
	candidate_records[identity] = candidate_record
	if not _validate_optional_records(candidate_records):
		return _failure("INVALID_OPTIONAL_RECORD_STATE", [str(record["record_id"])])
	optional_records = candidate_records
	snapshot_revision += 1
	return {"ok": true, "record": candidate_record.duplicate(true)}


func update_optional_record(
	domain_namespace: String, record_id: String, expected_revision: int, payload: Dictionary
) -> Dictionary:
	if domain_namespace == TRANSACTION_RECEIPT_NAMESPACE:
		return _failure("OPTIONAL_RECORD_NAMESPACE_RESERVED")
	if domain_namespace.is_empty() or record_id.is_empty() or expected_revision < 1:
		return _failure("INVALID_OPTIONAL_RECORD_UPDATE")
	var identity: String = _optional_record_identity(domain_namespace, record_id)
	if not optional_records.has(identity):
		return _failure("OPTIONAL_RECORD_NOT_FOUND", [record_id])
	var current: Dictionary = optional_records[identity]
	if bool(current.get("is_deleted", false)):
		return _failure("OPTIONAL_RECORD_DELETED", [record_id])
	if int(current.get("revision", -1)) != expected_revision:
		return _failure("OPTIONAL_RECORD_REVISION_CONFLICT", [record_id])
	if _canonical_json(payload).is_empty():
		return _failure("INVALID_OPTIONAL_RECORD_PAYLOAD", [record_id])
	var candidate_records: Dictionary = optional_records.duplicate(true)
	var candidate_record: Dictionary = candidate_records[identity]
	candidate_record["payload"] = payload.duplicate(true)
	candidate_record["revision"] = expected_revision + 1
	candidate_records[identity] = candidate_record
	if not _validate_optional_records(candidate_records):
		return _failure("INVALID_OPTIONAL_RECORD_STATE", [record_id])
	optional_records = candidate_records
	snapshot_revision += 1
	return {"ok": true, "record": candidate_record.duplicate(true)}


func delete_optional_record(
	domain_namespace: String, record_id: String, expected_revision: int
) -> Dictionary:
	if domain_namespace == TRANSACTION_RECEIPT_NAMESPACE:
		return _failure("OPTIONAL_RECORD_NAMESPACE_RESERVED")
	if domain_namespace.is_empty() or record_id.is_empty() or expected_revision < 1:
		return _failure("INVALID_OPTIONAL_RECORD_DELETE")
	var identity: String = _optional_record_identity(domain_namespace, record_id)
	if not optional_records.has(identity):
		return _failure("OPTIONAL_RECORD_NOT_FOUND", [record_id])
	var current: Dictionary = optional_records[identity]
	if int(current.get("revision", -1)) != expected_revision:
		return _failure("OPTIONAL_RECORD_REVISION_CONFLICT", [record_id])
	if bool(current.get("is_deleted", false)):
		return _failure("OPTIONAL_RECORD_DELETED", [record_id])
	var candidate_records: Dictionary = optional_records.duplicate(true)
	var tombstone: Dictionary = candidate_records[identity]
	tombstone["is_deleted"] = true
	tombstone["revision"] = expected_revision + 1
	candidate_records[identity] = tombstone
	if not _validate_optional_records(candidate_records):
		return _failure("INVALID_OPTIONAL_RECORD_STATE", [record_id])
	optional_records = candidate_records
	snapshot_revision += 1
	return {"ok": true, "record": tombstone.duplicate(true)}


func get_optional_record(domain_namespace: String, record_id: String) -> Dictionary:
	var identity: String = _optional_record_identity(domain_namespace, record_id)
	return optional_records[identity].duplicate(true) if optional_records.has(identity) else {}


static func _optional_record_identity(domain_namespace: String, record_id: String) -> String:
	return _canonical_json([domain_namespace, record_id])


func register_entity(record: Dictionary, width: float, depth: float) -> Dictionary:
	var entity_id: String = str(record.get("entity_id", ""))
	if entity_id.is_empty() or entity_registry.has(entity_id):
		return _failure("DUPLICATE_ENTITY_ID", [entity_id])
	var candidate: Dictionary = entity_registry.duplicate(true)
	candidate[entity_id] = record.duplicate(true)
	var index: Dictionary = P2ChunkWorld.build_entity_spatial_index(candidate, world_id, width, depth)
	if index.has("ok") and not index["ok"]:
		return index
	entity_registry = candidate
	entity_spatial_index = index
	snapshot_revision += 1
	return {"ok": true, "entity_id": entity_id}


func move_entity(entity_id: String, expected_revision: int, new_position: Array, width: float, depth: float) -> Dictionary:
	var prepared: Dictionary = P2ChunkWorld.prepare_entity_move(entity_registry, world_id, entity_id, expected_revision, new_position, width, depth)
	if not prepared.get("ok", false):
		return prepared
	entity_registry = prepared["records"]
	entity_spatial_index = prepared["spatial_index"]
	snapshot_revision += 1
	return {"ok": true, "state_revision": int(entity_registry[entity_id]["state_revision"])}


func rebuild_entity_index(width: float, depth: float) -> Dictionary:
	var index: Dictionary = P2ChunkWorld.build_entity_spatial_index(entity_registry, world_id, width, depth)
	if index.has("ok") and not index["ok"]:
		return index
	entity_spatial_index = index
	return index




func commit_region_aggregate(candidate: Dictionary, expected_revision: int) -> Dictionary:
	if region_aggregate_store.world_id != world_id:
		return _failure("REGION_AGGREGATE_STORE_WORLD_MISMATCH")
	var result: Dictionary = region_aggregate_store.commit(candidate, expected_revision)
	if result.get("ok", false):
		snapshot_revision += 1
	return result



func commit_region_aggregate_and_event(candidate: Dictionary, expected_revision: int, event: Dictionary) -> Dictionary:
	if region_aggregate_store.world_id != world_id:
		return _failure("REGION_AGGREGATE_STORE_WORLD_MISMATCH")
	var aggregate_records: Dictionary = region_aggregate_store.snapshot_records()
	var queue_snapshot: Dictionary = event_queue.snapshot()
	if not aggregate_records.get("ok", false) or queue_snapshot.is_empty():
		return _failure("WORLD_EVENT_TRANSACTION_PREPARE_FAILED")
	var staged_aggregates: Dictionary = P2RegionAggregateStore.restore_records(aggregate_records["records"], world_id)
	var staged_queue: Dictionary = P2WorldEventQueue.restore_snapshot(queue_snapshot)
	if not staged_aggregates.get("ok", false) or not staged_queue.get("ok", false):
		return _failure("WORLD_EVENT_TRANSACTION_PREPARE_FAILED")
	var aggregate_result: Dictionary = staged_aggregates["store"].commit(candidate, expected_revision)
	if not aggregate_result.get("ok", false):
		return aggregate_result
	var event_result: Dictionary = staged_queue["queue"].schedule(event)
	if not event_result.get("ok", false):
		return event_result
	if not event_result.get("created", false):
		return _failure("DUPLICATE_EVENT_TRANSACTION")
	region_aggregate_store = staged_aggregates["store"]
	event_queue = staged_queue["queue"]
	snapshot_revision += 1
	return {"ok": true, "aggregate": aggregate_result["aggregate"], "event": event_result["event"]}


func commit_region_aggregate_and_receipt(
	candidate: Dictionary,
	expected_revision: int,
	consumer_id: String,
	event_id: String,
	resolution_id: String
) -> Dictionary:
	if region_aggregate_store.world_id != world_id:
		return _failure("REGION_AGGREGATE_STORE_WORLD_MISMATCH")
	var aggregate_records: Dictionary = region_aggregate_store.snapshot_records()
	var queue_snapshot: Dictionary = event_queue.snapshot()
	if not aggregate_records.get("ok", false) or queue_snapshot.is_empty():
		return _failure("WORLD_EVENT_TRANSACTION_PREPARE_FAILED")
	var staged_aggregates: Dictionary = P2RegionAggregateStore.restore_records(aggregate_records["records"], world_id)
	var staged_queue: Dictionary = P2WorldEventQueue.restore_snapshot(queue_snapshot)
	if not staged_aggregates.get("ok", false) or not staged_queue.get("ok", false):
		return _failure("WORLD_EVENT_TRANSACTION_PREPARE_FAILED")
	var aggregate_result: Dictionary = staged_aggregates["store"].commit(candidate, expected_revision)
	if not aggregate_result.get("ok", false):
		return aggregate_result
	var receipt_result: Dictionary = staged_queue["queue"].record_inbox_receipt(
		consumer_id, event_id, resolution_id, str(candidate.get("integrity_hash", ""))
	)
	if not receipt_result.get("ok", false):
		return receipt_result
	var acknowledgement: Dictionary = staged_queue["queue"].acknowledge_resolution(event_id)
	if not acknowledgement.get("ok", false):
		return acknowledgement
	region_aggregate_store = staged_aggregates["store"]
	event_queue = staged_queue["queue"]
	snapshot_revision += 1
	return {"ok": true, "aggregate": aggregate_result["aggregate"], "receipt": receipt_result["receipt"], "event": acknowledgement["event"]}


func get_region_aggregate(domain_namespace: String, region_id: String) -> Dictionary:
	return region_aggregate_store.get_aggregate(domain_namespace, region_id)


func schedule_event(event: Dictionary) -> Dictionary:
	var result: Dictionary = event_queue.schedule(event)
	if result.get("ok", false) and result.get("created", false):
		snapshot_revision += 1
	return result


func mark_event_dispatched(event_id: String) -> Dictionary:
	var result: Dictionary = event_queue.mark_dispatched(event_id)
	if result.get("ok", false):
		snapshot_revision += 1
	return result


func record_event_inbox_receipt(consumer_id: String, event_id: String, resolution_id: String, result_hash: String) -> Dictionary:
	var result: Dictionary = event_queue.record_inbox_receipt(consumer_id, event_id, resolution_id, result_hash)
	if result.get("ok", false) and not result.get("duplicate", false):
		snapshot_revision += 1
	return result


func acknowledge_event_resolution(event_id: String) -> Dictionary:
	var result: Dictionary = event_queue.acknowledge_resolution(event_id)
	if result.get("ok", false):
		snapshot_revision += 1
	return result


func cancel_event_before_dispatch(event_id: String) -> bool:
	var changed: bool = event_queue.cancel_before_dispatch(event_id)
	if changed:
		snapshot_revision += 1
	return changed


func quarantine_event(event_id: String, error_code: String) -> bool:
	var changed: bool = event_queue.quarantine(event_id, error_code)
	if changed:
		snapshot_revision += 1
	return changed


func snapshot() -> String:
	if not dirty_chunks.is_empty():
		return ""
	if world_id.is_empty() or macro_model.is_empty() or str(macro_model.get("world_id", "")) != world_id or not P2MacroWorld.validate_model(macro_model).get("ok", false):
		return ""
	for identity in chunk_descriptors:
		if typeof(identity) != TYPE_STRING:
			return ""
		var descriptor: Variant = chunk_descriptors[identity]
		if not (descriptor is Dictionary) or not _valid_key(descriptor.get("chunk_key", {})) or _key_string(descriptor["chunk_key"]) != identity:
			return ""
		if not P2ChunkWorld.validate_chunk_descriptor(descriptor).get("ok", false):
			return ""
		var regenerated: Dictionary = P2ChunkWorld.generate_chunk_descriptor(
			macro_model, descriptor["chunk_key"],
			float(descriptor["chunk_width"]), float(descriptor["chunk_depth"])
		)
		if regenerated.is_empty() or _canonical_json(regenerated) != _canonical_json(descriptor):
			return ""
	for identity in chunk_deltas:
		if typeof(identity) != TYPE_STRING:
			return ""
		var delta: Variant = chunk_deltas[identity]
		if not (delta is Dictionary) or not _valid_key(delta.get("chunk_key", {})) or _key_string(delta["chunk_key"]) != identity or not chunk_descriptors.has(identity):
			return ""
		if not P2ChunkWorld.validate_chunk_delta(delta).get("ok", false):
			return ""
	var descriptor_records: Array = _dictionary_values_sorted(chunk_descriptors)
	var delta_records: Array = _dictionary_values_sorted(chunk_deltas)
	var registry_validation: Dictionary = P2ChunkWorld.validate_entity_registry(entity_registry, world_id)
	if not registry_validation.get("ok", false):
		return ""
	if not district_region_catalog.is_empty() and not _validate_region_catalog_envelope(district_region_catalog, macro_model):
		return ""
	if not _validate_optional_records(optional_records):
		return ""
	var event_queue_snapshot: Dictionary = event_queue.snapshot()
	if event_queue_snapshot.is_empty():
		return ""
	for event_id in event_queue.events:
		var event_scope: Dictionary = event_queue.events[event_id].get("scope", {})
		if event_scope.has("world_id") and str(event_scope["world_id"]) != world_id:
			return ""
	if region_aggregate_store.world_id != world_id:
		return ""
	var region_aggregate_snapshot: Dictionary = region_aggregate_store.snapshot_records()
	if not region_aggregate_snapshot.get("ok", false):
		return ""
	var base := {
		"snapshot_schema_version": SNAPSHOT_SCHEMA_VERSION,
		"world_id": world_id,
		"macro_model_hash": str(macro_model["canonical_model_hash"]),
		"macro_snapshot": P2MacroWorld.serialize_snapshot(macro_model),
		"district_region_catalog": district_region_catalog.duplicate(true),
		"optional_records": optional_records.duplicate(true),
		"snapshot_revision": snapshot_revision,
		"chunk_descriptors": descriptor_records,
		"chunk_deltas": delta_records,
		"entity_registry": _dictionary_sorted(entity_registry),
		"event_queue": event_queue_snapshot,
		"region_aggregates": region_aggregate_snapshot["records"]
	}
	base["record_manifest"] = _build_record_manifest(base)
	var canonical_base: String = _canonical_json(base)
	if canonical_base.is_empty():
		return ""
	var envelope: Dictionary = base.duplicate(true)
	envelope["integrity_hash"] = _sha256_hex(canonical_base.to_utf8_buffer())
	return _canonical_json(envelope)


static func restore_snapshot(raw_text: String, expected_world_id: String = "", expected_macro_hash: String = "") -> Dictionary:
	if not P2RawJson.validate_canonical(raw_text):
		return _failure("NONCANONICAL_WORLD_SNAPSHOT")
	var parsed: Variant = JSON.parse_string(raw_text)
	if not (parsed is Dictionary):
		return _failure("UNSUPPORTED_WORLD_SNAPSHOT")
	_normalize_snapshot_integer_contracts(parsed)
	if not [1, 2, 3, 4, SNAPSHOT_SCHEMA_VERSION].has(int(parsed.get("snapshot_schema_version", -1))):
		return _failure("UNSUPPORTED_WORLD_SNAPSHOT")
	var original_snapshot_version: int = int(parsed["snapshot_schema_version"])
	var digest: String = str(parsed.get("integrity_hash", ""))
	var raw_base: String = P2RawJson.remove_object_member(raw_text, "integrity_hash")
	if digest.is_empty() or raw_base.is_empty() or _sha256_hex(raw_base.to_utf8_buffer()) != digest:
		return _failure("WORLD_SNAPSHOT_INTEGRITY_MISMATCH")
	if original_snapshot_version >= 5:
		var stored_manifest: Variant = parsed.get("record_manifest", null)
		var stored_optional_records: Variant = parsed.get("optional_records", null)
		if not (stored_manifest is Dictionary) or not (stored_optional_records is Dictionary) or not _validate_optional_records(stored_optional_records):
			return _failure("WORLD_RECORD_MANIFEST_MISMATCH")
		var manifest_header: Variant = stored_manifest.get("header", {})
		if not (manifest_header is Dictionary):
			return _failure("WORLD_RECORD_MANIFEST_MISMATCH")
		var manifest_version: int = int(manifest_header.get("manifest_schema_version", -1))
		var expected_manifest: Dictionary = {}
		if manifest_version == 1:
			expected_manifest = _build_record_manifest(parsed, true)
		elif manifest_version == RECORD_MANIFEST_SCHEMA_VERSION:
			expected_manifest = _build_record_manifest(parsed)
		else:
			return _failure("WORLD_RECORD_MANIFEST_MISMATCH")
		if not _apply_raw_manifest_record_hashes(expected_manifest, parsed, raw_text):
			return _failure("WORLD_RECORD_MANIFEST_MISMATCH")
		if expected_manifest != stored_manifest:
			return _failure("WORLD_RECORD_MANIFEST_MISMATCH")
	var raw_macro_envelope: Variant = JSON.parse_string(str(parsed.get("macro_snapshot", "")))
	if not (raw_macro_envelope is Dictionary):
		return _failure("INVALID_STORED_MACRO_SNAPSHOT")
	var legacy_macro_schema_version: int = int(raw_macro_envelope.get("macro_schema_version", -1))
	var original_macro_model: Variant = raw_macro_envelope.get("model", null)
	if not (original_macro_model is Dictionary):
		return _failure("INVALID_STORED_MACRO_SNAPSHOT")
	var original_macro_hash: String = str(original_macro_model.get("canonical_model_hash", ""))
	var macro_model: Dictionary = P2MacroWorld.restore_snapshot(str(parsed.get("macro_snapshot", "")))
	if macro_model.is_empty() or macro_model.has("ok"):
		return _failure("INVALID_STORED_MACRO_SNAPSHOT")
	var stored_world_id: String = str(parsed.get("world_id", ""))
	var stored_macro_hash: String = str(parsed.get("macro_model_hash", ""))
	if stored_world_id != str(macro_model.get("world_id", "")) or stored_macro_hash != original_macro_hash:
		return _failure("WORLD_MACRO_IDENTITY_MISMATCH")
	if legacy_macro_schema_version == P2MacroWorld.MACRO_SCHEMA_VERSION and stored_macro_hash != str(macro_model.get("canonical_model_hash", "")):
		return _failure("WORLD_MACRO_IDENTITY_MISMATCH")
	if legacy_macro_schema_version != 1 and legacy_macro_schema_version != P2MacroWorld.MACRO_SCHEMA_VERSION:
		return _failure("UNSUPPORTED_MACRO_SNAPSHOT")
	if not expected_world_id.is_empty() and expected_world_id != stored_world_id:
		return _failure("WORLD_IDENTITY_MISMATCH")
	if not expected_macro_hash.is_empty() and expected_macro_hash != stored_macro_hash:
		return _failure("WORLD_MACRO_IDENTITY_MISMATCH")
	if typeof(parsed.get("snapshot_revision", null)) != TYPE_INT or int(parsed["snapshot_revision"]) < 0:
		return _failure("INVALID_WORLD_SNAPSHOT_REVISION")
	var descriptor_records: Variant = parsed.get("chunk_descriptors", null)
	var delta_records: Variant = parsed.get("chunk_deltas", null)
	if not (descriptor_records is Array) or not (delta_records is Array):
		return _failure("INVALID_WORLD_CHUNK_COLLECTIONS")
	descriptor_records = descriptor_records.duplicate(true)
	delta_records = delta_records.duplicate(true)
	var descriptor_order: Array = []
	for descriptor_item in descriptor_records:
		if not (descriptor_item is Dictionary) or not _valid_key(descriptor_item.get("chunk_key", {})):
			return _failure("INVALID_STORED_CHUNK_DESCRIPTOR")
		descriptor_order.append(_key_string(descriptor_item["chunk_key"]))
	var delta_order: Array = []
	for delta_item in delta_records:
		if not (delta_item is Dictionary) or not _valid_key(delta_item.get("chunk_key", {})):
			return _failure("INVALID_STORED_CHUNK_DELTA")
		delta_order.append(_key_string(delta_item["chunk_key"]))
	if descriptor_order != _sorted_unique_strings(descriptor_order) or delta_order != _sorted_unique_strings(delta_order):
		return _failure("NONCANONICAL_WORLD_CHUNK_ORDER")
	var store := P2WorldPersistence.new(stored_world_id, macro_model)
	if original_snapshot_version >= 5:
		store.optional_records = parsed["optional_records"].duplicate(true)
	if original_snapshot_version >= 4:
		var stored_region_catalog: Variant = parsed.get("district_region_catalog", null)
		if not (stored_region_catalog is Dictionary):
			return _failure("INVALID_STORED_DISTRICT_REGION_CATALOG")
		if not stored_region_catalog.is_empty():
			var raw_region_catalog: String = P2RawJson.object_member(raw_text, "district_region_catalog")
			if not _refresh_raw_hashed_record(stored_region_catalog, raw_region_catalog, "canonical_catalog_hash"):
				return _failure("INVALID_STORED_DISTRICT_REGION_CATALOG")
			if not _validate_region_catalog_envelope(stored_region_catalog, macro_model):
				return _failure("INVALID_STORED_DISTRICT_REGION_CATALOG")
			var migrated_region_catalog: Dictionary = _migrate_region_catalog(stored_region_catalog)
			if migrated_region_catalog.is_empty() or not _validate_region_catalog_envelope(migrated_region_catalog, macro_model):
				return _failure("INVALID_STORED_DISTRICT_REGION_CATALOG")
			store.district_region_catalog = migrated_region_catalog
		else:
			store.district_region_catalog = {}
	if original_snapshot_version >= 2:
		var event_queue_data: Variant = parsed.get("event_queue", null)
		if not (event_queue_data is Dictionary):
			return _failure("INVALID_STORED_EVENT_QUEUE")
		var restored_event_queue: Dictionary = P2WorldEventQueue.restore_snapshot(event_queue_data)
		if not restored_event_queue.get("ok", false):
			return _failure("INVALID_STORED_EVENT_QUEUE", [str(restored_event_queue.get("error", ""))])
		store.event_queue = restored_event_queue["queue"]
		for event_id in store.event_queue.events:
			var event_scope: Dictionary = store.event_queue.events[event_id].get("scope", {})
			if event_scope.has("world_id") and str(event_scope["world_id"]) != stored_world_id:
				return _failure("STORED_EVENT_WORLD_MISMATCH", [str(event_id)])
	else:
		# Schema v1 predates the generic event queue; preserve the verified source and migrate in memory.
		store.event_queue = P2WorldEventQueue.new()
	if original_snapshot_version >= 3:
		var region_records: Variant = parsed.get("region_aggregates", null)
		if not (region_records is Array):
			return _failure("INVALID_STORED_REGION_AGGREGATES")
		for aggregate in region_records:
			if not (aggregate is Dictionary):
				return _failure("INVALID_STORED_REGION_AGGREGATES")
			var aggregate_key: String = _canonical_json([str(aggregate.get("domain_namespace", "")), str(aggregate.get("region_id", ""))])
			var raw_aggregate: String = _raw_manifest_record_value("region_aggregates", aggregate_key, parsed, raw_text)
			if not _refresh_raw_hashed_record(aggregate, raw_aggregate, "integrity_hash"):
				return _failure("INVALID_STORED_REGION_AGGREGATES")
		var restored_region_store: Dictionary = P2RegionAggregateStore.restore_records(region_records, stored_world_id)
		if not restored_region_store.get("ok", false):
			return _failure("INVALID_STORED_REGION_AGGREGATES", [str(restored_region_store.get("error", ""))])
		store.region_aggregate_store = restored_region_store["store"]
	else:
		store.region_aggregate_store = P2RegionAggregateStore.new(stored_world_id)
	for descriptor in descriptor_records:
		var raw_descriptor_key: String = P2RawJson.object_member(raw_text, "chunk_descriptors")
		var raw_descriptor: String = _raw_manifest_record_value("chunk_descriptors", P2RawJson.object_member(raw_descriptor_key, "chunk_key"), parsed, raw_text)
		if not _refresh_raw_hashed_record(descriptor, raw_descriptor, "descriptor_hash"):
			return _failure("INVALID_STORED_CHUNK_DESCRIPTOR")
		var validation: Dictionary = P2ChunkWorld.validate_chunk_descriptor(descriptor)
		if not validation.get("ok", false) or str(descriptor.get("macro_model_hash", "")) != stored_macro_hash:
			return _failure("INVALID_STORED_CHUNK_DESCRIPTOR")
		if legacy_macro_schema_version == 1:
			descriptor["macro_model_hash"] = str(macro_model["canonical_model_hash"])
			descriptor["landmark_descriptors"] = []
			descriptor.erase("descriptor_hash")
			descriptor["descriptor_hash"] = _sha256_hex(_canonical_json(descriptor).to_utf8_buffer())
			if descriptor["descriptor_hash"].is_empty() or not P2ChunkWorld.validate_chunk_descriptor(descriptor).get("ok", false):
				return _failure("LEGACY_CHUNK_DESCRIPTOR_MIGRATION_FAILED")
		elif not descriptor.has("landmark_descriptors"):
			return _failure("INVALID_STORED_CHUNK_DESCRIPTOR")
		if legacy_macro_schema_version == P2MacroWorld.MACRO_SCHEMA_VERSION:
			var regenerated: Dictionary = P2ChunkWorld.generate_chunk_descriptor(
				macro_model, descriptor["chunk_key"],
				float(descriptor["chunk_width"]), float(descriptor["chunk_depth"])
			)
			if regenerated.is_empty() or _canonical_json(regenerated) != _canonical_json(descriptor):
				return _failure("STORED_CHUNK_DESCRIPTOR_MACRO_MISMATCH", [_key_string(descriptor["chunk_key"])])
		var descriptor_identity: String = _key_string(descriptor["chunk_key"])
		if store.chunk_descriptors.has(descriptor_identity):
			return _failure("DUPLICATE_STORED_CHUNK_DESCRIPTOR", [descriptor_identity])
		store.chunk_descriptors[descriptor_identity] = descriptor.duplicate(true)
	for delta in delta_records:
		var raw_delta_array: String = P2RawJson.object_member(raw_text, "chunk_deltas")
		var raw_delta: String = _raw_manifest_record_value("chunk_deltas", P2RawJson.object_member(raw_delta_array, "chunk_key"), parsed, raw_text)
		if not _refresh_raw_hashed_record(delta, raw_delta, "integrity_hash"):
			return _failure("INVALID_STORED_CHUNK_DELTA")
		var delta_validation: Dictionary = P2ChunkWorld.validate_chunk_delta(delta)
		if not delta_validation.get("ok", false):
			return _failure("INVALID_STORED_CHUNK_DELTA")
		var delta_identity: String = _key_string(delta["chunk_key"])
		if store.chunk_deltas.has(delta_identity) or not store.chunk_descriptors.has(delta_identity):
			return _failure("ORPHAN_OR_DUPLICATE_CHUNK_DELTA", [delta_identity])
		store.chunk_deltas[delta_identity] = delta.duplicate(true)
	var registry: Variant = parsed.get("entity_registry", null)
	if not (registry is Dictionary):
		return _failure("INVALID_ENTITY_REGISTRY")
	var registry_validation: Dictionary = P2ChunkWorld.validate_entity_registry(registry, stored_world_id)
	if not registry_validation.get("ok", false):
		return registry_validation
	store.entity_registry = registry.duplicate(true)
	store.snapshot_revision = int(parsed["snapshot_revision"])
	# Loaded chunks and spatial indexes are derived runtime state; rebuild on demand.
	return {"ok": true, "store": store}


static func _valid_key(key: Dictionary) -> bool:
	return key.size() == 2 and typeof(key.get("x", null)) == TYPE_INT and typeof(key.get("z", null)) == TYPE_INT


static func _key_string(key: Dictionary) -> String:
	return "%d,%d" % [int(key["x"]), int(key["z"])]


static func _dictionary_values_sorted(source: Dictionary) -> Array:
	var keys: Array = source.keys()
	keys.sort()
	var values: Array = []
	for key in keys:
		values.append(source[key])
	return values


static func _sorted_unique_strings(values: Array) -> Array:
	var sorted_values: Array = values.duplicate()
	sorted_values.sort()
	var result: Array = []
	for value in sorted_values:
		if result.is_empty() or result[-1] != value:
			result.append(value)
	return result


static func _dictionary_sorted(source: Dictionary) -> Dictionary:
	var keys: Array = source.keys()
	keys.sort()
	var result: Dictionary = {}
	for key in keys:
		result[key] = source[key]
	return result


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








static func _validate_optional_records(records: Dictionary) -> bool:
	for stable_key in records:
		var record: Variant = records[stable_key]
		if str(stable_key).is_empty() or not (record is Dictionary) or typeof(record.get("schema_version", null)) != TYPE_INT or int(record["schema_version"]) < 1:
			return false
		if record.has("revision") and (typeof(record["revision"]) != TYPE_INT or int(record["revision"]) < 0):
			return false
		if record.has("is_deleted") and typeof(record["is_deleted"]) != TYPE_BOOL:
			return false
		if record.has("payload") and not (record["payload"] is Dictionary):
			return false
		if record.has("world_id") and (typeof(record["world_id"]) != TYPE_STRING or str(record["world_id"]).is_empty()):
			return false
		if record.has("domain_namespace") and (typeof(record["domain_namespace"]) != TYPE_STRING or str(record["domain_namespace"]).is_empty()):
			return false
		if record.has("record_id") and (typeof(record["record_id"]) != TYPE_STRING or str(record["record_id"]).is_empty()):
			return false
		if record.has("record_type_id") and (typeof(record["record_type_id"]) != TYPE_STRING or str(record["record_type_id"]).is_empty()):
			return false
		if record.has("payload") and _canonical_json(record["payload"]).is_empty():
			return false
	return true


static func _refresh_raw_hashed_record(record: Dictionary, raw_record: String, hash_field: String) -> bool:
	if raw_record.is_empty():
		return false
	var stored_digest: String = str(record.get(hash_field, ""))
	var raw_base: String = P2RawJson.remove_object_member(raw_record, hash_field)
	if stored_digest.is_empty() or raw_base.is_empty() or _sha256_hex(raw_base.to_utf8_buffer()) != stored_digest:
		return false
	var normalized_base: Dictionary = record.duplicate(true)
	normalized_base.erase(hash_field)
	var normalized_digest: String = _sha256_hex(_canonical_json(normalized_base).to_utf8_buffer())
	if normalized_digest.is_empty():
		return false
	record[hash_field] = normalized_digest
	return true


static func _normalize_snapshot_integer_contracts(snapshot_data: Dictionary) -> void:
	_normalize_integer_fields(snapshot_data, ["snapshot_schema_version", "snapshot_revision"])
	var manifest: Variant = snapshot_data.get("record_manifest", null)
	if manifest is Dictionary:
		var header: Variant = manifest.get("header", null)
		if header is Dictionary:
			_normalize_integer_fields(header, ["manifest_schema_version", "snapshot_revision", "world_revision", "record_count"])
		var manifest_records: Variant = manifest.get("records", null)
		if manifest_records is Array:
			for record in manifest_records:
				if record is Dictionary:
					_normalize_integer_fields(record, ["schema_version", "byte_length", "revision"])
	var descriptors: Variant = snapshot_data.get("chunk_descriptors", null)
	if descriptors is Array:
		for descriptor in descriptors:
			if descriptor is Dictionary:
				_normalize_chunk_key(descriptor.get("chunk_key", null))
				var features: Variant = descriptor.get("feature_descriptors", null)
				if features is Array:
					for feature in features:
						if feature is Dictionary:
							_normalize_integer_fields(feature, ["source_segment_index", "piece_index"])
	var deltas: Variant = snapshot_data.get("chunk_deltas", null)
	if deltas is Array:
		for delta in deltas:
			if delta is Dictionary:
				_normalize_integer_fields(delta, ["delta_schema_version", "revision", "last_simulation_time_usec"])
				_normalize_chunk_key(delta.get("chunk_key", null))
				var mutations: Variant = delta.get("mutations", null)
				if mutations is Array:
					for mutation in mutations:
						if mutation is Dictionary:
							_normalize_integer_fields(mutation, ["state_schema_version"])
				var delta_entities: Variant = delta.get("entity_records", null)
				if delta_entities is Array:
					for entity in delta_entities:
						if entity is Dictionary:
							_normalize_integer_fields(entity, ["entity_schema_version", "state_revision"])
	var registry: Variant = snapshot_data.get("entity_registry", null)
	if registry is Dictionary:
		for entity_id in registry:
			if registry[entity_id] is Dictionary:
				_normalize_integer_fields(registry[entity_id], ["entity_schema_version", "state_revision"])
	var queue: Variant = snapshot_data.get("event_queue", null)
	if queue is Dictionary:
		_normalize_integer_fields(queue, ["envelope_schema_version"])
		var events: Variant = queue.get("events", null)
		if events is Array:
			for event in events:
				if event is Dictionary:
					_normalize_integer_fields(event, ["event_schema_version", "envelope_schema_version", "created_at_sim_usec", "due_at_sim_usec", "attempt_count"])
	var aggregates: Variant = snapshot_data.get("region_aggregates", null)
	if aggregates is Array:
		for aggregate in aggregates:
			if aggregate is Dictionary:
				_normalize_integer_fields(aggregate, ["aggregate_schema_version", "revision", "last_simulation_time_usec"])
	var optional_records_value: Variant = snapshot_data.get("optional_records", null)
	if optional_records_value is Dictionary:
		for record_id in optional_records_value:
			if optional_records_value[record_id] is Dictionary:
				_normalize_integer_fields(optional_records_value[record_id], ["schema_version", "revision"])
	var region_catalog: Variant = snapshot_data.get("district_region_catalog", null)
	if region_catalog is Dictionary:
		_normalize_integer_fields(region_catalog, ["max_candidate_sites", "max_local_street_segments"])


static func _normalize_chunk_key(value: Variant) -> void:
	if value is Dictionary:
		_normalize_integer_fields(value, ["x", "z"])


static func _normalize_integer_fields(record: Dictionary, field_names: Array) -> void:
	for field in field_names:
		if not record.has(field) or typeof(record[field]) != TYPE_FLOAT:
			continue
		var numeric_value: float = float(record[field])
		if is_finite(numeric_value) and floor(numeric_value) == numeric_value and numeric_value >= -9223372036854775808.0 and numeric_value < 9223372036854775808.0:
			record[field] = int(numeric_value)

static func _apply_raw_manifest_record_hashes(manifest: Dictionary, snapshot_data: Dictionary, raw_snapshot_text: String) -> bool:
	var entries: Variant = manifest.get("records", null)
	if not (entries is Array):
		return false
	for entry in entries:
		if not (entry is Dictionary):
			return false
		var record_type: String = str(entry.get("record_type", ""))
		var stable_key: String = str(entry.get("stable_key", ""))
		if record_type == "macro_snapshot" or record_type == "metadata":
			continue
		var raw_record: String = _raw_manifest_record_value(record_type, stable_key, snapshot_data, raw_snapshot_text)
		if raw_record.is_empty():
			return false
		var bytes: PackedByteArray = raw_record.to_utf8_buffer()
		entry["byte_length"] = bytes.size()
		entry["record_hash"] = _sha256_hex(bytes)
	var root_payload: Dictionary = {"header": manifest.get("header", {}), "records": entries}
	manifest["manifest_root"] = _sha256_hex(_canonical_json(root_payload).to_utf8_buffer())
	return not str(manifest["manifest_root"]).is_empty()


static func _raw_manifest_record_value(record_type: String, stable_key: String, snapshot_data: Dictionary, raw_snapshot_text: String) -> String:
	var raw_collection: String = P2RawJson.object_member(raw_snapshot_text, record_type)
	match record_type:
		"district_region_catalog", "event_queue":
			return raw_collection
		"entity_registry", "optional_records":
			if stable_key == "$collection":
				return raw_collection
			return P2RawJson.object_member(raw_collection, stable_key)
		"chunk_descriptors", "chunk_deltas", "region_aggregates":
			if stable_key == "$collection":
				return raw_collection
			var raw_items: Array = P2RawJson.array_items(raw_collection)
			for raw_item in raw_items:
				var item: Variant = JSON.parse_string(str(raw_item))
				if not (item is Dictionary):
					return ""
				var item_key: String = ""
				if record_type == "region_aggregates":
					item_key = _canonical_json([str(item.get("domain_namespace", "")), str(item.get("region_id", ""))])
					if item_key != stable_key:
						item_key = _canonical_json(item.get("district_id", {}))
				else:
					item_key = P2RawJson.object_member(str(raw_item), "chunk_key")
				if item_key == stable_key:
					return str(raw_item)
			return ""
		_:
			return ""


static func _build_record_manifest(snapshot_data: Dictionary, legacy_manifest_v1: bool = false) -> Dictionary:
	var entries: Array = []
	var macro_envelope: Variant = JSON.parse_string(str(snapshot_data.get("macro_snapshot", "")))
	_append_manifest_entry(entries, "macro_snapshot", "macro", int(macro_envelope.get("macro_schema_version", 0)) if macro_envelope is Dictionary else 0, int(snapshot_data.get("world_revision", 0)), snapshot_data.get("macro_snapshot", ""))
	_append_manifest_entry(entries, "district_region_catalog", "region_catalog", 1, int(snapshot_data.get("world_revision", 0)), snapshot_data.get("district_region_catalog", {}))
	_append_array_manifest_entries(entries, "chunk_descriptors", snapshot_data.get("chunk_descriptors", []), "chunk_key", "descriptor_schema_version", int(snapshot_data.get("world_revision", 0)))
	_append_array_manifest_entries(entries, "chunk_deltas", snapshot_data.get("chunk_deltas", []), "chunk_key", "delta_schema_version", int(snapshot_data.get("world_revision", 0)))
	_append_dictionary_manifest_entries(entries, "entity_registry", snapshot_data.get("entity_registry", {}), "entity_schema_version", int(snapshot_data.get("world_revision", 0)))
	var event_queue_value: Variant = snapshot_data.get("event_queue", {})
	var event_queue: Dictionary = event_queue_value if event_queue_value is Dictionary else {}
	_append_manifest_entry(entries, "event_queue", "event_queue", int(event_queue.get("envelope_schema_version", 1)), int(snapshot_data.get("world_revision", 0)), event_queue)
	if legacy_manifest_v1:
		_append_array_manifest_entries(entries, "region_aggregates", snapshot_data.get("region_aggregates", []), "district_id", "aggregate_schema_version", int(snapshot_data.get("world_revision", 0)))
	else:
		_append_region_aggregate_manifest_entries(entries, snapshot_data.get("region_aggregates", []), int(snapshot_data.get("world_revision", 0)))
	_append_dictionary_manifest_entries(entries, "optional_records", snapshot_data.get("optional_records", {}), "schema_version", int(snapshot_data.get("world_revision", 0)))
	var metadata := {
		"snapshot_schema_version": int(snapshot_data.get("snapshot_schema_version", SNAPSHOT_SCHEMA_VERSION)),
		"world_id": str(snapshot_data.get("world_id", "")),
		"snapshot_revision": int(snapshot_data.get("snapshot_revision", 0)),
		"world_revision": int(snapshot_data.get("world_revision", 0)),
		"macro_model_hash": str(macro_envelope.get("canonical_model_hash", "")) if macro_envelope is Dictionary else ""
	}
	_append_manifest_entry(entries, "metadata", "world", SNAPSHOT_SCHEMA_VERSION, int(snapshot_data.get("world_revision", 0)), metadata)
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if str(a["record_type"]) == str(b["record_type"]):
			return str(a["stable_key"]) < str(b["stable_key"])
		return str(a["record_type"]) < str(b["record_type"])
	)
	var header := {
		"manifest_schema_version": 1 if legacy_manifest_v1 else RECORD_MANIFEST_SCHEMA_VERSION,
		"world_id": str(snapshot_data.get("world_id", "")),
		"snapshot_revision": int(snapshot_data.get("snapshot_revision", 0)),
		"world_revision": int(snapshot_data.get("world_revision", 0)),
		"required_record_types": ["chunk_deltas", "chunk_descriptors", "district_region_catalog", "entity_registry", "event_queue", "macro_snapshot", "metadata", "region_aggregates"],
		"record_count": entries.size()
	}
	var root_payload := {"header": header, "records": entries}
	return {"header": header, "records": entries, "manifest_root": _sha256_hex(_canonical_json(root_payload).to_utf8_buffer())}


static func _append_dictionary_manifest_entries(
	entries: Array, record_type: String, records: Variant, schema_field: String, default_revision: int
) -> void:
	if not (records is Dictionary):
		_append_manifest_entry(entries, record_type, "$collection", 1, default_revision, records)
		return
	var keys: Array = records.keys()
	keys.sort()
	if keys.is_empty():
		_append_manifest_entry(entries, record_type, "$collection", 1, default_revision, {})
		return
	for stable_key in keys:
		var record: Variant = records[stable_key]
		var schema_version: int = int(record.get(schema_field, 1)) if record is Dictionary else 1
		var revision: int = int(record.get("revision", record.get("state_revision", default_revision))) if record is Dictionary else default_revision
		_append_manifest_entry(entries, record_type, str(stable_key), schema_version, revision, record)




static func _append_array_manifest_entries(
	entries: Array, record_type: String, records: Variant,
	key_field: String, schema_field: String, default_revision: int
) -> void:
	if not (records is Array):
		_append_manifest_entry(entries, record_type, "$collection", 1, default_revision, records)
		return
	if records.is_empty():
		_append_manifest_entry(entries, record_type, "$collection", 1, default_revision, [])
		return
	for record in records:
		if not (record is Dictionary):
			_append_manifest_entry(entries, record_type, "$collection", 1, default_revision, records)
			return
		var stable_key: String = _canonical_json(record.get(key_field, {}))
		var schema_version: int = int(record.get(schema_field, 1))
		var revision: int = int(record.get("revision", record.get("state_revision", default_revision)))
		_append_manifest_entry(entries, record_type, stable_key, schema_version, revision, record)


static func _append_region_aggregate_manifest_entries(
	entries: Array, records: Variant, default_revision: int
) -> void:
	if not (records is Array):
		_append_manifest_entry(entries, "region_aggregates", "$collection", 1, default_revision, records)
		return
	if records.is_empty():
		_append_manifest_entry(entries, "region_aggregates", "$collection", 1, default_revision, [])
		return
	for record in records:
		if not (record is Dictionary):
			_append_manifest_entry(entries, "region_aggregates", "$collection", 1, default_revision, records)
			return
		var stable_key: String = _canonical_json([
			str(record.get("domain_namespace", "")), str(record.get("region_id", ""))
		])
		var schema_version: int = int(record.get("aggregate_schema_version", 1))
		var revision: int = int(record.get("revision", default_revision))
		_append_manifest_entry(entries, "region_aggregates", stable_key, schema_version, revision, record)


static func _append_manifest_entry(
	entries: Array, record_type: String, stable_key: String,
	schema_version: int, revision: int, record_value: Variant
) -> void:
	var record_bytes: PackedByteArray = _canonical_json(record_value).to_utf8_buffer()
	entries.append({
		"record_type": record_type,
		"stable_key": stable_key,
		"schema_version": schema_version,
		"byte_length": record_bytes.size(),
		"revision": revision,
		"record_hash": _sha256_hex(record_bytes)
	})



static func _migrate_region_catalog(catalog: Dictionary) -> Dictionary:
	var version: String = str(catalog.get("catalog_version", ""))
	if version == "district_regions_v2":
		return catalog.duplicate(true)
	if version != "district_regions_v1":
		return {}
	var migrated: Dictionary = catalog.duplicate(true)
	migrated["catalog_version"] = "district_regions_v2"
	migrated["max_candidate_sites"] = maxi(int(migrated.get("max_candidate_sites", 0)), 2048)
	migrated["parcel_frontage_width"] = 10.0
	migrated["parcel_depth"] = 8.0
	migrated["local_street_spacing"] = 36.0
	migrated["local_street_length"] = 24.0
	migrated["local_road_width"] = 3.5
	migrated["max_local_street_segments"] = 512
	migrated.erase("canonical_catalog_hash")
	migrated["canonical_catalog_hash"] = _sha256_hex(_canonical_json(migrated).to_utf8_buffer())
	return migrated


static func _validate_region_catalog_envelope(catalog: Dictionary, macro: Dictionary) -> bool:
	if str(catalog.get("content_catalog_version", "")) != str(macro.get("content_catalog_version", "")):
		return false
	var expected_ids: Array = []
	for district in macro.get("districts", []):
		expected_ids.append(str(district.get("district_id", "")))
	expected_ids.sort()
	var regions: Variant = catalog.get("regions", null)
	if not (regions is Array):
		return false
	var actual_ids: Array = []
	for region in regions:
		if not (region is Dictionary):
			return false
		actual_ids.append(str(region.get("district_id", "")))
	actual_ids.sort()
	if actual_ids != expected_ids:
		return false
	var base: Dictionary = catalog.duplicate(true)
	var digest: String = str(base.get("canonical_catalog_hash", ""))
	base.erase("canonical_catalog_hash")
	var catalog_version: String = str(catalog.get("catalog_version", ""))
	if catalog_version == "district_regions_v2":
		for field in ["parcel_frontage_width", "parcel_depth", "local_street_spacing", "local_street_length", "local_road_width"]:
			var raw_value: Variant = catalog.get(field, null)
			if typeof(raw_value) != TYPE_INT and typeof(raw_value) != TYPE_FLOAT:
				return false
			var value: float = float(raw_value)
			if not is_finite(value) or value <= 0.0:
				return false
		if int(catalog.get("max_candidate_sites", 0)) <= 0 or int(catalog.get("max_local_street_segments", 0)) <= 0:
			return false
	elif catalog_version != "district_regions_v1":
		return false
	return digest.length() == 64 and _sha256_hex(_canonical_json(base).to_utf8_buffer()) == digest


static func _failure(code: String, refs: Array = []) -> Dictionary:
	return {"ok": false, "error": code, "refs": refs}
