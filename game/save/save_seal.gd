class_name SaveSeal
extends RefCounted
## The keyed checksum on every save: HMAC-SHA256 over a canonical form of the parsed values
## (sorted keys, numbers as double bits, escaped strings), so reformatting the file does not
## break it. The key is in the source, so it only stops casual hand edits.

## Key the checksum is made with.
const KEY: String = "commons-the-brigade-books-v1"
## Length of a seal in hex digits.
const HEX_LENGTH: int = 64


## The hex seal over a save's schema version, data and extras.
static func of(version: int, data: Variant, extras: Variant) -> String:
	var form: String = _canonical({"schema_version": version, "data": data, "extra": extras})
	var crypto: Crypto = Crypto.new()
	var digest: PackedByteArray = crypto.hmac_digest(
		HashingContext.HASH_SHA256, KEY.to_utf8_buffer(), form.to_utf8_buffer()
	)
	return digest.hex_encode()


## True when `seal` has the shape of a seal: a string of 64 hex digits.
static func is_shaped(seal: Variant) -> bool:
	if not seal is String:
		return false
	var text: String = seal
	return text.length() == HEX_LENGTH and text.is_valid_hex_number()


## Canonical text of a value: dictionary keys sorted, numbers as double bits, strings
## escaped as JSON does.
static func _canonical(value: Variant) -> String:
	if value is Dictionary:
		var dictionary: Dictionary = value
		var keys: Array[String] = []
		for key: Variant in dictionary:
			keys.append(str(key))
		keys.sort()
		var parts: PackedStringArray = []
		for key: String in keys:
			parts.append(JSON.stringify(key) + ":" + _canonical(dictionary[key]))
		return "{" + ",".join(parts) + "}"
	if value is Array:
		var items: Array = value
		var parts: PackedStringArray = []
		for item: Variant in items:
			parts.append(_canonical(item))
		return "[" + ",".join(parts) + "]"
	if value is int or value is float:
		return "#" + RunState.float_text(float(value))
	if value is String:
		return JSON.stringify(value)
	if value is bool:
		return "true" if value else "false"
	return "null"
