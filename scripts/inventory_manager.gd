extends Node
## Small validated inventory for the offline MVP.

signal inventory_changed

const MAX_STACK: int = 99
const ALLOWED_ITEMS: Array[String] = ["food", "water", "scrap", "general_medicine", "zombie_antibiotic"]
var items: Dictionary = {}


func add_item(item_id: StringName, quantity: int = 1) -> int:
	var key: String = String(item_id)
	if key not in ALLOWED_ITEMS or quantity <= 0:
		return 0
	var current: int = int(items.get(key, 0))
	var added: int = mini(quantity, MAX_STACK - current)
	if added <= 0:
		return 0
	items[key] = current + added
	WorldSessionCoordinator.dispatch_signal(self, &"inventory_changed", [])
	return added


func remove_item(item_id: StringName, quantity: int = 1) -> bool:
	var key: String = String(item_id)
	if key not in ALLOWED_ITEMS or quantity <= 0:
		return false
	var current: int = int(items.get(key, 0))
	if current < quantity:
		return false
	var remaining: int = current - quantity
	if remaining == 0:
		items.erase(key)
	else:
		items[key] = remaining
	WorldSessionCoordinator.dispatch_signal(self, &"inventory_changed", [])
	return true


func get_count(item_id: StringName) -> int:
	return int(items.get(String(item_id), 0))


func clear() -> void:
	items.clear()
	WorldSessionCoordinator.dispatch_signal(self, &"inventory_changed", [])


func snapshot() -> Dictionary:
	return items.duplicate(true)


func is_valid_snapshot(data: Variant) -> bool:
	if not (data is Dictionary):
		return false
	for key in data.keys():
		if String(key) not in ALLOWED_ITEMS:
			return false
		var value: Variant = data[key]
		if typeof(value) != TYPE_INT or int(value) < 0 or int(value) > MAX_STACK:
			return false
	return true


func prepare_restore(data: Variant) -> Dictionary:
	if not is_valid_snapshot(data):
		return {}
	return {"participant": "inventory_manager", "snapshot": data.duplicate(true)}


func commit_prepared_restore(prepared: Variant) -> bool:
	if not (prepared is Dictionary) or str(prepared.get("participant", "")) != "inventory_manager":
		return false
	var candidate: Variant = prepared.get("snapshot", null)
	if not is_valid_snapshot(candidate):
		return false
	return restore_snapshot(candidate)


func restore_snapshot(data: Variant) -> bool:
	if not is_valid_snapshot(data):
		return false
	var restored: Dictionary = {}
	for key in data.keys():
		var amount: int = int(data[key])
		if amount > 0:
			restored[String(key)] = amount
	items = restored
	WorldSessionCoordinator.dispatch_signal(self, &"inventory_changed", [])
	return true
