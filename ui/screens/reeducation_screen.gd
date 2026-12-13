class_name ReeducationScreen
extends Control
## Reeducation report shown instead of the store after a mid Denunciation. The plot is
## already emptied and a Cadre exchanged when it opens; it only reports that.

## Font size of the report at the standard text size.
const BODY_SIZE: int = 26


## Builds the report with a Continue button that returns to the run; call once.
func open(app: App) -> void:
	var sheet: VBoxContainer = ScreenKit.centered_sheet(self, ScreenKit.ART.watchers)
	var heading: Control = ScreenKit.header(tr("reed.eyebrow"), tr("reed.title"))
	sheet.add_child(heading)
	sheet.add_child(ScreenKit.label(tr("reed.body"), BODY_SIZE))
	var next: Button = ScreenKit.button(tr("reed.continue"), CommonsTheme.PRIMARY)
	next.pressed.connect(_leave.bind(app))
	sheet.add_child(next)
	ScreenKit.reveal(sheet)
	UiMotion.stamp(heading)
	next.grab_focus()


# Returns to the run, or just goes back when the run is not awaiting reeducation.
func _leave(app: App) -> void:
	if app.controller.awaiting() != RunController.AWAIT_REEDUCATION:
		app.back()
		return
	app.controller.leave_reeducation()
	var run_over: bool = app.controller.awaiting() == RunController.AWAIT_RUN_OVER
	app.show_screen(
		app.screen_for(RunController.AWAIT_RUN_OVER) if run_over else ScreenId.SET_INTRO, true
	)
