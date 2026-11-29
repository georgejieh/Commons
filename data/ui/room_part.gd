class_name RoomPart
extends Resource
## One painted part of a page built as a room (ADR 0044): the sprite cut for it, how it is
## sliced to any size, and how much of it lies outside the control it is drawn for, as a
## tag's string or a sign's chains do. The sides of every Vector4 here are left, top,
## right and bottom, in the sprite's pixels.

## The sprite's file, which the art stage may stand another for.
@export_file("*.tres") var path: String = ""
## What is never stretched at each side: the corners and the edges of a nine-slice.
@export var slice: Vector4 = Vector4.ZERO
## What lies outside the control's own box at each side: the clear pixels every part is
## cut with, and whatever hangs past it.
@export var bleed: Vector4 = Vector4(2.0, 2.0, 2.0, 2.0)
## The scale the sprite is drawn at.
@export var drawn: float = 1.0
## Drawn at whatever scale its own height fills the control's, and sliced across only, so
## what is round on it stays round: a tag's eyelet, a rail's screws.
@export var by_height: bool = false
## Repeats the middle instead of stretching it: cork and grain have a size of their own.
@export var tiled: bool = false
## The outline the focus is traced on, as shares of the control's box; empty for the box
## itself.
@export var outline: PackedVector2Array = []
