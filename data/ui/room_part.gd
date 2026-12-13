class_name RoomPart
extends Resource
## One painted part of a page built as a room: its sprite, how it is sliced to any size, and how
## much of it extends outside the control it is drawn for (a tag's string, a sign's chains). Each
## `Vector4` here holds left, top, right and bottom, in sprite pixels.

## The sprite's file path, which the art stage may replace with another.
@export var path: String = ""
## Size never stretched at each side: the corners and edges of a nine-slice.
@export var slice: Vector4 = Vector4.ZERO
## How far the sprite extends outside the control's own box at each side: the clear pixels
## every part is cut with, plus anything that hangs past them.
@export var bleed: Vector4 = Vector4(2.0, 2.0, 2.0, 2.0)
## Scale the sprite is drawn at.
@export var drawn: float = 1.0
## Whether the sprite is scaled so its height fills the control's, and sliced across only, so
## round features stay round: a tag's eyelet, a rail's screws.
@export var by_height: bool = false
## Whether the middle is repeated instead of stretched; cork and grain have a size of their own.
@export var tiled: bool = false
## Outline the focus is traced along, as shares of the control's box; empty for the box itself.
@export var outline: PackedVector2Array = []
