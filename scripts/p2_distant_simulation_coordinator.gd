class_name P2DistantSimulationCoordinator
extends RefCounted
## Deterministic bounded event dispatch. Domain handlers return candidate aggregates; P2 owns no gameplay formulas.

var world_store: P2WorldPersistence
var adapters: Dictionary = {}


func _init(store: P2WorldPersistence = null) -> void:
	world_store = store


func register_adapter(consumer_id: String, handler: Callable) -> bool:
	if consumer_id.is_empty() or not handler.is_valid():
		return false
	adapters[consumer_id] = handler
	return true


func unregister_adapter(consumer_id: String) -> bool:
	if not adapters.has(consumer_id):
		return false
	adapters.erase(consumer_id)
	return true


func process_due_events(simulation_time_usec: int, max_events: int) -> Dictionary:
	if world_store == null or simulation_time_usec < 0 or max_events < 0:
		return _failure("INVALID_DISTANT_SIMULATION_BUDGET")
	var pending: Array = world_store.event_queue.due_batch(simulation_time_usec)
	pending.append_array(world_store.event_queue.pending_redelivery_batch())
	pending.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["due_at_sim_usec"]) != int(b["due_at_sim_usec"]):
			return int(a["due_at_sim_usec"]) < int(b["due_at_sim_usec"])
		return str(a["event_id"]) < str(b["event_id"])
	)
	var deferred: Array = []
	for index in range(min(max_events, pending.size()), pending.size()):
		deferred.append(str(pending[index]["event_id"]))
	var processed: Array = []
	var quarantined: Array = []
	var errors: Array = []
	for index in range(min(max_events, pending.size())):
		var event: Dictionary = pending[index]
		var event_id: String = str(event["event_id"])
		var consumer_id: String = str(event["consumer_id"])
		if not adapters.has(consumer_id):
			if world_store.quarantine_event(event_id, "UNKNOWN_REQUIRED_ADAPTER"):
				quarantined.append(event_id)
			else:
				errors.append({"event_id": event_id, "error_code": "QUARANTINE_FAILED"})
			continue
		var dispatch: Dictionary = world_store.mark_event_dispatched(event_id)
		if not dispatch.get("ok", false):
			errors.append({"event_id": event_id, "error_code": str(dispatch.get("error", "DISPATCH_FAILED"))})
			continue
		var handler: Callable = adapters[consumer_id]
		if not handler.is_valid():
			errors.append({"event_id": event_id, "error_code": "INVALID_DOMAIN_ADAPTER"})
			continue
		var response: Variant = handler.call(event.duplicate(true))
		if not (response is Dictionary):
			errors.append({"event_id": event_id, "error_code": "INVALID_ADAPTER_RESPONSE"})
			continue
		if response.get("permanent_error", false):
			var permanent_code: String = str(response.get("error_code", "DOMAIN_EVENT_REJECTED"))
			if world_store.quarantine_event(event_id, permanent_code):
				quarantined.append(event_id)
			else:
				errors.append({"event_id": event_id, "error_code": "QUARANTINE_FAILED"})
			continue
		if not response.get("ok", false):
			errors.append({"event_id": event_id, "error_code": str(response.get("error_code", "ADAPTER_RETRY_REQUIRED"))})
			continue
		if not (response.get("aggregate", null) is Dictionary) or typeof(response.get("expected_revision", null)) != TYPE_INT or typeof(response.get("resolution_id", null)) != TYPE_STRING:
			errors.append({"event_id": event_id, "error_code": "INVALID_ADAPTER_COMMIT_RESULT"})
			continue
		var committed: Dictionary = world_store.commit_region_aggregate_and_receipt(
			response["aggregate"], int(response["expected_revision"]), consumer_id,
			event_id, str(response["resolution_id"])
		)
		if not committed.get("ok", false):
			errors.append({"event_id": event_id, "error_code": str(committed.get("error", "AGGREGATE_EVENT_COMMIT_FAILED"))})
			continue
		processed.append(event_id)
	return {"ok": true, "processed": processed, "deferred": deferred, "quarantined": quarantined, "errors": errors}


static func _failure(code: String) -> Dictionary:
	return {"ok": false, "error": code, "processed": [], "deferred": [], "quarantined": [], "errors": []}
