class_name SetupView
extends RefCounted
## What run setup offers a full run, read from the profile: households and stakes with their
## unlock state, what the last generation left, the next generation number and the player's
## name drawn from the run's seed.

## One sheet for each household, open or locked by finished runs.
var households: Array[UnlockSheet] = []
## One sheet for each stake, open up to the profile's highest. Only the first locked stake
## says how it opens.
var stakes: Array[UnlockSheet] = []
## One line describing what was inherited, or empty.
var inherited: String = ""
## Generation number of the next run, from 1.
var generation: int = 1
## The highest unlocked stake, which setup selects first.
var top_stake: int = 0
## The player's full name in a run started from the seed, such as "Jianguo Zhang".
var player_name: String = ""


## Setup for the profile, with the player's name drawn from `seed_value`.
static func of(profile: SaveService, seed_value: int = 0) -> SetupView:
	return from_data(Profile.read(profile), seed_value)


## Same as `of`, from profile data already read.
static func from_data(data: ProfileData, seed_value: int = 0) -> SetupView:
	var view: SetupView = SetupView.new()
	view.generation = data.generation + 1
	var surname: String = Surnames.or_fallback(data.surname)
	var given: String = RunNames.player_given(seed_value, view.generation, surname)
	view.player_name = Surnames.full_name(given, surname)
	view.top_stake = mini(data.stake, RunStakes.last())
	var base: int = RunStarter.FULL_RUN.starting_coupons
	for household: HouseholdDef in RunStarter.HOUSEHOLDS.households:
		var left: int = RunUnlocks.runs_left(household.unlock_tier, data.finished_runs)
		var sheet: UnlockSheet = UnlockSheet.locked(UnlockSheet.runs_line(left))
		if left == 0:
			var rules: String = TranslationServer.translate(household.text_key).format(
				household.text_values(base)
			)
			sheet = UnlockSheet.opened(
				household.id, TranslationServer.translate(household.name_key), rules
			)
		sheet.index = view.households.size()
		view.households.append(sheet)
	var list: Array[StakeDef] = RunStakes.STAKES.stakes
	for index: int in list.size():
		var sheet: UnlockSheet = UnlockSheet.locked("")
		if index <= view.top_stake:
			sheet = UnlockSheet.opened(
				list[index].id, TranslationServer.translate(list[index].name_key), _rule(index)
			)
		elif index == view.top_stake + 1:
			var below: String = TranslationServer.translate(list[view.top_stake].name_key)
			sheet = UnlockSheet.locked(
				TranslationServer.translate("unlock.win_at").format({"stake": below})
			)
		sheet.index = index
		view.stakes.append(sheet)
	view.inherited = inherited_line(data.lineage_kind, data.lineage_values)
	return view


## ID of the household setup selects first.
func default_household() -> String:
	return RunStarter.HOUSEHOLDS.default_id


## Rule lines for a stake: its own and those of every lower stake, or just the base line
## for stake 0.
func stake_rules(stake: int) -> Array[String]:
	var lines: Array[String] = []
	for index: int in range(1, stake + 1):
		lines.append(_rule(index))
	if lines.is_empty():
		lines.append(_rule(0))
	return lines


## One line naming what a lineage leaves, or empty if it leaves nothing.
static func inherited_line(kind: String, values: Dictionary) -> String:
	match kind:
		RunLineage.HEIRLOOM:
			var rank: int = int(values.get(RunLineage.RANK, Ranks.INVALID))
			var suit: int = int(values.get(RunLineage.SUIT, Deck.NO_SUIT))
			if not Ranks.is_valid(rank) or suit < 0 or suit >= Deck.SUITS:
				return ""
			var card: String = CardName.of_rank(rank, suit)
			return TranslationServer.translate("lineage.heirloom").format({"card": card})
		RunLineage.LOYAL:
			return _loyal_line(RunLineage.families(values))
		RunLineage.LABEL:
			return TranslationServer.translate("lineage.label").format(
				{"amount": RunLineage.DEFAULT_PARAMS.label_denunciation}
			)
	return ""


static func _loyal_line(families: Array[String]) -> String:
	var names: Array[String] = []
	for family_id: String in families:
		var family: FamilyDef = RunDefaults.VILLAGE.family(family_id)
		if family != null:
			names.append(TranslationServer.translate(family.name_key))
	if names.is_empty():
		return ""
	if names.size() == 1:
		return TranslationServer.translate("lineage.loyal").format({"name": names[0]})
	var joined: String = TranslationServer.translate("list.pair").format(
		{"a": names[0], "b": names[1]}
	)
	return TranslationServer.translate("lineage.loyal_many").format({"names": joined})


static func _rule(index: int) -> String:
	var stake: StakeDef = RunStakes.STAKES.stakes[index]
	return TranslationServer.translate(stake.text_key).format(stake.text_values())
