class_name SessionNotice
extends Control
## Modal notice about the game's session: a second copy is open, the last session did not
## close, a run or profile save was restored or lost, or a new window mode needs confirming.
## It shows a sheet and a row of buttons over a dim; focus stays on the buttons. A page can
## lay out the sheet and buttons itself through `hung`.

## Draw order, above every screen and the tutorial layer (same as BooksNotice).
const DRAW_ORDER: int = BooksNotice.DRAW_ORDER
## Body font size at the standard text size.
const BODY_SIZE: int = 24
## Body text key for a restored profile, by the load's notice key (damaged, or from a
## newer version).
const PROFILE_RESTORED: Dictionary[String, String] = {
	SaveService.RESTORED_KEY: "session.profile_read.restored_body",
	SaveService.NEWER_KEY: "session.profile_read.newer_restored",
}
## Body text key for a profile that could not be loaded, by the load's notice key.
const PROFILE_LOST: Dictionary[String, String] = {
	SaveService.UNREADABLE_KEY: "session.profile_read.unreadable",
	SaveService.NEWER_KEY: "session.profile_read.newer",
}

## Theme type of the heading; a page under the notice can use a smaller one.
var heading: String = CommonsTheme.HEADLINE
## Sheet width in pixels.
var width: float = BooksNotice.WIDTH
## Colour of the dim over the page below.
var dim: Color = BooksNotice.DIM
## When valid, the page below positions the sheet and the buttons (which are then siblings
## of the sheet, not inside it): `hung.call(notice)` runs once they are built and whenever
## the notice or sheet changes size.
var hung: Callable = Callable()
var _eyebrow: String
var _title: String
var _body: String
var _line: String
var _buttons: Array[Button]
var _panel: Control = null
## Called on Escape or the gamepad's back button, if valid.
var _cancel: Callable = Callable()


## `line` is an optional typewriter line under the body, such as a folder path.
func _init(
	eyebrow: String, title: String, body: String, choices: Array[Button], line: String = ""
) -> void:
	_eyebrow = eyebrow
	_title = title
	_body = body
	_buttons = choices
	_line = line


## Notice for a second copy: Quit (focused) and Open anyway.
static func already_open(seconds: int, quit: Callable, anyway: Callable) -> SessionNotice:
	var leave: Button = ScreenKit.button(
		TranslationServer.translate("session.open.quit"), CommonsTheme.PRIMARY
	)
	leave.pressed.connect(quit)
	var go_on: Button = ScreenKit.button(TranslationServer.translate("session.open.anyway"))
	go_on.pressed.connect(anyway)
	var body: String = TranslationServer.translate("session.open.body")
	var wait: String = TranslationServer.translate("session.open.wait").format({"seconds": seconds})
	return SessionNotice.new(
		TranslationServer.translate("session.open.eyebrow"),
		TranslationServer.translate("session.open.title"),
		"%s\n\n%s" % [body, wait],
		[leave, go_on]
	)


## Notice after a session that did not close: OK (focused) and a button opening `folder`,
## where the files were copied. In this and the other title notices, `make_button` (if
## valid) is called with the text and kind to build each button instead of ScreenKit.
static func kept(folder: String, make_button: Callable = Callable()) -> SessionNotice:
	var ok: Button = _choice(make_button, "session.kept.ok", CommonsTheme.PRIMARY)
	var open_button: Button = _choice(make_button, "session.kept.open", CommonsTheme.SECONDARY)
	var folder_path: String = ProjectSettings.globalize_path(folder)
	open_button.pressed.connect(func() -> void: OS.shell_open(folder_path))
	var notice: SessionNotice = SessionNotice.new(
		TranslationServer.translate("session.kept.eyebrow"),
		TranslationServer.translate("session.kept.title"),
		TranslationServer.translate("session.kept.body"),
		[ok, open_button],
		folder_path
	)
	ok.pressed.connect(notice.close)
	return notice


## Notice after a finished run the profile could not record. The run save is kept, so
## Continue reopens its ending.
static func run_kept(make_button: Callable = Callable()) -> SessionNotice:
	return _with_ok(
		"session.run_kept.eyebrow",
		"session.run_kept.title",
		"session.run_kept.body",
		"session.run_kept.ok",
		make_button
	)


## Notice after the run save was restored from backup or could not be loaded. The body
## comes from `loaded.notice_key`.
static func run_read(loaded: SaveLoad, make_button: Callable = Callable()) -> SessionNotice:
	var restored: bool = loaded.status == SaveLoad.Status.RESTORED_FROM_BACKUP
	return _with_ok(
		"session.run_read.eyebrow",
		"session.run_read.restored" if restored else "session.run_read.lost",
		loaded.notice_key,
		"session.run_read.ok",
		make_button
	)


## Notice after the family's history was restored from backup or could not be loaded.
static func profile_read(loaded: SaveLoad, make_button: Callable = Callable()) -> SessionNotice:
	var restored: bool = loaded.status == SaveLoad.Status.RESTORED_FROM_BACKUP
	var bodies: Dictionary[String, String] = PROFILE_RESTORED if restored else PROFILE_LOST
	var body: String = bodies[loaded.notice_key]
	return _with_ok(
		"session.profile_read.eyebrow",
		"session.profile_read.restored" if restored else "session.profile_read.lost",
		body,
		"session.profile_read.ok",
		make_button
	)


## Question after a window mode or size change: Keep (focused) or Go back (also Escape and
## the gamepad's back button). The caller restores the old display after `seconds`.
static func display_check(seconds: int, keep: Callable, restore: Callable) -> SessionNotice:
	var keep_button: Button = ScreenKit.button(
		TranslationServer.translate("display.check.keep"), CommonsTheme.PRIMARY
	)
	keep_button.pressed.connect(keep)
	var back: Button = ScreenKit.button(TranslationServer.translate("display.check.back"))
	back.pressed.connect(restore)
	var body: String = TranslationServer.translate("display.check.body")
	var notice: SessionNotice = SessionNotice.new(
		TranslationServer.translate("display.check.eyebrow"),
		TranslationServer.translate("display.check.title"),
		body.format({"seconds": seconds}),
		[keep_button, back]
	)
	notice._cancel = restore
	return notice


## Notice built from string keys, with one button that closes it.
static func _with_ok(
	eyebrow: String, title: String, body: String, ok: String, make_button: Callable = Callable()
) -> SessionNotice:
	var button: Button = _choice(make_button, ok, CommonsTheme.PRIMARY)
	var notice: SessionNotice = SessionNotice.new(
		TranslationServer.translate(eyebrow),
		TranslationServer.translate(title),
		TranslationServer.translate(body),
		[button]
	)
	button.pressed.connect(notice.close)
	return notice


## Button for string `key` and `kind`, from `make_button` if valid, else ScreenKit.
static func _choice(make_button: Callable, key: String, kind: String) -> Button:
	var words: String = TranslationServer.translate(key)
	return (
		make_button.call(words, kind) if make_button.is_valid() else ScreenKit.button(words, kind)
	)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = DRAW_ORDER
	var shade: ColorRect = ColorRect.new()
	shade.color = dim
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	var paper: VBoxContainer = ScreenKit.card(Vector2(width, 0))
	paper.add_theme_constant_override("separation", 14)
	paper.add_child(ScreenKit.eyebrow(_eyebrow.to_upper()))
	paper.add_child(ScreenKit.styled(_title, heading))
	paper.add_child(ScreenKit.label(_body, BODY_SIZE, ScreenKit.INK))
	if not _line.is_empty():
		var line: Label = ScreenKit.label(_line, BODY_SIZE, ScreenKit.INK)
		# Wrap a long path after a separator, and mid-name only if a name is too long.
		line.add_theme_font_override("font", ScreenKit.TYPEWRITER)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		paper.add_child(line)
	SheetPad.column(paper)
	_panel = ScreenKit.card_panel(paper)
	if hung.is_valid():
		_hang_apart()
	else:
		var controls: Array[Control] = []
		controls.assign(_buttons)
		paper.add_child(ScreenKit.row(controls))
		var center: CenterContainer = CenterContainer.new()
		center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(center)
		center.add_child(_panel)
	get_viewport().gui_focus_changed.connect(_on_focus_changed)
	_buttons[0].grab_focus.call_deferred()


## Adds the sheet and buttons as direct children and has `hung` position them now and
## whenever sizes change.
func _hang_apart() -> void:
	add_child(_panel)
	for choice: Button in _buttons:
		add_child(choice)
	var place: Callable = func() -> void: hung.call(self)
	resized.connect(place)
	_panel.minimum_size_changed.connect(place)
	place.call()


## Removes the notice and returns focus to the page below.
func close() -> void:
	get_viewport().gui_focus_changed.disconnect(_on_focus_changed)
	queue_free()


## The notice's buttons in order; the first has focus. For tests.
func buttons() -> Array[Button]:
	return _buttons


## The sheet panel, for layout tests.
func sheet() -> Control:
	return _panel


func _input(event: InputEvent) -> void:
	if _cancel.is_valid() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_cancel.call()


func _on_focus_changed(control: Control) -> void:
	if is_inside_tree() and not _buttons.has(control):
		_buttons[0].grab_focus.call_deferred()
