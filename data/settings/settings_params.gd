class_name SettingsParams
extends Resource
## Default player settings. A player's changes are saved over these.

## Linear volume of the music bus, 0 to 1.
@export var music_volume: float = 0.8
## Linear volume of the Effects bus, 0 to 1.
@export var effects_volume: float = 0.8
## Linear volume of the Voice bus, 0 to 1.
@export var voice_volume: float = 0.8
## Scales down or disables shake, hit-stop and other motion.
@export var reduced_motion: bool = false
## Whether the full-screen print and grain pass runs. Off is the low-quality setting.
@export var post_process: bool = true
## Scales every dread layer, from 0 (clean board) to 1.
@export var horror_intensity: float = 1.0
## Turns off every flicker and the lamp's flutter.
@export var no_flash: bool = false
## Set once the first-launch content note has been read.
@export var content_note_seen: bool = false
## ID of the chosen card back design; cosmetic, per player.
@export var card_back: String = "sunrise"
## Chosen text size, as an index into `text_scales`; 0 is Standard.
@export var text_size: int = 0
## Chosen table pace, as an index into `MotionPresets.pace_scales`; 1 is Standard.
@export var table_pace: int = 1
## Whether the table offers its Hint button.
@export var show_hint: bool = true
## Window mode: 0 window, 1 borderless full screen, 2 exclusive full screen. Stored as a number
## because the mode names belong to the UI layer, which data cannot reference.
@export var window_mode: int = 1
## Window size, as an index into `window_sizes`.
@export var window_size: int = 2
## Whether each frame waits for the screen's refresh.
@export var vsync: bool = true

@export_group("Text size")
## Multiplier applied to every font size for Standard, Large and Largest. Not saved.
@export var text_scales: Array[float] = [1.0, 1.15, 1.3]
## Smallest font size, in canvas pixels, that any readable text uses. Not saved.
@export var least_text_px: int = 14
## Base font size, in pixels, from which text counts as display type (title, headlines, ending
## title) and does not scale. Not saved.
@export var display_text_px: int = 40

@export_group("Display")
## Window sizes offered, smallest first, all 16:9 like the canvas, which stretches to fill
## them. Not saved.
@export var window_sizes: Array[Vector2i] = [
	Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440)
]
## Seconds a new window mode or size stays unconfirmed before the old one is restored. Not
## saved.
@export var display_check_seconds: int = 10
