class_name Acoustics
extends Node3D

@export_group("Sound Waves")
@export_range(2.5, 25.0, 0.1, "suffix:m/s") var wave_speed: float = 5.5
@export_range(0.1, 20.0, 0.1, "suffix:s") var fade_time: float = 5.0
@export_range(0.1, 5.0, 0.1, "suffix:s") var trail_time: float = 0.9
@export_range(0.1, 20.0, 0.1, "suffix:m") var tap_reach: float = 5.5
@export_range(0.1, 8.0, 0.1, "suffix:m") var step_reach: float = 2.8

@export_group("Echo", "echo_")
@export_range(0.1, 5.0, 0.1, "suffix:m") var echo_reach: float = 1.3
@export_range(0.01, 1.0, 0.01) var echo_strength: float = 0.4

var view: EchoView = EchoView.new()
var _walls: WallLayout
var _pending: Dictionary[Pulse, float] = {}
var _clips: Dictionary[Pulse.Sound, AudioStream] = {}
var _voices: Dictionary[AudioStreamPlayer3D, float] = {}


func _ready() -> void:
	add_child(view)
	for key: StringName in Pulse.Sound.keys():
		var path: String = "res://audio/%s.wav" % key.to_lower()
		if ResourceLoader.exists(path):
			_clips[Pulse.Sound[key]] = load(path) as AudioStream


func _exit_tree() -> void:
	if _voices.is_empty():
		return
	for voice: AudioStreamPlayer3D in _voices:
		voice.stop()
	_voices.clear()
	if not OS.has_feature("web"):
		var remaining: float = AudioServer.get_time_to_next_mix()
		var buffer: float = remaining + AudioServer.get_time_since_last_mix()
		OS.delay_usec(ceili(1000000.0 * (maxf(remaining, 0.0) + buffer)))


func set_walls(parts: Array[MeshInstance3D]) -> void:
	_walls = WallLayout.new(parts)
	view.set_walls(_walls)


func tap(point: Vector3, normal: Vector3) -> void:
	emit_pulse(Pulse.new(Pulse.Sound.TAP, point + normal * 0.035, normal, tap_reach, 1.0, 1.0))


func step(point: Vector3) -> void:
	emit_pulse(
		Pulse.new(Pulse.Sound.STEP, point + Vector3.UP * 0.05, Vector3.UP, step_reach, 0.67, 0.67)
	)


func emit_pulse(pulse: Pulse) -> void:
	_play(pulse)
	_reflect(pulse)


func _play(pulse: Pulse) -> void:
	view.reveal(pulse)
	_listen(pulse)


func _listen(pulse: Pulse) -> void:
	if pulse.volume <= 0.0 or not _clips.has(pulse.sound):
		return
	var voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	voice.stream = _clips[pulse.sound]
	voice.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	voice.max_distance = 15.0
	voice.unit_size = 2.0
	add_child(voice)
	voice.global_position = pulse.origin
	_voices[voice] = linear_to_db(pulse.volume)
	_update_voice(voice)
	if voice.finished.connect(_finish.bind(voice)) != OK:
		_finish(voice)
		return
	voice.play()


func _finish(voice: AudioStreamPlayer3D) -> void:
	if _voices.erase(voice):
		voice.queue_free()


func _clear_path(a: Vector3, b: Vector3) -> bool:
	return _walls.clear_path(Vector2(a.x, a.z), Vector2(b.x, b.z))


func _update_voice(voice: AudioStreamPlayer3D) -> void:
	var eye: Vector3 = get_viewport().get_camera_3d().global_position
	var clear: bool = _clear_path(voice.global_position, eye)
	voice.volume_db = _voices[voice] - (0.0 if clear else 9.0)
	voice.attenuation_filter_cutoff_hz = 5000.0 if clear else 1400.0


func _reflect(pulse: Pulse) -> void:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var origin: Vector3 = pulse.origin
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
		var normal: Vector3 = hit.normal
		var reflected: Vector3 = point + normal * 0.025
		if distance >= pulse.reach or not _clear_path(origin, reflected):
			continue
		contacts.append(point)
		var gain: float = echo_strength * (1.0 - 0.55 * distance / pulse.reach)
		var echo: Pulse = Pulse.new(
			pulse.sound,
			reflected,
			normal,
			minf(echo_reach, pulse.reach - distance),
			pulse.strength * gain,
			pulse.volume * gain
		)
		_pending[echo] = distance
		if contacts.size() == limit:
			break


func _physics_process(delta: float) -> void:
	for voice: AudioStreamPlayer3D in _voices:
		_update_voice(voice)
	var travel: float = wave_speed * delta
	for echo: Pulse in _pending.keys():
		_pending[echo] -= travel
		if _pending[echo] <= 0.0 and _pending.erase(echo):
			_play(echo)


func _process(delta: float) -> void:
	view.advance(wave_speed * delta, delta / fade_time, delta / trail_time)
