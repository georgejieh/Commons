class_name SurnameScreen
extends Control
## The household register, where the family's name is written: the name on the right page's
## line, the offered names as seals in the tray, the lot cup for a random name, the stamp to
## confirm and the folded notice to read the content note again. The line opens focused with
## a name already on it. An accepted name is sealed as the stamp lands; on a first launch the
## page then passes the name to the tutorial, which saves it with the profile, and from
## Settings it saves the profile and goes back. A refused name stays, with the reason written
## under the line. Works with keyboard, gamepad and mouse.

var _app: App
## True when the page is changing an existing profile's surname from Settings.
var _renaming: bool = false
var _desk: ArrivalDesk = ArrivalDesk.new()
## The control under the pointer, which is lit in place of the focused one; null for none.
var _hovered: Control = null
## Seed for Random; taken when the page opens and advanced on each press.
var _seed: int = 0
## True from an accepted Confirm until the page moves on.
var _sealing: bool = false


## Builds the page with a surname on the line and the line focused; call once.
func open(app: App) -> void:
	_app = app
	_renaming = not app.arrival.first_launch
	_seed = int(Time.get_ticks_usec())
	add_child(_desk)
	_desk.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var line: LineEdit = _desk.book.field
	line.text_changed.connect(_on_typed)
	line.text_submitted.connect(func(_text: String) -> void: confirm())
	_desk.book.lit = _lit.bind(line)
	for seal: NameSeal in _desk.tray.seals:
		seal.pressed.connect(_put.bind(seal.surname))
		seal.lit = _lit.bind(seal)
	for prop: PropButton in _desk.props():
		prop.glow().lit_by = _lit.bind(prop)
	_desk.cup.pressed.connect(_draw_lot)
	_desk.stamp.pressed.connect(confirm)
	_desk.slip.pressed.connect(_open_note)
	_desk.notice.go_on.pressed.connect(_close_note)
	for control: Control in _controls():
		control.mouse_entered.connect(_hover.bind(control, true))
		control.mouse_exited.connect(_hover.bind(control, false))
		control.focus_entered.connect(_relight)
		control.focus_exited.connect(_relight)
	_wire_focus()
	var current: String = Surnames.of_profile(Saves.profile_service())
	_put(current if _renaming else Surnames.pick(_next_seed()))
	# Focus alone leaves the field waiting for Enter before editing, so start editing explicitly.
	line.grab_focus()
	line.edit()
	line.caret_column = line.text.length()


## Accepts the surname on the line, sealing it as the stamp lands, or shows why it is refused.
func confirm() -> void:
	if _sealing:
		return
	var surname: String = field().text
	var refusal_text: String = Surnames.refusal(surname)
	_desk.book.note.text = refusal_text
	_desk.book.refused = _family_holding(surname) if not refusal_text.is_empty() else -1
	_desk.stamp.play(ThingMotion.Kind.STAMP)
	if not refusal_text.is_empty():
		return
	_sealing = true
	if UiMotion.reduced():
		_desk.book.sealed = true
		_move_on(surname)
		return
	var stroke: float = ThingMotion.TIMES[ThingMotion.Kind.STAMP]
	var tween: Tween = create_tween()
	tween.tween_interval(stroke * ThingMotion.STRIKE)
	tween.tween_callback(func() -> void: _desk.book.sealed = true)
	tween.tween_interval(stroke * (1.0 - ThingMotion.STRIKE))
	tween.tween_callback(_move_on.bind(surname))


## The surname field, for tests.
func field() -> LineEdit:
	return _desk.book.field


## The register page the field is written on.
func field_paper() -> Control:
	return _desk.book


## The name seals in the order offered, for tests.
func seals() -> Array[NameSeal]:
	return _desk.tray.seals.duplicate()


## The lot cup, which picks one of the offered surnames; for tests.
func random_button() -> Button:
	return _desk.cup


## The stamp, which confirms; for tests.
func confirm_button() -> Button:
	return _desk.stamp


## The folded notice, which opens the content note again; for tests and the walks.
func note_button() -> Button:
	return _desk.slip


## The desk the page lies on, for tests and the walks.
func desk() -> ArrivalDesk:
	return _desk


## The text explaining why a surname was refused, or "".
func note() -> String:
	return _desk.book.note.text


func _move_on(surname: String) -> void:
	if _renaming:
		Surnames.change(Saves.profile_service(), surname)
		_app.back()
		return
	_app.arrival.surname = surname
	var next: String = _app.arrival.next_screen()
	if next == ScreenId.ARRIVAL:
		_app.show_in_place(next)
	else:
		_app.show_screen(next, true)


## The index of the village family whose name is `surname`, or -1.
func _family_holding(surname: String) -> int:
	var families: Array[FamilyDef] = RunDefaults.VILLAGE.families
	for index: int in families.size():
		if tr(families[index].name_key).to_lower() == surname.to_lower():
			return index
	return -1


func _draw_lot() -> void:
	_put(Surnames.pick(_next_seed()))
	_desk.cup.kept_open = true
	_desk.cup.play(ThingMotion.Kind.RATTLE)


func _open_note() -> void:
	_desk.hold_still(true)
	_desk.notice.open_from(_desk.slip)


func _close_note() -> void:
	var back_to_desk: Callable = func() -> void:
		_desk.hold_still(false)
		_desk.slip.grab_focus()
	_desk.notice.put_away(_desk.slip, back_to_desk)


## Every control on the page, the line first.
func _controls() -> Array[Control]:
	var controls: Array[Control] = [field()]
	controls.append_array(_desk.tray.seals)
	controls.append_array(_desk.props())
	return controls


## True while `control` is the lit thing: the one under the pointer, or with nothing under the
## pointer, the one with the focus.
func _lit(control: Control) -> bool:
	if _hovered != null:
		return control == _hovered
	return control.has_focus()


func _hover(control: Control, on: bool) -> void:
	if on:
		_hovered = control
	elif _hovered == control:
		_hovered = null
	_relight()


func _relight() -> void:
	_desk.book.queue_redraw()
	for seal: NameSeal in _desk.tray.seals:
		seal.glow().queue_redraw()
	for prop: PropButton in _desk.props():
		prop.glow().queue_redraw()


## Connects focus neighbours: the line, then the seals as a grid, then the cup, the stamp and
## the folded notice, each able to reach the others.
func _wire_focus() -> void:
	var offered: Array[NameSeal] = _desk.tray.seals
	var columns: int = SealTray.COLUMNS
	var last_row: int = offered.size() - columns
	for index: int in offered.size():
		var seal: NameSeal = offered[index]
		var column: int = index % columns
		var above: Control = field()
		if index >= columns:
			above = offered[index - columns]
		var below: Control = _desk.stamp
		if index < last_row:
			below = offered[index + columns]
		var before: Control = _desk.cup
		if column > 0:
			before = offered[index - 1]
		var after: Control = _desk.stamp
		if column < columns - 1:
			after = offered[index + 1]
		_link(seal, before, above, after, below)
	_link(field(), _desk.cup, _desk.slip, _desk.slip, offered[0])
	_link(_desk.cup, _desk.stamp, field(), offered[columns], offered[last_row])
	_link(_desk.stamp, offered[offered.size() - 1], _desk.slip, _desk.cup, _desk.cup)
	_link(_desk.slip, field(), _desk.stamp, _desk.cup, _desk.stamp)
	var order: Array[Control] = _controls()
	for index: int in order.size():
		var next: Control = order[(index + 1) % order.size()]
		order[index].focus_next = order[index].get_path_to(next)
		next.focus_previous = next.get_path_to(order[index])


## Sets `control`'s neighbours on its left, top, right and bottom.
func _link(control: Control, left: Control, top: Control, right: Control, bottom: Control) -> void:
	var neighbours: Array[Control] = [left, top, right, bottom]
	var sides: Array[Side] = [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]
	for side_index: int in sides.size():
		var other: Control = neighbours[side_index]
		control.set_focus_neighbor(sides[side_index], control.get_path_to(other))


## Sets the line to `surname`, as if typed or picked.
func _put(surname: String) -> void:
	field().text = surname
	field().caret_column = surname.length()
	_on_typed(surname)


## Strips disallowed characters from the line, clears what the last Confirm wrote, and raises
## the matching seal.
func _on_typed(typed: String) -> void:
	var kept: String = Surnames.clean(typed)
	if kept != typed:
		var caret: int = mini(field().caret_column, kept.length())
		field().text = kept
		field().caret_column = caret
	_desk.book.note.text = ""
	_desk.book.refused = -1
	_desk.cup.kept_open = false
	for seal: NameSeal in _desk.tray.seals:
		seal.picked = seal.surname == kept


func _next_seed() -> int:
	_seed += 1
	return _seed
