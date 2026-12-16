class_name SkillAimer
extends Node2D
## League-of-Legends-authentic dynamic targeting & range indicator system.
##
## Two-step casting (press skill to arm -> see exact reach, shape, and targets
## -> click to commit). Purely presentation: SkillCaster still validates and
## resolves the cast authoritatively (docs/ARQUITECTURA.md).
##
## Visual rendering runs on a dedicated GPU SDF shader (`lol_indicator.gdshader`)
## so every shape (LINE, CONE, CIRCLE_AOE, SELF_AOE, RING_AOE, DASH, TARGET,
## VECTOR) gets sub-pixel anti-aliased frosted sapphire-cyan glass fills, dark
## outer contrast halos (crisp contrast on bright grass), inward Fresnel glow,
## beveled spearhead arrowheads with luminous inner V-flares, dynamic range-rim
## highlights, live enemy ground lock rings, and crimson blocked shift.

## Drawn in world space regardless of who owns this node.
const TOP_LEVEL := true

## Fallback reach for skillshots declaring neither cast_range nor projectile life.
const DEFAULT_SHOT_RANGE := 320.0

## Shared targeting-UI cyan referenced by SkillSlot's armed border as well.
const RETICLE_COLOR := Color(0.45, 0.94, 1.0)

## Kept for backward compatibility (validate_systems.gd + smite cursor + blocked icon).
const AOE_MARKER_TEX := preload("res://assets/ui/indicators/aoe_marker.png")
const BLOCKED_TEX := preload("res://assets/ui/indicators/blocked_warning.png")
const BEAM_TEX := preload("res://assets/ui/indicators/skillshot_beam.png")
const CURSOR_TEX := preload("res://assets/ui/indicators/smite_cursor.png")

const INDICATOR_SHADER := preload("res://assets/shaders/lol_indicator.gdshader")
const GLOW_PAD := 34.0

var _skill_id: String = ""
var _owner: Node2D = null
var _point: Vector2 = Vector2.ZERO
var _raw_cursor: Vector2 = Vector2.ZERO
var _has_cursor: bool = false
var _out_of_range: bool = false
var _anim_time: float = 0.0
var _locked_enemies: Array[Vector2] = []

var _quad: ColorRect = null
var _mat: ShaderMaterial = null

## True while the armed skill is aimed but cannot be committed — presentation
## only, the owner decides why (bow/arrows, mana/stamina, etc.).
var blocked: bool = false


func _ready() -> void:
	# Moved every drawn frame, not on the physics tick: physics interpolation
	# would draw it a tick behind and stepping.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	top_level = TOP_LEVEL
	z_index = -2
	visible = false
	global_position = Vector2.ZERO

	_mat = ShaderMaterial.new()
	_mat.shader = INDICATOR_SHADER

	_quad = ColorRect.new()
	_quad.name = "IndicatorQuad"
	_quad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_quad.color = Color.WHITE
	_quad.material = _mat
	# Draw behind SkillAimer._draw() so BLOCKED_TEX icon sits cleanly on top.
	_quad.show_behind_parent = true
	_quad.visible = false
	add_child(_quad)


func setup(p_owner: Node2D) -> void:
	_owner = p_owner


func is_aiming() -> bool:
	return _skill_id != ""


func current_skill() -> String:
	return _skill_id


func arm(skill_id: String) -> void:
	_skill_id = skill_id
	_has_cursor = false
	_out_of_range = false
	_locked_enemies.clear()
	# Non-zero start phase so static screenshots also show mid-flight wave sheen.
	_anim_time = 0.45
	visible = true
	if bool(SkillDB.get_skill(skill_id).get("cursor_only", false)):
		Input.set_custom_mouse_cursor(CURSOR_TEX, Input.CURSOR_ARROW, CURSOR_TEX.get_size() * 0.5)
	_sync_shader()
	queue_redraw()


func cancel() -> void:
	if _skill_id != "" and bool(SkillDB.get_skill(_skill_id).get("cursor_only", false)):
		Input.set_custom_mouse_cursor(null)
	_skill_id = ""
	blocked = false
	_has_cursor = false
	_out_of_range = false
	_locked_enemies.clear()
	visible = false
	if _quad != null:
		_quad.visible = false
	queue_redraw()


## Where the cast would land right now, already clamped to the skill's range.
func aim_point() -> Vector2:
	return _point


func _process(delta: float) -> void:
	if not is_aiming() or _owner == null:
		return
	_anim_time += delta
	var s := SkillDB.get_skill(_skill_id)
	var origin := _owner.global_position
	var cursor := _owner.get_global_mouse_position()
	_raw_cursor = cursor
	_has_cursor = true
	var max_range := float(s.get("cast_range", 0.0))
	if max_range > 0.0 and origin.distance_to(cursor) > max_range:
		_point = origin + (cursor - origin).normalized() * max_range
		_out_of_range = true
	else:
		_point = cursor
		_out_of_range = false
	_refresh_locked_enemies(s, origin)
	_sync_shader()
	queue_redraw()


func _draw() -> void:
	_sync_shader()
	if not is_aiming() or _owner == null or not blocked:
		return
	var s := SkillDB.get_skill(_skill_id)
	if bool(s.get("cursor_only", false)):
		return
	var origin := _owner.global_position
	var max_range := float(s.get("cast_range", 0.0))
	var radius := float(s.get("radius", 0.0))
	var shape := SkillDB.indicator_of(_skill_id)
	_draw_blocked(_blocked_anchor(origin, shape, max_range, s), maxf(radius, 14.0))


# --------------------------------------------------------------- shader sync


func _sync_shader() -> void:
	if _quad == null or _mat == null:
		return
	if not is_aiming() or _owner == null:
		_quad.visible = false
		return
	var s := SkillDB.get_skill(_skill_id)
	if bool(s.get("cursor_only", false)):
		_quad.visible = false
		return

	global_position = Vector2.ZERO
	var origin := _owner.global_position
	var max_range := float(s.get("cast_range", 0.0))
	var radius := float(s.get("radius", 0.0))
	var shape := SkillDB.indicator_of(_skill_id)
	var dir := _aim_dir(origin)

	var length := _skillshot_range(s, max_range)
	var half_w := _line_half_width(s, radius)
	var spread := deg_to_rad(maxf(float(s.get("spread_deg", 30.0)), 8.0))
	var end_r := float(s.get("end_radius", 0.0))
	var inner_r := float(s.get("inner_radius", radius * 0.55))
	var proj_count := int(s.get("projectile_count", 1))
	var eff_radius := maxf(radius, 14.0)

	match shape:
		SkillDB.IndicatorShape.SELF_AOE:
			eff_radius = maxf(radius, 18.0)
		SkillDB.IndicatorShape.RING_AOE:
			eff_radius = maxf(radius, inner_r + 12.0)
		SkillDB.IndicatorShape.DASH:
			eff_radius = maxf(radius, 16.0)
			half_w = clampf(float(s.get("indicator_width", eff_radius * 0.72)) * 0.5, 11.0, 26.0)
		SkillDB.IndicatorShape.TARGET:
			eff_radius = maxf(float(s.get("click_slack", 14.0)), 14.0)
		SkillDB.IndicatorShape.VECTOR:
			length = float(s.get("vector_length", 140.0))
			half_w = maxf(float(s.get("indicator_width", radius * 2.0)), 22.0) * 0.5

	var bounds := _compute_bounds(origin, shape, max_range, eff_radius, length, end_r, dir)
	_quad.position = bounds.position
	_quad.size = bounds.size
	_quad.visible = true

	_mat.set_shader_parameter("u_rect_pos", bounds.position)
	_mat.set_shader_parameter("u_rect_size", bounds.size)
	_mat.set_shader_parameter("u_shape", int(shape))
	_mat.set_shader_parameter("u_origin", origin)
	_mat.set_shader_parameter("u_target", _point)
	_mat.set_shader_parameter("u_dir", dir)
	_mat.set_shader_parameter("u_cast_range", max_range)
	_mat.set_shader_parameter("u_radius", eff_radius)
	_mat.set_shader_parameter("u_inner_radius", inner_r)
	_mat.set_shader_parameter("u_half_width", half_w)
	_mat.set_shader_parameter("u_length", length)
	_mat.set_shader_parameter("u_spread", spread)
	_mat.set_shader_parameter("u_end_radius", end_r)
	_mat.set_shader_parameter("u_proj_count", proj_count)
	_mat.set_shader_parameter("u_out_of_range", 1.0 if _out_of_range else 0.0)
	_mat.set_shader_parameter("u_blocked", 1.0 if blocked else 0.0)
	_mat.set_shader_parameter("u_has_lock", 1.0 if not _locked_enemies.is_empty() else 0.0)
	_mat.set_shader_parameter("u_time", _anim_time)

	var lc := mini(_locked_enemies.size(), 6)
	_mat.set_shader_parameter("u_lock_count", lc)
	for i in lc:
		_mat.set_shader_parameter("u_lock%d" % i, _locked_enemies[i])


func _expand_circle(rect: Rect2, center: Vector2, r: float) -> Rect2:
	var rr := Vector2(r + GLOW_PAD, r + GLOW_PAD)
	return rect.merge(Rect2(center - rr, rr * 2.0))


func _compute_bounds(origin: Vector2, shape: SkillDB.IndicatorShape, max_range: float,
		radius: float, length: float, end_r: float, dir: Vector2) -> Rect2:
	var rect := Rect2(origin - Vector2(GLOW_PAD, GLOW_PAD), Vector2(GLOW_PAD * 2.0, GLOW_PAD * 2.0))

	match shape:
		SkillDB.IndicatorShape.SELF_AOE, SkillDB.IndicatorShape.RING_AOE:
			rect = _expand_circle(rect, origin, radius)
		SkillDB.IndicatorShape.CIRCLE_AOE, SkillDB.IndicatorShape.DASH, SkillDB.IndicatorShape.TARGET:
			if max_range > 0.0:
				rect = _expand_circle(rect, origin, max_range)
			rect = _expand_circle(rect, _point, radius + 12.0)
		SkillDB.IndicatorShape.LINE, SkillDB.IndicatorShape.CONE:
			rect = _expand_circle(rect, origin, length + end_r)
		SkillDB.IndicatorShape.VECTOR:
			if max_range > 0.0:
				rect = _expand_circle(rect, origin, max_range)
			rect = _expand_circle(rect, _point, 16.0)
			rect = _expand_circle(rect, _point + dir * length, 44.0)

	for pos in _locked_enemies:
		rect = _expand_circle(rect, pos, 24.0)

	rect.size = Vector2(maxf(rect.size.x, 64.0), maxf(rect.size.y, 64.0))
	return rect


# ------------------------------------------------------------------- helpers


func _aim_dir(origin: Vector2) -> Vector2:
	var target := _raw_cursor if _has_cursor else _point
	var d := target - origin
	if d.length_squared() < 0.001:
		return Vector2.RIGHT
	return d.normalized()


func _skillshot_range(s: Dictionary, max_range: float) -> float:
	if max_range > 0.0:
		return max_range
	var reach := float(s.get("projectile_speed", 0.0)) * float(s.get("projectile_life", 0.0))
	return reach if reach > 0.0 else DEFAULT_SHOT_RANGE


func _line_half_width(s: Dictionary, radius: float) -> float:
	var explicit := float(s.get("indicator_width", 0.0))
	if explicit > 0.0:
		return explicit * 0.5
	return clampf(maxf(radius * 2.2, 13.0), 13.0, 44.0)


func _blocked_anchor(origin: Vector2, shape: SkillDB.IndicatorShape,
		max_range: float, s: Dictionary) -> Vector2:
	match shape:
		SkillDB.IndicatorShape.SELF_AOE, SkillDB.IndicatorShape.RING_AOE:
			return origin
		SkillDB.IndicatorShape.LINE, SkillDB.IndicatorShape.CONE:
			var dir := _aim_dir(origin)
			var reach := _skillshot_range(s, max_range)
			return origin + dir * minf(reach * 0.52, 115.0)
		_:
			return _point


# ---------------------------------------------- live enemy-in-zone highlights


func _owner_team() -> StringName:
	if _owner != null:
		var sc = _owner.get("skills")
		if sc != null and sc.get("team") != null:
			return sc.team
	return &"player"


func _refresh_locked_enemies(s: Dictionary, origin: Vector2) -> void:
	_locked_enemies.clear()
	if not is_inside_tree() or _owner == null:
		return
	var world := get_world_2d()
	if world == null:
		return
	var space := world.direct_space_state
	if space == null:
		return

	var shape := SkillDB.indicator_of(_skill_id)
	var max_range := float(s.get("cast_range", 0.0))
	var radius := float(s.get("radius", 0.0))
	var query_center := origin
	var query_radius := maxf(max_range + radius, 64.0)

	match shape:
		SkillDB.IndicatorShape.SELF_AOE, SkillDB.IndicatorShape.RING_AOE:
			query_radius = maxf(radius, 32.0) + 16.0
		SkillDB.IndicatorShape.CIRCLE_AOE:
			query_center = _point
			query_radius = maxf(radius, 16.0) + 16.0
		SkillDB.IndicatorShape.TARGET:
			query_center = _point
			query_radius = maxf(float(s.get("click_slack", 14.0)), 12.0) + 16.0
		SkillDB.IndicatorShape.LINE, SkillDB.IndicatorShape.CONE:
			query_radius = _skillshot_range(s, max_range) + float(s.get("end_radius", 0.0)) + 24.0
		SkillDB.IndicatorShape.DASH:
			query_radius = maxf(max_range, origin.distance_to(_point)) + radius + 24.0
		SkillDB.IndicatorShape.VECTOR:
			query_center = _point
			query_radius = float(s.get("vector_length", 140.0)) + 32.0

	var cshape := CircleShape2D.new()
	cshape.radius = query_radius
	var params := PhysicsShapeQueryParameters2D.new()
	params.shape = cshape
	params.transform = Transform2D(0.0, query_center)
	params.collide_with_areas = true
	params.collide_with_bodies = false
	params.collision_mask = 0xFFFFFFFF

	var my_team := _owner_team()
	var dir := _aim_dir(origin)
	var length := _skillshot_range(s, max_range)
	var half_w := _line_half_width(s, radius)
	var spread := deg_to_rad(maxf(float(s.get("spread_deg", 30.0)), 8.0))
	var end_r := float(s.get("end_radius", 0.0))
	var inner_r := float(s.get("inner_radius", radius * 0.55))
	var slack := maxf(float(s.get("click_slack", 14.0)), 10.0)

	for hit in space.intersect_shape(params, 32):
		var area = hit.get("collider")
		if not (area is Hurtbox) or area.team == my_team:
			continue
		var pos: Vector2 = area.global_position
		var inside := false
		match shape:
			SkillDB.IndicatorShape.SELF_AOE:
				inside = origin.distance_to(pos) <= radius + 8.0
			SkillDB.IndicatorShape.RING_AOE:
				var d := origin.distance_to(pos)
				inside = d >= inner_r - 4.0 and d <= radius + 8.0
			SkillDB.IndicatorShape.CIRCLE_AOE:
				inside = _point.distance_to(pos) <= radius + 8.0
			SkillDB.IndicatorShape.TARGET:
				inside = _point.distance_to(pos) <= slack + 6.0
			SkillDB.IndicatorShape.DASH:
				inside = _point.distance_to(pos) <= radius + 8.0 or _dist_to_segment(pos, origin, _point) <= maxf(half_w, 14.0)
			SkillDB.IndicatorShape.LINE:
				var tip := origin + dir * length
				inside = _dist_to_segment(pos, origin, tip) <= maxf(radius + 10.0, half_w * 0.75) or (end_r > 0.0 and tip.distance_to(pos) <= end_r + 8.0)
			SkillDB.IndicatorShape.CONE:
				var rel := pos - origin
				var d := rel.length()
				if d <= length + 8.0 and d > 0.001:
					inside = absf(dir.angle_to(rel.normalized())) <= spread * 0.5 + 0.06
			SkillDB.IndicatorShape.VECTOR:
				var vlen := float(s.get("vector_length", 140.0))
				var vw := maxf(float(s.get("indicator_width", radius * 2.0)), 22.0) * 0.5
				inside = _dist_to_segment(pos, _point, _point + dir * vlen) <= vw + 8.0
		if inside:
			_locked_enemies.append(pos)


func _dist_to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var len_sq := ab.length_squared()
	if len_sq < 0.0001:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
	return p.distance_to(a + ab * t)


## Warning icon shown beside the indicator while `blocked` is true.
func _draw_blocked(center: Vector2, r: float) -> void:
	var native := BLOCKED_TEX.get_size()
	var size_px := clampf(r * 0.72, 22.0, 32.0)
	var scale_f: float = size_px / maxf(native.x, native.y)
	var size := native * scale_f
	var pulse := 0.85 + 0.15 * sin(_anim_time * 8.0)
	var pos := center + Vector2(maxf(r * 0.75, 18.0), -maxf(r * 0.75, 18.0)) - size * 0.5
	draw_texture_rect(BLOCKED_TEX, Rect2(pos, size), false, Color(1, 1, 1, pulse))
