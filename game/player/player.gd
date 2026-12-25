@tool
class_name CanePlayer
extends CharacterBody3D

@export var acoustics: Acoustics:
	set(value):
		acoustics = value
		update_configuration_warnings()
@export var eye: Camera3D:
	set(value):
		eye = value
		update_configuration_warnings()
@export var aim: RayCast3D:
	set(value):
		aim = value
		update_configuration_warnings()
@export var ground: RayCast3D:
	set(value):
		ground = value
		update_configuration_warnings()
@export var cane: Node2D:
	set(value):
		cane = value
		update_configuration_warnings()

@export_group("Movement")
@export_range(0.1, 8.0, 0.1, "suffix:m/s") var walk_speed: float = 2.2
@export_range(0.2, 2.0, 0.01, "suffix:m") var step_length: float = 0.78

var _pending: bool = false
var _stride: float = 0.0
var _contact: Vector2
var _strike: float = 0.0


func _get_configuration_warnings() -> PackedStringArray:
	if not eye or not aim or not ground or not cane:
		return ["Assign the camera, both contact rays and the cane."]
	if not acoustics:
		return ["Assign the scene's Acoustics node."]
	return []


func _ready() -> void:
	if Engine.is_editor_hint() or not _get_configuration_warnings().is_empty():
		set_physics_process(false)
		set_process_unhandled_input(false)
		return
	if not OS.has_feature("web"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton:
		var click: InputEventMouseButton = event as InputEventMouseButton
		if click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			tap()
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion: Vector2 = (event as InputEventMouseMotion).screen_relative * 0.0025
		rotate_y(-motion.x)
		eye.rotation.x = clampf(eye.rotation.x - motion.y, -1.3, 1.3)


func tap() -> void:
	_pending = true


func _physics_process(delta: float) -> void:
	var direction: Vector3 = Vector3(
		int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A)),
		0.0,
		int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W))
	)
	var walk: Vector3 = global_basis * direction.normalized() * walk_speed
	velocity = Vector3(walk.x, velocity.y + get_gravity().y * delta, walk.z)
	if move_and_slide() and is_on_floor():
		_stride += get_position_delta().slide(Vector3.UP).length()
		if _stride >= step_length:
			_stride -= step_length
			acoustics.step(global_position)
	if _pending:
		_pending = false
		_hit()
	_pose_cane(delta)


func _hit() -> void:
	var ray: RayCast3D = aim
	ray.force_raycast_update()
	if not ray.is_colliding():
		ray = ground
		ray.force_raycast_update()
	if ray.is_colliding():
		var point: Vector3 = ray.get_collision_point()
		acoustics.tap(point, ray.get_collision_normal())
		_contact = Vector2(0.5, 0.96)
		if eye.is_position_in_frustum(point):
			_contact = eye.unproject_position(point) / get_viewport().get_visible_rect().size
		_strike = 1.0


func _pose_cane(delta: float) -> void:
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var rest: Vector2 = Vector2(0.58, 0.76 + 0.012 * sin(_stride * TAU / step_length))
	var tip: Vector2 = screen * rest.lerp(_contact, smoothstep(0.0, 1.0, _strike))
	cane.position = screen * Vector2(0.81, 1.06)
	cane.rotation = Vector2.UP.angle_to(tip - cane.position)
	cane.scale = Vector2(screen.y / 720.0, tip.distance_to(cane.position) / 360.0)
	_strike = move_toward(_strike, 0.0, delta * 4.0)
