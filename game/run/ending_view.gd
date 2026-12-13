class_name EndingView
extends RefCounted
## The ending screen's content for a finished run, as plain values with all text filled in.
## Built from the run state alone, so a save loaded at the run's end shows the same page.

## Id of the ending or death.
var id: String = ""
## True when the run ended in a death rather than an ending.
var death: bool = false
## Heading of the ending's page.
var title: String = ""
## Paragraph under the heading, with the family name and the Year filled in.
var text: String = ""
## Famine at the end of the run.
var famine: int = 0
## Denunciation at the end of the run.
var denunciation: int = 0
## True when the family ended the run as a landlord.
var landlord: bool = false
## The epilogue's lines, filled in, in order.
var lines: Array[String] = []
## Historical note under the epilogue, or empty for an ending without one.
var note: String = ""
## Decorative Chinese text for the title card, or empty.
var seal: String = ""
## The player's full name in this run, shown under the eyebrow.
var player_name: String = ""


## Builds the view for `state`. `surname` is the player's family name.
static func of(state: RunState, surname: String) -> EndingView:
	var params: EndingParams = Endings.DEFAULT_PARAMS
	var view: EndingView = EndingView.new()
	view.id = Endings.outcome(state, RunDefaults.METERS, params)
	view.death = Endings.is_death(view.id)
	view.title = TranslationServer.translate(Endings.title_key(view.id))
	var text_values: Dictionary[String, Variant] = {"surname": surname, "year": state.year}
	view.text = TranslationServer.translate(Endings.text_key(view.id)).format(text_values)
	view.famine = state.famine
	view.denunciation = state.denunciation
	view.landlord = YearClass.is_landlord(state)
	var epilogue: Array[EpilogueLine] = Endings.epilogue(
		state, view.id, RunDefaults.VILLAGE, RunDefaults.MEMORY, params
	)
	for line: EpilogueLine in epilogue:
		var names: PackedStringArray = []
		for name_key: String in line.name_keys:
			names.append(TranslationServer.translate(name_key))
		# The dead line's key lists its names with commas; the others join them with "and".
		var values: Dictionary[String, Variant] = {
			"name": joined(names), "surname": surname, "names": ", ".join(names)
		}
		view.lines.append(TranslationServer.translate(line.key).format(values))
	if Endings.NOTED.has(view.id):
		view.note = TranslationServer.translate(Endings.NOTE_KEY)
	view.seal = params.seals.get(view.id, "")
	view.player_name = TranslationServer.translate("end.name").format(
		{"name": Surnames.full_name(state.names.player_given_name(), surname)}
	)
	return view


## Joins surnames for one line, in roster order: "Sun", "Sun and Gao", "Sun, Gao and Ma".
static func joined(names: PackedStringArray) -> String:
	if names.size() <= 1:
		return "" if names.is_empty() else names[0]
	if names.size() == 2:
		return TranslationServer.translate("list.pair").format({"a": names[0], "b": names[1]})
	var rest: String = ", ".join(names.slice(0, names.size() - 1))
	return TranslationServer.translate("list.last").format({"rest": rest, "last": names[-1]})
