@tool
class_name CatRig
extends Skeleton3D

enum Joint {
	HIPS,
	CHEST,
	HEAD,
	LEFT_EAR,
	RIGHT_EAR,
	TAIL,
	CURL,
	TIP,
	LEFT_ELBOW,
	LEFT_FRONT,
	RIGHT_ELBOW,
	RIGHT_FRONT,
	LEFT_HOCK,
	LEFT_BACK,
	RIGHT_HOCK,
	RIGHT_BACK,
}

const STANCE: float = 0.59


func walk(time: float, phase: float, stride: float, turn: float) -> void:
	var cycle: float = phase * TAU
	var sway: float = sin(cycle - 0.4)
	var breath: float = 0.003 * sin(time * 3.2)
	var chest: Vector3 = Vector3(-0.009 * sway, breath - 0.005 * cos(2.0 * cycle), 0.0)
	var hips: Vector3 = Vector3(-0.013 * cos(cycle), -0.007 * sin(2.0 * cycle), 0.0)
	_pose(Joint.HIPS, hips, Vector3(0, -0.065 * sway - 0.16 * turn, 0.052 * sway))
	_pose(Joint.CHEST, chest, Vector3(0, 0.05 * sway + 0.14 * turn, -0.04 * sway))
	_leg(Joint.LEFT_ELBOW, phase, stride, turn)
	_leg(Joint.RIGHT_ELBOW, phase + 0.5, stride, turn)
	_leg(Joint.LEFT_HOCK, phase + 0.18, stride, turn)
	_leg(Joint.RIGHT_HOCK, phase + 0.68, stride, turn)
	var look: float = sin(1.7 * time) * 0.12 + turn * 0.43
	var tilt: float = 0.09 * sin(2.4 * time)
	_pose(
		Joint.HEAD, Vector3.ZERO, Vector3(0.06 + tilt - 0.037 * sin(2.0 * cycle), look, tilt * 0.65)
	)
	var flick: float = pow(maxf(0.0, cos(3.0 * time)), 32.0)
	_pose(Joint.LEFT_EAR, Vector3.ZERO, Vector3(-0.19 * flick, -0.16 * look, 0.23 * flick))
	_pose(Joint.RIGHT_EAR, Vector3.ZERO, Vector3(0, 0.16 * look, -0.08 * sin(time * 4.0)))
	var wave: float = 3.5 * time
	_pose(Joint.TAIL, Vector3.ZERO, Vector3(0.1 * cos(wave), -0.35 * turn, 0.24 * sin(wave)))
	_pose(Joint.CURL, Vector3.ZERO, Vector3(0.14 * cos(wave - 1.0), 0, 0.31 * sin(wave - 1.0)))
	_pose(Joint.TIP, Vector3.ZERO, Vector3(0.24 * sin(wave - 2.0), 0.58 * sin(wave - 1.8), 0))


func front_contact(phase: float) -> Vector3:
	var paw: Joint = Joint.LEFT_FRONT if phase < 0.5 else Joint.RIGHT_FRONT
	return to_global(get_bone_pose_position(paw))


func _pose(joint: Joint, shift: Vector3, angles: Vector3) -> void:
	set_bone_pose_position(joint, get_bone_rest(joint).origin + shift)
	set_bone_pose_rotation(joint, Quaternion.from_euler(angles))


func _leg(bend: Joint, phase: float, stride: float, turn: float) -> void:
	var paw: int = bend + 1
	var rest: Vector3 = get_bone_rest(paw).origin
	var contact: float = fposmod(phase, 1.0)
	var swing: float = clampf((contact - STANCE) / (1.0 - STANCE), 0.0, 1.0)
	var lift: float = pow(sin(PI * swing), 2.0)
	var travel: float = contact - STANCE * 0.5 - smoothstep(0.0, 1.0, swing)
	var yaw: float = -turn * travel * 1.2
	var target: Vector3 = rest.rotated(Vector3.UP, yaw)
	target.z += stride * travel
	target.y += 0.043 * lift
	target.x += signf(rest.x) * lift * 0.008
	set_bone_pose_position(paw, target)
	set_bone_pose_rotation(
		paw, Quaternion.from_euler(Vector3(-0.38 * sin(TAU * swing) * lift, yaw, 0))
	)
	var pivot: Vector3 = get_bone_rest(bend).origin
	var offset: Vector3 = (target - rest) * Vector3(0.58, 0.7, 0.52)
	offset.z += lift * (0.011 if rest.z < 0.0 else -0.009)
	set_bone_pose_position(bend, pivot + offset)
	var before: Vector3 = (rest - pivot).normalized()
	var after: Vector3 = (target - pivot - offset).normalized()
	set_bone_pose_rotation(bend, Quaternion(before, after))
