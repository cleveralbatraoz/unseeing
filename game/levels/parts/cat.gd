@tool
extends SoundSource

const TURN_TIME: float = 1.25

@export var rig: CatRig:
	set(value):
		rig = value
		update_configuration_warnings()

@export_group("Movement")
@export_range(0.05, 3.0, 0.01, "suffix:m/s") var walk_speed: float = 0.44
@export_range(0.1, 2.0, 0.01, "suffix:s") var step_interval: float = 0.32
@export_range(1, 100) var steps_before_turn: int = 8

var _time: float = 0.0
var _walking: float = 0.0
var _turn: float = 0.0
var _side: float = 1.0
var _phase: float = 0.0
var _stride: float = 0.0


func _init() -> void:
	sound_volume = 0.15
	sound_brightness = 0.6
	sound_reach = 0.5
	sound_strength = 0.17


func _get_configuration_warnings() -> PackedStringArray:
	var warnings: PackedStringArray = super()
	if not rig:
		warnings.append_array(["Assign the cat rig."])
	return warnings


func _physics_process(delta: float) -> void:
	_time += delta
	if _turn <= 0.0 and (_walking >= steps_before_turn * step_interval or _blocked()):
		_turn = TURN_TIME
		_walking = 0.0
		_side = -_side
	var turn: float = 0.0
	var stride: float = 0.0
	var step: bool = false
	if _turn > 0.0:
		var previous: float = _turn / TURN_TIME
		_turn = maxf(0.0, _turn - delta)
		var remaining: float = _turn / TURN_TIME
		rotate_y(_side * PI * (smoothstep(0.0, 1.0, previous) - smoothstep(0.0, 1.0, remaining)))
		turn = _side * sin(PI * remaining)
		_phase += 3.0 * (previous - remaining)
	else:
		_walking += delta
		global_position -= global_basis.z * (walk_speed * delta)
		_phase += delta / (2.0 * step_interval)
		stride = minf(0.32, 2.0 * step_interval * walk_speed)
		step = _pulse_due(delta, step_interval)
	_phase = fposmod(_phase, 1.0)
	_stride = move_toward(_stride, stride, 1.8 * delta)
	rig.walk(_time, _phase, _stride, turn)
	if step:
		_emit(Pulse.Sound.STEP, rig.front_contact(_phase))


func _blocked() -> bool:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	for side: int in range(-1, 2):
		var origin: Vector3 = to_global(Vector3(side * 0.13, 0.16, 0))
		var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			origin, origin - global_basis.z * 0.45, 1
		)
		if not space.intersect_ray(ray).is_empty():
			return true
	return false
