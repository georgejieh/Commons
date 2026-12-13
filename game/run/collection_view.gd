class_name CollectionView
extends RefCounted
## Content of the collection page: every Cadre, Campaign, Directive, Reform and envelope
## either shop can sell, grouped by kind, each open or locked by the profile's finished
## runs. A locked item shows only when it opens.

## String keys of the section headings, indexed by the section constants below.
const SECTION_KEYS: Array[String] = [
	"coll.collective",
	"coll.private",
	"coll.campaigns",
	"coll.directives",
	"coll.reforms",
	"coll.envelopes",
]
## Section index of the Cadres the state store sells.
const COLLECTIVE: int = 0
## Section index of the Cadres the black market sells.
const PRIVATE: int = 1
## Section index of the Campaigns either shop sells.
const CAMPAIGNS: int = 2
## Section index of the Directives.
const DIRECTIVES: int = 3
## Section index of the Reforms.
const REFORMS: int = 4
## Section index of the envelopes either shop sells.
const ENVELOPES: int = 5

## Finished runs that decide which items are open.
var finished_runs: int = 0
var _sections: Array[Array] = []


## Returns the collection as opened by `profile`'s finished runs.
static func of(profile: SaveService) -> CollectionView:
	return for_runs(Profile.read(profile).finished_runs)


## Returns the collection after `runs` finished runs.
static func for_runs(runs: int) -> CollectionView:
	var view: CollectionView = CollectionView.new()
	view.finished_runs = runs
	for _key: String in SECTION_KEYS:
		view._sections.append([])
	for definition: ModifierDef in RunPools.STORE_CADRES.cadres:
		view._add(
			COLLECTIVE,
			definition.unlock_tier,
			definition.id,
			definition.name_key,
			ItemText.cadre(definition)
		)
	for definition: ModifierDef in RunPools.MARKET_CADRES.cadres:
		view._add(
			PRIVATE,
			definition.unlock_tier,
			definition.id,
			definition.name_key,
			ItemText.cadre(definition)
		)
	for definition: CampaignDef in RunCampaigns.all():
		view._add(
			CAMPAIGNS,
			definition.unlock_tier,
			definition.id,
			definition.name_key,
			ItemText.campaign(definition)
		)
	for definition: DirectiveDef in RunPools.DIRECTIVES.directives:
		view._add(
			DIRECTIVES,
			definition.unlock_tier,
			definition.id,
			definition.name_key,
			ItemText.directive(definition)
		)
	for definition: ReformDef in RunReforms.all():
		view._add(
			REFORMS,
			definition.unlock_tier,
			definition.id,
			definition.name_key,
			ItemText.reform(definition)
		)
	for definition: EnvelopeDef in RunPools.STORE.envelopes + RunPools.MARKET.envelopes:
		var rules: String = ItemText.envelope(definition, definition.choices)
		view._add(ENVELOPES, definition.unlock_tier, definition.id, definition.name_key, rules)
	return view


## Returns the section heading keys in order.
func section_keys() -> Array[String]:
	return SECTION_KEYS.duplicate()


## Returns the sheets of `section`, in shop order.
func sheets(section: int) -> Array[UnlockSheet]:
	var found: Array[UnlockSheet] = []
	found.assign(_sections[section])
	return found


## Returns the number of items, open or locked.
func total() -> int:
	var count: int = 0
	for section: Array in _sections:
		count += section.size()
	return count


## Returns the number of open items.
func open_count() -> int:
	var count: int = 0
	for section: Array in _sections:
		for sheet: UnlockSheet in section:
			if sheet.open:
				count += 1
	return count


## Returns the top line giving how many items are open.
func open_line() -> String:
	var values: Dictionary = {"open": open_count(), "total": total()}
	return TranslationServer.translate("coll.open").format(values)


# Adds an item's sheet, open once its tier is unlocked.
func _add(section: int, tier: int, item_id: String, name_key: String, rules: String) -> void:
	var runs_remaining: int = RunUnlocks.runs_left(tier, finished_runs)
	var sheet: UnlockSheet = UnlockSheet.locked(UnlockSheet.runs_line(runs_remaining))
	if runs_remaining == 0:
		var name: String = TranslationServer.translate(name_key)
		sheet = UnlockSheet.opened(item_id, name, rules)
		if section == COLLECTIVE or section == PRIVATE:
			sheet.art_id = item_id
	sheet.index = _sections[section].size()
	_sections[section].append(sheet)
