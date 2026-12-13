extends Node
## The Saves autoload: holds the save services for the run and the profile. It reads and
## writes files only; run state lives in RunController.

var _run: SaveService = null
var _profile: SaveService = null


# Paths are chosen here because the tree is needed to tell a normal launch from a tool or test.
func _enter_tree() -> void:
	use_default_paths()


## Returns the service that saves and loads the run.
func run_service() -> SaveService:
	return _run


## Returns the service that saves and loads the profile.
func profile_service() -> SaveService:
	return _profile


## Uses the game's own save files on a normal launch, and the sandbox's otherwise (SavePaths).
func use_default_paths() -> void:
	var is_normal_launch: bool = SavePaths.normal_launch(get_tree())
	_run = SaveService.for_run(SavePaths.of(SaveService.RUN_PATH, is_normal_launch))
	_profile = Profile.service(SavePaths.of(SaveService.PROFILE_PATH, is_normal_launch))


## Points the run save at `path` and the profile at a file beside it, so tests never write
## the player's profile.
func use_run_path(path: String) -> void:
	_run = SaveService.for_run(path)
	_profile = Profile.service(path.get_basename() + "_profile.json")
