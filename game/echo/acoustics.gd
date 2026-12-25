class_name Acoustics
extends Node3D

@export_group("Sound Waves")
@export_range(2.5, 25.0, 0.1, "suffix:m/s") var wave_speed: float = 5.5
@export_range(0.1, 20.0, 0.1, "suffix:s") var fade_time: float = 5.0
@export_range(0.1, 20.0, 0.1, "suffix:m") var tap_reach: float = 5.5
@export_range(0.1, 8.0, 0.1, "suffix:m") var step_reach: float = 2.8

@export_group("Echo", "echo_")
@export_range(0.1, 5.0, 0.1, "suffix:m") var echo_reach: float = 1.3
@export_range(0.01, 1.0, 0.01) var echo_strength: float = 0.4

var view: EchoView = EchoView.new()
var _pending: Dictionary[Pulse, float] = {}
var _clips: Dictionary[Pulse.Sound, AudioStream] = {}


func _ready() -> void:
	add_child(view)
	for key: StringName in Pulse.Sound.keys():
		var path: String = "res://audio/%s.wav" % key.to_lower()
		if ResourceLoader.exists(path):
			_clips[Pulse.Sound[key]] = load(path) as AudioStream


func tap(point: Vector3, normal: Vector3) -> void:
	emit_at(Pulse.Sound.TAP, point + normal * 0.035, tap_reach, 1.0, normal)


func step(point: Vector3) -> void:
	emit_at(Pulse.Sound.STEP, point + Vector3.UP * 0.05, step_reach, 0.67)


func emit_at(
	sound: Pulse.Sound, point: Vector3, reach: float, strength: float, normal: Vector3 = Vector3.UP
) -> void:
	var pulse: Pulse = Pulse.new(sound, point, normal, reach, strength)
	_play(pulse)
	_reflect(pulse)


func _play(pulse: Pulse) -> void:
	view.reveal(pulse)
	_listen(pulse)


func _listen(pulse: Pulse) -> void:
	if not _clips.has(pulse.sound):
		return
	var voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	voice.stream = _clips[pulse.sound]
	voice.volume_db = linear_to_db(pulse.strength)
	voice.max_distance = 15.0
	voice.unit_size = 2.0
	add_child(voice)
	voice.global_position = pulse.origin
	if voice.finished.connect(voice.queue_free) != OK:
		voice.queue_free()
		return
	voice.play()


func _reflect(pulse: Pulse) -> void:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var origin: Vector3 = pulse.origin + pulse.normal * 0.18
	var limit: int = 4 if pulse.sound == Pulse.Sound.TAP else 1
	var contacts: Array[Vector3] = []
	for i: int in 12:
		var direction: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 12)
		var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			origin, origin + direction * pulse.reach, 1
		)
		var hit: Dictionary = space.intersect_ray(ray)
		if hit.is_empty():
			continue
		var point: Vector3 = hit.position
		var distance: float = origin.distance_to(point)
		if (
			distance < 0.45
			or contacts.any(func(other: Vector3) -> bool: return other.distance_to(point) < 1.8)
		):
			continue
		contacts.append(point)
		var normal: Vector3 = hit.normal
		var echo: Pulse = Pulse.new(
			pulse.sound,
			point + normal * 0.025,
			normal,
			echo_reach,
			pulse.strength * echo_strength * (1.0 - 0.55 * distance / pulse.reach)
		)
		_pending[echo] = distance
		if contacts.size() == limit:
			break


func _physics_process(delta: float) -> void:
	var travel: float = wave_speed * delta
	for echo: Pulse in _pending.keys():
		_pending[echo] -= travel
		if _pending[echo] <= 0.0 and _pending.erase(echo):
			_play(echo)


func _process(delta: float) -> void:
	view.advance(wave_speed * delta, delta / fade_time)
