class_name WildRibbon
extends Control
## Red swallowtail ribbon with a gold thread, drawn down a wild card's left edge under the
## index. Creases, fraying and a torn hole grow with the corruption stage.

## Size of the ribbon, in card pixels.
const SIZE: Vector2 = Vector2(13, 36)
## Position of the ribbon on the card, under the suit pip and above the chop.
const AT: Vector2 = Vector2(1, 90)
## Dark red of the fold at the top, before the stage darkens it.
const FOLD: Color = Color("6e120d")
## Colour of the gold thread, before the stage fades it.
const GOLD: Color = Color("d9a93c")
## Depth of the swallowtail cut, in pixels.
const NOTCH: float = 6.0
## Space under the tails for frayed threads, in pixels, so none reaches the chop below.
const FRAY: float = 5.0
## Seed for the random wear, so the ribbon draws the same each time.
const SEED: int = 7741
## Frayed threads at stage 0 and at the last stage.
const THREADS: Vector2i = Vector2i(2, 9)
## Creases at stage 0 and at the last stage.
const CREASES: Vector2i = Vector2i(1, 4)
## Wear level, as a share of the last stage, from which a hole is torn through the ribbon.
const TORN_FROM: float = 0.75

## Varies the wear between cards, so several wild cards do not look identical.
var salt: int = 0


func _init() -> void:
	custom_minimum_size = SIZE
	size = SIZE
	position = AT
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


## Shows or hides the ribbon; `card_salt` varies its wear. Redraws at the current stage.
func show_on(on: bool, card_salt: int = 0) -> void:
	visible = on
	salt = card_salt
	if on:
		queue_redraw()


func _draw() -> void:
	var wear_level: float = BowlGrime.wear()
	var silk: Color = BowlGrime.faded(ScreenKit.PRINT_RED, wear_level).lerp(
		BowlGrime.DRIED, 0.45 * (wear_level - 0.3)
	)
	var outline: PackedVector2Array = _outline()
	var edge_outline: PackedVector2Array = _outline(1.2)
	draw_colored_polygon(edge_outline, Color(ScreenKit.INK, 0.85))
	draw_colored_polygon(outline, silk)
	# Fold where the ribbon tucks under the card's edge.
	draw_colored_polygon(
		PackedVector2Array([Vector2(0, 0), Vector2(size.x, 0), Vector2(0, 5)]),
		BowlGrime.faded(FOLD, wear_level)
	)
	var thread: Color = Color(BowlGrime.faded(GOLD, wear_level), 0.9 - 0.4 * wear_level)
	var bottom: float = size.y - FRAY
	draw_line(Vector2(size.x / 2.0, 5), Vector2(size.x / 2.0, bottom - NOTCH - 2), thread, 1.0)
	_draw_grime(wear_level, silk)


## The ribbon's outline: a strip with a swallowtail cut, expanded by `grow` pixels.
func _outline(grow: float = 0.0) -> PackedVector2Array:
	var mid: float = size.x / 2.0
	var bottom: float = size.y - FRAY
	return PackedVector2Array(
		[
			Vector2(-grow, -grow),
			Vector2(size.x + grow, -grow),
			Vector2(size.x + grow, bottom + grow),
			Vector2(mid, bottom - NOTCH + grow),
			Vector2(-grow, bottom + grow),
		]
	)


## Draws creases, a stain, frayed threads and, at high wear, a hole, in shades of `silk`.
func _draw_grime(wear_level: float, silk: Color) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = SEED + salt * 31
	var crease: Color = Color(silk.darkened(0.35), 0.8)
	for _crease: int in roundi(lerpf(CREASES.x, CREASES.y, wear_level)):
		var y: float = rng.randf_range(8.0, size.y - FRAY - NOTCH - 4.0)
		draw_line(
			Vector2(0.5, y), Vector2(size.x - 0.5, y + rng.randf_range(-3.0, 3.0)), crease, 1.0
		)
	var stain: Vector2 = Vector2(rng.randf_range(3.0, size.x - 3.0), rng.randf_range(10.0, 24.0))
	draw_circle(stain, 2.5 + 2.0 * wear_level, Color(BowlGrime.TEA, 0.2 + 0.35 * wear_level))
	for _thread: int in roundi(lerpf(THREADS.x, THREADS.y, wear_level)):
		var is_left: bool = rng.randf() < 0.5
		var x: float = rng.randf_range(0.5, size.x / 2.0 - 1.0)
		var tail: float = size.y - FRAY - x * NOTCH / size.x * 2.0
		var thread_start: Vector2 = Vector2(x if is_left else size.x - x, tail)
		var hang: Vector2 = Vector2(
			rng.randf_range(-1.5, 1.5), rng.randf_range(1.5, FRAY * (0.5 + 0.5 * wear_level))
		)
		draw_line(thread_start, thread_start + hang, Color(silk.darkened(0.2), 0.9), 1.0)
	if wear_level >= TORN_FROM:
		# The card shows through the hole, ringed by a dark edge.
		var hole: Vector2 = Vector2(rng.randf_range(4.0, size.x - 4.0), rng.randf_range(14.0, 26.0))
		var radius: float = 1.2 + 8.0 * (wear_level - TORN_FROM)
		draw_circle(hole, radius + 0.8, Color(ScreenKit.INK, 0.8))
		draw_circle(hole, radius, BowlGrime.aged(ScreenKit.CARD_STOCK, wear_level))
