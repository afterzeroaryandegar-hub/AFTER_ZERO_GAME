class_name P2ChunkLifecycleCoordinator
extends RefCounted
## Tokenized, budgeted lifecycle state machine. It owns no Nodes and never mutates SceneTree.

const TRANSITIONS := {
	"UNLOADED": ["QUEUED"],
	"QUEUED": ["GENERATING_DATA", "UNLOADED"],
	"GENERATING_DATA": ["VALIDATING_DATA", "UNLOADED"],
	"VALIDATING_DATA": ["INSTANTIATING", "UNLOADED"],
	"INSTANTIATING": ["APPLYING_PERSISTENT_DELTA", "UNLOADED"],
	"APPLYING_PERSISTENT_DELTA": ["ACTIVE", "UNLOADED"],
	"ACTIVE": ["QUIESCING"],
	"QUIESCING": ["CAPTURING_DELTA"],
	"CAPTURING_DELTA": ["SAVING"],
	"SAVING": ["UNLOADED", "ACTIVE"]
}

var _next_token: int = 1
var _entries: Dictionary = {}


func request_load(key: Dictionary) -> int:
	if not _valid_key(key):
		return -1
	var identity: String = _key_string(key)
	if _entries.has(identity) and str(_entries[identity]["state"]) != "UNLOADED":
		return int(_entries[identity]["token"])
	var token: int = _next_token
	_next_token += 1
	_entries[identity] = {"key": key.duplicate(true), "state": "QUEUED", "token": token}
	return token


func transition(key: Dictionary, token: int, next_state: String) -> bool:
	if not _valid_key(key):
		return false
	var identity: String = _key_string(key)
	if not _entries.has(identity):
		return false
	var entry: Dictionary = _entries[identity]
	if int(entry["token"]) != token:
		return false
	var allowed: Array = TRANSITIONS.get(str(entry["state"]), [])
	if not allowed.has(next_state):
		return false
	entry["state"] = next_state
	return true


func cancel_load(key: Dictionary, token: int) -> bool:
	if not _valid_key(key):
		return false
	var identity: String = _key_string(key)
	if not _entries.has(identity):
		return false
	var entry: Dictionary = _entries[identity]
	if int(entry["token"]) != token:
		return false
	if str(entry["state"]) in ["ACTIVE", "QUIESCING", "CAPTURING_DELTA", "SAVING"]:
		return false
	entry["state"] = "UNLOADED"
	entry["token"] = _next_token
	_next_token += 1
	return true


func request_unload(key: Dictionary, token: int) -> bool:
	return transition(key, token, "QUIESCING")


func rollback_unload(key: Dictionary, token: int) -> bool:
	if not _valid_key(key):
		return false
	var identity: String = _key_string(key)
	if not _entries.has(identity):
		return false
	var entry: Dictionary = _entries[identity]
	if int(entry["token"]) != token or str(entry["state"]) not in ["QUIESCING", "CAPTURING_DELTA", "SAVING"]:
		return false
	entry["state"] = "ACTIVE"
	return true


func state(key: Dictionary) -> String:
	if not _valid_key(key):
		return "INVALID"
	var identity: String = _key_string(key)
	return str(_entries[identity]["state"]) if _entries.has(identity) else "UNLOADED"


func is_active(key: Dictionary) -> bool:
	return state(key) == "ACTIVE"


func _valid_key(key: Dictionary) -> bool:
	return key.size() == 2 and typeof(key.get("x", null)) == TYPE_INT and typeof(key.get("z", null)) == TYPE_INT


func _key_string(key: Dictionary) -> String:
	return "%d,%d" % [int(key["x"]), int(key["z"])]
