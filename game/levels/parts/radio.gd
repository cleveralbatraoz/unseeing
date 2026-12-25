@tool
extends SoundSource

@export var speaker: Node3D:
	set(value):
		speaker = value
		update_configuration_warnings()

@export_range(0.1, 10.0, 0.01, "suffix:s") var sound_interval: float = 1.5


func _init() -> void:
	sound_volume = 0.9
	sound_brightness = 0.9
	sound_reach = 12.0
	sound_strength = 0.9


func _get_configuration_warnings() -> PackedStringArray:
	var warnings: PackedStringArray = super()
	if not speaker:
		warnings.append_array(["Assign the speaker."])
	return warnings


func _physics_process(delta: float) -> void:
	if _pulse_due(delta, sound_interval):
		_emit(Pulse.Sound.RADIO, speaker.global_position - global_basis.z * 0.06)
