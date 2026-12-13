class_name PlayerStyle
extends RefCounted
## How the player played one Set: plays per hand type and landlord calls. Mirroring
## families copy it.

## The plays of each hand type in the Set, indexed by Pattern.Type.
var type_counts: PackedInt64Array = PackedInt64Array()
## How many of the player's bids called the landlord seat.
var calls: int = 0
## How many bids the player took.
var bid_turns: int = 0


func _init() -> void:
	type_counts.resize(Pattern.Type.size())


## Builds a style from one Set's events for `player`.
static func from_events(events: Array[RunEvent], player: int) -> PlayerStyle:
	var style: PlayerStyle = PlayerStyle.new()
	for event: RunEvent in events:
		if event.type == RunEvent.Type.BID and event.seat == player:
			style.bid_turns += 1
			style.calls += event.value
		elif event.round_event != null and event.round_event.seat == player:
			if event.round_event.type == RoundEvent.Type.PLAYED:
				style.type_counts[event.round_event.pattern.type] += 1
	return style


## Rebuilds a style from the run save.
static func from_dict(data: Dictionary) -> PlayerStyle:
	var style: PlayerStyle = PlayerStyle.new()
	var counts: Array = data["type_counts"]
	for index: int in mini(counts.size(), style.type_counts.size()):
		style.type_counts[index] = int(counts[index])
	style.calls = int(data["calls"])
	style.bid_turns = int(data["bid_turns"])
	return style


## The style as a map for the run save.
func to_dict() -> Dictionary:
	return {"type_counts": Array(type_counts), "calls": calls, "bid_turns": bid_turns}


## Each hand type's share of all plays in `styles`, 0 to 1.
static func type_shares(styles: Array[PlayerStyle]) -> PackedFloat32Array:
	var shares: PackedFloat32Array = PackedFloat32Array()
	shares.resize(Pattern.Type.size())
	var total: int = 0
	for style: PlayerStyle in styles:
		for type: int in style.type_counts.size():
			shares[type] += style.type_counts[type]
			total += style.type_counts[type]
	if total > 0:
		for type: int in shares.size():
			shares[type] /= total
	return shares


## Fraction of bids that called, across `styles`; 0.5 when there were no bids.
static func bid_rate(styles: Array[PlayerStyle]) -> float:
	var called: int = 0
	var turns: int = 0
	for style: PlayerStyle in styles:
		called += style.calls
		turns += style.bid_turns
	return 0.5 if turns == 0 else float(called) / turns


## Makes `config` play like the player: a liking for each hand type by its share, the most
## played type liked by the pool's style liking and the others in proportion, and ambition
## matching the bid rate. Trait levels do not change them afterwards.
static func mirror(config: BotConfig, styles: Array[PlayerStyle], pool: BossPool) -> void:
	var shares: PackedFloat32Array = type_shares(styles)
	shares[Pattern.Type.PASS] = 0.0
	var most: float = 0.0
	for share: float in shares:
		most = maxf(most, share)
	var liking: PackedFloat32Array = PackedFloat32Array()
	liking.resize(shares.size())
	if most > 0.0:
		for type: int in shares.size():
			liking[type] = pool.style_liking * shares[type] / most
	config.liking = liking
	config.ambition = (bid_rate(styles) - 0.5) * pool.ambition_span
	config.mirrored = true
	# A copy of the player never plays below Medium.
	if config.tier < BotConfig.Tier.MEDIUM:
		config.tier = BotConfig.Tier.MEDIUM
