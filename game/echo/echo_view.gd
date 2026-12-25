class_name EchoView
extends MeshInstance3D

const SEGMENTS: int = 96
const FADE: float = 5.0


class Wave:
	var pulse: Pulse
	var radius: float = 0.0
	var limits: Array[float] = []
	var contacts: Array[Contact] = []


class Contact:
	var outline: Contours
	var index: int
	var distance: float


var _parts: Array[Contours] = []
var _waves: Array[Wave] = []
var _ink: ImmediateMesh = ImmediateMesh.new()
var _drawing: bool = false


func _ready() -> void:
	var white: StandardMaterial3D = StandardMaterial3D.new()
	white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	white.vertex_color_use_as_albedo = true
	material_override = white
	mesh = _ink
	top_level = true
	global_transform = Transform3D.IDENTITY


func register(part: MeshInstance3D) -> void:
	_parts.append(Contours.new(part))


func reveal(pulse: Pulse) -> void:
	var wave: Wave = Wave.new()
	wave.pulse = pulse
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		pulse.origin, pulse.origin, 1
	)
	for part: Contours in _parts:
		var frame: Transform3D = part.target.global_transform
		var bounds: AABB = frame * part.target.get_aabb()
		if not bounds.grow(pulse.reach).has_point(pulse.origin):
			continue
		for i: int in part.energy.size():
			var center: Vector3 = frame * part.centers[i]
			var distance: float = center.distance_to(pulse.origin)
			if distance > pulse.reach:
				continue
			ray.to = center.move_toward(pulse.origin, 0.018)
			var hit: Vector3 = space.intersect_ray(ray).get("position", center)
			if center.distance_to(hit) > 0.28:
				continue
			var contact: Contact = Contact.new()
			contact.outline = part
			contact.index = i
			contact.distance = distance
			wave.contacts.append(contact)
	for i: int in SEGMENTS:
		ray.to = pulse.origin + _direction(pulse.normal, i) * pulse.reach
		var hit: Vector3 = space.intersect_ray(ray).get("position", ray.to)
		wave.limits.append(pulse.origin.distance_to(hit))
	_waves.append(wave)


static func _direction(axis: Vector3, i: int) -> Vector3:
	var across: Vector3 = Vector3.RIGHT if absf(axis.x) < 0.9 else Vector3.FORWARD
	return axis.cross(across).normalized().rotated(axis, TAU * i / SEGMENTS)


func _process(delta: float) -> void:
	_ink.clear_surfaces()
	_drawing = false
	var eye: Vector3 = get_viewport().get_camera_3d().global_position
	for i: int in range(_waves.size() - 1, -1, -1):
		var wave: Wave = _waves[i]
		_advance(wave, delta, eye)
		if wave.radius >= wave.pulse.reach:
			_waves.remove_at(i)
	for part: Contours in _parts:
		var frame: Transform3D = part.target.global_transform
		for i: int in part.energy.size():
			if part.energy[i] <= 0.0:
				continue
			var a: Vector3 = frame * part.lines[i * 2]
			var b: Vector3 = frame * part.lines[i * 2 + 1]
			_line(a.move_toward(eye, 0.012), b.move_toward(eye, 0.012), part.energy[i])
			part.energy[i] -= delta / FADE
	if _drawing:
		_ink.surface_end()


func _advance(wave: Wave, delta: float, eye: Vector3) -> void:
	var pulse: Pulse = wave.pulse
	var previous: float = wave.radius
	wave.radius += delta * Pulse.SPEED
	for contact: Contact in wave.contacts:
		if previous <= contact.distance and contact.distance < wave.radius:
			var energy: Array[float] = contact.outline.energy
			energy[contact.index] = maxf(energy[contact.index], pulse.strength)
	var shade: float = pulse.strength * (1.0 - smoothstep(0.65, 1.0, wave.radius / pulse.reach))
	var front: Vector3 = pulse.origin.direction_to(eye)
	for i: int in SEGMENTS:
		if wave.radius <= wave.limits[i]:
			_arc(pulse.origin, pulse.normal, wave.radius, i, shade)
		if wave.radius < pulse.origin.distance_to(eye) and pulse.normal != front:
			_arc(pulse.origin, front, wave.radius, i, shade * 0.72)


func _arc(origin: Vector3, normal: Vector3, radius: float, i: int, shade: float) -> void:
	_line(
		origin + _direction(normal, i) * radius, origin + _direction(normal, i + 1) * radius, shade
	)


func _line(a: Vector3, b: Vector3, shade: float) -> void:
	if not _drawing:
		_ink.surface_begin(Mesh.PRIMITIVE_LINES)
		_drawing = true
	_ink.surface_set_color(Color(shade, shade, shade))
	_ink.surface_add_vertex(a)
	_ink.surface_add_vertex(b)
