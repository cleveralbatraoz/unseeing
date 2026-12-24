class_name EchoView
extends MeshInstance3D

const SEGMENTS: int = 96
const FADE: float = 5.0


class Mark:
	var target: MeshInstance3D
	var lines: Array[Vector3]
	var arrivals: Array[float]


class Wave:
	var pulse: Pulse
	var marks: Array[Mark] = []
	var limits: Array[float]
	var time: float = 0.0


var _edges: Dictionary[MeshInstance3D, PackedVector3Array] = {}
var _waves: Array[Wave] = []
var _ink: ImmediateMesh = ImmediateMesh.new()


func _ready() -> void:
	var white: StandardMaterial3D = StandardMaterial3D.new()
	white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	white.vertex_color_use_as_albedo = true
	material_override = white
	mesh = _ink
	top_level = true
	global_transform = Transform3D.IDENTITY


func register(part: MeshInstance3D) -> void:
	_edges[part] = PackedVector3Array(Contours.edges(part.mesh, part.global_basis))


func reveal(pulse: Pulse) -> void:
	var wave: Wave = Wave.new()
	wave.pulse = pulse
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		pulse.origin, pulse.origin, 1
	)
	for target: MeshInstance3D in _edges:
		var frame: Transform3D = target.global_transform
		var bounds: AABB = frame * target.get_aabb()
		if not bounds.grow(pulse.reach).has_point(pulse.origin):
			continue
		var points: PackedVector3Array = _edges[target]
		var mark: Mark = Mark.new()
		mark.target = target
		for i: int in range(0, points.size(), 2):
			var center: Vector3 = frame * ((points[i] + points[i + 1]) * 0.5)
			var distance: float = center.distance_to(pulse.origin)
			if distance > pulse.reach:
				continue
			ray.to = center.move_toward(pulse.origin, 0.018)
			var hit: Dictionary = space.intersect_ray(ray)
			var contact: Vector3 = hit.get("position", center)
			if center.distance_to(contact) > 0.28:
				continue
			mark.lines.append(points[i])
			mark.lines.append(points[i + 1])
			mark.arrivals.append(distance / Pulse.SPEED)
		if not mark.arrivals.is_empty():
			wave.marks.append(mark)
	for i: int in SEGMENTS:
		ray.to = pulse.origin + _direction(pulse.normal, i) * pulse.reach
		var hit: Dictionary = space.intersect_ray(ray)
		var contact: Vector3 = hit.get("position", ray.to)
		wave.limits.append(pulse.origin.distance_to(contact))
	_waves.append(wave)


static func _direction(axis: Vector3, i: int) -> Vector3:
	var across: Vector3 = Vector3.RIGHT if absf(axis.x) < 0.9 else Vector3.FORWARD
	return axis.cross(across).normalized().rotated(axis, TAU * i / SEGMENTS)


func _process(delta: float) -> void:
	_ink.clear_surfaces()
	if _waves.is_empty():
		return
	var eye: Vector3 = get_viewport().get_camera_3d().global_position
	_ink.surface_begin(Mesh.PRIMITIVE_LINES)
	var drew: bool = false
	for i: int in range(_waves.size() - 1, -1, -1):
		var wave: Wave = _waves[i]
		var pulse: Pulse = wave.pulse
		wave.time += delta
		var radius: float = wave.time * Pulse.SPEED
		if radius > pulse.reach + FADE * Pulse.SPEED:
			_waves.remove_at(i)
			continue
		if radius <= pulse.reach:
			var shade: float = pulse.strength * (1.0 - smoothstep(0.72, 1.0, radius / pulse.reach))
			_ink.surface_set_color(Color(shade, shade, shade))
			for j: int in SEGMENTS:
				if radius <= wave.limits[j]:
					_ink.surface_add_vertex(pulse.origin + _direction(pulse.normal, j) * radius)
					_ink.surface_add_vertex(pulse.origin + _direction(pulse.normal, j + 1) * radius)
					drew = true
		for mark: Mark in wave.marks:
			var frame: Transform3D = mark.target.global_transform
			for j: int in mark.arrivals.size():
				var age: float = wave.time - mark.arrivals[j]
				if age < 0.0 or age > FADE:
					continue
				var shade: float = pulse.strength * (1.0 - smoothstep(0.0, FADE, age))
				_ink.surface_set_color(Color(shade, shade, shade))
				_ink.surface_add_vertex((frame * mark.lines[j * 2]).move_toward(eye, 0.012))
				_ink.surface_add_vertex((frame * mark.lines[j * 2 + 1]).move_toward(eye, 0.012))
				drew = true
	if drew:
		_ink.surface_end()
	else:
		_ink.clear_surfaces()
