class_name SearchHabits
extends RefCounted
## Side B's habit in a match of tools/search_styles.gd and side A's model of it: a bonus per
## hand type that every B seat adds to the plays it scores, as BotConfig.type_bias does, and
## the bonus A's ranking gives B's seats in its rollouts and, when asked, in the replay that
## weighs dealt worlds.

## How side A's ranking models side B: not at all, in its rollouts, or in its rollouts and
## the replay of the round so far.
enum Model { NONE, ROLLOUTS, BOTH }

## The models by the name --model takes.
const MODELS: Dictionary[String, Model] = {
	"none": Model.NONE,
	"rollouts": Model.ROLLOUTS,
	"both": Model.BOTH,
}
## Joins the names of hand-type groups in --their-liking and in the report.
const JOIN: String = "+"
## Separates the groups from the size in --their-liking.
const SIZE_MARK: String = ":"

## The hand types B's seats like.
var liked: Array[Pattern.Type] = []
## The names of the groups B likes, joined by JOIN.
var liked_names: String = ""
## Bonus B's seats add to a play of a liked type, in the scorer's units: points of hand value,
## where PlayerStyle.mirror gives a type's share of the player's plays times 2.0.
var size: float = 0.0
## How A's ranking models B.
var model: Model = Model.NONE
## Bonus A's model gives B's seats for a liked type, in the same units as `size`.
var model_size: float = 0.0


## Reads --their-liking GROUPS:SIZE, GROUPS being names of `groups` (each a list of
## Pattern.Type) joined by JOIN, --model and --model-size (the true size unless given).
## Records a fault on `options` for a value it cannot read.
static func from_options(options: ToolOptions, groups: Dictionary[String, Array]) -> SearchHabits:
	var habits: SearchHabits = SearchHabits.new()
	var liking: String = options.text("their-liking")
	if not liking.is_empty():
		var parts: PackedStringArray = liking.split(SIZE_MARK)
		if parts.size() != 2 or not parts[1].is_valid_float():
			options.refuse("--their-liking takes GROUPS:SIZE, not '%s'." % liking)
			return habits
		for group: String in parts[0].split(JOIN):
			if not groups.has(group):
				options.refuse(
					"--their-liking names %s, not '%s'." % [", ".join(groups.keys()), group]
				)
				return habits
			habits.liked.append_array(groups[group])
		habits.liked_names = parts[0]
		habits.size = parts[1].to_float()
	var model_name: String = options.text("model", "none")
	if not MODELS.has(model_name):
		options.refuse("--model takes none, rollouts or both, not '%s'." % model_name)
	habits.model = MODELS[model_name] if MODELS.has(model_name) else Model.NONE
	habits.model_size = options.number("model-size", habits.size)
	return habits


## Returns the type bias every B seat plays with: `size` for each liked type, or empty when B
## likes nothing.
func their_bias() -> PackedFloat32Array:
	return _row(size) if not liked.is_empty() else PackedFloat32Array()


## Returns each seat's bonus per hand type in A's rollouts when A's seat `seat` decides with
## the landlord at `landlord`: B's seats get `model_size` for the liked types and A's seats
## nothing; empty when A does not model B.
func model_rows(seat: int, landlord: int) -> Array[PackedFloat32Array]:
	var rows: Array[PackedFloat32Array] = []
	if model == Model.NONE or liked.is_empty():
		return rows
	var a_is_landlord: bool = seat == landlord
	for other: int in Seats.COUNT:
		var is_b: bool = (other == landlord) != a_is_landlord
		rows.append(_row(model_size) if is_b else PackedFloat32Array())
	return rows


## Returns true when A's replay of the round so far also plays B's seats with the model.
func in_replay() -> bool:
	return model == Model.BOTH


## Returns the share of the plays in `type_counts`, indexed by Pattern.Type with passes left
## out, whose type B likes; 0 when it likes none or there are no plays.
func liked_share(type_counts: PackedInt32Array) -> float:
	var total: int = 0
	var liked_count: int = 0
	for type: int in type_counts.size():
		if type == Pattern.Type.PASS:
			continue
		total += type_counts[type]
		if liked.has(type):
			liked_count += type_counts[type]
	return float(liked_count) / total if total > 0 else 0.0


## Returns the habit's values in the report's order: the liked groups, the size, the model's
## name and its size.
func settings() -> Array:
	return [liked_names, size, MODELS.find_key(model), model_size]


func _row(bonus: float) -> PackedFloat32Array:
	var row: PackedFloat32Array = PackedFloat32Array()
	row.resize(Pattern.Type.size())
	for type: Pattern.Type in liked:
		row[type] = bonus
	return row
