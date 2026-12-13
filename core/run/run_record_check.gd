class_name RunRecordCheck
extends RefCounted
## Validates that a migrated run save has the shape RunRecord.resume() needs. A save that fails
## is treated as damaged and the save service falls back to its backup.


## True when `data` has a checkpoint with every RunState field and well-formed commands and
## decisions.
static func is_valid(data: Dictionary) -> bool:
	if not data.get("checkpoint") is Dictionary or not data.get("commands") is Array:
		return false
	if not SearchedDecisions.is_valid(data.get("decisions"), data.get(RunRecord.WRITTEN_KEY)):
		return false
	var checkpoint: Dictionary = data["checkpoint"]
	for key: String in RunState.new(0).to_dict():
		if not checkpoint.has(key):
			return false
	if not _observations_valid(checkpoint["observations"]):
		return false
	if not _shapes_valid(checkpoint):
		return false
	var phase: Variant = checkpoint["phase"]
	if not (phase is int or phase is float) or phase < 0 or phase >= RunFlow.State.size():
		return false
	for entry: Variant in data["commands"]:
		if not entry is Dictionary:
			return false
		var command: Dictionary = entry
		var type: String = str(command.get("type"))
		if not RunRecord.COMMAND_FIELDS.has(type):
			return false
		for field: String in RunRecord.COMMAND_FIELDS[type]:
			if not command.has(field):
				return false
		if command.has(ReadingCodec.KEY) and not ReadingCodec.is_valid(command[ReadingCodec.KEY]):
			return false
		if type == "books" and not RunCorrections.is_valid(command["figures"]):
			return false
	return true


## True when every checkpoint field has the same kind of value (dictionary, array or number)
## as in a fresh run.
static func _shapes_valid(checkpoint: Dictionary) -> bool:
	var fresh: Dictionary = RunState.new(0).to_dict()
	for key: String in fresh:
		if fresh[key] is Dictionary and not checkpoint[key] is Dictionary:
			return false
		if fresh[key] is Array and not checkpoint[key] is Array:
			return false
		# JSON parses every number as a float.
		var is_number: bool = checkpoint[key] is int or checkpoint[key] is float
		if fresh[key] is int and not is_number:
			return false
	if not CardMarks.is_valid(checkpoint["card_marks"]):
		return false
	if not Deck.is_valid(checkpoint["deck"]):
		return false
	if not CadreMemos.is_valid(checkpoint["cadre_memos"]):
		return false
	if not DeckOrder.is_valid(checkpoint["deck_order"]):
		return false
	for reform_id: Variant in checkpoint["reforms"]:
		if not reform_id is String:
			return false
	if not _counters_valid(checkpoint["year_rounds"], checkpoint["year_landlord_rounds"]):
		return false
	if not RunIdentity.is_valid(checkpoint["identity"]):
		return false
	# Identities saved since the books were added carry the file's entry count.
	var identity: Dictionary = checkpoint["identity"]
	if not RunState.is_count(identity.get("file_entries")):
		return false
	if not RunBooks.is_valid(checkpoint["books"]):
		return false
	if not RunState.is_count(checkpoint["year_starved"]):
		return false
	if not RunState.is_count(checkpoint["famine_market_buys"]):
		return false
	if not RunState.is_count(checkpoint["seatless_sets"]):
		return false
	# False Report's steps are a whole count and cannot exceed the norm steps.
	if not RunState.is_count(checkpoint["reported_steps"]):
		return false
	if checkpoint["reported_steps"] > checkpoint["norm_steps"]:
		return false
	for event_id: Variant in checkpoint["quota_corruption"]:
		if not event_id is String:
			return false
	if not RunNames.is_valid(checkpoint["names"]) or not VillageDrift.is_valid(checkpoint["drift"]):
		return false
	if not ReadingCodec.wild_ranks_valid(checkpoint["wild_ranks"]):
		return false
	return _levels_valid(checkpoint["hand_levels"])


## True when both Year counters are whole counts and landlord rounds do not exceed rounds.
static func _counters_valid(rounds: Variant, landlord: Variant) -> bool:
	for value: Variant in [rounds, landlord]:
		if not RunState.is_count(value):
			return false
	return landlord <= rounds


## True when `value` has one number per hand type.
static func _levels_valid(value: Variant) -> bool:
	if not value is Array:
		return false
	var levels: Array = value
	if levels.size() != Pattern.Type.size():
		return false
	for level: Variant in levels:
		if not (level is int or level is float):
			return false
	return true


## True when `value` maps family IDs to arrays.
static func _observations_valid(value: Variant) -> bool:
	if not value is Dictionary:
		return false
	var observations: Dictionary = value
	for family: Variant in observations:
		if not family is String or not observations[family] is Array:
			return false
	return true
