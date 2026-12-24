class_name Pulse
extends RefCounted

enum Sound { TAP, STEP, FAN, RADIO }

const SPEED: float = 5.5

var sound: Sound
var origin: Vector3
var normal: Vector3
var reach: float
var strength: float


func _init(clip: Sound, point: Vector3, axis: Vector3, radius: float, gain: float) -> void:
	sound = clip
	origin = point
	normal = axis
	reach = radius
	strength = gain
