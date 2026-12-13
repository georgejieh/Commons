class_name TableResize
extends RefCounted
## Applies a new text size to the table's pieces at the next deal. The theme's text changes
## at once, but rebuilding mid-round would lose a need being set, an open reading picker and
## unplayed events, so the table is rebuilt only after a deal has been shown and none of its
## cards played: the queue is drained, the run awaits a bid or lead, and the menu is closed.
## The rebuild replays the Set silently, as on a resume, keeping the hand's sort.

var _table: TableScreen
var _app: App
var _menu: PauseMenu
## The text size level the table was built at, and the plays shown since the deal.
var _built: int = 0
var _plays: int = 0


## Sets the table, app and menu, and records the text size the table is built at.
func setup(table: TableScreen, app: App, menu: PauseMenu) -> void:
	_table = table
	_app = app
	_menu = menu
	_built = TextSize.level()


## Counts the deal's plays; a new deal resets the count.
func on_event(event: RunEvent) -> void:
	match event.type:
		RunEvent.Type.SET_STARTED, RunEvent.Type.DEALT:
			_plays = 0
		RunEvent.Type.ROUND:
			if event.round_event.type == RoundEvent.Type.PLAYED:
				_plays += 1


## Returns true when the table was built at a different text size than the current one.
func is_due() -> bool:
	return _built != TextSize.level()


## Called when the queue drains: rebuilds the table if a new size is due and it is safe to.
## Deferred so the old table finishes its own call first.
func drained(awaiting: int) -> void:
	var at_deal: bool = awaiting == RunController.AWAIT_BID or awaiting == RunController.AWAIT_PLAY
	if is_due() and at_deal and _plays == 0 and not _menu.visible and not _app.arrival.is_running():
		_rebuild.call_deferred()


func _rebuild() -> void:
	if not _table.is_inside_tree() or _app.switcher.current() != _table or not is_due():
		return
	var sort: HandView.Sort = _table.hand_view.sort_mode
	var built: TableScreen = _app.switcher.reload()
	built.open(_app)
	built.keep_sort(sort)
