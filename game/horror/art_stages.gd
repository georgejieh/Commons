class_name ArtStages
extends RefCounted
## Picks every key asset's art for the hidden corruption stage (ADR 0018, ADR 0025).
## Screens ask for an asset by its base texture, or a Cadre or ending picture or a room's part by
## its file, and get that stage's variant, so the art itself changes across a profile,
## under the meter layers' effects. Variant files load only when shown.
##
## The stage comes from the profile's corruption, latched when a run starts, at each
## round's start and on the title, and served unchanged in between, so it never moves
## inside a round. The horror-intensity setting caps the stage the art shows. Nothing
## outside this horror layer reads the value: screens ask for art, never for a number.
##
## Past the last stage is one more (ADR 0022): while the family's file holds an entry and
## corruption is at its last stage, the stage is FILED_STAGE. Corruption alone never
## reaches it. Art there is the last stage's and wear stays at its most; what changes is
## how the screens show the run's figures (ShownFigures).

## The horror config: the layers and the art variants for each stage.
const CONFIG: HorrorConfig = preload("res://data/horror/horror_config.tres")
## The art library, whose picture_cache sets how many pictures stay loaded.
const ART: ArtLibrary = preload("res://data/ui/art.tres")
## The last stage corruption alone reaches.
const LAST_STAGE: int = BoardState.CORRUPTION_STAGES - 1
## The stage past the last, reached only with an entry in the family's file.
const FILED_STAGE: int = LAST_STAGE + 1
## Corruption points per stage: stage = floor(corruption / STAGE_SPAN), at most the last.
const STAGE_SPAN: float = 10.0
## Development builds only: a stage, or a corruption value 0 to 100, for the session. The
## stage flag takes 0 to FILED_STAGE (10), so a tool can show the stage past the last; the
## value flag never reaches it, as corruption alone never does.
const STAGE_FLAG: String = "--corruption-stage"
## The development flag that sets a corruption value from 0 to 100 for the session.
const VALUE_FLAG: String = "--corruption"
## The setting that caps the stage the art shows.
const INTENSITY_KEY: String = "horror_intensity"

## The stage tests and tools force; -1 means use the real stage.
static var stage_override: int = -1
## The art variants tests and tools use in place of the config's; empty means the config's.
static var variants_override: Array[ArtVariant] = []
## The horror intensity tests and tools force, 0 to 1; -1 means the setting's.
static var intensity_override: float = -1.0

## The stage latched from the profile the last time the app read it.
static var _latched: int = 0
## The stage files loaded for one stage, held so a picture that leaves the screen and
## comes back mid-play is not read from disk again. Dropped when the stage changes.
static var _loaded: Dictionary[String, Texture2D] = {}
static var _loaded_stage: int = -1
## A page's painted parts by the file asked for, at the stage the art shows: parts are
## small and many are drawn every frame, so they keep out of the picture cache. They have
## their own stage, so a picture asked for at another stage (a dread board's) never drops
## them, and the parts of the stage before are held once more: a page that drew one
## straight to its canvas item draws a picture still loaded until it draws again.
static var _parts: Dictionary[String, Texture2D] = {}
static var _parts_before: Dictionary[String, Texture2D] = {}
static var _parts_stage: int = -1
## Cadre and ending pictures, loaded by file when shown.
static var _pictures: ArtCache = ArtCache.new(ART.picture_cache)


## The hidden corruption stage, 0 to FILED_STAGE: the override, then a development
## build's flags, then the stage latched from the profile.
static func stage() -> int:
	if stage_override >= 0:
		return mini(stage_override, FILED_STAGE)
	return stage_from(OS.is_debug_build(), OS.get_cmdline_user_args(), _latched)


## True at the stage past the last (ADR 0022).
static func past_last() -> bool:
	return stage() == FILED_STAGE


## The stage from what a build was given: only a debug build reads the flags, the stage
## flag before the value flag. A release build always gets the latched stage.
static func stage_from(debug: bool, args: PackedStringArray, latched: int) -> int:
	if debug:
		var at: int = args.find(STAGE_FLAG)
		if at >= 0 and at + 1 < args.size():
			return clampi(args[at + 1].to_int(), 0, FILED_STAGE)
		at = args.find(VALUE_FLAG)
		if at >= 0 and at + 1 < args.size():
			return stage_of(args[at + 1].to_float())
	return clampi(latched, 0, FILED_STAGE)


## The stage a corruption value from 0 to 100 shows.
static func stage_of(corruption: float) -> int:
	return clampi(floori(corruption / STAGE_SPAN), 0, LAST_STAGE)


## The stage a profile shows: its corruption's, or the stage past the last when the file
## holds an entry and corruption is at the last stage.
static func stage_with_file(corruption: float, filed: bool) -> int:
	var reached: int = stage_of(corruption)
	return FILED_STAGE if filed and reached == LAST_STAGE else reached


## Reads the profile's corruption and file and holds their stage until the next latch.
## The app calls this as a run starts, at each round's start and on the title, never
## inside a round.
static func latch(profile: SaveService) -> void:
	var data: ProfileData = Profile.read(profile)
	latch_value(data.corruption, not data.file.is_empty())


## Latches the stage of a corruption value, 0 to 100, as latch does from a profile.
static func latch_value(corruption: float, filed: bool = false) -> void:
	_latched = stage_with_file(corruption, filed)


## The highest stage the art may show at a horror intensity from 0 to 1.
static func cap_for(level: float) -> int:
	return clampi(roundi(LAST_STAGE * clampf(level, 0.0, 1.0)), 0, LAST_STAGE)


## The stage the art shows: the stage, capped by the horror-intensity setting.
static func art_stage() -> int:
	return mini(stage(), cap_for(intensity()))


## The horror-intensity setting, 1 when no settings are loaded.
static func intensity() -> float:
	if intensity_override >= 0.0:
		return intensity_override
	return float(SettingsStore.value_or(INTENSITY_KEY, 1.0))


## The art to show for texture at a stage (the current one when -1), never above the
## intensity's cap. Textures with no variants come back unchanged.
static func resolve(texture: Texture2D, at_stage: int = -1) -> Texture2D:
	if texture == null:
		return null
	var variant: ArtVariant = _variant_for(texture)
	if variant == null:
		return texture
	var shown_stage: int = _shown(at_stage)
	var path: String = variant.path_at(shown_stage)
	if path.is_empty():
		return variant.base if variant.base != null else _pictures.picture(variant.base_path)
	_hold_stage(shown_stage)
	if not _loaded.has(path):
		_loaded[path] = load(path)
	return _loaded[path]


## A Cadre's or an ending's picture by its file, at a stage (the current one when -1),
## loaded on demand through the picture cache. Null for an empty path.
static func picture(path: String, at_stage: int = -1) -> Texture2D:
	if path.is_empty():
		return null
	var variant: ArtVariant = _variant_by_path(path)
	if variant == null:
		return _pictures.picture(path)
	var shown: String = variant.path_at(_shown(at_stage))
	return _pictures.picture(variant.base_file() if shown.is_empty() else shown)


## A painted part of a page by its file (ADR 0044), at the stage the art shows: found once
## for the stage and held until the stage changes.
static func part(path: String) -> Texture2D:
	var shown_stage: int = _shown(-1)
	if _parts_stage != shown_stage:
		_parts_before = _parts
		_parts = {}
		_parts_stage = shown_stage
	if not _parts.has(path):
		var variant: ArtVariant = _variant_by_path(path)
		var shown: String = "" if variant == null else variant.path_at(shown_stage)
		_parts[path] = load(path if shown.is_empty() else shown)
	return _parts[path]


## Lets go of every picture and stage file held, as the app closes, so none outlives it.
static func release() -> void:
	_pictures.clear()
	_loaded.clear()
	_parts.clear()
	_parts_before.clear()
	_loaded_stage = -1
	_parts_stage = -1


## The pictures loaded on demand, for tests and tools.
static func pictures() -> ArtCache:
	return _pictures


## The base asset a shown texture came from, or the texture itself.
static func base_of(texture: Texture2D) -> Texture2D:
	var variant: ArtVariant = _variant_for(texture)
	if variant == null or variant.base == null:
		return texture
	return variant.base


## Drops the files held for another stage than shown_stage.
static func _hold_stage(shown_stage: int) -> void:
	if _loaded_stage != shown_stage:
		_loaded.clear()
		_loaded_stage = shown_stage


static func _shown(at_stage: int) -> int:
	var wanted: int = stage() if at_stage < 0 else at_stage
	return mini(wanted, cap_for(intensity()))


static func _variants() -> Array[ArtVariant]:
	return variants_override if not variants_override.is_empty() else CONFIG.art


static func _variant_for(texture: Texture2D) -> ArtVariant:
	for variant: ArtVariant in _variants():
		if variant.base != null and variant.base == texture:
			return variant
	return _variant_by_path(texture.resource_path)


static func _variant_by_path(path: String) -> ArtVariant:
	if path.is_empty():
		return null
	for variant: ArtVariant in _variants():
		if variant.base_file() == path or variant.has_path(path):
			return variant
	return null
