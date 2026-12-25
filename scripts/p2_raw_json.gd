class_name P2RawJson
extends RefCounted
## Small lexical scanner for canonical JSON. It preserves original number tokens for integrity hashing.

static func validate_canonical(raw_text: String) -> bool:
	if raw_text.is_empty():
		return false
	var cursor: Array = [0]
	var end_index: int = _scan_value(raw_text, cursor)
	return end_index == raw_text.length()


static func restore_numeric_types(parsed_value: Variant, raw_text: String) -> Variant:
	var cursor: Array = [0]
	return _restore_value(parsed_value, raw_text, cursor, 0)


static func _skip_json_whitespace(raw_text: String, cursor: Array) -> void:
	while int(cursor[0]) < raw_text.length():
		var character: String = raw_text.substr(int(cursor[0]), 1)
		if character != " " and character != "\t" and character != "\n" and character != "\r":
			break
		cursor[0] = int(cursor[0]) + 1


static func _restore_value(parsed_value: Variant, raw_text: String, cursor: Array, depth: int = 0) -> Variant:
	if depth > 128:
		return parsed_value
	_skip_json_whitespace(raw_text, cursor)
	var start_index: int = int(cursor[0])
	if start_index >= raw_text.length():
		return parsed_value
	var first: String = raw_text.substr(start_index, 1)
	if first == "{":
		cursor[0] = start_index + 1
		_skip_json_whitespace(raw_text, cursor)
		if raw_text.substr(int(cursor[0]), 1) == "}":
			cursor[0] = int(cursor[0]) + 1
			return parsed_value
		while int(cursor[0]) < raw_text.length():
			_skip_json_whitespace(raw_text, cursor)
			var key_start: int = int(cursor[0])
			var key_end: int = _scan_string(raw_text, key_start)
			if key_end <= key_start:
				return parsed_value
			var key_token: String = raw_text.substr(key_start, key_end - key_start)
			var key_value: Variant = JSON.parse_string(key_token)
			if typeof(key_value) != TYPE_STRING:
				return parsed_value
			var key: String = str(key_value)
			cursor[0] = key_end
			_skip_json_whitespace(raw_text, cursor)
			if raw_text.substr(int(cursor[0]), 1) != ":":
				return parsed_value
			cursor[0] = int(cursor[0]) + 1
			if not parsed_value.has(key):
				return parsed_value
			parsed_value[key] = _restore_value(parsed_value[key], raw_text, cursor, depth + 1)
			_skip_json_whitespace(raw_text, cursor)
			var delimiter: String = raw_text.substr(int(cursor[0]), 1)
			cursor[0] = int(cursor[0]) + 1
			if delimiter == "}":
				return parsed_value
			if delimiter != ",":
				return parsed_value
		return parsed_value
	if first == "[":
		cursor[0] = start_index + 1
		_skip_json_whitespace(raw_text, cursor)
		if raw_text.substr(int(cursor[0]), 1) == "]":
			cursor[0] = int(cursor[0]) + 1
			return parsed_value
		for index in range(parsed_value.size()):
			parsed_value[index] = _restore_value(parsed_value[index], raw_text, cursor, depth + 1)
			_skip_json_whitespace(raw_text, cursor)
			var delimiter: String = raw_text.substr(int(cursor[0]), 1)
			cursor[0] = int(cursor[0]) + 1
			if delimiter == "]":
				break
			if delimiter != ",":
				break
		return parsed_value
	if first == "\"":
		cursor[0] = _scan_string(raw_text, start_index)
		return parsed_value
	var scalar_end: int = start_index
	while scalar_end < raw_text.length():
		var character: String = raw_text.substr(scalar_end, 1)
		if character == "," or character == "]" or character == "}" or character == " " or character == "\t" or character == "\n" or character == "\r":
			break
		scalar_end += 1
	var scalar_token: String = raw_text.substr(start_index, scalar_end - start_index)
	cursor[0] = scalar_end
	if not scalar_token.is_empty() and not scalar_token.contains(".") and not scalar_token.contains("e") and not scalar_token.contains("E") and scalar_token != "true" and scalar_token != "false" and scalar_token != "null":
		return scalar_token.to_int()
	return parsed_value

static func object_member(raw_text: String, member_name: String) -> String:
	var members: Array = _object_members(raw_text)
	for member in members:
		if str(member["key"]) == member_name:
			return raw_text.substr(int(member["value_start"]), int(member["value_end"]) - int(member["value_start"]))
	return ""


static func remove_object_member(raw_text: String, member_name: String) -> String:
	var members: Array = _object_members(raw_text)
	for index in range(members.size()):
		if str(members[index]["key"]) != member_name:
			continue
		if members.size() == 1:
			return "{}"
		if index == 0:
			var next_start: int = int(members[1]["key_start"])
			return raw_text.substr(0, int(members[0]["key_start"])) + raw_text.substr(next_start)
		var previous_end: int = int(members[index - 1]["value_end"])
		var current_end: int = int(members[index]["value_end"])
		return raw_text.substr(0, previous_end) + raw_text.substr(current_end)
	return ""


static func array_items(raw_text: String) -> Array:
	var result: Array = []
	if raw_text.length() < 2 or raw_text.substr(0, 1) != "[" or raw_text.substr(raw_text.length() - 1, 1) != "]":
		return result
	var cursor: Array = [1]
	if raw_text.substr(1, 1) == "]":
		return result
	while int(cursor[0]) < raw_text.length():
		var start_index: int = int(cursor[0])
		var end_index: int = _scan_value(raw_text, cursor)
		if end_index <= start_index:
			return []
		result.append(raw_text.substr(start_index, end_index - start_index))
		if end_index >= raw_text.length():
			return []
		var delimiter: String = raw_text.substr(end_index, 1)
		cursor[0] = end_index + 1
		if delimiter == "]":
			return result
		if delimiter != ",":
			return []
	return []


static func _object_members(raw_text: String) -> Array:
	var result: Array = []
	if raw_text.length() < 2 or raw_text.substr(0, 1) != "{" or raw_text.substr(raw_text.length() - 1, 1) != "}":
		return result
	var cursor: Array = [1]
	if raw_text.substr(1, 1) == "}":
		return result
	while int(cursor[0]) < raw_text.length():
		var key_start: int = int(cursor[0])
		var key_end: int = _scan_string(raw_text, key_start)
		if key_end <= key_start:
			return []
		var key_token: String = raw_text.substr(key_start, key_end - key_start)
		var key_value: Variant = JSON.parse_string(key_token)
		if typeof(key_value) != TYPE_STRING or JSON.stringify(key_value) != key_token:
			return []
		cursor[0] = key_end
		if raw_text.substr(int(cursor[0]), 1) != ":":
			return []
		cursor[0] = int(cursor[0]) + 1
		var value_start: int = int(cursor[0])
		var value_end: int = _scan_value(raw_text, cursor)
		if value_end <= value_start:
			return []
		result.append({
			"key": str(key_value),
			"key_start": key_start,
			"value_start": value_start,
			"value_end": value_end
		})
		if value_end >= raw_text.length():
			return []
		var delimiter: String = raw_text.substr(value_end, 1)
		cursor[0] = value_end + 1
		if delimiter == "}":
			return result
		if delimiter != ",":
			return []
	return []


static func _scan_value(raw_text: String, cursor: Array, depth: int = 0) -> int:
	if depth > 128:
		return -1
	var start_index: int = int(cursor[0])
	if start_index >= raw_text.length():
		return -1
	var first: String = raw_text.substr(start_index, 1)
	if first == "\"":
		var string_end: int = _scan_string(raw_text, start_index)
		if string_end <= start_index:
			return -1
		var token: String = raw_text.substr(start_index, string_end - start_index)
		var decoded: Variant = JSON.parse_string(token)
		if typeof(decoded) != TYPE_STRING or JSON.stringify(decoded) != token:
			return -1
		cursor[0] = string_end
		return string_end
	if first == "{":
		cursor[0] = start_index + 1
		if raw_text.substr(int(cursor[0]), 1) == "}":
			cursor[0] = int(cursor[0]) + 1
			return int(cursor[0])
		var previous_key: String = ""
		var has_previous_key: bool = false
		while int(cursor[0]) < raw_text.length():
			var key_start: int = int(cursor[0])
			var key_end: int = _scan_string(raw_text, key_start)
			if key_end <= key_start:
				return -1
			var key_token: String = raw_text.substr(key_start, key_end - key_start)
			var key_value: Variant = JSON.parse_string(key_token)
			if typeof(key_value) != TYPE_STRING or JSON.stringify(key_value) != key_token:
				return -1
			var key: String = str(key_value)
			if has_previous_key and key <= previous_key:
				return -1
			previous_key = key
			has_previous_key = true
			cursor[0] = key_end
			if raw_text.substr(int(cursor[0]), 1) != ":":
				return -1
			cursor[0] = int(cursor[0]) + 1
			if _scan_value(raw_text, cursor, depth + 1) < 0:
				return -1
			var delimiter: String = raw_text.substr(int(cursor[0]), 1)
			cursor[0] = int(cursor[0]) + 1
			if delimiter == "}":
				return int(cursor[0])
			if delimiter != ",":
				return -1
		return -1
	if first == "[":
		cursor[0] = start_index + 1
		if raw_text.substr(int(cursor[0]), 1) == "]":
			cursor[0] = int(cursor[0]) + 1
			return int(cursor[0])
		while int(cursor[0]) < raw_text.length():
			if _scan_value(raw_text, cursor, depth + 1) < 0:
				return -1
			var delimiter: String = raw_text.substr(int(cursor[0]), 1)
			cursor[0] = int(cursor[0]) + 1
			if delimiter == "]":
				return int(cursor[0])
			if delimiter != ",":
				return -1
		return -1
	var scalar_end: int = start_index
	while scalar_end < raw_text.length():
		var character: String = raw_text.substr(scalar_end, 1)
		if character == "," or character == "]" or character == "}":
			break
		scalar_end += 1
	var scalar_token: String = raw_text.substr(start_index, scalar_end - start_index)
	if scalar_token.is_empty():
		return -1
	if scalar_token == "true" or scalar_token == "false" or scalar_token == "null":
		cursor[0] = scalar_end
		return scalar_end
	if not scalar_token.contains(".") and not scalar_token.contains("e") and not scalar_token.contains("E"):
		var digits: String = scalar_token
		if digits.begins_with("-"):
			digits = digits.substr(1)
		if digits.is_empty() or (digits.length() > 1 and digits.begins_with("0")) or scalar_token == "-0":
			return -1
		for index in range(digits.length()):
			var code: int = digits.unicode_at(index)
			if code < 48 or code > 57:
				return -1
		cursor[0] = scalar_end
		return scalar_end
	var number_value: Variant = JSON.parse_string(scalar_token)
	if typeof(number_value) != TYPE_INT and typeof(number_value) != TYPE_FLOAT:
		return -1
	var numeric_value: float = float(number_value)
	if not is_finite(numeric_value) or JSON.stringify(numeric_value) != scalar_token:
		return -1
	cursor[0] = scalar_end
	return scalar_end


static func _scan_string(raw_text: String, start_index: int) -> int:
	if start_index >= raw_text.length() or raw_text.substr(start_index, 1) != "\"":
		return -1
	var index: int = start_index + 1
	var escaped: bool = false
	while index < raw_text.length():
		var character: String = raw_text.substr(index, 1)
		if escaped:
			escaped = false
		elif character == "\\":
			escaped = true
		elif character == "\"":
			return index + 1
		index += 1
	return -1
