class_name DisplayWindow
extends Node
## Applies the chosen window mode, size and vertical sync at startup and whenever they change.
## A new mode or size is reverted and saved unless the player keeps it within
## display_check_seconds. Only a real launch with a display drives the window; elsewhere
## only the settings change.

## The settings defaults; display_check_seconds is how long the player has to keep a new mode.
const PARAMS: SettingsParams = SettingsStore.DEFAULTS
## Window modes by setting value: windowed, borderless full screen, exclusive full screen.
const MODES: Array[Window.Mode] = [
	Window.MODE_WINDOWED, Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN
]
## Mode setting value for a window, the first of MODES.
const WINDOWED: int = 0
## Setting key for the window mode.
const MODE: String = "window_mode"
## Setting key for the window size.
const SIZE: String = "window_size"
## Setting key for vertical sync.
const VSYNC: String = "vsync"

## Reverts to the last kept window when the player does not keep a new one in time.
var revert_timer: Timer = Timer.new()
var _host: Control
var _window: Callable
## Mode and size the player has kept; an unkept change reverts to these.
var _kept_mode: int = 0
var _kept_size: int = 0
var _notice: SessionNotice = null
## Control that had focus when the notice opened; refocused when it closes.
var _focus: Control = null
var _restoring: bool = false


## `window` is called with a Window.Mode, a size and a vsync flag to set the window; if it
## is invalid the window is never touched. The notice is added to `host`.
func _init(host: Control, window: Callable) -> void:
	_host = host
	_window = window


## Returns a display that drives the window on a real launch with a display, and one that
## touches nothing otherwise.
static func for_app(app: Control) -> DisplayWindow:
	if not LaunchGate.guards(app) or DisplayServer.get_name() == "headless":
		return DisplayWindow.new(app, Callable())
	return DisplayWindow.new(app, DisplayWindow.drive.bind(app.get_window()))


## Sets `window` to `mode` and vsync; when windowed, also sets `size` and centres it.
static func drive(mode: Window.Mode, size: Vector2i, vsync: bool, window: Window) -> void:
	var sync: DisplayServer.VSyncMode = (
		DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED
	)
	DisplayServer.window_set_vsync_mode(sync, window.get_window_id())
	window.mode = mode
	if mode == Window.MODE_WINDOWED:
		window.size = size
		window.move_to_center()


## Usable size of the screen the game is on, or zero with no display.
static func usable_screen() -> Vector2i:
	if DisplayServer.get_name() == "headless":
		return Vector2i.ZERO
	var screen: int = DisplayServer.window_get_current_screen()
	return DisplayServer.screen_get_usable_rect(screen).size


## Indexes into window_sizes of the sizes that fit `usable`, always including the smallest.
## With an unknown screen (zero), all of them.
static func offered(usable: Vector2i) -> Array[int]:
	var indexes: Array[int] = [0]
	for index: int in range(1, PARAMS.window_sizes.size()):
		var size: Vector2i = PARAMS.window_sizes[index]
		if usable == Vector2i.ZERO or (size.x <= usable.x and size.y <= usable.y):
			indexes.append(index)
	return indexes


## The chosen mode setting, clamped to the range of MODES.
static func mode_chosen() -> int:
	return clampi(int(Settings.value(MODE)), 0, MODES.size() - 1)


## Index of the chosen window size: the largest offered size at or under the saved one.
static func size_chosen(usable: Vector2i) -> int:
	var chosen: int = int(Settings.value(SIZE))
	var largest_fit: int = 0
	for index: int in offered(usable):
		if index <= chosen:
			largest_fit = index
	return largest_fit


func _ready() -> void:
	revert_timer.one_shot = true
	revert_timer.wait_time = PARAMS.display_check_seconds
	revert_timer.timeout.connect(_restore)
	add_child(revert_timer)
	_kept_mode = mode_chosen()
	_kept_size = size_chosen(usable_screen())
	if _window.is_valid():
		_apply()
		Settings.changed.connect(_on_setting)


## The keep-or-revert notice while it shows, else null.
func notice() -> SessionNotice:
	return _notice


func _on_setting(key: String) -> void:
	if _restoring or not [MODE, SIZE, VSYNC].has(key):
		return
	var mode: int = mode_chosen()
	var size: int = size_chosen(usable_screen())
	var has_changed: bool = mode != _kept_mode or (mode == WINDOWED and size != _kept_size)
	_apply()
	if has_changed and _notice == null:
		_focus = _host.get_viewport().gui_get_focus_owner()
		_notice = SessionNotice.display_check(PARAMS.display_check_seconds, _keep, _restore)
		_host.add_child(_notice)
		revert_timer.start()
	elif not has_changed:
		_kept_size = size


func _keep() -> void:
	_kept_mode = mode_chosen()
	_kept_size = size_chosen(usable_screen())
	_close()


## Restores the last kept mode and size, updates the settings sheet and saves, so the game
## never starts in a window the player could not see.
func _restore() -> void:
	_restoring = true
	Settings.set_value(MODE, _kept_mode)
	Settings.set_value(SIZE, _kept_size)
	_restoring = false
	_apply()
	Settings.save()
	_close()


func _close() -> void:
	revert_timer.stop()
	if _notice != null:
		_notice.close()
		_notice = null
	if is_instance_valid(_focus) and _focus.is_visible_in_tree():
		_focus.grab_focus()
	_focus = null


func _apply() -> void:
	var size: Vector2i = PARAMS.window_sizes[size_chosen(usable_screen())]
	_window.call(MODES[mode_chosen()], size, bool(Settings.value(VSYNC)))
