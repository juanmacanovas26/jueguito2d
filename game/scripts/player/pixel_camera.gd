class_name PixelCamera
extends Camera2D
## Player camera with its own follow smoothing that keeps the character
## perfectly still on screen while walking, at any resolution and frame rate.
##
## Why not Camera2D's built-in position smoothing: it leaves the camera a
## fractional number of pixels behind the player, and the renderer rounds the
## camera (canvas transform) and the player sprite to whole pixels separately
## (rendering/2d/snap/*). With a fractional gap those two roundings disagree
## from one frame to the next, so a player walking at steady speed jumps
## back and forth by one pixel (measured with tools/pixel_stability_probe:
## x alternating 641/642 at 1280x720, 961/963 at 1920x1009). That is the
## "tiembla al caminar" bug.
##
## Here the smoothing runs on its own center, and the camera sits at that
## center rounded to a WHOLE-screen-pixel offset from its parent. Camera and
## player then share the same sub-pixel phase on screen, the rounding always
## agrees, and the gap only changes in clean one-pixel steps as the camera
## catches up. Pair it with rendering/2d/snap/snap_2d_vertices_to_pixel ON
## and snap_2d_transforms_to_pixel OFF: transform snapping rounds the player
## in world units before the window scale, which brings the jitter back at
## any non-integer scale (1366x768, 1600x900, 1920x1080...). Runs on the physics tick, the same one move_and_slide() uses,
## so it also stays still on monitors faster than 60 Hz.

## How fast the camera catches up, like position_smoothing_speed.
@export var follow_speed := 10.0
## Off: the camera stays glued to the player (no lag at all).
@export var follow_smoothing := true
## A jump larger than this in one tick is a teleport (door, respawn, zone
## change): cut to the new place instead of gliding across the map.
@export var teleport_distance := 256.0

## Screen pixels the sprite sits off a rounding tie (see offset_for).
const TIE_BREAK := 0.1

var _center := Vector2.ZERO
var _target_last := Vector2.ZERO


func _ready() -> void:
	# The engine's smoothing is what causes the jitter; ours replaces it.
	position_smoothing_enabled = false
	process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS
	snap_to_target()


func _physics_process(delta: float) -> void:
	var target := _target()
	if not follow_smoothing or target.distance_to(_target_last) > teleport_distance:
		_center = target
	else:
		_center = _center.lerp(target, 1.0 - exp(-follow_speed * delta))
	_target_last = target
	position = offset_for(_center, target, screen_pixels_per_unit())


## Offset from the parent for a smoothed center: a whole number of SCREEN
## pixels (window scale x zoom), so the player's sprite always lands on the
## same sub-pixel phase and keeps its exact shape, plus TIE_BREAK so that
## phase never sits on a .5 rounding tie (at 1.25x or 1.5x a whole-pixel
## gap can land exactly on one, and float noise then flips the rounding
## every frame). Pure so validate_visuals can check it without rendering.
static func offset_for(center: Vector2, target: Vector2, px_per_unit := 1.0) -> Vector2:
	return ((center - target) * px_per_unit).round() / px_per_unit + Vector2.ONE * (TIE_BREAK / px_per_unit)


## Screen pixels one world unit covers: the window's stretch scale (a
## maximized 1080p window is 1.5x the 1280x720 base) times the zoom.
func screen_pixels_per_unit() -> float:
	var vp := get_viewport()
	var stretch := vp.get_final_transform().x.x if vp != null else 1.0
	return maxf(stretch * zoom.x, 0.01)


## Cuts straight to the parent (after a teleport); replaces reset_smoothing().
func snap_to_target() -> void:
	_center = _target()
	_target_last = _center
	position = offset_for(_center, _center, screen_pixels_per_unit())
	reset_smoothing()


func _target() -> Vector2:
	var parent := get_parent() as Node2D
	return parent.global_position if parent != null else global_position
