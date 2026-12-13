class_name ControlsScreen
extends Control
## Controls page opened from the settings sheet at the title: a header over a ControlsPage.
## Back and Escape return to Settings.

var _page: ControlsPage = null


## Builds the page for `app` with the ControlsPage under its header.
func open(app: App) -> void:
	var column: VBoxContainer = ScreenKit.page(self)
	column.add_child(ScreenKit.header(tr("controls.eyebrow"), tr("controls.title")))
	_page = ControlsPage.new()
	# Shrink to the sheet's width so the scroll bar sits beside the keys, not at the page edge.
	_page.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_page.left.connect(func() -> void: app.back())
	column.add_child(_page)
	ScreenKit.reveal(column)
	_page.focus_first()


## The page, for tests.
func page() -> ControlsPage:
	return _page
