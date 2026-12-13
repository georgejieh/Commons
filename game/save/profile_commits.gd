class_name ProfileCommits
extends RefCounted
## Writes a run's results to the profile, each only once: a finished run is recorded only if
## history lacks its ID, and a Quota's memory is taken only if it is later than the last one
## taken from that run, so a crash between the run save and the profile repeats nothing.
## Only a full run moves the generation, wins, history, lineage and stake.


## Starts a full run as the family's next generation: writes the profile and copies the
## generation, drift and file size into the run. Returns the lineage the run inherits,
## removed from the profile in the same write, or an empty one if the run is not full or
## the write fails.
static func start_run(profile: SaveService, state: RunState) -> Lineage:
	var data: ProfileData = Profile.read(profile)
	state.identity.finished_runs = data.finished_runs
	if not state.identity.is_full():
		return Lineage.new()
	data.generation += 1
	state.identity.generation = data.generation
	# Every entry in the family's file raises the run's targets.
	state.identity.file_entries = data.file.size()
	data.drift = VillageDrift.next(data.drift, data.generation, RunDefaults.VILLAGE)
	state.drift = VillageDrift.from_dict(data.drift.to_dict())
	var taken: Lineage = Lineage.new(data.lineage_kind, data.lineage_values.duplicate(true))
	data.lineage_kind = RunLineage.NONE
	data.lineage_values = {}
	# On a failed write the profile still holds the lineage, so it must not be handed out
	# or the next run would inherit it again.
	if Profile.write(profile, data) != OK:
		return Lineage.new()
	return taken


## Takes what the run has reached: the Quota just ended and, when `is_finished`, the run's
## record. Returns OK when the profile holds it all, written now or earlier; otherwise the
## write's error, with nothing marked as taken so a later call retries.
static func commit(profile: SaveService, state: RunState, is_finished: bool) -> Error:
	var data: ProfileData = Profile.read(profile)
	var changed: bool = _take_quota(data, state)
	if is_finished and state.identity.is_full() and not data.has_run(state.identity.id):
		_record(data, state)
		changed = true
	return Profile.write(profile, data) if changed else OK


## Index of the Quota now ending or just ended, counted from 0 across the run.
static func quota_number(state: RunState) -> int:
	return state.set_number()


static func _take_quota(data: ProfileData, state: RunState) -> bool:
	var quota: int = quota_number(state)
	if data.committed_run == state.identity.id and quota <= data.committed_quota:
		return false
	# A recorded run adds nothing more, so a corruption reset is never undone.
	if data.has_run(state.identity.id):
		return false
	data.memory = VillageMemory.from_dict(state.memory.to_dict())
	if state.identity.is_full():
		data.corruption = CorruptionEvents.added(data.corruption, state.quota_corruption)
	data.committed_run = state.identity.id
	data.committed_quota = quota
	return true


static func _record(data: ProfileData, state: RunState) -> void:
	var outcome: String = Endings.outcome(state, RunDefaults.METERS)
	data.finished_runs += 1
	if outcome == Endings.THE_COMMONS:
		data.corruption = 0.0
	var landlord_run: bool = YearClass.is_landlord(state)
	if landlord_run and not Endings.is_death(outcome):
		data.landlord_endings += 1
	if not Endings.is_death(outcome):
		data.wins += 1
		# A win at the highest unlocked stake unlocks the next one, up to the last.
		if state.identity.stake == data.stake:
			data.stake = mini(data.stake + 1, RunStakes.last())
	var bequeathed: Lineage = RunLineage.left_by(state, RunDefaults.METERS, RunDefaults.MEMORY)
	data.lineage_kind = bequeathed.kind
	data.lineage_values = bequeathed.values
	var entry: HistoryEntry = HistoryEntry.new()
	entry.run_id = state.identity.id
	entry.generation = state.identity.generation
	entry.outcome = outcome
	entry.class_id = HistoryEntry.LANDLORD if landlord_run else HistoryEntry.PEASANT
	entry.year = state.year
	entry.household = state.identity.household
	entry.stake = state.identity.stake
	for roster_entry: RosterEntry in state.roster:
		if roster_entry.status == RosterEntry.Status.DEAD:
			entry.dead.append(Roster.name_key(RunDefaults.VILLAGE, roster_entry))
	data.add_history(entry)
