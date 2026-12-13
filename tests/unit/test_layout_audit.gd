extends GdUnitTestSuite
## The layout audit (tools/layout_audit.gd) finds each fault it targets and passes a clean
## page: overlapping text, text partly under another paper, text clipped by its own box, text
## outside the screen or its paper, and type below the minimum size. By-design cases are
## ignored: a piece in flight, and a slip over the paper of the word it was opened from.

const AUDIT: GDScript = preload("res://tools/layout_audit.gd")

var _page: Control


func before_test() -> void:
	_page = auto_free(Control.new())
	_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_page.size = Vector2(1920, 1080)
	get_tree().root.add_child(_page)


func _label(text: String, label_position: Vector2, parent: Control = null) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 24)
	(parent if parent != null else _page).add_child(label)
	label.position = label_position
	return label


func _paper(paper_rect: Rect2) -> Panel:
	var paper: Panel = Panel.new()
	paper.add_theme_stylebox_override("panel", StyleBoxFlat.new())
	_page.add_child(paper)
	paper.position = paper_rect.position
	paper.size = paper_rect.size
	return paper


func _found() -> String:
	await await_idle_frame()
	await await_idle_frame()
	var audit: RefCounted = AUDIT.new()
	return _mine(audit.call("check", get_tree().root))


func test_a_clean_page_has_no_finding() -> void:
	_label("audit-one", Vector2(100, 100))
	_label("audit-two", Vector2(100, 200))
	assert_str(await _found()).is_empty()


func test_text_over_text_is_found() -> void:
	_label("audit-under words", Vector2(100, 100))
	_label("audit-over words", Vector2(140, 108))
	assert_str(await _found()).contains("OVERLAP")


func test_text_partly_under_another_paper_is_found() -> void:
	_label("audit-covered line of words", Vector2(100, 100))
	_paper(Rect2(220, 60, 400, 200))
	assert_str(await _found()).contains("COVERED")


func test_text_cut_by_its_box_is_found() -> void:
	var cut: Label = _label("audit-cut " + "word ".repeat(40), Vector2(100, 100))
	cut.autowrap_mode = TextServer.AUTOWRAP_WORD
	cut.clip_text = true
	cut.size = Vector2(200, 40)
	assert_str(await _found()).contains("CLIPPED")


func test_text_off_the_screen_or_its_paper_is_found() -> void:
	_label("audit-off the screen", Vector2(1850, 100))
	var sheet: Panel = _paper(Rect2(300, 500, 200, 80))
	_label("audit-off its paper by far", Vector2(60, 20), sheet)
	var found: String = await _found()
	assert_str(found).contains("OFFSCREEN")
	assert_str(found).contains("OFF-PAPER")


func test_small_type_is_found() -> void:
	var small: Label = _label("audit-small", Vector2(100, 100))
	small.add_theme_font_size_override("font_size", 12)
	assert_str(await _found()).contains("SMALL")


func test_a_slip_over_the_row_it_explains_is_by_design_but_over_another_is_found() -> void:
	var row: HBoxContainer = HBoxContainer.new()
	_page.add_child(row)
	row.position = Vector2(100, 400)
	var explained: Label = _label("audit-the card explained", Vector2.ZERO, row)
	var neighbour_label: Label = _label("audit-its neighbour", Vector2.ZERO, row)
	var elsewhere: Label = _label("audit-another page's line", Vector2(100, 700))
	var slip: DetailSlip = DetailSlip.new()
	_page.add_child(slip)
	slip.show_for(explained, "slip title", "slip rule")
	await await_idle_frame()
	var neighbour: Rect2 = neighbour_label.get_global_rect()
	slip.global_position = neighbour.position + Vector2(neighbour.size.x * 0.5, -10.0)
	var found: String = await _found()
	assert_str(found).not_contains("audit-its neighbour")
	slip.global_position = elsewhere.global_position + Vector2(elsewhere.size.x * 0.5, -10.0)
	assert_str(await _found()).contains('COVERED "audit-another page')


## A stall's single offer sits in its own holder, and the slip names which row it is in.
func test_a_slip_in_a_low_row_may_lie_over_that_row() -> void:
	var offers: HBoxContainer = HBoxContainer.new()
	offers.add_to_group(SlipPlacer.LOW_ROW)
	_page.add_child(offers)
	offers.position = Vector2(600, 600)
	var held: Array[PanelContainer] = []
	for words: String in ["audit-explained offer", "audit-offer beside it"]:
		var holder: HBoxContainer = HBoxContainer.new()
		offers.add_child(holder)
		var panel: PanelContainer = PanelContainer.new()
		panel.add_theme_stylebox_override("panel", StyleBoxFlat.new())
		panel.custom_minimum_size = Vector2(240, 120)
		holder.add_child(panel)
		_label(words, Vector2.ZERO, panel)
		held.append(panel)
	var slip: DetailSlip = DetailSlip.new()
	_page.add_child(slip)
	slip.show_for(held[0], "slip title", "slip rule")
	await await_idle_frame()
	slip.global_position = held[1].global_position + Vector2(120.0, -10.0)
	assert_str(await _found()).is_empty()


func test_cards_of_one_fan_are_by_design_but_another_paper_over_a_card_is_found() -> void:
	var kind: GDScript = GDScript.new()
	kind.source_code = "extends Control\n"
	assert_int(kind.reload()).is_equal(OK)
	var fan: Control = Control.new()
	_page.add_child(fan)
	var under: Control = _card(fan, kind, "audit-the card under", Vector2(100, 100))
	_card(fan, kind, "audit-the card over", Vector2(220, 60))
	assert_str(await _found()).not_contains("COVERED")
	under.position = Vector2(100, 400)
	var stranger: Control = _card(fan, null, "audit-a stranger", Vector2(220, 360))
	assert_object(stranger).is_not_null()
	assert_str(await _found()).contains('COVERED "audit-the card under')


## Creates a card in `fan`: its words, with a paper of its own over them, like a card face.
func _card(fan: Control, kind: GDScript, words: String, card_position: Vector2) -> Control:
	var card: Control = Control.new()
	card.set_script(kind)
	fan.add_child(card)
	card.position = card_position
	_label(words, Vector2.ZERO, card)
	var face: Panel = Panel.new()
	face.add_theme_stylebox_override("panel", StyleBoxFlat.new())
	card.add_child(face)
	face.position = Vector2(0, 40)
	face.size = Vector2(400, 200)
	return card


func test_type_at_the_games_least_is_not_small() -> void:
	var least: Label = _label("audit-at the least", Vector2(100, 100))
	least.add_theme_font_size_override("font_size", SettingsStore.DEFAULTS.least_text_px)
	assert_str(await _found()).is_empty()


func test_a_piece_in_flight_is_left_until_it_rests() -> void:
	_label("audit-under words", Vector2(100, 100))
	var moving: Label = _label("audit-flying words", Vector2(140, 108))
	await await_idle_frame()
	var audit: RefCounted = AUDIT.new()
	audit.call("look", get_tree().root)
	moving.position.y += 3.0
	assert_str(_mine(audit.call("check", get_tree().root))).is_empty()
	audit.call("look", get_tree().root)
	assert_str(_mine(audit.call("check", get_tree().root))).contains("OVERLAP")


func test_a_slip_over_its_words_row_is_by_design_but_over_another_is_found() -> void:
	var row: Control = Control.new()
	_page.add_child(row)
	var card: Panel = _paper(Rect2(100, 100, 400, 200))
	var neighbour: Panel = _paper(Rect2(520, 100, 400, 200))
	for paper: Panel in [card, neighbour]:
		paper.reparent(row)
	var name_label: Label = _label("audit-the card's name", Vector2(20, 20), card)
	var word: Label = _label("audit-the rules with a word", Vector2(20, 120), card)
	var beside: Label = _label("audit-the neighbour's name", Vector2(20, 20), neighbour)
	var elsewhere: Label = _label("audit-another page's line", Vector2(100, 700))
	var slip: Panel = _paper(Rect2(0, 0, 300, 120))
	slip.set_script(_with_source())
	slip.set("source", word)
	for covered: Label in [name_label, beside]:
		slip.global_position = covered.global_position + Vector2(covered.size.x * 0.5, -10.0)
		assert_str(await _found()).not_contains("COVERED")
	slip.global_position = elsewhere.global_position + Vector2(elsewhere.size.x * 0.5, -10.0)
	assert_str(await _found()).contains('COVERED "audit-another page')


func test_a_shout_over_the_table_is_by_design() -> void:
	_label("audit-a line on the table", Vector2(100, 100))
	var shout: Control = Control.new()
	var kind: GDScript = GDScript.new()
	kind.source_code = "extends Control\n\n\nfunc shout() -> void:\n\tpass\n"
	assert_int(kind.reload()).is_equal(OK)
	shout.set_script(kind)
	_page.add_child(shout)
	_label("audit-THE SHOUT", Vector2(140, 108), shout)
	assert_str(await _found()).is_empty()


## Returns a paper script that names the text it was opened from, as a keyword slip does.
func _with_source() -> GDScript:
	var script: GDScript = GDScript.new()
	script.source_code = "extends Panel\n\nvar source: Control = null\n"
	assert_int(script.reload()).is_equal(OK)
	return script


static func _mine(lines: PackedStringArray) -> String:
	var mine: PackedStringArray = []
	for line: String in lines:
		if line.contains("audit-"):
			mine.append(line)
	return "\n".join(mine)
