class_name EmptyPlace
extends Control
## A place on a shop's back shelf with no Cadre in it (ADR 0044): where a print stood, the
## wall is paler and cleaner, the size of its frame, with the nail it hung by bare at the
## top; the paler wall fades out at its edge. A place whose Cadre was sold this visit has a
## paper slip on the nail saying so; one that never held a Cadre, as under rationing or
## Short Supply, may have that note on a slip in red. It takes no input and no focus.

## How far the pale ground is inside the place, in pixels: a frame's own edge.
const INSET: float = 8.0
## How far down the place its nail is, in pixels.
const NAIL_DOWN: float = 34.0
## Clear round the word on the slip, across and down, in pixels.
const SLIP: Vector2 = Vector2(22.0, 8.0)
## How far the slip's top is over the nail, in pixels.
const OVER: float = 10.0
## Clear between the pin's foot and the words under it, in pixels.
const UNDER_PIN: float = 10.0
## The seed of the grime round the pale ground.
const SEED: int = 3391
## How many specks of grime gather along the pale ground's edge, unworn (x) and at the
## most (y).
const SPECKS: Vector2i = Vector2i(40, 150)
## How far from the edge a speck may lie, in pixels.
const STRAY: float = 7.0

## The words on the slip, or null where the place has none.
var word: Label = null

## The paler wall, its edge feathered by its shadow in its own colour.
var _ground: StyleBoxFlat = StyleBoxFlat.new()


## Half the height the pin's head is drawn at on the nail.
static func pin_half() -> float:
	var head: Texture2D = RoomKit.art(RoomParts.PIN)
	return RoomKit.ROOM.nail_width * head.get_height() / head.get_width() / 2.0


## A bare place, one sold this visit, or a bare one with note on its slip.
func _init(sold: bool, note: String = "") -> void:
	custom_minimum_size = StoreScreen.CARD
	# As tall as the row's tallest card, the frame it stands for.
	size_flags_vertical = Control.SIZE_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ground.shadow_size = roundi(RoomKit.ROOM.bare_feather)
	if sold:
		word = ScreenKit.styled(TranslationServer.translate("store.sold"), CommonsTheme.HEADLINE)
		var face: FontVariation = RoomKit.trimmed(CommonsTheme.BOLD, RoomKit.ROOM.sign_trim)
		word.add_theme_font_override("font", face)
	elif not note.is_empty():
		word = ScreenKit.label(note, StoreNotes.NOTE_SIZE, ScreenKit.WARNING_RED)
		word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		word.custom_minimum_size.x = StoreScreen.CARD.x - (INSET + SLIP.x) * 2.0
		# A slip from the rail over it keeps off the note, as it keeps off a heading.
		word.add_to_group(SlipPlacer.KEEP_CLEAR)
	else:
		return
	word.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(word)
	if sold:
		UiMotion.stamp(word)


func _ready() -> void:
	if word != null:
		word.reset_size()
		word.position = Vector2(
			(custom_minimum_size.x - word.size.x) / 2.0, NAIL_DOWN + pin_half() + UNDER_PIN
		)


## The pale ground, its grimed edge, the nail, and the slip on it.
func _draw() -> void:
	var worn: float = BowlGrime.wear()
	var ground: Rect2 = Rect2(Vector2.ZERO, size).grow(-INSET)
	# The shadow alone paints the wall, so its feather meets no hard edge of a fill.
	_ground.shadow_color = RoomKit.ROOM.bare_wall.lerp(RoomKit.ROOM.bare_wall_worn, worn)
	_ground.bg_color = Color(_ground.shadow_color, 0.0)
	_ground.draw(get_canvas_item(), ground.grow(-RoomKit.ROOM.bare_feather))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = SEED
	var dirt: Color = Color(BowlGrime.CRACK, 0.2 + 0.3 * worn)
	for _speck: int in roundi(lerpf(SPECKS.x, SPECKS.y, worn)):
		draw_circle(_at_edge(ground, rng), rng.randf_range(0.6, 2.2), dirt)
	var nail: Vector2 = Vector2(size.x / 2.0, NAIL_DOWN)
	if word != null:
		# The slip's top is over the nail, so the pin goes through it above the words.
		var over: float = word.position.y - NAIL_DOWN + OVER
		var slip: Rect2 = Rect2(word.position, word.size).grow_individual(
			SLIP.x, over, SLIP.x, SLIP.y
		)
		RoomShadow.draw(get_canvas_item(), slip, RoomShadow.Kind.HANGS)
		CampaignPaper.scrap(self, slip, worn, RoomKit.paper())
	RoomKit.pin(get_canvas_item(), nail, RoomKit.ROOM.nail_width)


## A point along the edge of ground, a little off it either way.
static func _at_edge(ground: Rect2, rng: RandomNumberGenerator) -> Vector2:
	var along: float = rng.randf()
	var off: float = rng.randf_range(-STRAY, STRAY)
	match rng.randi_range(0, 3):
		0:
			return ground.position + Vector2(ground.size.x * along, off)
		1:
			return ground.end - Vector2(ground.size.x * along, off)
		2:
			return ground.position + Vector2(off, ground.size.y * along)
	return ground.end - Vector2(off, ground.size.y * along)
