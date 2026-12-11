extends GdUnitTestSuite
## The note that says which debuff moved cards and what moved (DebuffMoments), in the
## fullest table TableWorstCase stands: where it stands and what it says.

const SEED: int = 4303
const SCREENS_AT: Array[Vector2i] = [Vector2i(1920, 1080), Vector2i(1280, 800)]
## The least room, in pixels, between the debuff note and the pieces it keeps off.
const NOTE_CLEAR: float = 8.0
## A villager's name longer than any the village gives, so the note is tried at its widest.
const LONG_NAME: String = "Comrade Ouyang"

var _app: App
var _was_size: Vector2i


func before_test() -> void:
	_was_size = get_tree().root.size
	Saves.use_run_path(TestFolder.of("test_debuff_note") + "run.json")
	Saves.run_service().delete()
	_app = AppKit.make(self)
	_app.new_run(SEED)


func after_test() -> void:
	Settings.set_value(TextSize.SETTING, 0)
	Settings.set_value("reduced_motion", false)
	get_tree().root.size = _was_size
	Saves.run_service().delete()


## The debuff note that says which debuff moved cards stands on the board's centre line,
## NOTE_CLEAR or more from the Campaign leaflets, the Brigade notice, the seat cards and
## their speech scraps, the Cadre board and the kitty's tabs, in the fullest table at
## every text size in both windows (fix 18: it stood over a leaflet and a seat card), at
## its fullest: Redistribution's most cards, the two jokers, given to the longest name, on
## two lines where one would run past the pile's room (fix 20).
func test_the_debuff_note_stands_clear_on_the_centre_line() -> void:
	var problems: PackedStringArray = []
	for level: int in TextSize.count():
		Settings.set_value(TextSize.SETTING, level)
		for screen: Vector2i in SCREENS_AT:
			get_tree().root.size = screen
			Settings.set_value("reduced_motion", true)
			var table: TableScreen = await TableWorstCase.open(_app, self, false)
			TableWorstCase.fill(_app, table, {"intel": true})
			var held: Array[CardInstance] = _app.controller.table.player_cards()
			table.hand_view.mark_kitty([held[0].id(), held[1].id(), held[2].id()])
			await await_idle_frame()
			Settings.set_value("reduced_motion", false)
			var where: String = "size %d %s" % [level, screen]
			var named: String = _longest_name()
			table.moments.names()[2] = named
			var jokers: Array[int] = _jokers()
			var ids: String = "%d,%d" % [jokers[0], jokers[1]]
			var passed: RunEvent = RunEvent.new(RunEvent.Type.CARDS_PASSED, 0, 2, 0.0, ids)
			passed.debuff = "redistribution"
			table.debuff_beats.on_event(passed, false)
			_check_note(table, where, named, problems)
			table.debuff_beats.on_event(RunEvent.new(RunEvent.Type.SET_STARTED), false)
	assert_array(problems).override_failure_message("\n".join(problems)).is_empty()


## The longer of the village's longest name and LONG_NAME.
func _longest_name() -> String:
	var longest: String = PromptLines.longest_seat_name(_app.controller)
	return longest if longest.length() > LONG_NAME.length() else LONG_NAME


## The two jokers' card IDs, the Big Joker first.
func _jokers() -> Array[int]:
	var ids: Array[int] = []
	var deck: Deck = Deck.new()
	for rank: int in [Ranks.BIG_JOKER, Ranks.SMALL_JOKER]:
		for card_id: int in Deck.SIZE:
			if deck.card(card_id).base_rank() == rank:
				ids.append(card_id)
				break
	return ids


func _check_note(
	table: TableScreen, where: String, named: String, problems: PackedStringArray
) -> void:
	var beats: DebuffMoments = table.debuff_beats
	var cards: String = "%s, %s" % [tr("rank.big_joker"), tr("rank.small_joker")]
	var said: String = tr("beat.redistribution.given").format({"cards": cards, "name": named})
	if beats.note_text() != said:
		problems.append("%s: the note says %s" % [where, beats.note_text()])
	var note: Rect2 = beats.note.get_global_rect()
	if absf(note.get_center().x - TableDesk.centre_x()) > 1.0:
		problems.append("%s: the note %s is off the centre line" % [where, note])
	var pieces: Dictionary[String, Rect2] = TableWorstCase.pieces(table)
	var keep: Dictionary[String, Rect2] = {}
	for piece: String in ["Campaign tray", "brigade notice", "left seat", "right seat"]:
		keep[piece] = pieces[piece]
	keep["Cadre board"] = pieces["Cadre board"]
	for seat: int in table.seats:
		var scrap: Control = table.seats[seat].speech_line.get_parent()
		if scrap.is_visible_in_tree():
			keep["scrap %d" % seat] = scrap.get_global_rect()
	for view: CardView in table.hand_view.views():
		var tab: KittyTab = view.kitty_tab()
		if tab.is_visible_in_tree():
			keep["kitty tab %d" % view.card_id] = tab.get_global_rect()
	for piece: String in keep:
		if keep[piece].has_area() and keep[piece].grow(NOTE_CLEAR).intersects(note):
			problems.append(
				(
					"%s: the note %s within %d px of the %s %s"
					% [where, note, NOTE_CLEAR, piece, keep[piece]]
				)
			)
	if not Rect2(Vector2.ZERO, Vector2(get_tree().root.get_visible_rect().size)).encloses(note):
		problems.append("%s: the note %s is off screen" % [where, note])
	ClipCheck.check(beats.note, where, problems)
	print("DEBUFF NOTE %s %s" % [where, note])


## Redistribution's rules say "1 card" when it passes one and "2 cards" when it passes two,
## by the string table's ".one" form (fix 18).
func test_redistribution_rules_count_one_card() -> void:
	var definition: ModifierDef = RunDefinitions.modifiers["redistribution"].duplicate()
	for cards: int in [1, 2]:
		var counted: Dictionary[String, int] = {"cards": cards}
		definition.parameters = counted
		var text: String = CadreText.rules(definition)
		var said: String = "passes %d card%s drawn" % [cards, "" if cards == 1 else "s"]
		assert_str(text).override_failure_message(text).contains(said)
