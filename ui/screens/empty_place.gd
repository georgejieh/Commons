class_name EmptyPlace
extends Control
## Empty slot on a shop's back shelf: a paler patch of wall with a bare nail. A slot whose
## Cadre was sold this visit shows a "sold" slip; one that never held a Cadre (rationing,
## Short Supply) may show a red note slip. It takes no input.

## Inset of the pale patch from the slot's edge, in pixels.
const INSET: float = 8.0
## Distance of the nail below the slot's top, in pixels.
const NAIL_DOWN: float = 34.0
## Padding around the slip's text, horizontal and vertical, in pixels.
const SLIP: Vector2 = Vector2(22.0, 8.0)
## Distance the slip's top extends above the nail, in pixels.
const OVER: float = 10.0
## Gap between the bottom of the pin and the slip's text, in pixels.
const UNDER_PIN: float = 10.0
## Random seed for the grime along the patch's edge.
const SEED: int = 3391
## Number of grime specks along the patch's edge: x with no wear, y at maximum wear.
const SPECKS: Vector2i = Vector2i(40, 150)
## Maximum distance of a speck from the patch's edge, in pixels.
const STRAY: float = 7.0

## The slip's text label, or null when the slot has no slip.
var word: Label = null

## Style of the pale patch; its feathered edge is drawn as a shadow.
var _ground: StyleBoxFlat = StyleBoxFlat.new()


## Half the drawn height of the pin's head.
static func pin_half() -> float:
	var head: Texture2D = RoomKit.art(RoomParts.PIN)
	return RoomKit.ROOM.nail_width * head.get_height() / head.get_width() / 2.0


## Creates a slot: `is_sold` shows the sold slip, otherwise a non-empty `note` is shown on a
## red slip.
func _init(is_sold: bool, note: String = "") -> void:
	custom_minimum_size = StoreScreen.CARD
	# Matches the height of the row's tallest card.
	size_flags_vertical = Control.SIZE_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ground.shadow_size = roundi(RoomKit.ROOM.bare_feather)
	if is_sold:
		word = ScreenKit.styled(TranslationServer.translate("store.sold"), CommonsTheme.HEADLINE)
		var face: FontVariation = RoomKit.trimmed(CommonsTheme.BOLD, RoomKit.ROOM.sign_trim)
		word.add_theme_font_override("font", face)
	elif not note.is_empty():
		word = ScreenKit.label(note, StoreNotes.NOTE_SIZE, ScreenKit.WARNING_RED)
		word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		word.custom_minimum_size.x = StoreScreen.CARD.x - (INSET + SLIP.x) * 2.0
		# Keeps slips from the rail clear of the note.
		word.add_to_group(SlipPlacer.KEEP_CLEAR)
	else:
		return
	word.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(word)
	if is_sold:
		UiMotion.stamp(word)


func _ready() -> void:
	if word != null:
		word.reset_size()
		word.position = Vector2(
			(custom_minimum_size.x - word.size.x) / 2.0, NAIL_DOWN + pin_half() + UNDER_PIN
		)


## Draws the pale patch, its grimy edge, the nail and the slip.
func _draw() -> void:
	var wear_amount: float = BowlGrime.wear()
	var ground: Rect2 = Rect2(Vector2.ZERO, size).grow(-INSET)
	# Only the shadow is drawn, so the feathered edge has no hard fill edge.
	_ground.shadow_color = RoomKit.ROOM.bare_wall.lerp(RoomKit.ROOM.bare_wall_worn, wear_amount)
	_ground.bg_color = Color(_ground.shadow_color, 0.0)
	_ground.draw(get_canvas_item(), ground.grow(-RoomKit.ROOM.bare_feather))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = SEED
	var dirt: Color = Color(BowlGrime.CRACK, 0.2 + 0.3 * wear_amount)
	for _speck: int in roundi(lerpf(SPECKS.x, SPECKS.y, wear_amount)):
		draw_circle(_at_edge(ground, rng), rng.randf_range(0.6, 2.2), dirt)
	var nail: Vector2 = Vector2(size.x / 2.0, NAIL_DOWN)
	if word != null:
		# The slip's top lies above the nail, so the pin passes through it above the text.
		var slip_rise: float = word.position.y - NAIL_DOWN + OVER
		var slip: Rect2 = Rect2(word.position, word.size).grow_individual(
			SLIP.x, slip_rise, SLIP.x, SLIP.y
		)
		RoomShadow.draw(get_canvas_item(), slip, RoomShadow.Kind.HANGS)
		CampaignPaper.scrap(self, slip, wear_amount, RoomKit.paper())
	RoomKit.pin(get_canvas_item(), nail, RoomKit.ROOM.nail_width)


## A random point near the edge of `ground`, up to STRAY pixels inside or outside it.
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
