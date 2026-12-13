class_name SearchStyle
extends RefCounted
## A villager under measurement: a name and the config it plays by, whose tier and traits
## (liking, room, grudge) decide how it chooses from a ranking of its plays.

## The villager's name in reports.
var name: String
## The config the villager plays by; its search seed is set per deal.
var config: BotConfig


func _init(style_name: String, villager_config: BotConfig) -> void:
	name = style_name
	config = villager_config


## Returns true when this villager likes plays of `play`'s type.
func likes(play: Pattern) -> bool:
	return config.liking_for(play.type) > 0.0


## Returns the hand types this villager likes.
func liked_types() -> Array[Pattern.Type]:
	var liked: Array[Pattern.Type] = []
	for type: int in config.liking.size():
		if config.liking[type] > 0.0:
			liked.append(type as Pattern.Type)
	return liked


## Returns the largest liking of any hand type, in win-rate points.
func liking() -> float:
	var most: float = 0.0
	for value: float in config.liking:
		most = maxf(most, value)
	return most


## Returns a copy whose liked types are liked by `size` and whose room is `room`, or the
## same traits where a value is negative.
func retuned(size: float, room: float) -> SearchStyle:
	var tuned: BotConfig = config.copy()
	if size >= 0.0:
		for type: Pattern.Type in liked_types():
			tuned.liking[type] = size
	if room >= 0.0:
		tuned.room = room
	return SearchStyle.new(name, tuned)
