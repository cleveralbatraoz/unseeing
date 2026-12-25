class_name EchoView
extends MeshInstance3D


class Route:
	var path: WavePath
	var edges: Dictionary[int, float]


class Wave:
	var pulse: Pulse
	var route: Route
	var radius: float = 0.0
	var objects: Dictionary[Contours, float] = {}


var _walls: WallLayout
var _routes: Dictionary[SoundSource, Route] = {}
var _boundary: WallContours
var _objects: Dictionary[Node3D, Contours] = {}
var _waves: Array[Wave] = []
var _trails: Array[Silhouette] = []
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


func set_walls(layout: WallLayout) -> void:
	_walls = layout
	_boundary = WallContours.new(layout)
	_routes.clear()


func register(root: Node3D, part: MeshInstance3D) -> void:
	if not _objects.has(root):
		_objects[root] = Contours.new(root, 1 + _objects.size() % (Silhouette.FIRST_POSE - 1))
	var object: Contours = _objects[root]
	object.parts.append(part)
	if object.mobile:
		part.hide()


func _route(pulse: Pulse) -> Route:
	var source: SoundSource = pulse.source
	if source and _routes.has(source) and _routes[source].path.matches(pulse):
		return _routes[source]
	var route: Route = Route.new()
	route.path = WavePath.new(_walls, pulse)
	route.edges = _boundary.arrivals(route.path, pulse)
	if source and not source.is_in_group(&"mobile"):
		_routes[source] = route
	return route


func reveal(pulse: Pulse) -> void:
	var wave: Wave = Wave.new()
	wave.pulse = pulse
	if pulse.source and _objects.has(pulse.source):
		_light(_objects[pulse.source], pulse.brightness)
	wave.route = _route(pulse)
	for root: Node3D in _objects:
		if root == pulse.source:
			continue
		var object: Contours = _objects[root]
		var distance: float = object.distance_to(wave.route.path)
		if distance < INF or object.mobile:
			wave.objects[object] = distance
	_waves.append(wave)


func _light(object: Contours, strength: float) -> void:
	if not object.mobile:
		object.light(self, strength)
		return
	if _trails.size() == Silhouette.MAX_POSES:
		_trails[0].queue_free()
		_trails.remove_at(0)
	var pose: Silhouette = Silhouette.new(object.parts, Silhouette.FIRST_POSE, true)
	pose.energy = strength
	pose.decay = strength
	add_child(pose)
	_trails.append(pose)


func advance(travel: float, fade: float, trail_fade: float) -> void:
	_ink.clear_surfaces()
	_drawing = false
	var camera: Camera3D = get_viewport().get_camera_3d()
	var eye: Vector3 = camera.global_position
	var projections: Array[Transform3D] = Silhouette.projections(camera)
	for i: int in range(_waves.size() - 1, -1, -1):
		var wave: Wave = _waves[i]
		_advance_wave(wave, travel)
		if wave.radius >= wave.pulse.reach:
			_waves.remove_at(i)
	for object: Contours in _objects.values():
		object.advance(projections, fade)
	for i: int in range(_trails.size() - 1, -1, -1):
		var pose: Silhouette = _trails[i]
		pose.order_pose(i)
		pose.draw(projections)
		pose.energy -= trail_fade * pose.decay
		if pose.energy <= 0.0:
			pose.queue_free()
			_trails.remove_at(i)
	for i: int in _boundary.energy.size():
		if _boundary.energy[i] <= 0.0:
			continue
		var a: Vector3 = _boundary.lines[i * 2]
		var b: Vector3 = _boundary.lines[i * 2 + 1]
		_line(a.lerp(eye, 0.005), b.lerp(eye, 0.005), _boundary.energy[i])
		_boundary.energy[i] -= fade
	if _drawing:
		_ink.surface_end()


func _advance_wave(wave: Wave, travel: float) -> void:
	var pulse: Pulse = wave.pulse
	var previous: float = wave.radius
	wave.radius += travel
	for index: int in wave.route.edges:
		var distance: float = wave.route.edges[index]
		if previous <= distance and distance <= wave.radius:
			_boundary.energy[index] = maxf(_boundary.energy[index], pulse.strength)
	for object: Contours in wave.objects.keys():
		var distance: float = (
			object.distance_to(wave.route.path) if object.mobile else wave.objects[object]
		)
		if distance <= wave.radius and wave.objects.erase(object):
			_light(object, pulse.strength)
	if wave.radius >= pulse.reach:
		return
	var shade: float = pulse.strength * (1.0 - smoothstep(0.65, 1.0, wave.radius / pulse.reach))
	var ring: PackedVector3Array = wave.route.path.ring(wave.radius)
	for i: int in range(0, ring.size(), 2):
		_line(ring[i], ring[i + 1], shade)


func _line(a: Vector3, b: Vector3, shade: float) -> void:
	if not _drawing:
		_ink.surface_begin(Mesh.PRIMITIVE_LINES)
		_drawing = true
	_ink.surface_set_color(Color(shade, shade, shade))
	_ink.surface_add_vertex(a)
	_ink.surface_add_vertex(b)
