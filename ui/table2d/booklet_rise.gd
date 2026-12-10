class_name BookletRise
extends RefCounted
## How the Rules booklet's spread grows out of the booklet among the controls and runs back
## into it (ADR 0046 and its amendment of 2026-12-05). The spread is drawn small at the
## booklet and grows to where it lies; started on screen, it stays on screen with its index
## tabs out past its right edge, since its corners move in a line. at() holds any point of
## the way, for the tests and the frames.

## Where the sheet keeps the tween that moves the spread.
const META: StringName = &"cheat_sheet_rise"

## How far out of the booklet the spread is, from 0 (closed) to 1 (open).
var share: float = 1.0
## True while the spread runs back into the booklet, before the sheet goes.
var closing: bool = false
var _sheet: Control
var _book: Control
var _desk: DeskTop = TableDesk.DESK
## Where the spread lies open, and where it starts from, in the sheet's pixels.
var _home: Vector2 = Vector2.ZERO
var _from: Vector2 = Vector2.ZERO
## How far the index tabs reach past the spread's right edge, in its pixels.
var _reach: float = 0.0


func _init(sheet: Control, book: Control) -> void:
	_sheet = sheet
	_book = book


## Where the spread lies open, and how far its tabs reach past its right edge.
func set_home(home: Vector2, reach: float = 0.0) -> void:
	_home = home
	_from = home
	_reach = reach


## Starts the spread from the booklet, from, a point in the sheet's pixels.
func start_at(from: Vector2) -> void:
	var small: float = _desk.rise_from
	var pivot: Vector2 = _book.pivot_offset
	var right: Vector2 = _book.size + Vector2(_reach, 0.0) - pivot
	var on_screen: Vector2 = from.clamp(pivot * small, _sheet.size - right * small)
	_from = on_screen - pivot


## Brings the spread up out of control from wherever it is; at once under reduced motion.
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


## Runs the spread back into control, then calls done; done at once under reduced motion.
func close(control: Control, done: Callable) -> void:
	stop()
	if UiMotion.reduced() or control == null or not control.is_inside_tree():
		done.call()
		return
	start_at(control.get_global_rect().get_center() - _sheet.global_position)
	run(0.0, done)


## Runs the spread from where it is to to (1 open, 0 closed) and calls done after.
func run(to: float, done: Callable = Callable()) -> Tween:
	var tween: Tween = UiMotion.hold(_sheet, META, _sheet.create_tween())
	tween.set_trans(Tween.TRANS_QUART)
	tween.set_ease(Tween.EASE_OUT if to > share else Tween.EASE_IN)
	var seconds: float = _desk.rise_time * absf(to - share)
	tween.tween_method(at, share, to, maxf(seconds, 0.001))
	if done.is_valid():
		tween.tween_callback(done)
	return tween


## Holds the spread at share of its way out, its scale and place both a straight line.
func at(out: float) -> void:
	share = out
	_book.position = _from.lerp(_home, out)
	_book.scale = Vector2.ONE * lerpf(_desk.rise_from, 1.0, out)


## Stops the spread wherever it is.
func stop() -> void:
	if _sheet.has_meta(META):
		UiMotion.end(_sheet.get_meta(META))
