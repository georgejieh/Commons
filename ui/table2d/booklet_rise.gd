class_name BookletRise
extends RefCounted
## Animates the Rules booklet's spread growing out of the booklet among the controls and
## shrinking back into it. The spread scales between the booklet and its open position, so its
## corners move in straight lines and it stays on screen if it starts on screen. at() sets any
## point of the way, for tests and frames.

## Meta key under which the sheet stores the spread's tween.
const META: StringName = &"cheat_sheet_rise"

## How far open the spread is, from 0 (closed) to 1 (open).
var share: float = 1.0
## True while the spread shrinks back into the booklet, before the sheet is removed.
var closing: bool = false
var _sheet: Control
var _book: Control
var _desk: DeskTop = TableDesk.DESK
## Where the spread is open, and where it starts from, in the sheet's pixels.
var _home: Vector2 = Vector2.ZERO
var _from: Vector2 = Vector2.ZERO


func _init(sheet: Control, book: Control) -> void:
	_sheet = sheet
	_book = book


## Sets the spread's open position.
func set_home(home: Vector2) -> void:
	_home = home
	_from = home


## Starts the spread from the booklet at `from`, a point in the sheet's pixels, clamped so
## the spread stays on screen.
func start_at(from: Vector2) -> void:
	var start_scale: float = _desk.rise_from
	var pivot: Vector2 = _book.pivot_offset
	var clamped_start: Vector2 = from.clamp(
		pivot * start_scale, _sheet.size - (_book.size - pivot) * start_scale
	)
	_from = clamped_start - pivot


## Opens the spread out of `control` from its current state; jumps to open under reduced motion.
func open(control: Control) -> void:
	stop()
	_book.modulate.a = 1.0
	if UiMotion.reduced() or control == null or not control.is_inside_tree():
		at(1.0)
		return
	if share <= 0.0 or share >= 1.0:
		start_at(control.get_global_rect().get_center() - _sheet.global_position)
		at(0.0)
	run(1.0)


## Closes the spread into `control`, then calls `done`; calls it at once under reduced motion.
func close(control: Control, done: Callable) -> void:
	stop()
	if UiMotion.reduced() or control == null or not control.is_inside_tree():
		done.call()
		return
	start_at(control.get_global_rect().get_center() - _sheet.global_position)
	run(0.0, done)


## Runs the spread from its current state to `to` (1 open, 0 closed), then calls `done`.
func run(to: float, done: Callable = Callable()) -> Tween:
	var tween: Tween = UiMotion.hold(_sheet, META, _sheet.create_tween())
	tween.set_trans(Tween.TRANS_QUART)
	tween.set_ease(Tween.EASE_OUT if to > share else Tween.EASE_IN)
	var duration: float = _desk.rise_time * absf(to - share)
	tween.tween_method(at, share, to, maxf(duration, 0.001))
	if done.is_valid():
		tween.tween_callback(done)
	return tween


## Sets the spread to `progress` of its way out (0 to 1), scale and position interpolated
## linearly.
func at(progress: float) -> void:
	share = progress
	_book.position = _from.lerp(_home, progress)
	_book.scale = Vector2.ONE * lerpf(_desk.rise_from, 1.0, progress)


## Stops the spread where it is.
func stop() -> void:
	if _sheet.has_meta(META):
		UiMotion.end(_sheet.get_meta(META))
