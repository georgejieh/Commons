class_name ArtLibrary
extends Resource
## Every texture the screens draw, by role, so art paths live in data. Cadre and ending pictures
## are file paths loaded only when a screen shows one (`ScreenKit`), so they take no memory
## until then.

## The poster under the table's desk glass.
@export var table_surface: Texture2D
## The desk's rack along its far edge, as a file path loaded while the table shows.
@export var desk_top: String = ""
## The desk's wood to the right of the glass, as a file path.
@export var desk_side: String = ""
## The desk's near edge, as a file path.
@export var desk_foot: String = ""
## The poster behind the pages that open and close a run.
@export var title: Texture2D
## The title poster, as a file path, loaded only while the title shows. Its banner, cloth and
## signpost are painted blank and the page letters them.
@export var title_poster: String = ""
## The backdrop of the state store.
@export var store: Texture2D
## The painted parts of a page built as a room, such as the store.
@export var room: RoomParts
## The wall of notices behind pages that list the run's items.
@export var notice_wall: Texture2D
## The village at night, for the title.
@export var title_night: Texture2D
## Faint eyes on black, drawn over the table's darkness.
@export var watchers: Texture2D
## The back of every card.
@export var card_back: Texture2D
## The card stock, for a page with no backdrop of its own.
@export var paper: Texture2D
## The card stock at quarter size, so its border keeps its scale on panels.
@export var panel_paper: Texture2D
## Cadre portrait file paths by modifier ID.
@export var cadres: Dictionary[String, String] = {}
## Ending picture file paths by ending ID. An ending with none shows its title as text.
@export var endings: Dictionary[String, String] = {}
## Number of Cadre and ending pictures kept loaded once off screen; the least recently shown is
## dropped first.
@export var picture_cache: int = 12
## Font that holds the Chinese characters drawn as decoration, such as Struggled's seal. Without
## it, or without the characters, the decoration is omitted rather than drawn as missing-glyph
## boxes.
@export var hanzi_font: Font


## Returns true when the Cadre has a picture file.
func has_cadre(cadre_id: String) -> bool:
	return not cadre_path(cadre_id).is_empty()


## Returns the Cadre's picture file, or "" if it has none.
func cadre_path(cadre_id: String) -> String:
	return cadres.get(cadre_id, "")


## Returns the ending's picture file, or "" if it has none.
func ending_path(ending_id: String) -> String:
	return endings.get(ending_id, "")
