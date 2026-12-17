class_name ArrivalScreen
extends Control
## First-launch page after the register: the same desk with the family's name sealed on its
## line, the tray put away, and Wang's slip lying where it stood with his line and a Sit in
## plate, which starts the arrival and has the focus. Skip stands where it stands at the table
## during the arrival, and asks for confirmation before going to the title.

## The family whose member hands over the slip.
const WANG: String = "wang"

var _desk: ArrivalDesk = ArrivalDesk.new()
var _slip: TutorialSlip = TutorialSlip.new()
var _skip: PropButton = PropButton.new("", "", PropButton.Opens.ON_HOVER, false)
var _confirm: SkipConfirm = SkipConfirm.new()


## Builds the page for `app`. Sit in starts the arrival; Skip abandons it once confirmed. Sit in
## gets the focus.
func open(app: App) -> void:
	add_child(_desk)
	_desk.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_desk.tray.visible = false
	_desk.still()
	_desk.hold_still(true)
	var line: LineEdit = _desk.book.field
	line.text = app.arrival.surname
	line.editable = false
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_desk.book.sealed = true
	add_child(_slip)
	_slip.set_face(_wang_face())
	_slip.set_width(ArrivalDesk.LAYOUT.wang_width)
	_slip.say(tr("tutorial.arrival.text"))
	_slip.go_on.text = tr("tutorial.arrival.sit_in")
	TutorialSlip.fit_plate(_slip.go_on, ["tutorial.arrival.sit_in"])
	_slip.show_go_on(true)
	_slip.go_on.glow().lit_by = _sit_in_lit
	_slip.go_on.pressed.connect(func() -> void: app.arrival.start())
	_skip.text = tr("tutorial.skip")
	_skip.focus_mode = Control.FOCUS_ALL
	RoomKit.set_words([_skip] as Array[Control], TableHud.MENU_SIZE)
	_skip.pressed.connect(_confirm.ask)
	for signal_name: String in ["mouse_entered", "mouse_exited", "focus_entered", "focus_exited"]:
		_skip.connect(signal_name, _slip.go_on.glow().queue_redraw)
	add_child(_skip)
	add_child(_confirm)
	_confirm.skipped.connect(func() -> void: app.arrival.skip())
	_wire_focus()
	resized.connect(_lay)
	_lay()
	_slip.go_on.grab_focus()


## The Sit in plate, for tests and the walks.
func sit_in_button() -> Button:
	return _slip.go_on


## The Skip plate, for tests and the walks.
func skip_button() -> Button:
	return _skip


## The confirmation shown when Skip is pressed, for tests and the walks.
func confirm() -> SkipConfirm:
	return _confirm


## Wang's slip, for tests.
func slip() -> TutorialSlip:
	return _slip


## The desk the page lies on, for tests.
func desk() -> ArrivalDesk:
	return _desk


## The page's text line, for tests.
func text() -> String:
	return tr("tutorial.arrival.text")


## Lays Wang's slip where the tray stood, centred on the centre line, and Skip on the rack's
## line where it stands at the table.
func _lay() -> void:
	_slip.reset_size()
	var tray: Rect2 = _desk.tray.painted()
	var middle: Vector2 = _desk.tray.position + tray.get_center()
	_slip.position = Vector2(
		TableDesk.centre_x() - _slip.size.x / 2.0, middle.y - _slip.size.y / 2.0
	)
	var font: Font = _skip.get_theme_font("font")
	var plate: Vector2 = RackLine.plate_size(font)
	_skip.plate_least = plate
	_skip.size = plate
	_skip.position = RackLine.arrival_skip(plate, font).position


func _wire_focus() -> void:
	var sit_in: PropButton = _slip.go_on
	for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		sit_in.set_focus_neighbor(side, sit_in.get_path_to(_skip))
		_skip.set_focus_neighbor(side, _skip.get_path_to(sit_in))
	sit_in.focus_next = sit_in.get_path_to(_skip)
	sit_in.focus_previous = sit_in.get_path_to(_skip)
	_skip.focus_next = _skip.get_path_to(sit_in)
	_skip.focus_previous = _skip.get_path_to(sit_in)


# Sit in is lit while it shows, unless Skip is hovered or focused.
func _sit_in_lit() -> bool:
	return _slip.go_on.is_visible_in_tree() and not (_skip.has_focus() or _skip.is_hovered())


func _wang_face() -> Texture2D:
	for family: FamilyDef in RunDefaults.VILLAGE.families:
		if family.id == WANG and family.portrait != null:
			var face: Texture2D = ArtStages.resolve(family.portrait)
			var box: Vector2 = TutorialSlip.FACE
			return FaceCrop.crop(face, family.portrait_face, box.x / box.y)
	return null
