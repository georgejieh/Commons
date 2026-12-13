class_name RunRecord
extends RefCounted
## A save: the run state at the last Set boundary, the player's commands since, and the plays
## searching villagers made since. Replaying them rebuilds any moment exactly.
## RunRecordMigrations upgrades old saves; RunRecordCheck validates them.

## Fields each command type's replay reads. Values are Arrays because a constant of
## PackedStringArray values is read incorrectly in Godot 4.7.2.
const COMMAND_FIELDS: Dictionary[String, Array] = {
	"bid": ["claim"],
	"swap": ["hand", "plot"],
	"play": ["cards"],
	"need": ["need"],
	"shop": [],
	"buy": ["slot"],
	"reroll": [],
	"market_buy": ["slot"],
	"market_reroll": [],
	"upgrade": ["kind"],
	"plot_card": ["slot"],
	"directive": ["slot"],
	"campaign": ["slot", "cards"],
	"begin": [],
	"campaign_buy": ["slot"],
	"market_campaign": ["slot"],
	"reform": ["slot"],
	"envelope_buy": ["slot"],
	"market_envelope": ["slot"],
	"envelope_pick": ["index"],
	"books": ["figures"],
	"sell_cadre": ["index", "market"],
	"sell_campaign": ["index", "market"],
	"mark_card": ["card", "market"],
	"deck_card": ["slot", "out"],
}
## Key marking a record whose searching-villager plays were written.
const WRITTEN_KEY: String = "decisions_written"

## The saved run state at the last Set start or end.
var checkpoint: Dictionary = {}
## The player's commands since the checkpoint, in order, each a map of its fields.
var commands: Array[Dictionary] = []
## Every play a searching villager made since the checkpoint, in order.
var decisions: Array[Dictionary] = []


## Rebuilds the loop from save `data` by replaying its commands. Returns null when a saved
## command or decision no longer applies. `searcher` decides searching villagers after the
## replay ends. With `outside`, searches are answered from outside the loop, so a villager the
## record ends before is left undecided. `weights`, if given, replace the searching villagers'
## own from the replay on.
static func resume(
	data: Dictionary,
	configs: Array[BotConfig],
	sets: SetConfig = SetConfig.new(),
	params: RunParams = RunDefaults.PARAMS,
	pool: Array[ModifierDef] = RunPools.DEBUFFS.debuffs,
	meters: MeterTable = RunDefaults.METERS,
	searcher: Callable = Callable(),
	outside: bool = false,
	weights: BotWeights = null
) -> RunLoop:
	var loop: RunLoop = RunLoop.new(
		RunState.from_dict(data["checkpoint"]), configs, sets, params, pool, meters
	)
	# Start the loop's own record from the same checkpoint, so its next save keeps it even
	# before a new Set starts.
	loop.record.mark(loop.state)
	loop.decisions.searcher = searcher
	loop.decisions.answered_outside = outside
	loop.decisions.weights = weights
	# Before the checkpoint resumes, since villagers can act before the first command.
	var written: Array[Dictionary] = []
	written.assign(data.get("decisions", []))
	var recorded: Array = data["commands"]
	loop.decisions.begin_replay(written, bool(data.get(WRITTEN_KEY, false)), recorded.size())
	loop.resume_at_checkpoint()
	for command: Dictionary in recorded:
		loop.decisions.next_command()
		if loop.decisions.failed() or _replay(loop, command) != RunLoop.Reason.OK:
			return null
	if not loop.decisions.end_replay():
		return null
	return loop


static func _replay(loop: RunLoop, command: Dictionary) -> RunLoop.Reason:
	match str(command["type"]):
		"bid":
			return loop.player_bid(bool(command["claim"]))
		"swap":
			return loop.player_swap(_ids(command["hand"]), _ids(command["plot"]))
		"play":
			# A reading is saved only when the cards can be read more than one way.
			var reading: Pattern = ReadingCodec.decode(command.get(ReadingCodec.KEY))
			return loop.player_play(_ids(command["cards"]), reading)
		"need":
			return loop.player_need(int(command["need"]))
		"shop":
			return loop.open_shop()
		"buy":
			return loop.player_buy(int(command["slot"]))
		"reroll":
			return loop.player_reroll()
		"market_buy":
			# Older records have no rank.
			var rank: int = int(command.get("rank", Ranks.INVALID))
			return loop.player_market_buy(int(command["slot"]), rank)
		"market_reroll":
			return loop.player_market_reroll()
		"upgrade":
			return loop.player_upgrade(str(command["kind"]))
		"plot_card":
			return loop.player_plot_card(int(command["slot"]))
		"directive":
			return loop.player_directive(int(command["slot"]))
		"campaign":
			return loop.player_campaign(int(command["slot"]), _ids(command["cards"]))
		"begin":
			return loop.player_begin()
		"campaign_buy":
			return loop.player_campaign_buy(int(command["slot"]))
		"market_campaign":
			return loop.player_market_campaign(int(command["slot"]))
		"reform":
			return loop.player_reform(int(command["slot"]))
		"envelope_buy":
			return loop.player_envelope_buy(int(command["slot"]))
		"market_envelope":
			return loop.player_market_envelope(int(command["slot"]))
		"envelope_pick":
			# Only a deck card pick names the slot it replaces.
			var out: int = int(command.get("out", Deck.NO_SLOT))
			return loop.player_envelope_pick(int(command["index"]), out)
		"books":
			return loop.player_books(command["figures"])
		"sell_cadre":
			return loop.player_sell_cadre(int(command["index"]), bool(command["market"]))
		"sell_campaign":
			return loop.player_sell_campaign(int(command["index"]), bool(command["market"]))
		"mark_card":
			return loop.player_mark_card(int(command["card"]), bool(command["market"]))
		"deck_card":
			return loop.player_deck_card(int(command["slot"]), int(command["out"]))
	return RunLoop.Reason.ILLEGAL


## Converts JSON numbers, which parse as floats, to int IDs.
static func _ids(values: Array) -> Array[int]:
	var ids: Array[int] = []
	for value: Variant in values:
		ids.append(int(value))
	return ids


## Takes a new checkpoint from `state` and clears the commands and decisions before it.
func mark(state: RunState) -> void:
	checkpoint = state.to_dict()
	commands.clear()
	decisions.clear()


## Appends a player command.
func add(command: Dictionary) -> void:
	commands.append(command)


## Records a searching villager's play: `seat`, `card_ids` (empty for a pass) and the
## `reading` when the cards can be read more than one way.
func decide(seat: int, card_ids: Array[int], reading: Pattern = null) -> void:
	var entry: Dictionary = {"seat": seat, "cards": card_ids.duplicate()}
	if reading != null:
		entry[ReadingCodec.KEY] = ReadingCodec.encode(reading)
	decisions.append(entry)


## Returns the record as save data, marked as holding written decisions.
func to_dict() -> Dictionary:
	return {
		"checkpoint": checkpoint.duplicate(true),
		"commands": commands.duplicate(true),
		"decisions": decisions.duplicate(true),
		WRITTEN_KEY: true,
	}
