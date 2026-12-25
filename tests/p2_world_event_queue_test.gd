extends SceneTree
class_name P2WorldEventQueueTestLoop
## GDScript fixtures for generic P2 event envelope, ordering and replay protection.

var checks: int = 0
var failures: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _event(event_id: String, due_at: int = 10) -> Dictionary:
	return {
		"event_id": event_id,
		"event_type_namespace": "p2.world",
		"event_type_id": "world.maintenance",
		"event_schema_version": 1,
		"envelope_schema_version": P2WorldEventQueue.ENVELOPE_SCHEMA_VERSION,
		"producer_id": "p2.scheduler",
		"consumer_id": "p2.world.adapter",
		"created_at_sim_usec": 0,
		"due_at_sim_usec": due_at,
		"scope": {"kind": "world", "world_id": "fixture-world"},
		"payload": {"operation": "fixture"},
		"status": "scheduled",
		"attempt_count": 0
	}


func _run() -> void:
	var queue := P2WorldEventQueue.new()
	_check(P2WorldEventQueue.validate_event(_event("event-a")).get("ok", false), "Valid generic event envelope is accepted")
	var bad_namespace := _event("bad-namespace")
	bad_namespace["event_type_namespace"] = "p9.unknown"
	_check(not P2WorldEventQueue.validate_event(bad_namespace).get("ok", true), "Unknown event namespace fails closed")
	var bad_version := _event("bad-version")
	bad_version["envelope_schema_version"] = 99
	_check(not P2WorldEventQueue.validate_event(bad_version).get("ok", true), "Unknown envelope schema fails closed")
	var bad_time := _event("bad-time")
	bad_time["due_at_sim_usec"] = -1
	_check(not P2WorldEventQueue.validate_event(bad_time).get("ok", true), "Negative simulation time fails closed")
	var nonfinite_payload := _event("nonfinite")
	nonfinite_payload["payload"] = {"bad": INF}
	_check(not P2WorldEventQueue.validate_event(nonfinite_payload).get("ok", true), "Non-finite payload data fails closed")

	_check(queue.schedule(_event("event-z")).get("created", false), "First event submission is recorded")
	_check(not queue.schedule(_event("event-z")).get("created", true), "Identical duplicate event submission is idempotent")
	var conflict := _event("event-z")
	conflict["payload"] = {"operation": "different"}
	_check(not queue.schedule(conflict).get("ok", true), "Conflicting duplicate event identity is rejected")
	queue.schedule(_event("event-b"))
	queue.schedule(_event("event-a"))
	var due: Array = queue.due_batch(10)
	_check(due.size() == 3 and due[0]["event_id"] == "event-a" and due[1]["event_id"] == "event-b" and due[2]["event_id"] == "event-z", "Due batch is stable by event ID at equal simulation time")
	_check(queue.due_batch(9).is_empty(), "Events are not due before authoritative simulation time")

	_check(queue.mark_dispatched("event-b").get("ok", false), "Scheduled event transitions to dispatched")
	_check(queue.pending_redelivery_batch().size() == 1 and queue.pending_redelivery_batch()[0]["event_id"] == "event-b", "Unacknowledged dispatch is eligible for redelivery")
	_check(queue.mark_dispatched("event-b").get("event", {}).get("attempt_count", 0) == 2, "Redelivery increments diagnostic attempts without changing event identity")
	_check(not queue.cancel_before_dispatch("event-b"), "Dispatched event cannot be cancelled by pre-dispatch cancellation")
	var receipt := queue.record_inbox_receipt("p2.world.adapter", "event-b", "resolution-b", "a".repeat(64))
	_check(receipt.get("ok", false) and not receipt.get("duplicate", true), "Consumer inbox receipt is recorded")
	_check(queue.record_inbox_receipt("p2.world.adapter", "event-b", "resolution-b", "a".repeat(64)).get("duplicate", false), "Identical inbox receipt replay is idempotent")
	_check(not queue.record_inbox_receipt("p2.world.adapter", "event-b", "other-resolution", "b".repeat(64)).get("ok", true), "Conflicting inbox receipt is rejected")
	_check(queue.acknowledge_resolution("event-b").get("ok", false), "P2 acknowledgement requires and consumes durable receipt")
	_check(queue.record_inbox_receipt("p2.world.adapter", "event-b", "resolution-b", "a".repeat(64)).get("duplicate", false), "Resolved event returns its prior inbox receipt on redelivery")
	_check(queue.pending_redelivery_batch().is_empty(), "Resolved event is no longer redelivered")
	_check(not queue.acknowledge_resolution("event-z").get("ok", true), "Event cannot resolve without dispatched state and inbox receipt")

	_check(queue.cancel_before_dispatch("event-a"), "Scheduled event can be cancelled before dispatch")
	_check(not queue.cancel_before_dispatch("event-a"), "Terminal cancellation is not repeated")
	_check(queue.quarantine("event-z", "UNKNOWN_ADAPTER"), "Unsupported event can be quarantined and retained")

	var snapshot_data: Dictionary = queue.snapshot()
	var restored: Dictionary = P2WorldEventQueue.restore_snapshot(snapshot_data)
	_check(restored.get("ok", false), "Event queue snapshot restores with canonical ordering")
	if restored.get("ok", false):
		_check(restored["queue"].snapshot() == snapshot_data, "Event queue snapshot round-trip is byte-structure stable")
	var reordered: Dictionary = snapshot_data.duplicate(true)
	reordered["events"].reverse()
	_check(not P2WorldEventQueue.restore_snapshot(reordered).get("ok", true), "Noncanonical event order is rejected")
	var corrupt_receipt: Dictionary = snapshot_data.duplicate(true)
	corrupt_receipt["inbox_receipts"][0]["result_hash"] = "bad"
	_check(not P2WorldEventQueue.restore_snapshot(corrupt_receipt).get("ok", true), "Corrupt inbox receipt is rejected")

	var malformed_live_event_queue := P2WorldEventQueue.new()
	malformed_live_event_queue.events["broken-index"] = {"payload": "missing event envelope"}
	_check(malformed_live_event_queue.snapshot().is_empty(), "Malformed live event prevents snapshot sorting and serialization")

	var mismatched_event_key_queue := P2WorldEventQueue.new()
	mismatched_event_key_queue.events[1] = _event("1")
	_check(mismatched_event_key_queue.snapshot().is_empty(), "Non-string event index identity fails closed")

	var malformed_live_queue := P2WorldEventQueue.new()
	malformed_live_queue.schedule(_event("malformed-live-receipt"))
	malformed_live_queue.mark_dispatched("malformed-live-receipt")
	malformed_live_queue.record_inbox_receipt("p2.world.adapter", "malformed-live-receipt", "resolution-live", "c".repeat(64))
	var live_receipt_key: String = str(malformed_live_queue.inbox_receipts.keys()[0])
	malformed_live_queue.inbox_receipts[live_receipt_key]["result_hash"] = "bad"
	_check(malformed_live_queue.snapshot().is_empty(), "Malformed live inbox receipt prevents an unrestorable queue snapshot")
	_check(checks >= 20, "Event queue fixture coverage threshold")
	_finish()


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("FAIL: " + label)


func _finish() -> void:
	print("P2WorldEventQueue: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
