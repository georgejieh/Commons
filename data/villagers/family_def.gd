class_name FamilyDef
extends Resource
## One household of the village: surname, inherited personality, voice, portrait, its own speech
## lines, and when it joins the village. Sent-down youth templates are also `FamilyDef`s, given a
## new surname on arrival.

## How a family joins the village: from the start, after some finished runs, or once a run has
## ended as a landlord.
enum Unlock { START, RUNS, LANDLORD_ENDING }

## The family's ID, as its saves and speech refer to it.
@export var id: String
## String key of the surname shown at the table.
@export var name_key: String
## Decorative characters, for stamps and posters only.
@export var hanzi: String
## The personality it inherits.
@export var personality: Personality
## The voice its letter bank is rendered from.
@export var voice: VoiceProfile
## The portrait on its seat panel.
@export var portrait: Texture2D
## Where the head is, as fractions of the portrait, so every crop is centred on the face.
@export var portrait_face: Rect2
## Lines only this family says. An event with none here falls back to the shared book.
@export var speech: SpeechBook
## When the family joins the village.
@export var unlock: Unlock = Unlock.START
## Finished runs needed before a RUNS family joins.
@export var unlock_runs: int = 0
## Whether the family starts at the personality's tier and gains one every
## `VillageBook.rise_sets` Sets seated.
@export var rising: bool = false
## Whether it copies the player's habits instead of its own.
@export var mirrors_player: bool = false
## Traits that change while a run meter is high, in order. A later shift of a trait wins over an
## earlier one while both hold.
@export var shifts: Array[TraitShift] = []
