class_name MinimapView
extends Control
## Live lightweight tactical radar for the top-right MMORPG minimap panel.
##
## Scans the active world zone at ~10 Hz (throttled so frame cost is negligible)
## and draws buildings, gatherable resources, POIs, live enemies, and the local
## player's directional arrow centered inside a dark obsidian-bronze radar well.

const ZOOM_LEVELS: Array[float] = [560.0, 820.0, 1200.0]
const REFRESH_INTERVAL := 0.10

var _zoom_idx: int = 1
var _timer: float = 0.0
var _player_pos: Vector2 = Vector2.ZERO
var _player_facing: Vector2 = Vector2.DOWN
var _enemies: Array[Vector2] = []
var _resources: Array[Vector2] = []
var _buildings: Array[Vector2] = []
var _pois: Array[Vector2] = []


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_PASS


func cycle_zoom() -> void:
	_zoom_idx = (_zoom_idx + 1) % ZOOM_LEVELS.size()
	queue_redraw()


func zoom_step(delta_step: int) -> void:
	_zoom_idx = clampi(_zoom_idx + delta_step, 0, ZOOM_LEVELS.size() - 1)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_step(-1)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_step(1)


func _process(delta: float) -> void:
	_timer += delta
	if _timer < REFRESH_INTERVAL:
		return
	_timer = 0.0
	_sample_world()
	queue_redraw()


func _sample_world() -> void:
	_enemies.clear()
	_resources.clear()
	_buildings.clear()
	_pois.clear()

	var p: Node = Game.get_local_player()
	if p == null or not (p is Node2D):
		return
	var p2d: Node2D = p as Node2D
	_player_pos = p2d.global_position
	if "facing" in p:
		var f: Vector2 = p.get("facing") as Vector2
		if f.length_squared() > 0.001:
			_player_facing = f.normalized()

	var max_range: float = ZOOM_LEVELS[_zoom_idx] * 1.15
	var max_sq: float = max_range * max_range

	var zone: Node = Game.get_world()
	if zone != null:
		var mobs_node: Node = zone.get_node_or_null("Mobs")
		if mobs_node != null:
			for child: Node in mobs_node.get_children():
				if child is Node2D and is_instance_valid(child) and (child as Node2D).visible:
					var pos: Vector2 = (child as Node2D).global_position
					if pos.distance_squared_to(_player_pos) <= max_sq:
						_enemies.append(pos)

		var markers_node: Node = zone.get_node_or_null("Markers")
		if markers_node != null:
			_collect_markers(markers_node, max_sq)

	var tree: SceneTree = get_tree()
	if tree != null:
		for node: Node in tree.get_nodes_in_group("gatherable"):
			if node is Node2D and is_instance_valid(node) and (node as Node2D).visible:
				var pos: Vector2 = (node as Node2D).global_position
				if pos.distance_squared_to(_player_pos) <= max_sq:
					_resources.append(pos)


func _collect_markers(root: Node, max_sq: float) -> void:
	for child: Node in root.get_children():
		if child is BuildingMarker:
			var bpos: Vector2 = (child as Node2D).global_position
			if bpos.distance_squared_to(_player_pos) <= max_sq:
				_buildings.append(bpos)
		elif child is POIMarker:
			var ppos: Vector2 = (child as Node2D).global_position
			if ppos.distance_squared_to(_player_pos) <= max_sq:
				_pois.append(ppos)
		if child.get_child_count() > 0:
			_collect_markers(child, max_sq)


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	if w < 16.0 or h < 16.0:
		return
	var center: Vector2 = Vector2(w * 0.5, h * 0.5)
	var radius: float = minf(w, h) * 0.39
	var world_range: float = ZOOM_LEVELS[_zoom_idx]
	var scale_px: float = radius / world_range

	# Warm deep-forest circular radar disc nestled cleanly inside the oak-and-brass ring
	draw_circle(center, radius + 2.0, Color(0.068, 0.098, 0.108, 0.98))

	# Subtle tactical grid cleanly clipped inside the circular compass disc
	var grid_world: float = 160.0
	var grid_px: float = grid_world * scale_px
	if grid_px >= 10.0:
		var ox: float = fposmod(_player_pos.x, grid_world) * scale_px
		var oy: float = fposmod(_player_pos.y, grid_world) * scale_px
		var grid_col: Color = Color(0.26, 0.38, 0.40, 0.18)
		var x: float = center.x - ox - floorf(radius / grid_px) * grid_px
		while x <= center.x + radius:
			var dx: float = absf(x - center.x)
			if dx < radius:
				var half_h: float = sqrt(maxf(0.0, radius * radius - dx * dx))
				draw_line(Vector2(x, center.y - half_h), Vector2(x, center.y + half_h), grid_col, 1.0)
			x += grid_px
		var y: float = center.y - oy - floorf(radius / grid_px) * grid_px
		while y <= center.y + radius:
			var dy: float = absf(y - center.y)
			if dy < radius:
				var half_w: float = sqrt(maxf(0.0, radius * radius - dy * dy))
				draw_line(Vector2(center.x - half_w, y), Vector2(center.x + half_w, y), grid_col, 1.0)
			y += grid_px

	# Concentric radar rings & subtle crosshair
	draw_arc(center, radius * 0.52, 0.0, TAU, 48, Color(0.66, 0.54, 0.32, 0.22), 1.0, true)
	draw_line(Vector2(center.x - radius + 2.0, center.y), Vector2(center.x + radius - 2.0, center.y), Color(0.66, 0.54, 0.32, 0.14), 1.0)
	draw_line(Vector2(center.x, center.y - radius + 2.0), Vector2(center.x, center.y + radius - 2.0), Color(0.66, 0.54, 0.32, 0.14), 1.0)

	# Buildings (warm stone-amber footprints)
	for bpos: Vector2 in _buildings:
		var rel: Vector2 = (bpos - _player_pos) * scale_px
		if rel.length() <= radius - 4.0:
			var pt: Vector2 = center + rel
			draw_rect(Rect2(pt.x - 4.0, pt.y - 3.5, 8.0, 7.0), Color(0.14, 0.11, 0.08, 0.9), true)
			draw_rect(Rect2(pt.x - 3.0, pt.y - 2.5, 6.0, 5.0), Color(0.76, 0.62, 0.38, 0.92), true)

	# Gatherable resources (soft emerald pips)
	for rpos: Vector2 in _resources:
		var rel: Vector2 = (rpos - _player_pos) * scale_px
		if rel.length() <= radius - 3.0:
			var pt: Vector2 = center + rel
			draw_circle(pt, 2.3, Color(0.24, 0.78, 0.44, 0.88))

	# POIs (gilded diamonds)
	for ppos: Vector2 in _pois:
		var rel: Vector2 = (ppos - _player_pos) * scale_px
		if rel.length() <= radius - 4.0:
			var pt: Vector2 = center + rel
			var diamond: PackedVector2Array = PackedVector2Array([
				pt + Vector2(0.0, -4.5), pt + Vector2(4.5, 0.0),
				pt + Vector2(0.0, 4.5), pt + Vector2(-4.5, 0.0)
			])
			draw_colored_polygon(diamond, Color(0.98, 0.84, 0.34, 0.98))

	# Enemies (crimson pips with dark rim)
	for epos: Vector2 in _enemies:
		var rel: Vector2 = (epos - _player_pos) * scale_px
		if rel.length() <= radius - 3.0:
			var pt: Vector2 = center + rel
			draw_circle(pt, 3.6, Color(0.12, 0.02, 0.03, 0.9))
			draw_circle(pt, 2.4, Color(0.95, 0.24, 0.24, 0.98))

	# Player directional chevron at center
	var fwd: Vector2 = _player_facing
	var right_v: Vector2 = Vector2(-fwd.y, fwd.x)
	var arrow: PackedVector2Array = PackedVector2Array([
		center + fwd * 6.8,
		center - fwd * 4.4 + right_v * 4.6,
		center - fwd * 2.0,
		center - fwd * 4.4 - right_v * 4.6
	])
	draw_colored_polygon(arrow, Color(1.0, 0.95, 0.74, 1.0))
	draw_polyline(PackedVector2Array([arrow[0], arrow[1], arrow[2], arrow[3], arrow[0]]), Color(0.14, 0.10, 0.04, 0.95), 1.1, true)

	# Hand-painted cozy medieval brass & carved oak circular minimap frame (Nano Banana HD)
	var ring_d: float = (radius * 2.0) * 1.285
	draw_texture_rect(UiTheme.TEX_MINIMAP_RING_HD, Rect2(center.x - ring_d * 0.5, center.y - ring_d * 0.5, ring_d, ring_d), false)

	# Crisp N / S / E / O labels cleanly inside the rim
	var font: Font = ThemeDB.fallback_font
	if font != null:
		draw_string(font, Vector2(center.x - 3.6, center.y - radius + 13.0), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, UiTheme.COL_GOLD_BRIGHT)
		draw_string(font, Vector2(center.x - 3.0, center.y + radius - 6.0), "S", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, UiTheme.COL_TEXT_MUTED)
		draw_string(font, Vector2(center.x + radius - 12.0, center.y + 3.0), "E", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, UiTheme.COL_TEXT_MUTED)
		draw_string(font, Vector2(center.x - radius + 6.0, center.y + 3.0), "O", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, UiTheme.COL_TEXT_MUTED)
