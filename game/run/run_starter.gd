class_name RunStarter
extends RefCounted
## Builds a run's opening state from a RunRequest: identity, coupons, carried memory,
## village roster and names, lineage, household and the stake's starting meters. It also
## provides the Sets and seat configs of each run kind, so Continue rebuilds the saved kind.

## The full run's numbers: starting coupons, Sets and seats.
const FULL_RUN: FullRunParams = preload("res://data/run/full_run.tres")
## The demo's numbers: starting coupons, Sets and seats.
const DEMO_RUN: DemoParams = preload("res://data/run/demo.tres")
## Every household a full run may begin as.
const HOUSEHOLDS: HouseholdPool = preload("res://data/run/households/households.tres")


## Returns the run's opening state, or null if the profile does not allow the request (a
## locked household or stake). With a null profile the run carries no memory and uses the
## request's lineage. A request with all_open ignores unlocks and needs no profile.
static func state(request: RunRequest, profile: SaveService = null) -> RunState:
	if request.all_open and profile != null:
		return null
	var data: ProfileData = ProfileData.new() if profile == null else Profile.read(profile)
	var surname: String = request.surname if profile == null else data.surname
	if request.all_open:
		data = everything_open()
	if not allows(request, data):
		return null
	var opening: RunState = RunState.new(request.seed_value)
	var start: int = request.start_time
	if start == 0:
		start = int(Time.get_unix_time_from_system())
	opening.identity.id = RunIdentity.make_id(request.seed_value, start)
	opening.identity.kind = request.kind
	opening.identity.household = request.household
	opening.identity.stake = request.stake
	if request.all_open:
		opening.identity.finished_runs = data.finished_runs
	opening.coupons = starting_coupons(request.kind)
	var lineage: Lineage = Lineage.new(request.lineage_kind, request.lineage_values)
	if profile != null:
		opening.memory = data.memory.carried(RunDefaults.MEMORY)
		lineage = ProfileCommits.start_run(profile, opening)
	if request.kind == RunRequest.FULL:
		Roster.start(opening, RunDefaults.VILLAGE, unlocked_families(data))
	var generation: int = request.generation if profile == null else opening.identity.generation
	_name(opening, request.kind, Surnames.or_fallback(surname), generation)
	_open(opening, request, lineage)
	return opening


## A full run names the player and every family; other kinds set only the player's surname.
static func _name(
	opening: RunState, kind: RunIdentity.Kind, surname: String, generation: int
) -> void:
	if kind != RunRequest.FULL:
		opening.names.player_surname = surname
		return
	RunNames.start(opening, RunDefaults.VILLAGE, surname, generation, Surnames.texts())


## True when the request has no household or an unlocked one, and a stake the profile has
## reached.
static func allows(request: RunRequest, data: ProfileData) -> bool:
	if request.stake < 0 or request.stake > data.stake:
		return false
	if request.household.is_empty():
		return true
	var chosen: HouseholdDef = HOUSEHOLDS.household(request.household)
	return chosen != null and chosen.unlock_tier <= data.finished_runs


## Returns a profile with every unlock open, for requests with all_open. It is never saved.
static func everything_open() -> ProfileData:
	var data: ProfileData = ProfileData.new()
	data.finished_runs = RunUnlocks.ALL_OPEN
	data.landlord_endings = 1
	data.stake = RunStakes.last()
	return data


# The lineage goes first so the heirloom is placed before the household's cards.
static func _open(opening: RunState, request: RunRequest, lineage: Lineage) -> void:
	var run: RunParams = RunDefaults.PARAMS
	RunLineage.apply(opening, lineage.kind, lineage.values, run)
	var chosen: HouseholdDef = HOUSEHOLDS.household(request.household)
	if chosen != null:
		var cadre: ModifierDef = RunDefinitions.modifiers.get(chosen.cadre_id)
		RunOpening.household(opening, chosen, cadre, run)
	RunOpening.stake(opening, RunStakes.total(request.stake), run)


## IDs of the optional families the profile has unlocked: by finished runs, or by any
## landlord ending (counted in the profile, so history trimming does not lose it).
static func unlocked_families(data: ProfileData) -> Array[String]:
	var unlocked: Array[String] = []
	var landlord: bool = data.landlord_endings > 0
	for family: FamilyDef in RunDefaults.VILLAGE.families:
		match family.unlock:
			FamilyDef.Unlock.RUNS:
				if data.finished_runs >= family.unlock_runs:
					unlocked.append(family.id)
			FamilyDef.Unlock.LANDLORD_ENDING:
				if landlord:
					unlocked.append(family.id)
	return unlocked


## The coupons a run of this kind begins with.
static func starting_coupons(kind: RunIdentity.Kind) -> int:
	match kind:
		RunRequest.FULL:
			return FULL_RUN.starting_coupons
		RunRequest.TUTORIAL:
			return RunTutorial.SCRIPT.starting_coupons
	return DEMO_RUN.starting_coupons


## The Sets a run of this kind plays.
static func sets(kind: RunIdentity.Kind) -> SetConfig:
	match kind:
		RunRequest.FULL:
			return SetConfig.new(FULL_RUN.sets)
		RunRequest.TUTORIAL:
			return SetConfig.new(RunTutorial.SCRIPT.sets)
	return SetConfig.new(DEMO_RUN.sets)


## The tutorial's request: it uses the script's seed and never writes the profile.
static func tutorial() -> RunRequest:
	var request: RunRequest = RunRequest.new(RunRequest.TUTORIAL, RunTutorial.SCRIPT.seed_value)
	request.writes_profile = false
	return request


## One bot config per demo seat. A full run replaces these with its roster each Set.
static func configs() -> Array[BotConfig]:
	var configs_out: Array[BotConfig] = []
	for tier: int in DEMO_RUN.tiers:
		configs_out.append(BotConfig.new(BotConfig.DEFAULT_WEIGHTS, tier as BotConfig.Tier))
	return configs_out


## The kind of run a save holds, or the demo's if its checkpoint names none.
static func saved_kind(data: Dictionary) -> RunIdentity.Kind:
	var checkpoint: Variant = data.get("checkpoint")
	if not checkpoint is Dictionary:
		return RunRequest.DEMO
	var saved: Dictionary = checkpoint
	if not RunIdentity.is_valid(saved.get("identity")):
		return RunRequest.DEMO
	return RunIdentity.from_dict(saved["identity"]).kind


## True when the run save, or its backup, holds a run that loads.
static func resumable(saves: SaveService) -> bool:
	var loaded: SaveLoad = saves.load_save()
	return (
		loaded.status == SaveLoad.Status.OK or loaded.status == SaveLoad.Status.RESTORED_FROM_BACKUP
	)
