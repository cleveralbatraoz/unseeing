@tool
extends SoundSource

@export var front_left: Node3D
@export var front_right: Node3D
@export var hind_left: Node3D
@export var hind_right: Node3D
@export var tail: Node3D

@export_group("Movement")
@export_range(0.05, 3.0, 0.01, "suffix:m/s") var walk_speed: float = 0.44
@export_range(0.1, 2.0, 0.01, "suffix:s") var step_interval: float = 0.32
@export_range(1, 100) var steps_before_turn: int = 8

@export_group("Sound", "sound_")
@export_range(0.1, 32.0, 0.1, "suffix:m") var sound_reach: float = 2.8
@export_range(0.01, 1.0, 0.01) var sound_strength: float = 0.35

var _time: float = 0.0
var _walking: float = 0.0
var _turn: float = 0.0


func _get_configuration_warnings() -> PackedStringArray:
	var warnings: PackedStringArray = super()
	if not (front_left and front_right and hind_left and hind_right and tail):
		warnings.append_array(["Assign all four legs and the tail."])
	return warnings


func _physics_process(delta: float) -> void:
	_time += delta
	tail.rotation.z = sin(_time * 3.0) * 0.28
	if _turn > 0.0:
		var angle: float = minf(_turn, 3.0 * delta)
		rotate_y(angle)
		_turn -= angle
		return
	if _walking >= steps_before_turn * step_interval or _blocked():
		_turn = PI
		_walking = 0.0
		_swing(0.0)
		return
	_walking += delta
	global_position -= global_basis.z * (walk_speed * delta)
	_swing(sin(_walking * PI / step_interval) * 0.35)
	if _pulse_due(delta, step_interval):
		acoustics.emit_at(
			Pulse.Sound.STEP, to_global(Vector3(0, 0.04, -0.14)), sound_reach, sound_strength
		)


func _swing(angle: float) -> void:
	front_left.rotation.x = angle
	hind_right.rotation.x = angle
	front_right.rotation.x = -angle
	hind_left.rotation.x = -angle


func _blocked() -> bool:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	for side: int in range(-1, 2):
		var origin: Vector3 = to_global(Vector3(side * 0.08, 0.16, 0))
		var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			origin, origin - global_basis.z * 0.44, 1
		)
		if not space.intersect_ray(ray).is_empty():
			return true
	return false
