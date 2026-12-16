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
## frame. Pure translation keeps the same crop; a different crop means the
## sprite deformed on screen, which reads as trembling/vibrating. Expect 1-2
## shapes. Without rendering/2d/snap (project.godot) a non-integer window
## scale (1366x768, 1600x900, a maximized 1080p window...) gave 5-60.

const ROUTE_MS := 3400

var _player: Node
var _shapes := {}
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
		print("window %s, scale %.3f, %d frames (%.0f fps): %d distinct sprite shapes -> %s" % [
			get_window().size, scale, _frames, _frames / (t / 1000.0), _shapes.size(),
			"STABLE" if _shapes.size() <= 2 else "TREMBLES"])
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
	_frames += 1
