class_name PixelCamera
extends Camera2D
## Player camera with its own follow smoothing that keeps the character
## perfectly still on screen while walking, at any resolution and refresh
## rate. That was the "tiembla al caminar" bug; three causes, three rules:
##
## 1. Camera2D's built-in smoothing leaves the camera a FRACTIONAL number of
##    pixels behind the player, and the renderer rounds camera and sprite to
##    whole pixels separately. With a fractional gap those roundings disagree
##    frame to frame, so a player walking at steady speed jumps back and forth
##    by a pixel (tools/pixel_stability_probe: x alternating 641/642 at
##    1280x720, 961/963 at 1920x1009). Here the smoothing runs on its own
##    center and the camera keeps a gap to the player of a WHOLE number of
##    SCREEN pixels (window scale x zoom) plus TIE_BREAK, so the sprite lands
##    on the same sub-pixel phase every frame: same place, same shape.
##    Pair it with rendering/2d/snap/snap_2d_vertices_to_pixel ON and
##    snap_2d_transforms_to_pixel OFF: transform snapping rounds the player in
##    world units before the window scale, which brings the jitter back at
##    any non-integer scale (1366x768, 1600x900, 1920x1080...).
##
## 2. The player only moves on the 60 Hz physics tick. A camera on the idle
##    tick of a faster monitor glides between two of those steps and the
##    player trembles (~3 px at 144 Hz); a camera on the physics tick holds
##    the player still but scrolls the world in uneven jumps (probe at 97 fps:
##    the ground stood still on 21 of 54 frames). The project turns on
##    physics interpolation (physics/common/physics_interpolation), so the
##    renderer draws the player between its last two physics positions.
##
## 3. This camera then places itself every drawn frame at exactly where the
##    renderer draws its parent, plus the whole-pixel gap. It interpolates the
##    parent itself instead of letting the engine interpolate the camera:
##    that would interpolate the GAP too, and a gap of 2.4 px for a frame
##    puts the sprite on another sub-pixel phase (it deformed for a few frames
##    each time the player started or stopped walking).

## How fast the camera catches up, like position_smoothing_speed.
@export var follow_speed := 10.0
## Off: the camera stays glued to the player (no lag at all).
@export var follow_smoothing := true
## A jump larger than this in one tick is a teleport (door, respawn, zone
## change): cut to the new place instead of gliding across the map.
@export var teleport_distance := 256.0

## Screen pixels the sprite sits off a rounding tie (see offset_for).
const TIE_BREAK := 0.1

## Camera minus where its parent is drawn: whole screen pixels + TIE_BREAK.
var gap := Vector2.ZERO

var _center := Vector2.ZERO
## The parent's position after the previous and the latest physics tick:
## what the renderer interpolates between.
var _prev := Vector2.ZERO
var _cur := Vector2.ZERO


func _ready() -> void:
	# The engine's smoothing is cause 1; ours replaces it.
	position_smoothing_enabled = false
	# Placed by hand every frame (rule 3), in world space.
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_callback = Camera2D.CAMERA2D_PROCESS_IDLE
	snap_to_target()


func _physics_process(delta: float) -> void:
	var target := _target()
	if not follow_smoothing or target.distance_to(_cur) > teleport_distance:
		_center = target
		_prev = target
	else:
		_center = _center.lerp(target, 1.0 - exp(-follow_speed * delta))
		_prev = _cur
	_cur = target
	gap = offset_for(_center, target, screen_pixels_per_unit())
	_place()


func _process(_delta: float) -> void:
	_place()


## Offset from the parent for a smoothed center: a whole number of SCREEN
## pixels plus TIE_BREAK, so the parent always lands on the same sub-pixel
## phase and that phase is never a .5 rounding tie (at 1.25x or 1.5x a
## whole-pixel gap can land exactly on one, and float noise then flips the
## rounding every frame). Pure so validate_visuals can check it.
static func offset_for(center: Vector2, target: Vector2, px_per_unit := 1.0) -> Vector2:
	return ((center - target) * px_per_unit).round() / px_per_unit + Vector2.ONE * (TIE_BREAK / px_per_unit)


## Screen pixels one world unit covers: the window's stretch scale (a
## maximized 1080p window is 1.4x the 1280x720 base) times the zoom.
func screen_pixels_per_unit() -> float:
	var vp := get_viewport()
	var stretch := vp.get_final_transform().x.x if vp != null else 1.0
	return maxf(stretch * zoom.x, 0.01)


## Where the renderer draws the parent this frame: between its last two
## physics positions when physics interpolation is on.
func drawn_target() -> Vector2:
	var parent := get_parent() as Node2D
	if parent != null and parent.is_physics_interpolated_and_enabled():
		return _prev.lerp(_cur, Engine.get_physics_interpolation_fraction())
	return _target()


## Cuts straight to the parent (after a teleport); replaces reset_smoothing().
## Teleport the parent with reset_physics_interpolation() too, or the
## renderer draws it sliding there for one tick.
func snap_to_target() -> void:
	_center = _target()
	_prev = _center
	_cur = _center
	gap = offset_for(_center, _center, screen_pixels_per_unit())
	_place()
	reset_smoothing()


func _place() -> void:
	global_position = drawn_target() + gap
	if is_inside_tree():
		force_update_scroll()


func _target() -> Vector2:
	var parent := get_parent() as Node2D
	return parent.global_position if parent != null else global_position
