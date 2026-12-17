extends Control
## A Control that draws through a callback. Optional tap callback.

var fn: Callable
var on_tap: Callable


func _draw() -> void:
	if fn.is_valid():
		fn.call(self)


func _gui_input(e: InputEvent) -> void:
	if on_tap.is_valid() and e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		on_tap.call()
		accept_event()
