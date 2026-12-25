@tool
extends Node

@export var levels: Array[PackedScene] = []:
	set(value):
		levels = value
		update_configuration_warnings()

var _current: Node
var _index: int = 0


func _get_configuration_warnings() -> PackedStringArray:
	if levels.is_empty() or levels.has(null):
		return ["Assign a scene for each level."]
	return []


func _ready() -> void:
	if Engine.is_editor_hint() or not _get_configuration_warnings().is_empty():
		set_process_unhandled_input(false)
		return
	_enter_level(0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.is_pressed() and not event.is_echo():
		var key: Key = (event as InputEventKey).physical_keycode
		if key == KEY_R:
			_enter_level(_index)
		elif key >= KEY_1 and key <= KEY_9 and key - KEY_1 < levels.size():
			_enter_level(key - KEY_1)


func _enter_level(index: int) -> void:
	if _current:
		remove_child(_current)
		_current.queue_free()
	_index = index
	_current = levels[index].instantiate()
	add_child(_current)
