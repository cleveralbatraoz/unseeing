@tool
extends SoundSource

@export var spinner: Node3D:
	set(value):
		spinner = value
		update_configuration_warnings()

@export_range(0.1, 60.0, 0.1, "suffix:rad/s") var spin_speed: float = 12.0

@export_group("Sound", "sound_")
@export_range(0.1, 10.0, 0.01, "suffix:s") var sound_interval: float = 0.9
@export_range(0.1, 32.0, 0.1, "suffix:m") var sound_reach: float = 8.0
@export_range(0.01, 1.0, 0.01) var sound_strength: float = 0.65


func _get_configuration_warnings() -> PackedStringArray:
	var warnings: PackedStringArray = super()
	if not spinner:
		warnings.append_array(["Assign the blade assembly."])
	return warnings


func _physics_process(delta: float) -> void:
	spinner.rotate_z(spin_speed * delta)
	if _pulse_due(delta, sound_interval):
		acoustics.emit_at(
			Pulse.Sound.FAN, spinner.to_global(Vector3.FORWARD * 0.12), sound_reach, sound_strength
		)
