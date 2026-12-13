class_name SearchHabits
extends RefCounted
## Side B's habits in a match of tools/search_styles.gd and side A's model of them: a bonus per
## hand type that every B seat adds to the plays it scores, as BotConfig.type_bias does; a lead
## habit, under which a B seat that leads by the native rollout policy leads a group of a liked
## hand type when it holds one; or a prototype villager in B's seats. A's ranking can give B's
## seats a bonus and a lead liking in its rollouts and, when asked, in the replay that weighs
## dealt worlds.

## How side A's ranking models side B: not at all, in its rollouts, or in its rollouts and
## the replay of the round so far.
enum Model { NONE, ROLLOUTS, BOTH }

## The models by the name --model takes.
const MODELS: Dictionary[String, Model] = {
	"none": Model.NONE,
	"rollouts": Model.ROLLOUTS,
	"both": Model.BOTH,
}
## Joins the names of hand-type groups in the options and in the report.
const JOIN: String = "+"
## Separates the groups from the size in --their-liking.
const SIZE_MARK: String = ":"
## Lead liking of each liked hand type. The policy only compares likings, so every liked type
## gets the same one.
const LEAD_LIKING: float = 1.0

## The hand types B's seats add a bonus to.
var liked: Array[Pattern.Type] = []
## The names of the groups B adds a bonus to, joined by JOIN.
var liked_names: String = ""
## Bonus B's seats add to a play of a liked type, in the scorer's units: points of hand value,
## where PlayerStyle.mirror gives a type's share of the player's plays times 2.0.
var size: float = 0.0
## The hand types B's seats lead when they hold a group of one; empty for no lead habit.
var lead_liked: Array[Pattern.Type] = []
## The names of the groups B leads by habit, joined by JOIN.
var lead_names: String = ""
## The prototype villager in B's seats, or empty when B is a bot.
var villager_name: String = ""
## How A's ranking models B.
var model: Model = Model.NONE
## Bonus A's model gives B's seats for a liked type, in the same units as `size`.
var model_size: float = 0.0
## The hand types A's model has B's seats lead by habit: B's own unless --model-lead names
## others.
var model_lead: Array[Pattern.Type] = []
## The names of the groups in `model_lead`, joined by JOIN.
var model_lead_names: String = ""


## Reads --their-liking GROUPS:SIZE, --their-lead GROUPS, --their-villager NAME, --model,
## --model-size (the true size unless given) and --model-lead GROUPS (the true lead habit
## unless given), GROUPS being names of `groups` (each a list of Pattern.Type) joined by
## JOIN. Records a fault on `options` for a value it cannot read; the villager's name is
## checked by the caller.
static func from_options(options: ToolOptions, groups: Dictionary[String, Array]) -> SearchHabits:
	var habits: SearchHabits = SearchHabits.new()
	var liking: String = options.text("their-liking")
	if not liking.is_empty():
		var parts: PackedStringArray = liking.split(SIZE_MARK)
		if parts.size() != 2 or not parts[1].is_valid_float():
			options.refuse("--their-liking takes GROUPS:SIZE, not '%s'." % liking)
			return habits
		habits.liked = _types_of(options, "their-liking", parts[0], groups)
		habits.liked_names = parts[0]
		habits.size = parts[1].to_float()
	habits.lead_names = options.text("their-lead")
	habits.lead_liked = _types_of(options, "their-lead", habits.lead_names, groups)
	habits.villager_name = options.text("their-villager")
	var model_name: String = options.text("model", "none")
	if not MODELS.has(model_name):
		options.refuse("--model takes none, rollouts or both, not '%s'." % model_name)
	habits.model = MODELS[model_name] if MODELS.has(model_name) else Model.NONE
	habits.model_size = options.number("model-size", habits.size)
	habits.model_lead_names = options.text("model-lead", habits.lead_names)
	habits.model_lead = _types_of(options, "model-lead", habits.model_lead_names, groups)
	return habits


## Returns the type bias every B seat plays with: `size` for each liked type, or empty when B
## likes nothing.
func their_bias() -> PackedFloat32Array:
	return _row(liked, size) if not liked.is_empty() else PackedFloat32Array()


## Returns the lead liking every B seat plays with, indexed by Pattern.Type.
func their_lead() -> PackedFloat32Array:
	return _row(lead_liked, LEAD_LIKING)


## Returns each seat's bonus per hand type in A's rollouts when A's seat `seat` decides with
## the landlord at `landlord`: B's seats get `model_size` for the liked types and A's seats
## nothing; empty when A does not model a bonus.
func model_rows(seat: int, landlord: int) -> Array[PackedFloat32Array]:
	if model == Model.NONE or liked.is_empty():
		var none: Array[PackedFloat32Array] = []
		return none
	return _b_rows(seat, landlord, _row(liked, model_size))


## Returns each seat's lead liking per hand type in A's rollouts, laid out as `model_rows`:
## B's seats like the types of `model_lead`; empty when A does not model a lead habit.
func model_lead_rows(seat: int, landlord: int) -> Array[PackedFloat32Array]:
	if model == Model.NONE or model_lead.is_empty():
		var none: Array[PackedFloat32Array] = []
		return none
	return _b_rows(seat, landlord, _row(model_lead, LEAD_LIKING))


## Returns true when A's replay of the round so far also plays B's seats with the model.
func in_replay() -> bool:
	return model == Model.BOTH


## Returns the hand types whose leads by B the report counts: B's lead habit, or else the
## types A's model has it lead.
func reported_leads() -> Array[Pattern.Type]:
	return lead_liked if not lead_liked.is_empty() else model_lead


## Returns the share of the plays in `type_counts`, indexed by Pattern.Type with passes left
## out, whose type B adds a bonus to; 0 when it likes none or there are no plays.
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


## Returns the habits' values in the report's order: the groups B adds a bonus to, the size,
## the model's name and size, B's lead habit, B's villager and the lead habit A models.
func settings() -> Array:
	return [
		liked_names,
		size,
		MODELS.find_key(model),
		model_size,
		lead_names,
		villager_name,
		model_lead_names if model != Model.NONE else "",
	]


# The types of the groups named in `names`, joined by JOIN; none for an empty text.
static func _types_of(
	options: ToolOptions, option: String, names: String, groups: Dictionary[String, Array]
) -> Array[Pattern.Type]:
	var types: Array[Pattern.Type] = []
	if names.is_empty():
		return types
	for group: String in names.split(JOIN):
		if not groups.has(group):
			options.refuse("--%s names %s, not '%s'." % [option, ", ".join(groups.keys()), group])
			return types
		types.append_array(groups[group])
	return types


# `row` for B's seats and an empty row for A's, when A's seat `seat` decides.
static func _b_rows(seat: int, landlord: int, row: PackedFloat32Array) -> Array[PackedFloat32Array]:
	var rows: Array[PackedFloat32Array] = []
	var a_is_landlord: bool = seat == landlord
	for other: int in Seats.COUNT:
		var is_b: bool = (other == landlord) != a_is_landlord
		rows.append(row if is_b else PackedFloat32Array())
	return rows


static func _row(types: Array[Pattern.Type], value: float) -> PackedFloat32Array:
	var row: PackedFloat32Array = PackedFloat32Array()
	row.resize(Pattern.Type.size())
	for type: Pattern.Type in types:
		row[type] = value
	return row
