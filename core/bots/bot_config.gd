class_name BotConfig
extends RefCounted
## Settings that make one bot play differently from another: tier, weights and traits.

## How a bot decides: Easy plays greedily, Medium uses the scored policy, Hard also reads
## the table, Expert also takes a play its rollouts find stronger than its policy's.
enum Tier { EASY, MEDIUM, HARD, EXPERT }

## Default scoring and decision weights.
const DEFAULT_WEIGHTS: BotWeights = preload("res://data/bots/default_weights.tres")
## Values each personality trait level sets; used by from_personality and take_traits.
const TABLE: PersonalityTable = preload("res://data/bots/personality_table.tres")
## Upper bound of cooperation, a probability.
const MAX_COOPERATION: float = 1.0

## Scoring and decision weights. Shared between copies and never modified.
var weights: BotWeights
## How this bot decides; fixed at construction.
var tier: Tier
## Seed for the rolls of a decision and the deals of the unseen cards a ranking plays; set by
## the run from its ai stream.
var search_seed: int
## Added to the card count at which this bot treats a landlord as running away; higher
## means it bombs sooner. 0 until a personality sets it.
var bomb_shift: float = 0.0
## Probability (0 to 1) that this bot passes on its teammate's play; 1 until a personality
## sets it.
var cooperation: float = 1.0
## Cooperation added while the player is this bot's teammate, from the family's memory of
## the player. Set by the run each round; 0 otherwise.
var loyalty: float = 0.0
## Probability (0 to 1) that this bot declares its true need in a Mutual Aid trade.
var honesty: float = 1.0
## Fraction of true need added when lying.
var lie_share: float = 0.0
## Subtracted from the bid thresholds; higher means bidding on weaker hands.
var ambition: float = 0.0
## Score added per point of memory when answering a seat this bot holds a grudge against.
var grudge: float = 0.0
## Grudge memory per seat, from villager memory.
var memory: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0])
## Probability (0 to 1) that this bot tries on a decision; otherwise it slacks.
var effort: float = 1.0
## Win-rate points added to a ranked play's worth by its type, indexed by Pattern.Type.
## Empty for none.
var liking: PackedFloat32Array = PackedFloat32Array()
## Win-rate points added to a peasant's ranked play per unit of room it leaves its side: the
## landlord cannot beat the standing play without a bomb or the rocket, and the partner owns
## it or can. 0 until a personality sets it.
var room: float = 0.0
## Authored villager that answers every decision instead of the tiers, or null. Set by the
## run that holds the script.
var scripted: ScriptedVillager = null
## True once PlayerStyle.mirror has set ambition and liking to copy the player; take_traits
## then keeps them.
var mirrored: bool = false


func _init(
	bot_weights: BotWeights = DEFAULT_WEIGHTS, bot_tier: Tier = Tier.HARD, seed_value: int = 0
) -> void:
	weights = bot_weights
	tier = bot_tier
	search_seed = seed_value


## Returns a config of the personality's tier with its five traits applied.
static func from_personality(personality: Personality, seed_value: int = 0) -> BotConfig:
	var tier_value: Tier = personality.tier
	var config: BotConfig = BotConfig.new(DEFAULT_WEIGHTS, tier_value, seed_value)
	config.take_traits(personality)
	return config


## Applies the personality's traits and the hand types it likes. The tier is unchanged, and
## so are the ambition and liking of a mirrored bot.
func take_traits(personality: Personality) -> void:
	bomb_shift = TABLE.bomb_aggression[personality.bomb_aggression]
	cooperation = TABLE.cooperation[personality.cooperation]
	room = TABLE.room[personality.cooperation]
	honesty = TABLE.honesty[personality.honesty]
	lie_share = TABLE.lie_share[personality.honesty]
	grudge = TABLE.grudge[personality.grudge]
	if mirrored:
		return
	ambition = TABLE.ambition[personality.ambition]
	liking = PackedFloat32Array()
	if not personality.liked.is_empty():
		liking.resize(Pattern.Type.size())
		for type: Pattern.Type in personality.liked:
			liking[type] = TABLE.liking[personality.liking]


## Returns a copy that shares nothing the run changes. Weights and script are shared
## because nothing changes them during play.
func copy() -> BotConfig:
	var clone: BotConfig = BotConfig.new(weights, tier, search_seed)
	clone.bomb_shift = bomb_shift
	clone.cooperation = cooperation
	clone.loyalty = loyalty
	clone.honesty = honesty
	clone.lie_share = lie_share
	clone.ambition = ambition
	clone.grudge = grudge
	clone.memory = memory.duplicate()
	clone.effort = effort
	clone.liking = liking.duplicate()
	clone.room = room
	clone.scripted = scripted
	clone.mirrored = mirrored
	return clone


## Returns cooperation plus loyalty, capped at MAX_COOPERATION and never below cooperation.
func team_cooperation() -> float:
	return maxf(cooperation, minf(cooperation + loyalty, MAX_COOPERATION))


## Returns room plus loyalty times the table's loyalty room, never above the room of the
## highest cooperation level.
func team_room() -> float:
	var highest: float = TABLE.room[Personality.Level.HIGH]
	return minf(highest, room + loyalty * TABLE.loyalty_room)


## Returns the win-rate points a ranked play of this bot gains per unit of room when it sits
## as a peasant beside `teammate`: the team room, turned toward spite as the grudge against
## the teammate grows.
func room_weight(teammate: int) -> float:
	var spite: float = grudge * memory[teammate]
	var turned: float = spite / (1.0 + spite)
	return team_room() * (1.0 - turned) - TABLE.spite_room * turned


## Returns the win-rate points a ranked play of `type` gains from this bot's liking.
func liking_for(type: Pattern.Type) -> float:
	return 0.0 if liking.is_empty() else liking[type]


## Returns true for a tier that takes a play its rollouts find stronger than its policy's
## (Expert). The other tiers count no play as winning more than their policy's.
func takes_stronger_plays() -> bool:
	return tier == Tier.EXPERT


## Returns the config rollouts play by.
func rollout_config() -> BotConfig:
	return BotConfig.new(weights, Tier.MEDIUM)


## Returns true for tiers that count cards, block endgames and use seat roles (Hard up).
func reads_the_table() -> bool:
	return tier >= Tier.HARD
