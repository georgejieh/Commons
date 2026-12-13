class_name EndingScreen
extends Control
## Final page of a run: the ending's title card, text, the two meters and the final class,
## with each family's epilogue line revealed one after another beside them. The story scrolls
## when large text makes it too tall; the figures and the way home stay at the foot.

## Page margin: x at the sides, y above and below, in pixels.
const MARGIN: Vector2 = Vector2(56, 36)
## Colour that darkens the backdrop under the page.
const SHADE: Color = Color(0.05, 0.03, 0.02, 0.5)
## Height of the title card when there is room and no picture.
const FRAME_HEIGHT: float = 308.0
## Height of the title card when it holds a picture; the title is then shown below the frame.
const PICTURE_HEIGHT: float = 288.0
## Margin between the picture and its frame, in pixels.
const PICTURE_INSET: float = 10.0
## Minimum title card height; the card shrinks to this before the story scrolls.
const FRAME_LEAST: float = 150.0
## Largest title font size at the standard text size; it shrinks to fit one line.
const TITLE_MAX: int = 84
## Smallest title font size at the standard text size.
const TITLE_MIN: int = 48
## Font size of the ending's text at the standard text size.
const TEXT_SIZE: int = 22
## Font size of the historical note at the standard text size.
const NOTE_SIZE: int = 18
## Font size of the player's name line at the standard text size.
const NAME_SIZE: int = 26
## Width of the red Chinese-character seal in the heading, in pixels.
const SEAL_WIDTH: float = 92.0
## Width of the text column on a death page, which has no epilogue column.
const DEATH_WIDTH: float = 1180.0

## The ending's heading.
var heading_row: HBoxContainer
var _view: EndingView
## The run's final state, used to draw the figures.
var _state: RunView = null
## Label under the eyebrow showing the player's name.
var _name: Label
var _title: Label
## The title card's frame control.
var _frame: Control
## Height of the frame when there is room for it.
var _frame_full: float = 0.0
var _story_column: VBoxContainer
var _list: EpilogueList = null
var _story_scroll: ProseScroll = null
var _show_all: Button = null
var _home: Button
## Tiles for the two meters and the final class, at the foot of the page.
var _figures: HBoxContainer


## Builds the page for `app` from the run's ending.
func open(app: App) -> void:
	_view = app.controller.seats.ending()
	_state = app.controller.run
	set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(ScreenKit.cover(ScreenKit.ART.title_night))
	add_child(ScreenKit.shade(SHADE))
	var margin: MarginContainer = ScreenKit.margins(int(MARGIN.x), int(MARGIN.y))
	add_child(margin)
	var paper: EndingPaper = EndingPaper.new()
	margin.add_child(paper)
	var page: VBoxContainer = VBoxContainer.new()
	page.add_theme_constant_override("separation", 16)
	paper.add_child(page)
	var columns: HBoxContainer = ScreenKit.row([], 48)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(columns)
	_story_scroll = _reading()
	columns.add_child(_story_scroll)
	if _view.death:
		columns.alignment = BoxContainer.ALIGNMENT_CENTER
	else:
		columns.add_child(_village())
	page.add_child(_buttons(app))
	ScreenKit.reveal(page)
	# The title is stamped in.
	UiMotion.stamp(heading_row)
	_start()


## Wraps the story in a scroll so large text can scroll while the way home stays on screen.
## A death page has no epilogue, so its column is centred on the sheet.
func _reading() -> ProseScroll:
	var story: VBoxContainer = _story()
	var reading: Control = story
	if _view.death:
		story.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		story.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		story.custom_minimum_size.x = DEATH_WIDTH
		var centred: CenterContainer = CenterContainer.new()
		centred.size_flags_vertical = Control.SIZE_EXPAND_FILL
		centred.add_child(story)
		reading = centred
	var scroll: ProseScroll = ProseScroll.new(reading)
	ScrollFade.over(scroll)
	scroll.resized.connect(_fit_frame.call_deferred)
	story.minimum_size_changed.connect(_fit_frame.call_deferred)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = (
		Control.SIZE_SHRINK_CENTER if _view.death else Control.SIZE_EXPAND_FILL
	)
	scroll.size_flags_stretch_ratio = story.size_flags_stretch_ratio
	return scroll


func _story() -> VBoxContainer:
	var story: VBoxContainer = VBoxContainer.new()
	story.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	story.size_flags_stretch_ratio = 1.15
	story.add_theme_constant_override("separation", 18)
	# The eyebrow and the player's name have no gap between them.
	_story_column = story
	var heading: VBoxContainer = VBoxContainer.new()
	heading.add_theme_constant_override("separation", 0)
	var eyebrow: Label = ScreenKit.eyebrow(tr("end.eyebrow"))
	heading.add_child(eyebrow)
	_name = ScreenKit.label(_view.player_name, NAME_SIZE, ScreenKit.INK)
	_name.add_theme_font_override("font", ScreenKit.DISPLAY_BOLD)
	heading.add_child(_name)
	story.add_child(heading)
	story.add_child(_title_card())
	var text: Label = ScreenKit.label(_view.text, TEXT_SIZE, ScreenKit.INK)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	story.add_child(text)
	# A death page's column is centred, so its lines are centred too.
	if _view.death:
		for line: Label in [eyebrow, _name, text]:
			line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var tiles: Array[Control] = [
		StatTile.figure(tr("end.famine"), _state, RunCorrections.FAMINE, _view.famine),
		StatTile.figure(
			tr("end.denunciation"), _state, RunCorrections.DENUNCIATION, _view.denunciation
		),
		_class_tile(),
	]
	_figures = ScreenKit.row(tiles, 20)
	return story


# Frame with the ending's picture and the title below it, or just the title inside the frame
# when the ending has no picture.
func _title_card() -> Control:
	var card: VBoxContainer = VBoxContainer.new()
	var frame: Control = Control.new()
	_frame = frame
	frame.custom_minimum_size = Vector2(0, FRAME_HEIGHT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(frame)
	var picture: Texture2D = ScreenKit.ending_art(_view.id)
	var printed: ArtFrame = ArtFrame.new()
	printed.set_anchors_preset(Control.PRESET_FULL_RECT)
	if picture != null:
		frame.custom_minimum_size.y = PICTURE_HEIGHT
		frame.add_child(_hung(picture, printed))
	else:
		frame.add_child(printed)
	_title = ScreenKit.label(_view.title, TITLE_MAX, ScreenKit.ENDING_INK)
	_title.autowrap_mode = TextServer.AUTOWRAP_OFF
	_title.add_theme_font_override("font", ScreenKit.DISPLAY_BOLD)
	var heading: HBoxContainer = ScreenKit.row([_title], 28)
	heading_row = heading
	heading.alignment = BoxContainer.ALIGNMENT_CENTER
	if HanziSeal.can_draw(_view.seal):
		heading.add_child(HanziSeal.new(_view.seal, SEAL_WIDTH))
	if picture != null:
		card.add_child(heading)
	else:
		var center: CenterContainer = CenterContainer.new()
		center.set_anchors_preset(Control.PRESET_FULL_RECT)
		center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		center.add_child(heading)
		frame.add_child(center)
	frame.resized.connect(_fit_title.bind(frame))
	_frame_full = frame.custom_minimum_size.y
	return card


# Shrinks the title card, down to FRAME_LEAST, by the amount the story overflows its column,
# and grows it back when room returns.
func _fit_frame() -> void:
	if _frame == null or _story_scroll == null or _story_scroll.size.y <= 0.0:
		return
	var spare_height: float = _story_scroll.size.y - _story_column.get_combined_minimum_size().y
	var target_height: float = clampf(
		_frame.custom_minimum_size.y + spare_height, FRAME_LEAST, _frame_full
	)
	if absf(target_height - _frame.custom_minimum_size.y) > 0.5:
		_frame.custom_minimum_size.y = floorf(target_height)


# Fits the picture inside a frame at its own aspect ratio, never stretched or cropped.
func _hung(picture: Texture2D, printed: ArtFrame) -> AspectRatioContainer:
	var hanger: AspectRatioContainer = AspectRatioContainer.new()
	hanger.set_anchors_preset(Control.PRESET_FULL_RECT)
	hanger.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hanger.stretch_mode = AspectRatioContainer.STRETCH_FIT
	hanger.ratio = picture.get_width() / maxf(1.0, picture.get_height())
	var print_area: Control = Control.new()
	print_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hanger.add_child(print_area)
	print_area.add_child(printed)
	var art: TextureRect = TextureRect.new()
	art.name = "EndingPicture"
	art.texture = picture
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: String in ["offset_left", "offset_top"]:
		art.set(side, PICTURE_INSET)
	for side: String in ["offset_right", "offset_bottom"]:
		art.set(side, -PICTURE_INSET)
	print_area.add_child(art)
	return hanger


# Shrinks the title to stay on one line, beside the seal if there is one.
func _fit_title(frame: Control) -> void:
	var title_width: float = frame.size.x - 80.0
	if HanziSeal.can_draw(_view.seal):
		title_width -= SEAL_WIDTH + 28.0
	var font: Font = ScreenKit.DISPLAY_BOLD
	var font_size: int = NameFit.one_line_size(
		font, _view.title, title_width, TextSize.px(TITLE_MAX), TextSize.least(TITLE_MIN), 2
	)
	_title.add_theme_font_size_override("font_size", maxi(font_size, TextSize.least(TITLE_MIN)))


func _class_tile() -> Control:
	var tile: VBoxContainer = ScreenKit.card(Vector2(240, 0))
	tile.add_child(ScreenKit.eyebrow(tr("end.class")))
	var key: String = "end.class.landlord" if _view.landlord else "end.class.peasant"
	tile.add_child(ScreenKit.styled(tr(key), CommonsTheme.TITLE))
	return ScreenKit.card_panel(tile)


func _village() -> VBoxContainer:
	var village: VBoxContainer = VBoxContainer.new()
	village.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	village.add_theme_constant_override("separation", 14)
	village.add_child(ScreenKit.eyebrow(tr("end.village")))
	_list = EpilogueList.new()
	_list.set_lines(_view.lines)
	village.add_child(_list)
	if not _view.note.is_empty():
		var note: Label = ScreenKit.label(_view.note, NOTE_SIZE, ScreenKit.INK)
		note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		village.add_child(note)
	return village


func _buttons(app: App) -> HBoxContainer:
	var bar: HBoxContainer = ScreenKit.row([_figures], 20)
	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(spacer)
	if _list != null:
		_show_all = ScreenKit.button(tr("end.show_all"), CommonsTheme.SECONDARY)
		_show_all.pressed.connect(skip)
		bar.add_child(_show_all)
	_home = ScreenKit.button(tr("end.to_title"), CommonsTheme.PRIMARY)
	# The run is over, so going home clears its save.
	_home.pressed.connect(app.leave_run)
	bar.add_child(_home)
	for button: Button in [_show_all, _home]:
		if button != null:
			button.size_flags_vertical = Control.SIZE_SHRINK_END
	return bar


func _start() -> void:
	if _list == null:
		_home.grab_focus.call_deferred()
		return
	_list.revealed.connect(_on_revealed)
	_list.reveal(UiMotion.PRESETS.epilogue_beat)
	if _list.is_revealing():
		_show_all.grab_focus.call_deferred()


## Shows every epilogue line at once.
func skip() -> void:
	if _list != null and _list.is_revealing():
		_list.show_all()


## True while epilogue lines are still being revealed.
func is_revealing() -> bool:
	return _list != null and _list.is_revealing()


func _on_revealed() -> void:
	if _show_all != null:
		_show_all.visible = false
	_home.grab_focus.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept") and is_revealing():
		skip()
		get_viewport().set_input_as_handled()


## The epilogue list, or null on a death page, for tests.
func epilogue() -> EpilogueList:
	return _list


## The story's scroll, for tests.
func story_scroll() -> ProseScroll:
	return _story_scroll


## The meters' and class's tiles, for tests.
func figures() -> HBoxContainer:
	return _figures


## The line naming the player, for tests.
func name_label() -> Label:
	return _name


## The button that leaves the run, for tests.
func home_button() -> Button:
	return _home


## The Show all button, or null on a page with no epilogue, for tests.
func show_all_button() -> Button:
	return _show_all
