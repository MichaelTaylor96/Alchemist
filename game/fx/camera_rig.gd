class_name CameraRig
extends Camera2D
## Follows the player smoothly, leans a little toward the mouse so you can
## see where you're throwing, and shakes with Fx.trauma.

const LOOK_AHEAD := 0.18
const MAX_LOOK := 40.0
const SHAKE_OFFSET := 9.0
const SHAKE_ROLL := 0.025

var _noise := FastNoiseLite.new()
var _t := 0.0
var _look := Vector2.ZERO


func _ready() -> void:
	position_smoothing_enabled = true
	position_smoothing_speed = 6.0
	_noise.frequency = 2.0
	ignore_rotation = false
	process_callback = Camera2D.CAMERA2D_PROCESS_IDLE


func _process(delta: float) -> void:
	_t += delta / maxf(Engine.time_scale, 0.05)
	var mouse := get_viewport().get_mouse_position() - get_viewport_rect().size / 2.0
	var want := (mouse * LOOK_AHEAD).limit_length(MAX_LOOK)
	_look = _look.lerp(want, 1.0 - exp(-4.0 * delta))
	var shake := Fx.trauma * Fx.trauma
	var jitter := Vector2(_noise.get_noise_2d(_t * 40.0, 0.0), _noise.get_noise_2d(0.0, _t * 40.0)) * SHAKE_OFFSET * shake
	offset = (_look + jitter).round()
	rotation = _noise.get_noise_2d(_t * 30.0, 100.0) * SHAKE_ROLL * shake
