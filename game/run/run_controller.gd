# gdlint: disable=max-public-methods,max-file-lines
# Over 20 public methods and 400 lines: the UI's single command surface plus run lifecycle.
class_name RunController
extends Node
## The UI's only way to touch a run. It owns the run loop and state, takes the UI's commands
## and re-emits the loop's events as signals. Screens read the run through the view objects
## (run, texts, figures, table, items, store, seats), which return copies. With a save
## service it saves after every state boundary and command.

## Emitted for each domain event the loop makes, in order; views render it.
signal event_emitted(event: RunEvent)
## Emitted when the value the loop waits on changes, one of the AWAIT constants.
signal awaiting_changed(awaiting: int)
## Emitted when the loop refuses a command, with the reason.
signal command_refused(command: String, reason: int)

## The run waits on the player's bid. This and the other AWAIT_ constants mirror what the
## loop waits on, for views that may not name the loop.
const AWAIT_BID: int = RunLoop.Awaiting.PLAYER_BID
## The run waits on the player to swap plot cards or go on.
const AWAIT_SWAP: int = RunLoop.Awaiting.PLAYER_SWAP
## The run waits on the player to play or pass.
const AWAIT_PLAY: int = RunLoop.Awaiting.PLAYER_PLAY
## The run waits on the player to declare their need from the Commons.
const AWAIT_NEED: int = RunLoop.Awaiting.PLAYER_NEED
## The Set is over; the run waits on the player to leave for the store or the next Set.
const AWAIT_SET_OVER: int = RunLoop.Awaiting.SET_OVER
## The run waits on the player in the shops after a Set.
const AWAIT_STORE: int = RunLoop.Awaiting.SHOP
## The run has ended and waits only for its ending to be shown.
const AWAIT_RUN_OVER: int = RunLoop.Awaiting.RUN_OVER
## The run waits on the player in the re-education that follows a Set when it is owed.
const AWAIT_REEDUCATION: int = RunLoop.Awaiting.REEDUCATION
## A peasant player may use a Campaign before the first play, then play on.
const AWAIT_OPENING: int = RunLoop.Awaiting.PLAYER_OPENING
## A villager's play is being searched; the player can only wait.
const AWAIT_VILLAGER: int = RunLoop.Awaiting.VILLAGER_SEARCH
## Reason value meaning a Campaign can be used now (CampaignEffect.Reason.OK).
const CAMPAIGN_OK: int = CampaignEffect.Reason.OK
## The envelope pick that keeps nothing.
const TAKE_NOTHING: int = EnvelopeCounter.NOTHING
## An envelope pick that names no deck card to take out.
const NO_CARD: int = Deck.NO_SLOT
## The reason a command carries when the loop accepted it.
const OK: int = RunLoop.Reason.OK

## True while searching villagers decide under the ExpertRunner's deadline, as in the live
## game. In the tree the loop waits while the search runs on the worker pool; outside the
## tree each search runs at once on the calling thread. Tools and tests that need
## repeatable results set it false before starting or resuming a run; searches then have
## no time limit.
var live_search: bool = true
## Weights a searching villager uses instead of its own, so a tool can sample fewer deals;
## null to use its own.
var search_weights: BotWeights = null
## The file detectors. A test may make them act, or capture the line a mismatch logs.
var file_watch: FileWatch = FileWatch.new()

## The run's state for screens to read; null with no run, as is every view.
var run: RunView
## Item and rules text for the run.
var texts: RunTexts
## The run's numbers as its rules set them.
var figures: RunFigures
## The round in play as the player sees it.
var table: RunTableView
## What the player holds and what is in force.
var items: RunItemsView
## The shops this visit.
var store: RunStoreView
## Who sits at the table.
var seats: RunSeatsView

var _loop: RunLoop
# Decides for the loop's searcher, and for a villager answered at once outside the tree.
# Every decision blocks until its samples finish.
var _runner: ExpertRunner = ExpertRunner.new()
# Searches running on the pool for the villager the loop is waiting on.
var _searches: VillagerSearches = VillagerSearches.new()
var _saves: SaveService = null
# The profile save, which outlives runs.
var _profile: SaveService = null
# True while the profile lacks something the run has reached because a write failed.
var _profile_owed: bool = false


## Starts a new demo run from `seed_value` with one bot config per seat. Tests use it to
## choose their own seats and Sets.
func start_run(
	seed_value: int,
	configs: Array[BotConfig],
	sets: SetConfig = SetConfig.new(),
	saves: SaveService = null,
	starting_coupons: int = 0,
	profile: SaveService = null
) -> void:
	var request: RunRequest = RunRequest.new(RunRequest.DEMO, seed_value)
	request.writes_profile = profile != null
	var state: RunState = RunStarter.state(request, profile)
	state.coupons = starting_coupons
	_begin(state, configs, sets, saves, profile)


## Starts the run `request` asks for, with the Sets and seats of its kind. The profile is
## written only when the request allows it. Returns false and starts nothing for a household
## or stake the profile has not unlocked.
func start(request: RunRequest, saves: SaveService = null, profile: SaveService = null) -> bool:
	var used: SaveService = profile if request.writes_profile else null
	var state: RunState = RunStarter.state(request, used)
	if state == null:
		return false
	var kind: RunIdentity.Kind = request.kind
	_begin(state, RunStarter.configs(), RunStarter.sets(kind), saves, used)
	return true


func _begin(
	state: RunState,
	configs: Array[BotConfig],
	sets: SetConfig,
	saves: SaveService,
	profile: SaveService
) -> void:
	_profile = profile
	_profile_owed = false
	file_watch.attach(saves, profile)
	_attach(RunLoop.new(state, configs, sets), saves)
	_loop.start_set()
	_serve()
	file_watch.started(_loop)
	_loop.set_log.flush()
	awaiting_changed.emit(_loop.awaiting())


## For tests: takes over a loop built outside the controller, so a test can set up a state
## no save would reach.
func resume(loop: RunLoop, saves: SaveService = null, profile: SaveService = null) -> void:
	_take_over(loop, saves, profile, null)


# Takes over a loop resumed from a save. `loaded` is what the load found (a failed seal or
# an unrecorded ledger number), which the file detectors act on. A save written just before a
# crash may be past a boundary the profile never recorded, so the profile is offered it
# again; it takes nothing twice.
func _take_over(loop: RunLoop, saves: SaveService, profile: SaveService, loaded: SaveLoad) -> void:
	_profile = profile
	_profile_owed = false
	file_watch.attach(saves, profile)
	_attach(loop, saves)
	if file_watch.resumed(_loop, loaded):
		_save()
	# A save written while a villager was thinking resumes waiting for that villager.
	if _serve():
		_save()
	_remember(_loop.flow.state())
	file_watch.sealed(_loop)
	_loop.set_log.flush()
	awaiting_changed.emit(_loop.awaiting())


## Continues the saved run as the kind it was saved as, with that kind's Sets and seats.
## Returns false when neither the save nor its backup loads.
func continue_saved(saves: SaveService, profile: SaveService = null) -> bool:
	var loaded: SaveLoad = saves.load_save()
	if (
		loaded.status != SaveLoad.Status.OK
		and loaded.status != SaveLoad.Status.RESTORED_FROM_BACKUP
	):
		return false
	var kind: RunIdentity.Kind = RunStarter.saved_kind(loaded.data)
	return resume_saved(saves, RunStarter.configs(), RunStarter.sets(kind), profile)


## Resumes the run in `saves`, falling back to its backup. Returns false when neither
## loads. A save written against other content, or whose commands no longer apply, resumes
## at its checkpoint, the start of its Quota.
func resume_saved(
	saves: SaveService, configs: Array[BotConfig], sets: SetConfig, profile: SaveService = null
) -> bool:
	var loaded: SaveLoad = saves.load_save()
	if (
		loaded.status != SaveLoad.Status.OK
		and loaded.status != SaveLoad.Status.RESTORED_FROM_BACKUP
	):
		return false
	var data: Dictionary = loaded.data
	if not ContentStamp.matches(loaded.extras):
		data = ContentStamp.at_checkpoint(data)
	var loop: RunLoop = _resumed(data, configs, sets)
	if loop == null:
		loop = _resumed(ContentStamp.at_checkpoint(data), configs, sets)
	if loop == null:
		return false
	_take_over(loop, saves, profile, loaded)
	return true


# Replays the save's run. When this controller searches live, searches are answered from
# outside, so a villager the record ends before is searched again, not here.
func _resumed(data: Dictionary, configs: Array[BotConfig], sets: SetConfig) -> RunLoop:
	var params: RunParams = RunDefaults.PARAMS
	var pool: Array[ModifierDef] = RunPools.DEBUFFS.debuffs
	var meters: MeterTable = RunDefaults.METERS
	var searcher: Callable = Callable()
	return RunRecord.resume(
		data, configs, sets, params, pool, meters, searcher, live_search, search_weights
	)


## True while the controller holds a run.
func has_run() -> bool:
	return _loop != null


## True when the profile holds everything the run has reached. After a failed write, the
## write is retried first if the run is at a Set's or the run's end; otherwise the next
## Set's end carries it.
func is_profile_whole() -> bool:
	if _profile_owed and _loop != null:
		_remember(_loop.flow.state())
	return not _profile_owed


## Bids for the landlord seat when `claim` is true, else passes on it.
func bid(claim: bool) -> int:
	return _act("bid", _loop.player_bid.bind(claim))


## Swaps the plot cards `plot_ids` into the hand in place of the hand cards `hand_ids`, one
## for one.
func swap(hand_ids: Array[int], plot_ids: Array[int]) -> int:
	return _act("swap", _loop.player_swap.bind(hand_ids.duplicate(), plot_ids.duplicate()))


## Plays the cards `card_ids`. `reading` is how they are read, one of readings_for(); with
## none, the strongest reading is used.
func play(card_ids: Array[int], reading: Pattern = null) -> int:
	var chosen: Pattern = null if reading == null else reading.copy()
	return _act("play", _loop.player_play.bind(card_ids.duplicate(), chosen))


## Passes the player's turn.
func pass_turn() -> int:
	var none: Array[int] = []
	return _act("pass", _loop.player_play.bind(none))


## Declares the player's `need` from the Commons at the split.
func declare_need(need: int) -> int:
	return _act("declare_need", _loop.player_need.bind(need))


## Moves past a finished Set: into the state store, or past the run's last Set to its end.
func finish_set() -> int:
	if is_last_set():
		return _act("finish_set", _loop.next_set)
	return _act("finish_set", _loop.open_shop)


## Buys the state store's Cadre in `slot`.
func buy(slot: int) -> int:
	return _act("buy", _loop.player_buy.bind(slot))


## Rerolls the state store's Cadres.
func reroll() -> int:
	return _act("reroll", _loop.player_reroll)


## Buys the black market's Cadre in `slot`, which adds Resentment. A Cadre that needs a
## `rank` (Ranks.THREE to Ranks.TWO) is refused without one.
func market_buy(slot: int, rank: int = Ranks.INVALID) -> int:
	return _act("market_buy", _loop.player_market_buy.bind(slot, rank))


## Rerolls the black market's Cadres.
func market_reroll() -> int:
	return _act("market_reroll", _loop.player_market_reroll)


## Buys one step of the private-plot upgrade `kind` at the black market.
func upgrade(kind: String) -> int:
	return _act("upgrade", _loop.player_upgrade.bind(kind))


## Buys the card in `slot` for the private plot at the black market.
func plot_card(slot: int) -> int:
	return _act("plot_card", _loop.player_plot_card.bind(slot))


## Issues the state store's Directive in `slot`; its hand types rise a level at once.
func directive(slot: int) -> int:
	return _act("directive", _loop.player_directive.bind(slot))


## Uses the held Campaign in `slot`, on the hand cards `card_ids` when it needs any.
func campaign(slot: int, card_ids: Array[int] = []) -> int:
	return _act("campaign", _loop.player_campaign.bind(slot, card_ids.duplicate()))


## Ends the opening, where a Campaign could be used, and goes on to the round's first play.
func begin_round() -> int:
	return _act("begin_round", _loop.player_begin)


## Buys the Campaign in `slot` on the state store's counter, or the black market's when
## `market` is true.
func campaign_buy(slot: int, market: bool = false) -> int:
	if market:
		return _act("campaign_buy", _loop.player_market_campaign.bind(slot))
	return _act("campaign_buy", _loop.player_campaign_buy.bind(slot))


## Sells the held Cadre at `index` back to the state store, or the black market when
## `market` is true, for part of its price there.
func sell_cadre(index: int, market: bool = false) -> int:
	return _act("sell_cadre", _loop.player_sell_cadre.bind(index, market))


## Sells the held Campaign at `index` back to the state store, or the black market when
## `market` is true.
func sell_campaign(index: int, market: bool = false) -> int:
	return _act("sell_campaign", _loop.player_sell_campaign.bind(index, market))


## Marks deck card `card_id` at the state store's desk, or the black market's when `market`
## is true, for the rest of the run.
func mark_card(card_id: int, market: bool = false) -> int:
	return _act("mark_card", _loop.player_mark_card.bind(card_id, market))


## Enacts the state store's Reform in `slot` for the rest of the run.
func reform(slot: int) -> int:
	return _act("reform", _loop.player_reform.bind(slot))


## Buys the envelope in `slot` on the state store's counter, or the black market's Parcel
## when `market` is true, and opens it at once.
func envelope_buy(slot: int, market: bool = false) -> int:
	if market:
		return _act("envelope_buy", _loop.player_market_envelope.bind(slot))
	return _act("envelope_buy", _loop.player_envelope_buy.bind(slot))


## Keeps the open envelope's item at `index`, or nothing with TAKE_NOTHING. A card for the
## deck replaces the deck card `out`.
func envelope_pick(index: int, out: int = NO_CARD) -> int:
	return _act("envelope_pick", _loop.player_envelope_pick.bind(index, out))


## Buys the state store's card in `slot` for the communal deck, replacing the deck card
## `out`, for the rest of the run. A refusal names the command "deck_card", as the loop does.
func exchange_card(slot: int, out: int) -> int:
	return _act("deck_card", _loop.player_deck_card.bind(slot, out))


## Leaves the store for the next Set, or the run's end.
func leave_store() -> int:
	return _act("leave_store", _loop.leave_store)


## Returns from reeducation to the next Set, or the run's end.
func leave_reeducation() -> int:
	return _act("leave_reeducation", _loop.leave_reeducation)


## Returns what the run waits on, one of the AWAIT constants.
func awaiting() -> int:
	return _loop.awaiting()


## True while the Set in play, or the one just ended, is the run's last.
func is_last_set() -> bool:
	return _loop.is_last_set()


## Returns the current Set's events so far, for a view that opens mid-Set.
func set_events() -> Array[RunEvent]:
	return _loop.events().duplicate()


## Discards the run without touching any save or profile.
func drop() -> void:
	_searches.let_go()
	_loop = null
	run = null
	texts = null
	figures = null
	table = null
	items = null
	store = null
	seats = null
	_profile_owed = false
	file_watch.dropped()


## Accepts figures found altered outside the game as the official ones, keyed by
## RunCorrections names. The file detectors send it.
func books(reported: Dictionary) -> int:
	return _act("books", _loop.player_books.bind(reported.duplicate()))


## For development tools and tests only: after changing the run's figures directly, reseals
## the second book so the next command compares against the new figures.
func reseal_book() -> void:
	if _loop != null:
		file_watch.sealed(_loop)


## Returns a full copy of the run state, for tests and development tools. The UI must not
## call it; screens read the run through `run` and the other views.
func state_copy() -> RunState:
	return RunState.from_dict(_loop.state.to_dict())


## Returns the run loop itself, for tests and development tools that set up or read what no
## command reaches. The UI must not call it; it uses commands and views.
func run_loop() -> RunLoop:
	return _loop


func _attach(loop: RunLoop, saves: SaveService) -> void:
	# A search still running for the loop being replaced is discarded when it ends.
	_searches.let_go()
	_loop = loop
	_loop.decisions.searcher = _runner.search if live_search else Callable()
	_loop.decisions.answered_outside = live_search
	_loop.decisions.weights = search_weights
	# A replayed loop may hold events nobody has seen; views read those from set_events(),
	# so the listener starts after them.
	_loop.set_log.flush()
	_saves = saves
	run = RunView.new(loop.state)
	texts = RunTexts.new(loop)
	figures = RunFigures.new(loop)
	table = RunTableView.new(loop)
	items = RunItemsView.new(loop)
	store = RunStoreView.new(loop)
	seats = RunSeatsView.new(loop)
	_latch_stage()
	_loop.set_log.on_add = func(event: RunEvent) -> void:
		# The art stage is latched from the profile at each round's start, before the table
		# sees the event, and never inside a round.
		if event.type == RunEvent.Type.SET_STARTED or event.type == RunEvent.Type.DEALT:
			_latch_stage()
		event_emitted.emit(event)
	_loop.on_boundary = func(at: RunLoop) -> void:
		_save()
		_remember(at.flow.state())


func _latch_stage() -> void:
	if _profile != null:
		ArtStages.latch(_profile)


# Runs one command. The file detectors check first, and anything they correct is saved
# before the command goes on.
func _act(command: String, act: Callable) -> int:
	# A search pending from when the controller left the tree is finished before the command.
	if not is_inside_tree():
		settle_search()
	if file_watch.check(_loop):
		_save()
	return _finish(command, act.call())


func _finish(command: String, reason: RunLoop.Reason) -> int:
	if reason == RunLoop.Reason.OK:
		_serve()
	_loop.set_log.flush()
	if reason != RunLoop.Reason.OK:
		command_refused.emit(command, reason)
	else:
		_save()
		awaiting_changed.emit(_loop.awaiting())
	file_watch.sealed(_loop)
	return reason


# Hands in a villager's play when its search has finished, and starts the search for the
# villager the loop is waiting on if none is running.
func _process(_delta: float) -> void:
	var decided: BotPlay = _searches.poll(_loop)
	if decided != null:
		_hand_in(decided)
	elif _awaits_villager():
		_searches.serve(_loop)


# Nothing polls searches once the controller leaves the tree, so each is stopped, awaited
# and discarded. The loop still waits for the villager: back in the tree its search
# restarts, and outside the tree it is made at the next command.
func _exit_tree() -> void:
	_searches.wait_all()


## For tools and tests that drive a run without frames: blocks until the villager the loop
## is waiting on has played, and hands the play in.
func settle_search() -> void:
	if not _awaits_villager():
		return
	var decided: BotPlay = _searches.wait(_loop)
	if decided == null:
		decided = _search_now()
	_hand_in(decided)


## Returns the number of searches still running on the pool: the one for the awaited
## villager plus abandoned ones not yet finished. For tests.
func searches_running() -> int:
	return _searches.running()


func _awaits_villager() -> bool:
	return _loop != null and _loop.awaiting() == RunLoop.Awaiting.VILLAGER_SEARCH


# Answers a villager the loop is waiting on. In the tree its search starts on the pool and
# _process hands the play in. Outside the tree each such villager is searched at once on
# this thread. Returns true when plays were handed in here.
func _serve() -> bool:
	if not _awaits_villager():
		return false
	if is_inside_tree():
		_searches.serve(_loop)
		return false
	while _awaits_villager():
		var reason: RunLoop.Reason = _loop.villager_play(_search_now())
		assert(reason == RunLoop.Reason.OK, "The loop refused the play it stood still for")
	return true


func _search_now() -> BotPlay:
	var request: SearchRequest = _loop.search_request()
	return _runner.search(request.view, request.legal, request.table, request.config)


# Hands in a searched play like a command's result: flushes events, saves, and reseals the
# second book over figures the play changed (a play can end a round and bank Grain), before
# announcing what the run waits on.
func _hand_in(decided: BotPlay) -> void:
	var reason: RunLoop.Reason = _loop.villager_play(decided)
	assert(reason == RunLoop.Reason.OK, "The loop refused the play it stood still for")
	_serve()
	_loop.set_log.flush()
	_save()
	file_watch.sealed(_loop)
	awaiting_changed.emit(_loop.awaiting())


# Writes the run save with the ledger's numbers and the content stamp as extras, then the
# ledger once the save is written.
func _save() -> void:
	if _saves == null:
		return
	var extras: Dictionary = file_watch.before_write(_loop.state.coupons)
	extras[ContentStamp.KEY] = ContentStamp.current()
	if _saves.save(_loop.record.to_dict(), extras) == Error.OK:
		file_watch.written(extras)


# Writes the village's memory to the profile at a Set's end, and the run's record at the run's
# end. ProfileCommits applies each only once. A failed write leaves the profile owed
# until a later write succeeds.
func _remember(at: RunFlow.State) -> void:
	if _profile == null:
		return
	if at == RunFlow.State.SET_END or at == RunFlow.State.RUN_END:
		var finished: bool = at == RunFlow.State.RUN_END
		_profile_owed = ProfileCommits.commit(_profile, _loop.state, finished) != Error.OK
