class_name RunRecordMigrations
extends RefCounted
## Upgrades older run saves to the current schema one version at a time. Each migration adds
## the fields its schema lacks. SaveService runs them in order before RunRecordCheck.


## Version 1 saves lack observations; adds none observed.
static func migrate_from_1(data: Dictionary) -> Dictionary:
	if data.get("checkpoint") is Dictionary:
		var checkpoint: Dictionary = data["checkpoint"]
		if not checkpoint.has("observations"):
			checkpoint["observations"] = {}
	return data


## Version 2 saves lack the meter, village and shop fields; migrate_from_3 always runs
## next and adds them.
static func migrate_from_2(data: Dictionary) -> Dictionary:
	return data


## Version 3 saves lack the state store's limited stock (nothing sold). Some also lack other
## fields added during schema 3; each missing field gets its starting value.
static func migrate_from_3(data: Dictionary) -> Dictionary:
	if data.get("checkpoint") is Dictionary:
		var checkpoint: Dictionary = data["checkpoint"]
		checkpoint.merge(_schema_3_defaults())
	return data


## Version 4 saves lack overfulfilment: no norm raised, none earned in the current Set.
## A save from inside a Set replays under the dice audit and may audit differently from the
## original run. A saved command the loop does not expect makes resume() return null.
static func migrate_from_4(data: Dictionary) -> Dictionary:
	if data.get("checkpoint") is Dictionary:
		var checkpoint: Dictionary = data["checkpoint"]
		checkpoint.merge({"norm_steps": 0, "over_steps": 0})
	return data


## Version 5 saves lack card marks and hand levels: no card marked, every hand type at its
## first level.
static func migrate_from_5(data: Dictionary) -> Dictionary:
	if data.get("checkpoint") is Dictionary:
		var checkpoint: Dictionary = data["checkpoint"]
		var fresh: RunState = RunState.new(0)
		checkpoint.merge(
			{"hand_levels": fresh.hand_levels.to_array(), "card_marks": fresh.card_marks.to_dict()}
		)
	return data


## Version 6 saves lack per-Cadre run state: a held Rehabilitation or Planned Allocation
## uses its data's rank, and every growth and count starts at zero.
static func migrate_from_6(data: Dictionary) -> Dictionary:
	if data.get("checkpoint") is Dictionary:
		var checkpoint: Dictionary = data["checkpoint"]
		checkpoint.merge({"cadre_memos": {}})
	return data


## Version 7 saves lack Reforms: none enacted and no gathered deck.
static func migrate_from_7(data: Dictionary) -> Dictionary:
	if data.get("checkpoint") is Dictionary:
		var checkpoint: Dictionary = data["checkpoint"]
		checkpoint.merge({"reforms": [], "deck_order": []})
	return data


## Version 8 saves lack Slogan of the Week: no ladder named a hand type.
static func migrate_from_8(data: Dictionary) -> Dictionary:
	if data.get("checkpoint") is Dictionary:
		var checkpoint: Dictionary = data["checkpoint"]
		checkpoint.merge({"slogan_type": RunState.NO_SLOGAN})
	return data


## Version 9 saves lack the Year's class counters: counting starts from zero when the run
## resumes, and a Year with no rounds is a peasant's.
static func migrate_from_9(data: Dictionary) -> Dictionary:
	if data.get("checkpoint") is Dictionary:
		var checkpoint: Dictionary = data["checkpoint"]
		checkpoint.merge({"year_rounds": 0, "year_landlord_rounds": 0})
	return data


## Version 10 saves lack run identity. They were all demo runs, so the identity is a demo
## with an ID made from the seed alone; no family has starved this Year.
static func migrate_from_10(data: Dictionary) -> Dictionary:
	if data.get("checkpoint") is Dictionary:
		var checkpoint: Dictionary = data["checkpoint"]
		var identity: RunIdentity = RunIdentity.new()
		identity.id = RunIdentity.make_id(str(checkpoint.get("seed", "0")).to_int(), 0)
		checkpoint.merge({"identity": identity.to_dict(), "year_starved": 0})
	return data


## Version 11 saves lack corruption data: no Quota events kept, no famine purchases counted.
static func migrate_from_11(data: Dictionary) -> Dictionary:
	if data.get("checkpoint") is Dictionary:
		var checkpoint: Dictionary = data["checkpoint"]
		checkpoint.merge({"quota_corruption": [], "famine_market_buys": 0})
	return data


## Version 12 saves lack written decisions. They are marked as holding none, so they replay
## with the unlimited search they were made with.
static func migrate_from_12(data: Dictionary) -> Dictionary:
	data["decisions"] = []
	data[RunRecord.WRITTEN_KEY] = false
	return data


## Version 13 saves lack the seatless Set count: counting starts from zero when the run
## resumes.
static func migrate_from_13(data: Dictionary) -> Dictionary:
	if data.get("checkpoint") is Dictionary:
		var checkpoint: Dictionary = data["checkpoint"]
		checkpoint.merge({"seatless_sets": 0})
	return data


## Version 14 saves lack names and drift. A full run is named from its seed and generation
## (RunNames.name_saved) and no village has drifted. `texts` maps each surname key to its text.
static func migrate_from_14(data: Dictionary, texts: Dictionary[String, String] = {}) -> Dictionary:
	if data.get("checkpoint") is Dictionary:
		var checkpoint: Dictionary = data["checkpoint"]
		RunNames.name_saved(checkpoint, RunDefaults.VILLAGE, texts)
		checkpoint["drift"] = {}
	return data


## Version 15 saves lack wild ranks: no rank was wild in the current round, so saved plays
## name no reading.
static func migrate_from_15(data: Dictionary) -> Dictionary:
	if data.get("checkpoint") is Dictionary:
		var checkpoint: Dictionary = data["checkpoint"]
		checkpoint.merge({"wild_ranks": []})
	return data


## Version 16 saves lack the books: no figure corrected, none dark, and no entry in the
## family's file.
static func migrate_from_16(data: Dictionary) -> Dictionary:
	if data.get("checkpoint") is Dictionary:
		var checkpoint: Dictionary = data["checkpoint"]
		checkpoint.merge({"books": RunBooks.new().to_dict()})
		if checkpoint.get("identity") is Dictionary:
			var identity: Dictionary = checkpoint["identity"]
			identity.merge({"file_entries": 0})
	return data


## Version 17 saves lack False Report: the norm has not been raised by a report.
static func migrate_from_17(data: Dictionary) -> Dictionary:
	if data.get("checkpoint") is Dictionary:
		var checkpoint: Dictionary = data["checkpoint"]
		checkpoint.merge({"reported_steps": 0})
	return data


## Version 18 saves lack the deck exchange: every slot of the communal deck holds its plain
## card.
static func migrate_from_18(data: Dictionary) -> Dictionary:
	if data.get("checkpoint") is Dictionary:
		var checkpoint: Dictionary = data["checkpoint"]
		checkpoint.merge({"deck": {}})
	return data


## Version 19 saves lack the observation count of claims enlarged by a trait shift; pads each
## family's row with zeros.
static func migrate_from_19(data: Dictionary) -> Dictionary:
	if data.get("checkpoint") is Dictionary:
		var checkpoint: Dictionary = data["checkpoint"]
		var observations: Variant = checkpoint.get("observations")
		if observations is Dictionary:
			var rows: Dictionary = observations
			for family: Variant in rows:
				if rows[family] is Array:
					var row: Array = rows[family]
					while row.size() < Observations.Kind.size():
						row.append(0)
	return data


## Version 20 saves lack villager hunger: no family has gone hungry.
static func migrate_from_20(data: Dictionary) -> Dictionary:
	if data.get("checkpoint") is Dictionary:
		var checkpoint: Dictionary = data["checkpoint"]
		checkpoint.merge({"villager_hunger": {}})
	return data


## Returns every field added during schema 3, at its starting value.
static func _schema_3_defaults() -> Dictionary:
	return {
		"famine_armed": true,
		"denunciation_armed": true,
		"rationed": false,
		"reeducation_due": false,
		"resentment": 0,
		"villager_denunciation": {},
		"commons_received": "0",
		"commons_paid": "0",
		"memory": {},
		"risen": [],
		"risen_used": [],
		"officials_used": [],
		"boss_id": "",
		"next_plot_id": CardInstance.FIRST_PLOT_ID,
		"plot_capacity_bonus": 0,
		"swap_bonus": 0,
		"boss_family": "",
		"styles": [],
		"store_sold": {},
	}
