@tool
extends SoundSource

@export var spinner: Node3D:
	set(value):
		spinner = value
		update_configuration_warnings()


func _get_configuration_warnings() -> PackedStringArray:
	var warnings: PackedStringArray = super()
	if not spinner:
		warnings.append_array(["Assign the blade assembly."])
	return warnings


func _physics_process(delta: float) -> void:
	spinner.rotate_z(12.0 * delta)
	if _pulse_due(delta, 0.9):
		acoustics.emit_at(Pulse.Sound.FAN, spinner.to_global(Vector3.FORWARD * 0.12), 8.0, 0.65)
