class_name CardBackDef
extends Resource
## One card back design: a cosmetic choice in Settings with no effect on play. Its inks colour
## the code-drawn back on moving cards; its art is the picture on the seat panels, which has
## corruption-stage variants.

## The ID the setting stores.
@export var id: String = ""
## String key of its name.
@export var name_key: String = ""
## Finished runs needed before it can be chosen.
@export var finished_runs: int = 0
## The seat panels' picture, the base for its stage variants; empty until the art exists.
@export var art: Texture2D
## True while it waits for its art: it shows as a locked sheet and cannot be chosen.
@export var art_pending: bool = false
## Paper colour of the code-drawn back.
@export var paper: Color = Color("ecd7a2")
## Border colour of the code-drawn back.
@export var border: Color = Color("b02a17")
## Colour of the printed lattice on the code-drawn back.
@export var lattice: Color = Color("b02a17")
