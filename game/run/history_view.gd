class_name HistoryView
extends RefCounted
## Text lines for the village history page: one line per finished run, one per family per
## Quota of the run in progress, and one per entry in the family's file.

## String key of each kind of deed, in SetSummary.Kind order.
const DEEDS: Array[String] = [
	"hist.deed.fed", "hist.deed.bombed", "hist.deed.denounced", "hist.deed.betrayed"
]
## Counts up to this are written as words, larger ones as numbers.
const WORDED: int = 3
## String key format for a figure named by an entry in the family's file.
const FILE_FIGURE: String = "hist.file.figure.%s"


## Returns one line per finished run in `profile`, newest first; empty when none finished.
static func generations(profile: SaveService) -> PackedStringArray:
	var lines: PackedStringArray = []
	var history: Array[HistoryEntry] = Profile.read(profile).history
	for index: int in range(history.size() - 1, -1, -1):
		lines.append(line(history[index]))
	return lines


## Returns the line for one finished run, such as "Generation 3. Lean Years. Peasant.
## Year 8.", followed by "Not at roll call: Li and Chen." when families died.
static func line(entry: HistoryEntry) -> String:
	var class_key: String = (
		"end.class.landlord" if entry.class_id == HistoryEntry.LANDLORD else "end.class.peasant"
	)
	var values: Dictionary[String, Variant] = {
		"number": entry.generation,
		"ending": TranslationServer.translate(Endings.title_key(entry.outcome)),
		"class": TranslationServer.translate(class_key),
		"year": entry.year,
	}
	var text: String = TranslationServer.translate("hist.generation").format(values)
	if entry.dead.is_empty():
		return text
	var names: PackedStringArray = []
	for name_key: String in entry.dead:
		names.append(TranslationServer.translate(name_key))
	return (
		text
		+ " "
		+ TranslationServer.translate("hist.not_at_roll_call").format(
			{"names": EndingView.joined(names)}
		)
	)


## Returns the run's Quota lines, such as "Quota 1. Wang: fed twice." for each family a Quota
## touched, or "Quota 3. Nothing to record." Families are in roster order (the table's when
## there is no roster), so a loaded run reads like a live one. `name_of` maps a family id to
## its display name.
static func run_lines(state: RunState, name_of: Callable) -> PackedStringArray:
	var order: Array[String] = []
	for entry: RosterEntry in state.roster:
		order.append(entry.family_id)
	if order.is_empty():
		order = state.table.duplicate()
	var lines: PackedStringArray = []
	for summary: SetSummary in state.summaries:
		var number: int = summary.set_number + 1
		var before: int = lines.size()
		var families: Array[String] = order.duplicate()
		for family: String in summary.counts:
			if not families.has(family):
				families.append(family)
		for family: String in families:
			var deeds: String = deeds_of(summary, family)
			if deeds.is_empty():
				continue
			var values: Dictionary[String, Variant] = {
				"number": number, "name": str(name_of.call(family)), "deeds": deeds
			}
			lines.append(TranslationServer.translate("hist.quota_line").format(values))
		if lines.size() == before:
			lines.append(
				TranslationServer.translate("hist.quota_nothing").format({"number": number})
			)
	return lines


## Returns what happened to `family` in `summary`, such as "bombed once, denounced once",
## or "" when nothing did.
static func deeds_of(summary: SetSummary, family: String) -> String:
	var parts: PackedStringArray = []
	for kind: int in DEEDS.size():
		var count: int = summary.count(family, kind as SetSummary.Kind)
		if count > 0:
			parts.append(TranslationServer.translate(DEEDS[kind]).format({"times": times(count)}))
	return ", ".join(parts)


## Returns `count` as "once", "twice", "three times", then "4 times" and up.
static func times(count: int) -> String:
	if count <= WORDED:
		return TranslationServer.translate("hist.times.%d" % count)
	return TranslationServer.translate("hist.times.many").format({"count": count})


## Returns one line per entry in the family's file, oldest first: when it was filed and what
## was corrected or that the papers were altered. Empty while the file is empty.
static func file_lines(profile: SaveService) -> PackedStringArray:
	var lines: PackedStringArray = []
	for entry: FileEntry in Profile.read(profile).file:
		lines.append(file_line(entry))
	return lines


## Returns the line for one file entry, such as "Generation 2, Year 3, Quota 1. The
## brigade's books were corrected to the household's figures for coupons and Famine." An
## entry with no Quota has no date.
static func file_line(entry: FileEntry) -> String:
	var what: String = TranslationServer.translate("hist.file.seal")
	if not entry.figures.is_empty():
		var names: PackedStringArray = []
		for figure: String in RunCorrections.FIGURES:
			if entry.figures.has(figure):
				names.append(TranslationServer.translate(FILE_FIGURE % figure))
		what = TranslationServer.translate("hist.file.corrected").format(
			{"figures": EndingView.joined(names)}
		)
	if entry.year <= 0:
		return what
	var values: Dictionary[String, Variant] = {
		"generation": entry.generation,
		"year": entry.year,
		"quota": entry.quota % SetConfig.SETS_PER_YEAR + 1,
	}
	return TranslationServer.translate("hist.file.when").format(values) + " " + what
