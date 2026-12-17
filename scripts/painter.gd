extends Node2D
## A drawing layer that hands its canvas to a callback.

var fn: Callable


func _draw() -> void:
	if fn.is_valid():
		fn.call(self)
