class_name Pulse
extends RefCounted

enum Sound { TAP, STEP, FAN, RADIO }

var sound: Sound
var origin: Vector3
var normal: Vector3
var reach: float
var strength: float
var volume: float
var source: SoundSource
var brightness: float


func _init(
	clip: Sound,
	point: Vector3,
	axis: Vector3,
	radius: float,
	power: float,
	gain: float,
	emitter: SoundSource = null
) -> void:
	sound = clip
	origin = point
	normal = axis
	reach = radius
	strength = power
	volume = gain
	source = emitter
	brightness = source.sound_brightness if source else 0.0
