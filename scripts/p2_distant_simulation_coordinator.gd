class_name P2DistantSimulationCoordinator
extends RefCounted
## Deterministic bounded event dispatch. Domain handlers return candidate aggregates; P2 owns no gameplay formulas.

var world_store: P2WorldPersistence
var adapters: Dictionary = {}
var catch_up_adapters: Dictionary = {}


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
		var handler: Callable = adapters[consumer_id]
		if not handler.is_valid():
			errors.append({"event_id": event_id, "error_code": "INVALID_DOMAIN_ADAPTER"})
			continue
		var dispatch: Dictionary = world_store.mark_event_dispatched(event_id)
		if not dispatch.get("ok", false):
			errors.append({"event_id": event_id, "error_code": str(dispatch.get("error", "DISPATCH_FAILED"))})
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


func process_due_events_default(simulation_time_usec: int) -> Dictionary:
	return process_due_events(simulation_time_usec, P2DistantSimulationPolicy.MAX_EVENTS_PER_PASS)


func reconcile_region_default(
	domain_namespace: String,
	region_id: String,
	target_simulation_time_usec: int
) -> Dictionary:
	return reconcile_region(
		domain_namespace, region_id, target_simulation_time_usec,
		P2DistantSimulationPolicy.MAX_CATCH_UP_STEPS_PER_PASS
	)


func register_catch_up_adapter(domain_namespace: String, handler: Callable) -> bool:
	if not P2RegionAggregateStore.DOMAIN_NAMESPACES.has(domain_namespace) or not handler.is_valid():
		return false
	catch_up_adapters[domain_namespace] = handler
	return true


func unregister_catch_up_adapter(domain_namespace: String) -> bool:
	if not catch_up_adapters.has(domain_namespace):
		return false
	catch_up_adapters.erase(domain_namespace)
	return true


func reconcile_region(
	domain_namespace: String,
	region_id: String,
	target_simulation_time_usec: int,
	max_steps: int
) -> Dictionary:
	if world_store == null or region_id.is_empty() or target_simulation_time_usec < 0 or max_steps <= 0:
		return _failure("INVALID_DISTANT_CATCH_UP_BUDGET")
	if not catch_up_adapters.has(domain_namespace):
		return _failure("UNKNOWN_CATCH_UP_ADAPTER")
	var current: Dictionary = world_store.get_region_aggregate(domain_namespace, region_id)
	if current.is_empty():
		return _failure("REGION_AGGREGATE_NOT_FOUND")
	var current_time: int = int(current.get("last_simulation_time_usec", -1))
	if current_time < 0 or target_simulation_time_usec < current_time:
		return _failure("DISTANT_CATCH_UP_TIME_REGRESSION")
	if target_simulation_time_usec == current_time:
		return {"ok": true, "committed": false, "deferred": false, "steps_processed": 0, "next_time_usec": current_time}
	var handler: Callable = catch_up_adapters[domain_namespace]
	if not handler.is_valid():
		return _failure("INVALID_CATCH_UP_ADAPTER")
	var response: Variant = handler.call(current.duplicate(true), target_simulation_time_usec, max_steps)
	if not (response is Dictionary) or not response.get("ok", false):
		return _failure(str(response.get("error_code", "CATCH_UP_ADAPTER_RETRY_REQUIRED")) if response is Dictionary else "INVALID_CATCH_UP_ADAPTER_RESPONSE")
	var candidate: Variant = response.get("aggregate", null)
	var steps: Variant = response.get("steps_processed", null)
	var next_time: Variant = response.get("next_time_usec", null)
	if not (candidate is Dictionary) or typeof(steps) != TYPE_INT or typeof(next_time) != TYPE_INT:
		return _failure("INVALID_CATCH_UP_COMMIT_RESULT")
	if int(steps) <= 0 or int(steps) > max_steps or int(next_time) <= current_time or int(next_time) > target_simulation_time_usec:
		return _failure("CATCH_UP_BUDGET_OR_PROGRESS_VIOLATION")
	if str(candidate.get("world_id", "")) != world_store.world_id or str(candidate.get("domain_namespace", "")) != domain_namespace or str(candidate.get("region_id", "")) != region_id:
		return _failure("CATCH_UP_AGGREGATE_IDENTITY_MISMATCH")
	if int(candidate.get("revision", -1)) != int(current.get("revision", 0)) + 1 or int(candidate.get("last_simulation_time_usec", -1)) != int(next_time):
		return _failure("CATCH_UP_AGGREGATE_REVISION_OR_TIME_MISMATCH")
	var candidate_validation: Dictionary = P2RegionAggregateStore.validate_aggregate(candidate, world_store.world_id)
	if not candidate_validation.get("ok", false):
		return _failure("INVALID_CATCH_UP_AGGREGATE: " + str(candidate_validation.get("error", "")))
	var committed: Dictionary = world_store.commit_region_aggregate(candidate, int(current.get("revision", 0)))
	if not committed.get("ok", false):
		return committed
	return {
		"ok": true,
		"committed": true,
		"deferred": int(next_time) < target_simulation_time_usec,
		"steps_processed": int(steps),
		"next_time_usec": int(next_time),
		"aggregate": committed.get("aggregate", candidate)
	}


static func _failure(code: String) -> Dictionary:
	return {"ok": false, "error": code, "processed": [], "deferred": [], "quarantined": [], "errors": []}
