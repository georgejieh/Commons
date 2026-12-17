class_name StampCarry
extends Control
## The stamp carried off its pad to the register and brought down on the name's line. The pad
## stays where it lies; the stamp rises, crosses to the line in an arc, strikes, rests, and
## goes back the way it came. It is drawn larger the higher it is, over a shadow that falls
## further from it and thins. It is drawn from the lifted stamp's picture, whose upper part is
## the stamp and whose lower part is the pad. Nothing is drawn while the stamp stands on its pad.

## Emitted as the stamp strikes the page.
signal struck
## Emitted as the stamp leaves the page, uncovering what it printed.
signal lifted
## Emitted once the stamp is back on its pad.
signal returned

## How far through the carry the stamp is: 0 on its pad, 1 at the strike, 2 back on its pad.
var clock: float = 0.0:
	set(value):
		clock = value
		queue_redraw()

var _layout: RegisterLayout = ArrivalDesk.LAYOUT
var _art: Texture2D = RoomKit.art(RoomParts.STAMP_LIFTED)
## Where the lifted stamp's picture is drawn over the pad, in this control's pixels.
var _home: Rect2 = Rect2()
## Where the middle of the stamp's foot comes down.
var _mark: Vector2 = Vector2.ZERO
var _carrying: bool = false
var _tween: Tween = null


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Sets where the lifted stamp's picture lies over the pad and where its foot strikes.
func lay(home: Rect2, mark: Vector2) -> void:
	_home = home
	_mark = mark
	queue_redraw()


## True from the stamp leaving its pad until it is back.
func is_carrying() -> bool:
	return _carrying


## Carries the stamp to the line, strikes and brings it back. Under reduced motion it strikes
## and returns at once.
func carry() -> void:
	_carrying = true
	if UiMotion.reduced() or not is_inside_tree():
		struck.emit()
		lifted.emit()
		_land()
		return
	clock = 0.0
	var times: Vector3 = _layout.carry_times
	UiMotion.end(_tween)
	_tween = create_tween()
	var down: PropertyTweener = _tween.tween_property(self, "clock", 1.0, times.x)
	down.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_tween.tween_callback(_strike)
	_tween.tween_interval(times.y)
	_tween.tween_callback(lifted.emit)
	_tween.tween_property(self, "clock", 2.0, times.z).set_trans(Tween.TRANS_SINE)
	_tween.tween_callback(_land)


## Shows the stamp at point `t` of its carry, stopped, for frames and tests.
func hold_at(t: float) -> void:
	UiMotion.end(_tween)
	_carrying = t > 0.0 and t < 2.0
	clock = t


## The stamp's rect now, in this control's pixels: the middle of its block's foot goes from
## over the pad to the mark.
func stamp_rect() -> Rect2:
	var resting: Rect2 = _piece(_stamp_part())
	var block: float = (_layout.stamp_block.x + _layout.stamp_block.y) / 2.0
	var home_foot: Vector2 = Vector2(resting.position.x + resting.size.x * block, resting.end.y)
	var foot: Vector2 = home_foot.lerp(_mark, _along())
	foot.y -= _layout.carry_arc * _height()
	var grown: Vector2 = resting.size * (1.0 + _layout.carry_grow * _height())
	return Rect2(foot - Vector2(grown.x * block, grown.y), grown)


func _strike() -> void:
	Audio.fill(AudioEvents.MOTION_STAMP)
	struck.emit()


func _land() -> void:
	_carrying = false
	clock = 0.0
	returned.emit()


func _draw() -> void:
	if not _carrying:
		return
	var canvas_item: RID = get_canvas_item()
	var pad: Rect2 = _piece(_pad_part())
	RoomShadow.draw(canvas_item, pad, RoomShadow.Kind.STANDS)
	draw_texture_rect_region(_art, pad, _pad_part())
	var stamp: Rect2 = stamp_rect()
	var block: Vector2 = _layout.stamp_block
	var cast: Vector2 = _layout.carry_shadow
	var ground: Rect2 = Rect2(
		stamp.position.x + stamp.size.x * block.x,
		stamp.position.y + _layout.carry_arc * _height() * cast.x,
		stamp.size.x * (block.y - block.x),
		stamp.size.y
	)
	var strength: float = 1.0 - cast.y * _height()
	RoomShadow.draw(canvas_item, ground, RoomShadow.Kind.STANDS, 0.0, strength)
	var foot: Vector2 = Vector2(ground.get_center().x, stamp.end.y)
	draw_set_transform(foot, _layout.strike_turn * _along())
	draw_texture_rect_region(_art, Rect2(stamp.position - foot, stamp.size), _stamp_part())
	draw_set_transform(Vector2.ZERO)


## How far along its way from the pad to the line the stamp is, from 0 to 1.
func _along() -> float:
	return 1.0 - absf(clock - 1.0)


## How high the stamp is on its arc, from 0 on the pad and on the line to 1 halfway.
func _height() -> float:
	return sin(_along() * PI)


## The stamp's part of the lifted picture, in the picture's pixels.
func _stamp_part() -> Rect2:
	var whole: Vector2 = _art.get_size()
	return Rect2(0.0, 0.0, whole.x, roundf(whole.y * _layout.stamp_share))


## The pad's part of the lifted picture, in the picture's pixels.
func _pad_part() -> Rect2:
	var whole: Vector2 = _art.get_size()
	var top: float = roundf(whole.y * _layout.stamp_share)
	return Rect2(0.0, top, whole.x, whole.y - top)


## Where `part` of the lifted picture is drawn while the stamp is over its pad.
func _piece(part: Rect2) -> Rect2:
	var ratio: Vector2 = _home.size / _art.get_size()
	return Rect2(_home.position + part.position * ratio, part.size * ratio)
