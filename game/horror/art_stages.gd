class_name ArtStages
extends RefCounted
## Chooses the art variant of each key asset for the hidden corruption stage. Screens ask by
## base texture or file and never read the stage number. The stage is latched at run start,
## round start and the title, so it never changes inside a round.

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
## Development-build flag that forces a stage, 0 to FILED_STAGE, for the session.
const STAGE_FLAG: String = "--corruption-stage"
## Development-build flag that sets a corruption value from 0 to 100 for the session; it
## never reaches FILED_STAGE.
const VALUE_FLAG: String = "--corruption"
## The setting that caps the stage the art shows.
const INTENSITY_KEY: String = "horror_intensity"

## The stage tests and tools force; -1 means use the real stage.
static var stage_override: int = -1
## The art variants tests and tools use in place of the config's; empty means the config's.
static var variants_override: Array[ArtVariant] = []
## The horror intensity tests and tools force, 0 to 1; -1 means the setting's.
static var intensity_override: float = -1.0

# Stage latched from the profile.
static var _latched: int = 0
# Variant files loaded for the current stage, so a picture that leaves the screen and
# returns is not read again. Cleared when the stage changes.
static var _loaded: Dictionary[String, Texture2D] = {}
static var _loaded_stage: int = -1
# Painted page parts by file at the shown stage. Parts are small and drawn every frame, so
# they bypass the picture cache and have their own stage. The previous stage's parts stay
# loaded until the next stage change, because a page that drew one directly to its canvas
# item keeps showing it until it redraws.
static var _parts: Dictionary[String, Texture2D] = {}
static var _parts_before: Dictionary[String, Texture2D] = {}
static var _parts_stage: int = -1
# Cadre and ending pictures, loaded by file when shown.
static var _pictures: ArtCache = ArtCache.new(ART.picture_cache)


## Returns the hidden corruption stage, 0 to FILED_STAGE: the override, else a development
## build's flags, else the stage latched from the profile.
static func stage() -> int:
	if stage_override >= 0:
		return mini(stage_override, FILED_STAGE)
	return stage_from(OS.is_debug_build(), OS.get_cmdline_user_args(), _latched)


## True at FILED_STAGE.
static func past_last() -> bool:
	return stage() == FILED_STAGE


## Returns the stage for the given build and command-line `args`. Only a debug build reads
## the flags, the stage flag before the value flag; a release build uses `latched`.
static func stage_from(debug: bool, args: PackedStringArray, latched: int) -> int:
	if debug:
		var flag_index: int = args.find(STAGE_FLAG)
		if flag_index >= 0 and flag_index + 1 < args.size():
			return clampi(args[flag_index + 1].to_int(), 0, FILED_STAGE)
		flag_index = args.find(VALUE_FLAG)
		if flag_index >= 0 and flag_index + 1 < args.size():
			return stage_of(args[flag_index + 1].to_float())
	return clampi(latched, 0, FILED_STAGE)


## Returns the stage for a corruption value from 0 to 100.
static func stage_of(corruption: float) -> int:
	return clampi(floori(corruption / STAGE_SPAN), 0, LAST_STAGE)


## Returns the stage for `corruption`: FILED_STAGE when `filed` and corruption is at the
## last stage, else the corruption's stage.
static func stage_with_file(corruption: float, filed: bool) -> int:
	var reached: int = stage_of(corruption)
	return FILED_STAGE if filed and reached == LAST_STAGE else reached


## Reads the profile's corruption and file entry and latches their stage until the next
## call. Call it only at run start, round start and on the title, never inside a round.
static func latch(profile: SaveService) -> void:
	var data: ProfileData = Profile.read(profile)
	latch_value(data.corruption, not data.file.is_empty())


## Latches the stage of a corruption value from 0 to 100, as latch() does from a profile.
static func latch_value(corruption: float, filed: bool = false) -> void:
	_latched = stage_with_file(corruption, filed)


## Returns the highest stage the art may show at a horror intensity from 0 to 1.
static func cap_for(level: float) -> int:
	return clampi(roundi(LAST_STAGE * clampf(level, 0.0, 1.0)), 0, LAST_STAGE)


## Returns the stage the art shows: the stage capped by the horror-intensity setting.
static func art_stage() -> int:
	return mini(stage(), cap_for(intensity()))


## Returns the horror-intensity setting, or 1 when no settings are loaded.
static func intensity() -> float:
	if intensity_override >= 0.0:
		return intensity_override
	return float(SettingsStore.value_or(INTENSITY_KEY, 1.0))


## Returns the art for `texture` at `at_stage` (the current stage when -1), capped by the
## intensity setting. A texture with no variants is returned unchanged.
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


## Returns a Cadre or ending picture by file at `at_stage` (the current stage when -1),
## loaded through the picture cache. Null for an empty path.
static func picture(path: String, at_stage: int = -1) -> Texture2D:
	if path.is_empty():
		return null
	var variant: ArtVariant = _variant_by_path(path)
	if variant == null:
		return _pictures.picture(path)
	var shown: String = variant.path_at(_shown(at_stage))
	return _pictures.picture(variant.base_file() if shown.is_empty() else shown)


## Returns a painted page part by file at the shown stage, loaded once and held until the
## stage changes.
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


## Lets go of the held parts whose files lie under `folder`, for a page whose parts no other
## page shows, so they are freed with it.
static func forget_parts(folder: String) -> void:
	for held: Dictionary[String, Texture2D] in [_parts, _parts_before]:
		for path: String in held.keys():
			if path.begins_with(folder):
				held.erase(path)


## Drops every held picture and stage file, so none outlives the app.
static func release() -> void:
	_pictures.clear()
	_loaded.clear()
	_parts.clear()
	_parts_before.clear()
	_loaded_stage = -1
	_parts_stage = -1


## Returns the cache of Cadre and ending pictures. For tests and tools.
static func pictures() -> ArtCache:
	return _pictures


## Returns the base texture a shown variant came from, or `texture` itself.
static func base_of(texture: Texture2D) -> Texture2D:
	var variant: ArtVariant = _variant_for(texture)
	if variant == null or variant.base == null:
		return texture
	return variant.base


# Drops the files held for any stage other than `shown_stage`.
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
