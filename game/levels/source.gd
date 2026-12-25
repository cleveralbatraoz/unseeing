@tool
class_name SoundSource
extends Node3D

@export var acoustics: Acoustics:
	set(value):
		acoustics = value
		update_configuration_warnings()

var _remaining: float = 0.0


func _get_configuration_warnings() -> PackedStringArray:
	if not acoustics:
		return PackedStringArray(["Assign the level's Acoustics node."])
	return PackedStringArray()


func _ready() -> void:
	set_physics_process(not Engine.is_editor_hint() and _get_configuration_warnings().is_empty())


func _pulse_due(delta: float, interval: float) -> bool:
	_remaining -= delta
	if _remaining > 0.0:
		return false
	_remaining += interval
	return true
