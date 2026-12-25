@tool
extends SoundSource

@export var speaker: Node3D:
	set(value):
		speaker = value
		update_configuration_warnings()


func _get_configuration_warnings() -> PackedStringArray:
	var warnings: PackedStringArray = super()
	if not speaker:
		warnings.append_array(["Assign the speaker."])
	return warnings


func _physics_process(delta: float) -> void:
	if _pulse_due(delta, 1.5):
		acoustics.emit_at(
			Pulse.Sound.RADIO, speaker.global_position - global_basis.z * 0.06, 12.0, 0.9
		)
