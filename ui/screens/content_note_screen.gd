class_name ContentNoteScreen
extends Control
## Content note shown once on first launch, before the title: the themes the game shows and
## how to turn the horror down. Continue records that it was seen, then goes to the Arrival
## page on a first launch or the title.

## Size of the note's lines at standard text.
const LINE_SIZE: int = 26


## Builds the note for `app`. Continue records that the note was seen before moving on.
func open(app: App) -> void:
	var sheet: VBoxContainer = ScreenKit.centered_sheet(self, ScreenKit.ART.title_night)
	sheet.add_child(ScreenKit.header(tr("note.eyebrow"), tr("note.title")))
	for key: String in ["note.themes", "note.board", "note.settings"]:
		var line: Label = ScreenKit.label(tr(key), LINE_SIZE)
		line.custom_minimum_size = Vector2(900, 0)
		sheet.add_child(line)
	var continue_button: Button = ScreenKit.button(tr("note.continue"), CommonsTheme.PRIMARY)
	continue_button.pressed.connect(
		func() -> void:
			Settings.set_value(App.CONTENT_NOTE_SEEN, true)
			Settings.save()
			app.show_screen(app.arrival.next_screen(), true)
	)
	sheet.add_child(continue_button)
	ScreenKit.reveal(sheet)
	continue_button.grab_focus()


## The note's whole text, for tests.
func text() -> String:
	return "\n".join([tr("note.themes"), tr("note.board"), tr("note.settings")])
