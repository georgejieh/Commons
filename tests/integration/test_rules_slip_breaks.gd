extends GdUnitTestSuite
## The rules-in-force slip named by its rules' names: a line never starts nor ends with the
## dot between two names (fix 9: the first line ended on a hanging dot), a rule's name never
## breaks inside, and the line that points to the Rules sheet never ends on a line of one
## word (fix 10: "full." stood alone at Largest), with three two-word names at every text
## size on both windows.

## Three debuffs whose names are two words each.
const TWO_WORDS: Array[String] = ["criticism_meeting", "night_shift", "plot_seized"]
## The space that does not break a line.
const NO_BREAK: String = " "

var _app: App


func before_test() -> void:
	AppKit.fresh_saves(self)
	_app = AppKit.make(self)
	_app.new_run(3)


func after_test() -> void:
	Settings.set_value(TextSize.SETTING, 0)
	Saves.run_service().delete()


func test_a_name_and_its_dot_keep_together() -> void:
	var was: Vector2i = get_tree().root.size
	var state: RunState = _app.controller.run_loop().state
	state.debuff_ladder.assign(["", TWO_WORDS[0], TWO_WORDS[1], TWO_WORDS[2]])
	state.round_index = 3
	for level: int in TextSize.count():
		Settings.set_value(TextSize.SETTING, level)
		for screen: Vector2i in ClipCheck.SIZES:
			get_tree().root.size = screen
			var table: TableScreen = _app.show_screen(ScreenId.TABLE, true)
			await await_idle_frame()
			table.skip_events()
			await await_idle_frame()
			var slip: DebuffStrip = table.debuffs
			# Named at its own type: a room a little short of the full form's.
			slip.allow_count = false
			slip.room = 100000.0
			slip.refit()
			slip.room = slip.size.y - 1.0
			slip.refit()
			await await_idle_frame()
			assert_bool(slip.is_named()).is_true()
			_check(slip.lines, "size %d %s" % [level, screen])
	get_tree().root.size = was


func _check(lines: RichTextLabel, where: String) -> void:
	# A no-break space read as a space: one character for one, so the places hold.
	var shown: String = lines.get_parsed_text().replace(NO_BREAK, " ")
	assert_int(lines.get_line_count()).override_failure_message(where).is_greater(0)
	for modifier_id: String in TWO_WORDS:
		var rule_name: String = tr("modifier.%s.name" % modifier_id)
		var at: int = shown.find(rule_name)
		(
			assert_int(at)
			. override_failure_message("%s: %s not shown" % [where, rule_name])
			. is_not_negative()
		)
		var first: int = lines.get_character_line(at)
		var last: int = lines.get_character_line(at + rule_name.length() - 1)
		assert_int(last).override_failure_message("%s: %s broke" % [where, rule_name]).is_equal(
			first
		)
	var pointer: String = tr("table.rules_named")
	var said: int = shown.find(pointer)
	(
		assert_int(said)
		. override_failure_message("%s: %s not shown" % [where, pointer])
		. is_not_negative()
	)
	var last_space: int = pointer.rfind(" ")
	var last_word: int = said + last_space + 1
	var word_before: int = said + pointer.left(last_space).rfind(" ") + 1
	var alone: String = "%s: the pointer's last word stands alone in %s" % [where, shown]
	var paired: bool = lines.get_character_line(last_word) == lines.get_character_line(word_before)
	assert_bool(paired).override_failure_message(alone).is_true()
	var dot: int = shown.find("·")
	while dot >= 0:
		var prior: int = dot - 1
		while prior > 0 and shown[prior] == " ":
			prior -= 1
		var seen: String = "%s: a dot starts a line in %s" % [where, shown]
		var together: bool = lines.get_character_line(dot) == lines.get_character_line(prior)
		assert_bool(together).override_failure_message(seen).is_true()
		var next: int = dot + 1
		while next < shown.length() and shown[next] == " ":
			next += 1
		var hangs: String = "%s: a dot ends a line in %s" % [where, shown]
		var kept: bool = lines.get_character_line(next) == lines.get_character_line(dot)
		assert_bool(kept).override_failure_message(hangs).is_true()
		dot = shown.find("·", dot + 1)
