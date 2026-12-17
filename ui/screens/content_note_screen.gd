class_name ContentNoteScreen
extends Control
## Content note shown once on first launch, before the title: the themes the game shows and
## how to turn the horror down, as a notice lying open over the darkened desk at the register.
## Continue records that it was seen and folds the notice back under its paperweight, then
## opens the register in place on a first launch, or goes to the title.

var _desk: ArrivalDesk = ArrivalDesk.new()


## Builds the note for `app`. Continue records that the note was seen before moving on.
func open(app: App) -> void:
	add_child(_desk)
	_desk.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_desk.hold_still(true)
	_desk.notice.go_on.pressed.connect(_go_on.bind(app))
	_desk.notice.open_now()


## The notice, for tests and the walks.
func notice() -> NoticeSheet:
	return _desk.notice


## The desk under the notice, for tests.
func desk() -> ArrivalDesk:
	return _desk


## The note's whole text, for tests.
func text() -> String:
	return _desk.notice.text()


func _go_on(app: App) -> void:
	Settings.set_value(App.CONTENT_NOTE_SEEN, true)
	Settings.save()
	var next: String = app.arrival.next_screen()
	var moved: Callable = func() -> void:
		if next == ScreenId.SURNAME or next == ScreenId.ARRIVAL:
			app.show_in_place(next)
		else:
			app.show_screen(next, true)
	_desk.notice.go_on.disabled = true
	_desk.notice.put_away(_desk.slip, moved)
