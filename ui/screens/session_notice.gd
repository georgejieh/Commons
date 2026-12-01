class_name SessionNotice
extends Control
## A notice about the game's own session (ADR 0037), over everything: that another copy
## is already open, that the last session did not close and where its files were copied,
## that a finished run could not be recorded and its save was kept, that the run save or
## the family's history was restored from its backup or could not be loaded, or whether
## to keep a new window mode (DisplayWindow). A sheet of paper on a dim, with
## its buttons in a row; the first has the focus and the focus stays among them by
## keyboard and gamepad, and the dim stops the mouse short of anything under it.
## A page built as its own picture hangs the notice itself (hung): the title stands the
## sheet on its signpost with the choices as boards under it, a quieter heading and a
## lighter dim, so its own name stays the loudest thing on it (ADR 0045).

## Above every screen and the arrival's layer, as the books notice is.
const DRAW_ORDER: int = BooksNotice.DRAW_ORDER
## The font size of the notice's body, at Standard.
const BODY_SIZE: int = 24
## The font size of the smaller line under the body, at Standard.
const LINE_SIZE: int = 22
## The body of the notice that the family's history was restored, by the load's notice:
## damaged, or from a newer version, with the save before it loaded in either case.
const PROFILE_RESTORED: Dictionary[String, String] = {
	SaveService.RESTORED_KEY: "session.profile_read.restored_body",
	SaveService.NEWER_KEY: "session.profile_read.newer_restored",
}
## The body of the notice that the family's history could not be loaded, by the load's
## notice: damaged, or from a newer version, kept either way.
const PROFILE_LOST: Dictionary[String, String] = {
	SaveService.UNREADABLE_KEY: "session.profile_read.unreadable",
	SaveService.NEWER_KEY: "session.profile_read.newer",
}

## The heading's type: the theme's headline, unless the page under the notice says less.
var heading: String = CommonsTheme.HEADLINE
## How wide the sheet is.
var width: float = BooksNotice.WIDTH
## How dark the page under the notice goes.
var dim: Color = BooksNotice.DIM
## When set, the page under the notice stands the sheet and the choices itself, which are
## then beside the sheet and not on it: hung.call(notice), once they are built and
## whenever the notice or its sheet changes size.
var hung: Callable = Callable()
var _eyebrow: String
var _title: String
var _body: String
var _line: String
var _buttons: Array[Button]
var _panel: Control = null
## What Escape or the pad's back button does, if anything.
var _cancel: Callable = Callable()


## line is a smaller line under the body, such as a folder's path, or empty.
func _init(
	eyebrow: String, title: String, body: String, choices: Array[Button], line: String = ""
) -> void:
	_eyebrow = eyebrow
	_title = title
	_body = body
	_buttons = choices
	_line = line


## The notice a second copy shows: Quit, with the focus, and Open anyway.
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


## The notice on the title after a session that did not close: OK, with the focus, and a
## button that opens the folder the files were copied to. make, here and in the title's
## other notices, makes a choice of words and a kind in place of the kit's button.
static func kept(folder: String, make: Callable = Callable()) -> SessionNotice:
	var ok: Button = _choice(make, "session.kept.ok", CommonsTheme.PRIMARY)
	var open_button: Button = _choice(make, "session.kept.open", CommonsTheme.SECONDARY)
	var shown: String = ProjectSettings.globalize_path(folder)
	open_button.pressed.connect(func() -> void: OS.shell_open(shown))
	var notice: SessionNotice = SessionNotice.new(
		TranslationServer.translate("session.kept.eyebrow"),
		TranslationServer.translate("session.kept.title"),
		TranslationServer.translate("session.kept.body"),
		[ok, open_button],
		shown
	)
	ok.pressed.connect(notice.close)
	return notice


## The notice on the title after a finished run whose record the profile could not take:
## OK, which closes it. The run's save was kept, so Continue opens its ending again.
static func run_kept(make: Callable = Callable()) -> SessionNotice:
	return _with_ok(
		"session.run_kept.eyebrow",
		"session.run_kept.title",
		"session.run_kept.body",
		"session.run_kept.ok",
		make
	)


## The notice on the title after the run save was restored from its backup, or could not
## be loaded, damaged or from a newer version: OK, which closes it. Its body is the load's
## own notice.
static func run_read(loaded: SaveLoad, make: Callable = Callable()) -> SessionNotice:
	var restored: bool = loaded.status == SaveLoad.Status.RESTORED_FROM_BACKUP
	return _with_ok(
		"session.run_read.eyebrow",
		"session.run_read.restored" if restored else "session.run_read.lost",
		loaded.notice_key,
		"session.run_read.ok",
		make
	)


## The notice on the title after the family's history was restored from its backup, or
## could not be loaded, damaged or from a newer version: OK, which closes it.
static func profile_read(loaded: SaveLoad, make: Callable = Callable()) -> SessionNotice:
	var restored: bool = loaded.status == SaveLoad.Status.RESTORED_FROM_BACKUP
	var bodies: Dictionary[String, String] = PROFILE_RESTORED if restored else PROFILE_LOST
	var body: String = bodies[loaded.notice_key]
	return _with_ok(
		"session.profile_read.eyebrow",
		"session.profile_read.restored" if restored else "session.profile_read.lost",
		body,
		"session.profile_read.ok",
		make
	)


## The question after a new window mode or size: Keep, with the focus, and Go back, which
## Escape and the pad's back button also choose. The old display comes back by itself
## after seconds.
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


## A notice of the strings under the keys given, with one button that closes it.
static func _with_ok(
	eyebrow: String, title: String, body: String, ok: String, make: Callable = Callable()
) -> SessionNotice:
	var button: Button = _choice(make, ok, CommonsTheme.PRIMARY)
	var notice: SessionNotice = SessionNotice.new(
		TranslationServer.translate(eyebrow),
		TranslationServer.translate(title),
		TranslationServer.translate(body),
		[button]
	)
	button.pressed.connect(notice.close)
	return notice


## A choice of the string under a key: what make makes of it and its kind, or the kit's
## button when no page makes its own.
static func _choice(make: Callable, key: String, kind: String) -> Button:
	var words: String = TranslationServer.translate(key)
	return make.call(words, kind) if make.is_valid() else ScreenKit.button(words, kind)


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
		var line: Label = ScreenKit.label(_line, LINE_SIZE, ScreenKit.INK)
		# A folder's path is ledger matter, typed; and it has no spaces to break at.
		line.add_theme_font_override("font", ScreenKit.TYPEWRITER)
		line.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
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


## Leaves the sheet and the choices for the page under the notice to stand, and has it
## stand them now and whenever their room changes.
func _hang_apart() -> void:
	add_child(_panel)
	for choice: Button in _buttons:
		add_child(choice)
	var stand: Callable = func() -> void: hung.call(self)
	resized.connect(stand)
	_panel.minimum_size_changed.connect(stand)
	stand.call()


## Takes the notice away, and leaves the focus to what is under it.
func close() -> void:
	get_viewport().gui_focus_changed.disconnect(_on_focus_changed)
	queue_free()


## The notice's buttons in their row, the first with the focus; for tests.
func buttons() -> Array[Button]:
	return _buttons


## The paper the notice is printed on, for layout tests.
func sheet() -> Control:
	return _panel


## Escape goes to the notice before any screen or menu under it can take it.
func _input(event: InputEvent) -> void:
	if _cancel.is_valid() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_cancel.call()


## Focus that leaves the notice's buttons, for a screen under it, comes back.
func _on_focus_changed(control: Control) -> void:
	if is_inside_tree() and not _buttons.has(control):
		_buttons[0].grab_focus.call_deferred()
