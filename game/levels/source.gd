@tool
class_name SoundSource
extends Node3D

@export var acoustics: Acoustics:
	set(value):
		acoustics = value
		update_configuration_warnings()

@export_group("Sound", "sound_")
@export_range(0.0, 1.0, 0.01) var sound_volume: float = 1.0
@export_range(0.01, 1.0, 0.01) var sound_brightness: float = 1.0
@export_range(0.1, 32.0, 0.1, "suffix:m") var sound_reach: float = 1.0
@export_range(0.01, 1.0, 0.01) var sound_strength: float = 1.0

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


func _emit(sound: Pulse.Sound, point: Vector3) -> void:
	acoustics.emit_pulse(
		Pulse.new(sound, point, Vector3.UP, sound_reach, sound_strength, sound_volume, self)
	)
