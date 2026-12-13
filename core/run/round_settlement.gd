class_name RoundSettlement
extends RefCounted
## Settles a round after its last card: end-of-round hooks, totals and banking, the
## Commons split and audit, and the Cadres and meters that react.

var _state: RunState
var _log: SetLog
var _stack: ModifierStack
var _table: SeatRules
var _meters: MeterTable
var _params: RunParams
var _configs: Array[BotConfig]
var _pools: RunPools
var _campaigns: RunCampaigns
var _debuffs: RunDebuffs


func _init(
	state: RunState,
	set_log: SetLog,
	stack: ModifierStack,
	table: SeatRules,
	meters: MeterTable,
	params: RunParams,
	configs: Array[BotConfig],
	pools: RunPools,
	campaigns: RunCampaigns,
	debuffs: RunDebuffs
) -> void:
	_state = state
	_log = set_log
	_stack = stack
	_table = table
	_meters = meters
	_params = params
	_configs = configs
	_pools = pools
	_campaigns = campaigns
	_debuffs = debuffs


## Banks the finished round `played`: runs end hooks, totals the scores, pays the stakes,
## banks the totals and moves the meters its debuffs raise.
func bank(played: RoundState, scoring: RoundScoring) -> void:
	var finish: RoundEvent.Finish = played.events()[-1].value as RoundEvent.Finish
	var winner: int = played.winner()
	var landlord: int = _state.landlord_seat
	var ending: RoundContext = RoundContext.new(landlord, winner, finish)
	ending.landlord_cards = played.remaining()[landlord]
	_stack.run_round_end(ending)
	_debuffs.ended(ending)
	# Applied before the round is scored so the Quota summary includes it.
	if ending.famine_fall > 0:
		var logged: Array[RunEvent] = _log.events()
		var fall: int = ending.famine_fall
		RunMeters.lower(
			_state, RunMeters.CADRE_FAMINE, fall, _meters, _stack, _params, RunLoop.PLAYER, logged
		)
	var totals: PackedFloat64Array = RoundTotals.totals(
		scoring.scores(), landlord, winner, finish, _table.rules_for(landlord)
	)
	# The losers pay before any Cadre, Campaign or debuff reads the totals.
	var moved: float = RoundTotals.stakes(totals, landlord, winner)
	if moved > 0.0:
		var rent: int = 1 if winner == landlord else 0
		_log.add(RunEvent.new(RunEvent.Type.STAKES_PAID, landlord, rent, moved))
	RunCadres.scale_commons(totals, landlord, ending.commons_scale)
	RunCadres.announce(_state, _log, RunLoop.PLAYER)
	_campaigns.settle(totals, landlord, winner)
	_debuffs.settle(totals, landlord)
	RoundBanking.bank(_state, totals, RunLoop.PLAYER, _log.events())
	for source: String in _debuffs.meter_sources:
		_raise(source)


## Splits the Commons by declared need (`player_need` is the player's), audits each
## claim and applies the results.
func split(player_need: int) -> void:
	var faces: int = NeedAudit.faces(_state, _pools.audit, _stack)
	var caught: Array[int] = []
	var events: Array[RunEvent] = _log.events()
	# A claim reads the meters as they stand when it is made.
	var shifted: Array[int] = TraitShifts.apply(_state, _configs, RunDefaults.VILLAGE, _meters)
	var claims_from: int = events.size()
	if RoundBanking.split(
		_state,
		RunLoop.PLAYER,
		player_need,
		_configs,
		_params,
		events,
		faces,
		caught,
		_pools.audit,
		_debuffs.cut
	):
		_raise(RunMeters.COMMONS_SHORTFALL)
	TraitShifts.note_claims(_state, shifted, events, claims_from, _params.base_need)
	for seat: int in caught:
		if seat == RunLoop.PLAYER:
			_raise(RunMeters.CAUGHT_LIE)
		else:
			VillagerStates.denounce(_state, seat, _meters, _params.meter_max, events)
	_settle_need(player_need, caught)


## Runs the Cadre hooks after the split: coupons for caught lies and lowered Resentment
## for an honest claim, which only a peasant makes.
func _settle_need(player_need: int, caught: Array[int]) -> void:
	var declared: int = player_need
	if _state.landlord_seat == RunLoop.PLAYER:
		declared = NeedContext.NOT_DECLARED
	var settled: NeedContext = RunCadres.settle_need(
		_stack, _state, RunLoop.PLAYER, declared, _params.base_need, caught
	)
	if settled.resentment_fall > 0:
		Resentment.lower(
			_state, settled.resentment_fall, Resentment.CADRE, RunDefaults.RESENTMENT, _log.events()
		)
	RunCadres.announce(_state, _log, RunLoop.PLAYER)


## Moves a meter by the source `source_id`. Callers check for death at a boundary.
func _raise(source_id: String) -> void:
	RunMeters.apply(_state, source_id, _meters, _stack, _params, RunLoop.PLAYER, _log.events())
