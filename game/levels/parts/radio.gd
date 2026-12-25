@tool
extends SoundSource

@export var speaker: Node3D:
	set(value):
		speaker = value
		update_configuration_warnings()

@export_group("Sound", "sound_")
@export_range(0.1, 10.0, 0.01, "suffix:s") var sound_interval: float = 1.5
@export_range(0.1, 32.0, 0.1, "suffix:m") var sound_reach: float = 12.0
@export_range(0.01, 1.0, 0.01) var sound_strength: float = 0.9


func _get_configuration_warnings() -> PackedStringArray:
	var warnings: PackedStringArray = super()
	if not speaker:
		warnings.append_array(["Assign the speaker."])
	return warnings


func _physics_process(delta: float) -> void:
	if _pulse_due(delta, sound_interval):
		acoustics.emit_at(
			Pulse.Sound.RADIO,
			speaker.global_position - global_basis.z * 0.06,
			sound_reach,
			sound_strength
		)
