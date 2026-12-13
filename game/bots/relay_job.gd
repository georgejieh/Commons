class_name RelayJob
extends RefCounted
## One ranking a worker thread asked NativeRelay for: the library's arguments, and the
## results once the main thread has taken them.

## The arguments of the library's ranking call.
var arguments: Array
## Posted once `results` and `rooms` are filled in.
var done: Semaphore = Semaphore.new()
## Two integers per play, the deals and the wins; empty when the library refused the ranking.
var results: PackedInt32Array = PackedInt32Array()
## Three integers per play, the first the deals with room.
var rooms: PackedInt32Array = PackedInt32Array()
## The library's object running the ranking; used on the main thread only.
var native: Object = null


func _init(ranking_arguments: Array) -> void:
	arguments = ranking_arguments
