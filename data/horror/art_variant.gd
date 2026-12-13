class_name ArtVariant
extends Resource
## One key asset's art at each corruption stage, from near-normal at stage 0 to full horror at
## stage 9. Stage art is held as file paths so only the stage on screen is loaded. An empty entry
## falls back to the nearest earlier stage, then the base.

## The asset as the game references it, such as art/backdrops/table_surface.png.
@export var base: Texture2D
## The asset's file path, for pictures loaded only when shown (Cadres, endings), so the variant
## never loads its base at start. Used when `base` is empty.
@export var base_path: String = ""
## Art file paths by corruption stage, 0 to 9; "" means no art of its own for that stage.
@export var stage_paths: Array[String] = []


## Returns the file for `stage`: that stage's, else the nearest earlier one's, else "" (use the
## base).
func path_at(stage: int) -> String:
	for index: int in range(mini(stage, stage_paths.size() - 1), -1, -1):
		if not stage_paths[index].is_empty():
			return stage_paths[index]
	return ""


## Returns true when `path` is one of the stage files, not the base.
func has_path(path: String) -> bool:
	return not path.is_empty() and stage_paths.has(path)


## Returns the base asset's file path, from the texture or `base_path`.
func base_file() -> String:
	if base != null:
		return base.resource_path
	return base_path
