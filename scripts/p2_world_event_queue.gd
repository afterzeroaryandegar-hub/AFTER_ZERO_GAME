class_name P2WorldEventQueue
extends RefCounted
## Generic, data-only, at-least-once world event transport.
## Consumer domain mutation and inbox receipt atomicity remain the adapter's responsibility.

const ENVELOPE_SCHEMA_VERSION: int = 1
const NAMESPACES: Array[String] = ["p2.world", "p3.zombie_ecology", "p4.community"]
const STATUSES: Array[String] = ["scheduled", "dispatched", "resolved", "cancelled", "quarantined"]

var events: Dictionary = {}
var inbox_receipts: Dictionary = {}


static func validate_event(event: Dictionary) -> Dictionary:
	var required := [
		"event_id", "event_type_namespace", "event_type_id", "event_schema_version",
		"envelope_schema_version", "producer_id", "consumer_id", "created_at_sim_usec",
		"due_at_sim_usec", "scope", "payload", "status", "attempt_count"
	]
	for field in required:
		if not event.has(field):
			return _failure("EVENT_FIELD_MISSING", [field])
	for field in ["event_id", "event_type_id", "producer_id", "consumer_id"]:
		if typeof(event[field]) != TYPE_STRING or str(event[field]).is_empty():
			return _failure("INVALID_EVENT_IDENTITY", [field])
	if typeof(event["event_type_namespace"]) != TYPE_STRING or not NAMESPACES.has(str(event["event_type_namespace"])):
		return _failure("UNKNOWN_EVENT_NAMESPACE")
	if typeof(event["event_schema_version"]) != TYPE_INT or int(event["event_schema_version"]) <= 0:
		return _failure("INVALID_EVENT_SCHEMA_VERSION")
	if typeof(event["envelope_schema_version"]) != TYPE_INT or int(event["envelope_schema_version"]) != ENVELOPE_SCHEMA_VERSION:
		return _failure("UNSUPPORTED_EVENT_ENVELOPE_VERSION")
	if typeof(event["created_at_sim_usec"]) != TYPE_INT or typeof(event["due_at_sim_usec"]) != TYPE_INT:
		return _failure("INVALID_EVENT_TIME")
	if int(event["created_at_sim_usec"]) < 0 or int(event["due_at_sim_usec"]) < int(event["created_at_sim_usec"]):
		return _failure("INVALID_EVENT_TIME")
	if not (event["scope"] is Dictionary) or event["scope"].is_empty():
		return _failure("INVALID_EVENT_SCOPE")
	if typeof(event["status"]) != TYPE_STRING or not STATUSES.has(str(event["status"])):
		return _failure("INVALID_EVENT_STATUS")
	if typeof(event["attempt_count"]) != TYPE_INT or int(event["attempt_count"]) < 0:
		return _failure("INVALID_EVENT_ATTEMPT_COUNT")
	if event.has("resolution_id") and (typeof(event["resolution_id"]) != TYPE_STRING or str(event["resolution_id"]).is_empty()):
		return _failure("INVALID_EVENT_RESOLUTION_ID")
	if str(event["status"]) == "resolved" and not event.has("resolution_id"):
		return _failure("RESOLVED_EVENT_MISSING_RESOLUTION_ID")
	if event.has("causation_id") and typeof(event["causation_id"]) != TYPE_STRING:
		return _failure("INVALID_EVENT_CAUSATION_ID")
	if event.has("correlation_id") and typeof(event["correlation_id"]) != TYPE_STRING:
		return _failure("INVALID_EVENT_CORRELATION_ID")
	if event.has("last_error_code") and typeof(event["last_error_code"]) != TYPE_STRING:
		return _failure("INVALID_EVENT_ERROR_CODE")
	if _canonical_json(event).is_empty():
		return _failure("NONCANONICAL_EVENT_PAYLOAD")
	return {"ok": true, "error": "", "refs": []}


func schedule(event: Dictionary) -> Dictionary:
	var candidate: Dictionary = event.duplicate(true)
	var validation: Dictionary = validate_event(candidate)
	if not validation.get("ok", false):
		return validation
	if str(candidate["status"]) != "scheduled" or int(candidate["attempt_count"]) != 0:
		return _failure("NEW_EVENT_MUST_BE_SCHEDULED")
	var event_id: String = str(candidate["event_id"])
	if events.has(event_id):
		if _immutable_event_hash(events[event_id]) == _immutable_event_hash(candidate):
			return {"ok": true, "created": false, "event": events[event_id].duplicate(true)}
		return _failure("EVENT_ID_CONTENT_CONFLICT", [event_id])
	events[event_id] = candidate
	return {"ok": true, "created": true, "event": candidate.duplicate(true)}


func due_batch(simulation_time_usec: int) -> Array:
	if simulation_time_usec < 0:
		return []
	var result: Array = []
	for event_id in events:
		var event: Dictionary = events[event_id]
		if str(event["status"]) == "scheduled" and int(event["due_at_sim_usec"]) <= simulation_time_usec:
			result.append(event.duplicate(true))
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a["event_id"]) < str(b["event_id"])
	)
	return result


func pending_redelivery_batch() -> Array:
	var result: Array = []
	for event_id in events:
		var event: Dictionary = events[event_id]
		if str(event["status"]) == "dispatched":
			var receipt_key: String = _receipt_key(str(event["consumer_id"]), str(event_id))
			if not inbox_receipts.has(receipt_key):
				result.append(event.duplicate(true))
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["due_at_sim_usec"]) != int(b["due_at_sim_usec"]):
			return int(a["due_at_sim_usec"]) < int(b["due_at_sim_usec"])
		return str(a["event_id"]) < str(b["event_id"])
	)
	return result


func mark_dispatched(event_id: String) -> Dictionary:
	if not events.has(event_id):
		return _failure("UNKNOWN_EVENT")
	var event: Dictionary = events[event_id]
	var receipt_key: String = _receipt_key(str(event["consumer_id"]), event_id)
	if str(event["status"]) == "scheduled":
		event["status"] = "dispatched"
	elif str(event["status"]) != "dispatched" or inbox_receipts.has(receipt_key):
		return _failure("EVENT_NOT_DISPATCHABLE")
	event["attempt_count"] = int(event["attempt_count"]) + 1
	return {"ok": true, "event": event.duplicate(true)}


## Call only after the domain adapter atomically commits its effect and inbox receipt.
func record_inbox_receipt(consumer_id: String, event_id: String, resolution_id: String, result_hash: String) -> Dictionary:
	if consumer_id.is_empty() or event_id.is_empty() or resolution_id.is_empty() or not _is_lowercase_hex_digest(result_hash):
		return _failure("INVALID_INBOX_RECEIPT")
	if not events.has(event_id) or str(events[event_id]["consumer_id"]) != consumer_id:
		return _failure("INBOX_EVENT_CONSUMER_MISMATCH")
	var key: String = _receipt_key(consumer_id, event_id)
	var receipt := {
		"consumer_id": consumer_id,
		"event_id": event_id,
		"resolution_id": resolution_id,
		"result_hash": result_hash
	}
	if inbox_receipts.has(key):
		if _canonical_json(inbox_receipts[key]) == _canonical_json(receipt):
			return {"ok": true, "duplicate": true, "receipt": inbox_receipts[key].duplicate(true)}
		return _failure("INBOX_RECEIPT_CONFLICT", [event_id])
	if str(events[event_id]["status"]) != "dispatched":
		return _failure("INBOX_EVENT_CONSUMER_MISMATCH")
	inbox_receipts[key] = receipt
	return {"ok": true, "duplicate": false, "receipt": receipt.duplicate(true)}


func acknowledge_resolution(event_id: String) -> Dictionary:
	if not events.has(event_id):
		return _failure("UNKNOWN_EVENT")
	var event: Dictionary = events[event_id]
	var key: String = _receipt_key(str(event["consumer_id"]), event_id)
	if str(event["status"]) != "dispatched" or not inbox_receipts.has(key):
		return _failure("DURABLE_INBOX_RECEIPT_REQUIRED")
	event["status"] = "resolved"
	event["resolution_id"] = str(inbox_receipts[key]["resolution_id"])
	return {"ok": true, "event": event.duplicate(true)}


func cancel_before_dispatch(event_id: String) -> bool:
	if not events.has(event_id) or str(events[event_id]["status"]) != "scheduled":
		return false
	events[event_id]["status"] = "cancelled"
	return true


func quarantine(event_id: String, error_code: String) -> bool:
	if not events.has(event_id) or error_code.is_empty():
		return false
	if str(events[event_id]["status"]) in ["resolved", "cancelled"]:
		return false
	if inbox_receipts.has(_receipt_key(str(events[event_id]["consumer_id"]), event_id)):
		return false
	events[event_id]["status"] = "quarantined"
	events[event_id]["last_error_code"] = error_code
	return true


func snapshot() -> Dictionary:
	var event_records: Array = []
	for event_id in events:
		var event: Variant = events[event_id]
		if typeof(event_id) != TYPE_STRING or not (event is Dictionary) or str(event.get("event_id", "")) != str(event_id) or not validate_event(event).get("ok", false):
			return {}
		event_records.append(event.duplicate(true))
	event_records.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a["event_id"]) < str(b["event_id"])
	)
	var receipt_records: Array = []
	for key in inbox_receipts:
		var receipt: Variant = inbox_receipts[key]
		if not (receipt is Dictionary):
			return {}
		for field in ["consumer_id", "event_id", "resolution_id", "result_hash"]:
			if typeof(receipt.get(field, null)) != TYPE_STRING or str(receipt[field]).is_empty():
				return {}
		var consumer_id: String = str(receipt["consumer_id"])
		var event_id: String = str(receipt["event_id"])
		if not _is_lowercase_hex_digest(str(receipt["result_hash"])) or str(key) != _receipt_key(consumer_id, event_id):
			return {}
		receipt_records.append(receipt.duplicate(true))
	receipt_records.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if str(a["consumer_id"]) != str(b["consumer_id"]):
			return str(a["consumer_id"]) < str(b["consumer_id"])
		return str(a["event_id"]) < str(b["event_id"])
	)
	var prior_receipt_consumer: String = ""
	var prior_receipt_event: String = ""
	for receipt in receipt_records:
		var event_id: String = str(receipt["event_id"])
		var consumer_id: String = str(receipt["consumer_id"])
		if not prior_receipt_consumer.is_empty() and (consumer_id < prior_receipt_consumer or (consumer_id == prior_receipt_consumer and event_id <= prior_receipt_event)):
			return {}
		prior_receipt_consumer = consumer_id
		prior_receipt_event = event_id
		if not events.has(event_id) or str(events[event_id].get("consumer_id", "")) != consumer_id or str(events[event_id].get("status", "")) not in ["dispatched", "resolved"]:
			return {}
		if str(events[event_id].get("status", "")) == "resolved" and str(events[event_id].get("resolution_id", "")) != str(receipt.get("resolution_id", "")):
			return {}
	for event_id in events:
		var event: Dictionary = events[event_id]
		var key: String = _receipt_key(str(event["consumer_id"]), str(event_id))
		if str(event["status"]) == "resolved" and not inbox_receipts.has(key):
			return {}
	return {"envelope_schema_version": ENVELOPE_SCHEMA_VERSION, "events": event_records, "inbox_receipts": receipt_records}


static func restore_snapshot(snapshot_data: Dictionary) -> Dictionary:
	if typeof(snapshot_data.get("envelope_schema_version", null)) != TYPE_INT or int(snapshot_data["envelope_schema_version"]) != ENVELOPE_SCHEMA_VERSION:
		return _failure("UNSUPPORTED_EVENT_QUEUE_SNAPSHOT")
	var event_records: Variant = snapshot_data.get("events", null)
	var receipt_records: Variant = snapshot_data.get("inbox_receipts", null)
	if not (event_records is Array) or not (receipt_records is Array):
		return _failure("INVALID_EVENT_QUEUE_SNAPSHOT")
	var queue := P2WorldEventQueue.new()
	var prior_event_id: String = ""
	for event in event_records:
		if not (event is Dictionary) or not validate_event(event).get("ok", false):
			return _failure("INVALID_STORED_EVENT")
		var event_id: String = str(event["event_id"])
		if not prior_event_id.is_empty() and event_id <= prior_event_id:
			return _failure("NONCANONICAL_EVENT_ORDER")
		prior_event_id = event_id
		queue.events[event_id] = event.duplicate(true)
	var prior_receipt_consumer: String = ""
	var prior_receipt_event: String = ""
	for receipt in receipt_records:
		if not (receipt is Dictionary):
			return _failure("INVALID_STORED_INBOX_RECEIPT")
		if typeof(receipt.get("consumer_id", null)) != TYPE_STRING or typeof(receipt.get("event_id", null)) != TYPE_STRING or typeof(receipt.get("resolution_id", null)) != TYPE_STRING or typeof(receipt.get("result_hash", null)) != TYPE_STRING:
			return _failure("INVALID_STORED_INBOX_RECEIPT")
		var consumer_id: String = str(receipt["consumer_id"])
		var event_id: String = str(receipt["event_id"])
		var resolution_id: String = str(receipt["resolution_id"])
		var result_hash: String = str(receipt["result_hash"])
		if consumer_id.is_empty() or event_id.is_empty() or resolution_id.is_empty() or not _is_lowercase_hex_digest(result_hash) or not queue.events.has(event_id) or str(queue.events[event_id]["consumer_id"]) != consumer_id:
			return _failure("INVALID_STORED_INBOX_RECEIPT")
		var key: String = _receipt_key(consumer_id, event_id)
		if not prior_receipt_consumer.is_empty() and (consumer_id < prior_receipt_consumer or (consumer_id == prior_receipt_consumer and event_id <= prior_receipt_event)):
			return _failure("NONCANONICAL_INBOX_ORDER")
		prior_receipt_consumer = consumer_id
		prior_receipt_event = event_id
		if str(queue.events[event_id]["status"]) not in ["dispatched", "resolved"] or (str(queue.events[event_id]["status"]) == "resolved" and str(queue.events[event_id].get("resolution_id", "")) != resolution_id):
			return _failure("INBOX_EVENT_STATE_MISMATCH")
		queue.inbox_receipts[key] = receipt.duplicate(true)
	for event_id in queue.events:
		var event: Dictionary = queue.events[event_id]
		var receipt_key: String = _receipt_key(str(event["consumer_id"]), str(event_id))
		if str(event["status"]) == "resolved" and not queue.inbox_receipts.has(receipt_key):
			return _failure("RESOLVED_EVENT_MISSING_INBOX_RECEIPT")
	return {"ok": true, "queue": queue}


static func _immutable_event_hash(event: Dictionary) -> String:
	var immutable: Dictionary = event.duplicate(true)
	for field in ["status", "attempt_count", "resolution_id", "last_error_code"]:
		immutable.erase(field)
	return _sha256_hex(_canonical_json(immutable).to_utf8_buffer())


static func _receipt_key(consumer_id: String, event_id: String) -> String:
	return _canonical_json([consumer_id, event_id])


static func _is_lowercase_hex_digest(value: String) -> bool:
	if value.length() != 64:
		return false
	for character in value:
		if not ("0123456789abcdef".contains(character)):
			return false
	return true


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
