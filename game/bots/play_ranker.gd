class_name PlayRanker
extends RefCounted
## Decides a villager's play by ranking its plays through the native search library and
## choosing from the ranking by the villager's traits. `decide` blocks; `begin` starts one
## ranking on the library's own thread and returns at once, `is_ranked` polls it and `take`
## returns the play. Both give the same play. Without the library, or when it refuses a
## decision, the villager plays its tier's policy play.

## The library's class, looked up by name so that every script compiles without it.
const LIBRARY_CLASS: StringName = &"NativeSearch"
## The command that builds the library, named in the error a missing library logs.
const BUILD_COMMAND: String = "bash tools/build_native.sh"
## Inference settings that deal the unseen cards uniformly: candidate deals per deal kept,
## the weight factors for a past decision played otherwise and for another play, and the
## most deals kept.
const UNIFORM: Array[float] = [0.0, 1.0, 1.0, 0.0]

const _RANK: StringName = &"rank_inferred"
const _BEGIN: StringName = &"begin_rank"
const _IS_RANKED: StringName = &"is_ranked"
const _TAKE: StringName = &"take_ranking"
const _ROOMS: StringName = &"last_rooms"

## Runs the rankings `decide` is asked for on threads other than the main one, which the
## library refuses; set by a tool while it plays on worker threads.
static var relay: NativeRelay = null
# True once a ranking that could not be made has been reported in this process.
static var _reported: bool = false

# The library's object, made on the main thread on first use; null without the library.
var _native: Object = null
var _library: StringName
# The decision begun and not yet taken, and its play once known.
var _begun: PlayRanking = null
var _play: BotPlay = null


## Returns how the ranking for `config` deals the unseen cards: weighed by the plays so far
## for a tier that takes stronger plays, uniformly for the others.
static func inference(config: BotConfig) -> PackedFloat64Array:
	if not config.takes_stronger_plays():
		return PackedFloat64Array(UNIFORM)
	var weights: BotWeights = config.weights
	return PackedFloat64Array(
		[weights.infer_oversample, weights.infer_doubt, weights.infer_partial, weights.infer_pool]
	)


## Returns the library's arguments for ranking `ranking`, for `rank_inferred` and
## `begin_rank`: the rules, weights, position, deal and plays so far, budget and inference.
static func arguments(ranking: PlayRanking) -> Array:
	var position: BotPosition = ranking.position
	var config: BotConfig = position.config
	var weights: BotWeights = config.weights
	var dealt: PackedInt64Array = SearchEncoding.deal(position, ranking.unseen)
	dealt.append_array(SearchEncoding.history(position.view.public))
	var halving: PackedInt64Array = PackedInt64Array(
		[weights.rank_budget, weights.rank_first, weights.rank_keep, PlayRanking.POLICY]
	)
	return [
		SearchEncoding.rules(position.table),
		SearchEncoding.weights(weights),
		SearchEncoding.position(position, ranking.plays),
		dealt,
		halving,
		inference(config),
	]


static func _on_main_thread() -> bool:
	return OS.get_thread_caller_id() == OS.get_main_thread_id()


## `library` names the library's class; a test may name one that does not exist.
func _init(library: StringName = LIBRARY_CLASS) -> void:
	_library = library


## Returns true when the library is loaded, so plays are ranked.
func has_library() -> bool:
	return ClassDB.class_exists(_library)


## Returns the play of the villager at `view` over its `legal` moves, as Bot.decide_play takes
## them without the budget. Blocks while the ranking runs.
func decide(view: SeatView, legal: Array[Pattern], table: BotTable, config: BotConfig) -> BotPlay:
	if config.scripted != null:
		return Bot.decide_play(view, legal, table, config, BotBudget.unlimited())
	var ranking: PlayRanking = PlayRanking.new(view, legal, table, config)
	if ranking.decided != null:
		return ranking.decided
	if not _can_rank():
		return ranking.policy
	if not _on_main_thread():
		var job: RelayJob = relay.rank(arguments(ranking))
		return _chosen(ranking, job.results, job.rooms)
	var results: PackedInt32Array = _library_object().callv(_RANK, arguments(ranking))
	return _chosen(ranking, results, _native.call(_ROOMS))


## Starts deciding the play `request` asks for and returns at once; call on the main thread.
## A play that needs no ranking is known at once. A decision begun earlier and not taken is
## dropped.
func begin(request: SearchRequest) -> void:
	if _begun != null:
		# The library's object lets a ranking it still runs end on its own when freed.
		_native = null
	_begun = null
	_play = null
	var config: BotConfig = request.config
	if config.scripted != null:
		_play = Bot.decide_play(
			request.view, request.legal, request.table, config, BotBudget.unlimited()
		)
		return
	var ranking: PlayRanking = PlayRanking.new(request.view, request.legal, request.table, config)
	_play = ranking.decided
	if _play != null:
		return
	if not _can_rank() or not _library_object().callv(_BEGIN, arguments(ranking)):
		_play = ranking.policy
		return
	_begun = ranking


## Returns true once the play begun with `begin` is known, so `take` will not wait.
func is_ranked() -> bool:
	if _play != null:
		return true
	return _begun != null and _native.call(_IS_RANKED)


## Returns true while a ranking runs on the library's thread.
func is_running() -> bool:
	return _begun != null


## Returns the play begun with `begin`, waiting for its ranking if it still runs, and forgets
## it. Null when none was begun.
func take() -> BotPlay:
	finish()
	var play: BotPlay = _play
	_play = null
	return play


## Waits for a running ranking and keeps its play for `take`, so nothing runs afterwards.
func finish() -> void:
	if _begun == null:
		return
	var results: PackedInt32Array = _native.call(_TAKE)
	_play = _chosen(_begun, results, _native.call(_ROOMS))
	_begun = null


func _chosen(ranking: PlayRanking, results: PackedInt32Array, rooms: PackedInt32Array) -> BotPlay:
	if not ranking.read(results, rooms):
		return ranking.policy
	return PlayChoice.choose(ranking)


# True when a ranking can be made here: the library is loaded and this is the main thread or
# a relay serves this one. Reports the first time it cannot.
func _can_rank() -> bool:
	if has_library() and (_on_main_thread() or relay != null):
		return true
	if not _reported:
		_reported = true
		var reason: String = (
			"the native search library is not loaded; build it with %s" % BUILD_COMMAND
			if not has_library()
			else "the library is called off the main thread with no relay"
		)
		push_error("Villagers play their tiers' policy plays: %s." % reason)
	return false


func _library_object() -> Object:
	if _native == null:
		_native = ClassDB.instantiate(_library)
	return _native
