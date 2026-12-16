extends Node2D
## Dev tool: does the player's sprite keep its shape on screen while walking,
## at THIS window size? Needs real rendering (not --headless), so it is not
## part of run_tests.ps1. Run it at the resolutions players use:
##
##   Godot_v4.7.1-stable_win64_console.exe --path game --resolution 1920x1009 \
##       res://tools/pixel_stability_probe.tscn
##
## It walks the player right, diagonally, stops and walks left (3.4 s), with
## the walk animation frozen on one frame, and crops the drawn sprite every
## frame. It reports two things that both read as "the character trembles":
##   - sprite shapes: a different crop means the sprite deformed on screen.
##   - back-and-forth moves: the sprite's screen position turning back on
##     itself. A following camera only ever moves it one way; the route's own
##     right->left turn accounts for 2.
##   - world judder: frames the ground did not scroll while the player kept
##     walking (the world moving only on physics ticks on a fast monitor).
## Expect "2 sprite shapes, 2 back-and-forth moves -> STABLE" and 0 judder
## at every size. Without physics interpolation: 21 of 54 frames at 97 fps.
## Before PixelCamera: 30-74 back-and-forth moves; with transform snapping
## off and Camera2D smoothing, 5-60 shapes. The logical (pre-stretch) x is
## printed next to the screen x to tell logic jitter from rendering jitter.

const ROUTE_MS := 3400

var _player: Node
var _shapes := {}
## Sprite's top-left on screen per frame, to catch whole-sprite back-and-forth.
var _xs: Array[int] = []
var _ys: Array[int] = []
var _lx: Array[float] = []
## A fixed red marker on the ground: its screen x per frame shows whether the
## world scrolls evenly (judder = frames that do not move, then a big jump).
var _marker: ColorRect
var _mx: Array[int] = []
var _frames := 0
var _t0 := 0


func _ready() -> void:
	Engine.max_fps = 144
	RenderingServer.set_default_clear_color(Color(0.1, 0.1, 0.1))
	_player = load("res://scenes/player/player.tscn").instantiate()
	add_child(_player)
	for i in 10:
		await get_tree().process_frame
	# Swap the animated paperdoll for one frozen frame of it, so only the
	# position on screen can change what is drawn.
	var frozen := Sprite2D.new()
	for c in _player.get_node("CharacterVisual").get_children():
		if c is Sprite2D and c.visible and c.texture != null:
			frozen.texture = c.texture
			frozen.offset = c.offset
			break
	for c in _player.get_children():
		if c is CanvasItem:
			c.visible = false
	_player.add_child(frozen)
	_marker = ColorRect.new()
	_marker.color = Color(1, 0, 0)
	_marker.size = Vector2(4, 4)
	_marker.position = Vector2(0, -260)
	add_child(_marker)
	_t0 = Time.get_ticks_msec()


func _process(_delta: float) -> void:
	if _t0 == 0:
		return
	var t := Time.get_ticks_msec() - _t0
	if t < 1200:
		_hold(["move_right"])
	elif t < 2000:
		_hold(["move_right", "move_down"])
	elif t < 2600:
		_hold([])
	elif t < ROUTE_MS:
		_hold(["move_left"])
	else:
		_hold([])
		var scale := get_viewport().get_final_transform().x.x
		var back_forth := _reversals(_xs) + _reversals(_ys)
		var judder := _still_frames()
		print("window %s, scale %.3f, %d frames (%.0f fps): %d sprite shapes, %d back-and-forth moves -> %s" % [
			get_window().size, scale, _frames, _frames / (t / 1000.0), _shapes.size(), back_forth,
			"STABLE" if _shapes.size() <= 2 and back_forth <= 6 and judder <= 2 else "TREMBLES"])
		print("world judder: %d of %d steady-walk frames the ground did not move" % [judder, _mx.size() / 3 - _mx.size() / 6 - 1])
		print("marker x per frame: ", _mx)
		print("screen x per frame: ", _xs)
		print("logical x per frame: ", _lx)
		get_tree().quit()
		return
	_sample()


func _hold(actions: Array) -> void:
	for a in ["move_left", "move_right", "move_up", "move_down"]:
		if actions.has(a):
			Input.action_press(a)
		else:
			Input.action_release(a)


func _sample() -> void:
	var img := get_viewport().get_texture().get_image()
	var p: Vector2 = get_viewport().get_final_transform() * _player.get_global_transform_with_canvas().origin
	var r := Rect2i(int(p.x) - 80, int(p.y) - 110, 160, 160).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	if r.size.x <= 0 or r.size.y <= 0:
		return
	var crop := img.get_region(r)
	var bg := crop.get_pixel(0, 0)
	var lo := Vector2i(9999, 9999)
	var hi := Vector2i(-1, -1)
	for y in crop.get_height():
		for x in crop.get_width():
			if not crop.get_pixel(x, y).is_equal_approx(bg):
				lo = Vector2i(mini(lo.x, x), mini(lo.y, y))
				hi = Vector2i(maxi(hi.x, x), maxi(hi.y, y))
	if hi.x < 0:
		return
	_shapes[hash(crop.get_region(Rect2i(lo, hi - lo + Vector2i.ONE)).get_data())] = true
	_xs.append(r.position.x + lo.x)
	_mx.append(_marker_x(img))
	_lx.append(snappedf(_player.get_global_transform_with_canvas().origin.x, 0.001))
	_ys.append(r.position.y + lo.y)
	_frames += 1


func _marker_x(img: Image) -> int:
	var m: Vector2 = get_viewport().get_final_transform() * _marker.get_global_transform_with_canvas().origin
	var y := clampi(int(m.y) + 1, 0, img.get_height() - 1)
	for x in range(maxi(0, int(m.x) - 60), mini(img.get_width(), int(m.x) + 60)):
		var c := img.get_pixel(x, y)
		if c.r > 0.9 and c.g < 0.1 and c.b < 0.1:
			return x
	return -1


## During the steady stretch of the first walk: frames where the world did not
## move at all while the player kept walking. 0 = smooth scrolling; about
## 1 - 60/fps of the frames = the world only moves on physics ticks (judder).
func _still_frames() -> int:
	var n := 0
	var lo := _mx.size() / 6
	var hi := _mx.size() / 3
	for i in range(lo + 1, hi):
		if _mx[i] >= 0 and _mx[i - 1] >= 0 and _mx[i] == _mx[i - 1]:
			n += 1
	return n


## How many times the sprite's screen position turns back on itself: a
## steady walk with a following camera only ever moves one way (or holds).
static func _reversals(v: Array[int]) -> int:
	var n := 0
	var last := 0
	for i in range(1, v.size()):
		var d := signi(v[i] - v[i - 1])
		if d != 0:
			if last != 0 and d != last:
				n += 1
			last = d
	return n
