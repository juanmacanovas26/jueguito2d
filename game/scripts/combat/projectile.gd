class_name Projectile
extends Area2D

@export var speed: float = 320.0
@export var lifetime: float = 1.4
@export var damage: float = 10.0
@export var poise_damage: float = 4.0
@export var team: StringName = &"player"
@export var pierce: int = 0
## 0..1 — damage reduced by this fraction per enemy pierced (0.1 = -10% each)
@export var pierce_damage_falloff: float = 0.0

## Frame rate for looping flipbook fallback effects.
const VFX_FPS := 20.0
const ORB_SHADER := preload("res://assets/shaders/vfx_orb.gdshader")
const MAGIC_EFFECTS := {
	"bolt_plain": true,
	"bolt_charged": true,
	"bolt_arcane": true,
}

static var _add_mat: CanvasItemMaterial = null
static var _trail_curve: Curve = null
static var _particle_curve: Curve = null

var direction: Vector2 = Vector2.RIGHT
var _alive: float = 0.0
var _hit_ids: Dictionary = {}
var _source: Node = null
var _hit_count: int = 0
var _effect_id: String = ""
var _tint_color: Color = Color.WHITE
var _proj_radius: float = 5.0
var _vfx_frames: Array[Texture2D] = []
var _vfx_sprite: Sprite2D = null
var _vfx_elapsed: float = 0.0
var _trail_line: Line2D = null
var _trail_particles: CPUParticles2D = null
var _trail_max_pts: int = 12
var _muzzle_spawned: bool = false
var end_burst: Dictionary = {}


func _ready() -> void:
	monitoring = true
	monitorable = false
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)
	_apply_layers()


func setup(
	p_dir: Vector2,
	p_team: StringName,
	p_damage: float,
	p_poise: float,
	p_speed: float,
	p_lifetime: float,
	p_source: Node,
	p_color: Color = Color(0.55, 0.75, 1.0, 0.95),
	p_radius: float = 5.0,
	p_pierce: int = 0,
	p_pierce_falloff: float = 0.0,
	## Visual style id: "bolt_plain", "bolt_charged", "bolt_arcane", "arrow",
	## or any game/assets/vfx/<id> folder. Empty string keeps the plain polygon dot.
	p_visual_effect: String = "",
	## Cosmetic sprite size multiplier (hitbox always stays at p_radius).
	p_visual_scale: float = 1.0,
	## {radius, damage, poise, effect} — optional AoE detonation at end of travel
	## or when the last pierce is consumed.
	p_end_burst: Dictionary = {}
) -> void:
	direction = p_dir.normalized() if p_dir.length_squared() > 0.0 else Vector2.RIGHT
	team = p_team
	damage = p_damage
	poise_damage = p_poise
	speed = p_speed
	lifetime = p_lifetime
	_source = p_source
	pierce = p_pierce
	pierce_damage_falloff = p_pierce_falloff
	end_burst = p_end_burst
	_effect_id = p_visual_effect
	_tint_color = p_color
	_proj_radius = p_radius
	_hit_count = 0
	_muzzle_spawned = false
	rotation = direction.angle()
	_apply_layers()
	_build_visual(p_color, p_radius, p_visual_effect, p_visual_scale)


func _apply_layers() -> void:
	collision_layer = 0
	if team == &"player":
		collision_mask = (1 << 0) | (1 << 2) # world + enemy hurtbox
		collision_layer = 1 << 3
	else:
		collision_mask = (1 << 0) | (1 << 1)
		collision_layer = 1 << 4


func _build_visual(color: Color, radius: float, effect_id: String = "", visual_scale: float = 1.0) -> void:
	var poly := get_node_or_null("Body") as Polygon2D
	_clear_trail_nodes()

	if MAGIC_EFFECTS.has(effect_id):
		# Polished GPU shader energy orb + world-space tapered comet ribbon + trailing particles.
		if poly:
			poly.visible = false
		_vfx_frames = []
		_ensure_fx_sprite()
		_vfx_sprite.visible = true
		_vfx_sprite.modulate = Color.WHITE
		_vfx_sprite.texture = VfxTextures.get_tex("orb_core")
		_setup_magic_orb(effect_id, color, radius)
	else:
		var frames: Array[Texture2D] = []
		if effect_id != "":
			frames = VfxLibrary.frames_for(effect_id)
		if frames.is_empty():
			# Plain vector dot — kept for mob projectiles / unstyled shots.
			_vfx_frames = []
			if _vfx_sprite:
				_vfx_sprite.visible = false
			if poly == null:
				poly = Polygon2D.new()
				poly.name = "Body"
				add_child(poly)
			poly.visible = true
			var pts: PackedVector2Array = PackedVector2Array()
			var n := 8
			for i in n:
				var a := TAU * float(i) / float(n)
				pts.append(Vector2(cos(a), sin(a)) * radius)
			poly.polygon = pts
			poly.color = color
		else:
			# Crisp sprite (e.g. physical arrow) + aerodynamic wind ribbon trail!
			if poly:
				poly.visible = false
			_vfx_frames = frames
			_vfx_elapsed = 0.0
			_ensure_fx_sprite()
			_vfx_sprite.visible = true
			_vfx_sprite.material = null
			_vfx_sprite.modulate = color
			_vfx_sprite.texture = frames[0]
			var native_radius := frames[0].get_size().x * 0.5
			if native_radius > 0.0:
				_vfx_sprite.scale = Vector2.ONE * (radius * visual_scale / native_radius)
			if effect_id == "arrow":
				_setup_arrow_trail(pierce > 0)

	var shape_node := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape_node == null:
		shape_node = CollisionShape2D.new()
		shape_node.name = "CollisionShape2D"
		add_child(shape_node)
	var circle := shape_node.shape as CircleShape2D
	if circle == null:
		circle = CircleShape2D.new()
		shape_node.shape = circle
	circle.radius = radius


func _ensure_fx_sprite() -> void:
	if _vfx_sprite == null:
		_vfx_sprite = Sprite2D.new()
		_vfx_sprite.name = "FxSprite"
		_vfx_sprite.centered = true
		add_child(_vfx_sprite)


func _clear_trail_nodes() -> void:
	if _trail_line != null and is_instance_valid(_trail_line):
		_trail_line.queue_free()
	_trail_line = null
	if _trail_particles != null and is_instance_valid(_trail_particles):
		_trail_particles.queue_free()
	_trail_particles = null


func _setup_magic_orb(effect_id: String, tint: Color, radius: float) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = ORB_SHADER

	var core_c := Color(0.96, 0.99, 1.0)
	var mid_c := Color(0.28, 0.82, 1.0)
	var outer_c := Color(0.10, 0.38, 0.96)
	var style := 0.0
	var spin := 6.0
	var orb_diam := 26.0
	var ribbon_w := 8.5
	var trail_pts := 13
	var p_tex := "star_flare"
	var p_amt := 18
	var p_life := 0.32
	var p_scale := 0.24

	match effect_id:
		"bolt_plain":
			# Mage Basic Attack: crisp sapphire-cyan arcane orb + comet tail + glinting stars
			core_c = Color(0.96, 0.99, 1.0)
			mid_c = Color(0.28, 0.84, 1.0)
			outer_c = Color(0.08, 0.38, 0.96)
			style = 0.0
			spin = 6.5
			orb_diam = maxf(radius * 5.2, 24.0)
			ribbon_w = 8.5
			trail_pts = 13
			p_tex = "star_flare"
			p_amt = 18
			p_life = 0.30
			p_scale = 0.24

		"bolt_charged":
			# Mage Charged Attack: radiant amethyst-violet plasma star (inherits charge tint!)
			core_c = Color(1.0, 0.97, 1.0)
			mid_c = tint.lerp(Color(0.80, 0.48, 1.0), 0.38)
			outer_c = tint.lerp(Color(0.38, 0.14, 0.90), 0.55)
			style = 1.0
			spin = 8.0
			orb_diam = maxf(radius * 4.8, 34.0)
			ribbon_w = 13.0
			trail_pts = 16
			p_tex = "star_flare"
			p_amt = 28
			p_life = 0.38
			p_scale = 0.34

		"bolt_arcane":
			# Arcane Bolt Skill: roaring solar fireball comet + molten trail + fire embers
			core_c = Color(1.0, 0.98, 0.84)
			mid_c = Color(1.0, 0.58, 0.14)
			outer_c = Color(0.92, 0.18, 0.04)
			style = 2.0
			spin = 9.0
			orb_diam = maxf(radius * 5.4, 34.0)
			ribbon_w = 12.0
			trail_pts = 15
			p_tex = "soft_glow"
			p_amt = 32
			p_life = 0.36
			p_scale = 0.26

	mat.set_shader_parameter("u_core_color", Vector3(core_c.r, core_c.g, core_c.b))
	mat.set_shader_parameter("u_mid_color", Vector3(mid_c.r, mid_c.g, mid_c.b))
	mat.set_shader_parameter("u_outer_color", Vector3(outer_c.r, outer_c.g, outer_c.b))
	mat.set_shader_parameter("u_spin_speed", spin)
	mat.set_shader_parameter("u_intensity", 1.25)
	mat.set_shader_parameter("u_style", style)
	_vfx_sprite.material = mat
	_vfx_sprite.scale = Vector2.ONE * (orb_diam / 64.0)

	# 1) Silky tapered rich-chroma comet ribbon in world coordinates (alpha-blended
	# so violet/fire/sapphire colors never wash out to yellow/white over bright grass)
	_trail_max_pts = trail_pts
	_trail_line = Line2D.new()
	_trail_line.top_level = true
	_trail_line.z_index = 4
	_trail_line.width = ribbon_w
	_trail_line.width_curve = _get_trail_curve()
	_trail_line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_trail_line.end_cap_mode = Line2D.LINE_CAP_ROUND
	_trail_line.joint_mode = Line2D.LINE_JOINT_ROUND
	_trail_line.antialiased = true
	var lg := Gradient.new()
	lg.offsets = PackedFloat32Array([0.0, 0.40, 0.80, 1.0])
	lg.colors = PackedColorArray([
		Color(outer_c.r, outer_c.g, outer_c.b, 0.0),
		Color(outer_c.r, outer_c.g, outer_c.b, 0.72),
		Color(mid_c.r, mid_c.g, mid_c.b, 0.92),
		Color(core_c.r, core_c.g, core_c.b, 1.0),
	])
	_trail_line.gradient = lg
	add_child(_trail_line)

	# 2) World-space trailing sparks / arcane glints / fire embers
	_trail_particles = CPUParticles2D.new()
	_trail_particles.local_coords = false
	_trail_particles.z_index = 5
	_trail_particles.amount = p_amt
	_trail_particles.lifetime = p_life
	_trail_particles.lifetime_randomness = 0.30
	_trail_particles.texture = VfxTextures.get_tex(p_tex)
	_trail_particles.material = _get_add_mat()
	_trail_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	_trail_particles.emission_sphere_radius = maxf(radius * 0.9, 4.0)
	_trail_particles.direction = Vector2(-1.0, 0.0)
	_trail_particles.spread = 38.0
	_trail_particles.gravity = Vector2(0.0, -18.0) if effect_id == "bolt_arcane" else Vector2.ZERO
	_trail_particles.initial_velocity_min = 14.0
	_trail_particles.initial_velocity_max = 52.0
	_trail_particles.damping_min = 40.0
	_trail_particles.damping_max = 80.0
	_trail_particles.angle_min = -180.0
	_trail_particles.angle_max = 180.0
	_trail_particles.angular_velocity_min = -140.0
	_trail_particles.angular_velocity_max = 140.0
	_trail_particles.scale_amount_min = p_scale * 0.55
	_trail_particles.scale_amount_max = p_scale * 1.15
	_trail_particles.scale_amount_curve = _get_particle_curve()
	var pg := Gradient.new()
	pg.offsets = PackedFloat32Array([0.0, 0.30, 0.75, 1.0])
	pg.colors = PackedColorArray([
		Color(core_c.r, core_c.g, core_c.b, 1.0),
		Color(mid_c.r, mid_c.g, mid_c.b, 0.95),
		Color(outer_c.r, outer_c.g, outer_c.b, 0.55),
		Color(outer_c.r, outer_c.g, outer_c.b, 0.0),
	])
	_trail_particles.color_ramp = pg
	_trail_particles.emitting = true
	add_child(_trail_particles)


func _setup_arrow_trail(charged: bool) -> void:
	_trail_max_pts = 11 if charged else 8
	_trail_line = Line2D.new()
	_trail_line.top_level = true
	_trail_line.z_index = 4
	_trail_line.width = 5.5 if charged else 3.0
	_trail_line.width_curve = _get_trail_curve()
	_trail_line.end_cap_mode = Line2D.LINE_CAP_ROUND
	_trail_line.antialiased = true
	_trail_line.material = _get_add_mat()
	var lg := Gradient.new()
	lg.offsets = PackedFloat32Array([0.0, 0.65, 1.0])
	if charged:
		lg.colors = PackedColorArray([
			Color(0.55, 0.90, 1.0, 0.0),
			Color(1.0, 0.92, 0.55, 0.65),
			Color(1.0, 0.99, 0.90, 0.92),
		])
	else:
		lg.colors = PackedColorArray([
			Color(0.85, 0.92, 1.0, 0.0),
			Color(0.92, 0.96, 1.0, 0.32),
			Color(1.0, 1.0, 1.0, 0.55),
		])
	_trail_line.gradient = lg
	add_child(_trail_line)

	if charged:
		_trail_particles = CPUParticles2D.new()
		_trail_particles.local_coords = false
		_trail_particles.z_index = 5
		_trail_particles.amount = 14
		_trail_particles.lifetime = 0.24
		_trail_particles.texture = VfxTextures.get_tex("star_flare")
		_trail_particles.material = _get_add_mat()
		_trail_particles.direction = Vector2(-1.0, 0.0)
		_trail_particles.spread = 24.0
		_trail_particles.gravity = Vector2.ZERO
		_trail_particles.initial_velocity_min = 12.0
		_trail_particles.initial_velocity_max = 36.0
		_trail_particles.scale_amount_min = 0.10
		_trail_particles.scale_amount_max = 0.22
		_trail_particles.scale_amount_curve = _get_particle_curve()
		var pg := Gradient.new()
		pg.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		pg.colors = PackedColorArray([
			Color(1.0, 0.98, 0.85, 0.95),
			Color(1.0, 0.86, 0.42, 0.65),
			Color(0.60, 0.90, 1.0, 0.0),
		])
		_trail_particles.color_ramp = pg
		_trail_particles.emitting = true
		add_child(_trail_particles)


func _physics_process(delta: float) -> void:
	if not _muzzle_spawned:
		_muzzle_spawned = true
		_spawn_muzzle_flash()
	global_position += direction * speed * delta
	_alive += delta
	if _trail_line != null:
		_trail_line.add_point(global_position)
		while _trail_line.get_point_count() > _trail_max_pts:
			_trail_line.remove_point(0)
	if _vfx_frames.size() > 1 and _vfx_sprite != null:
		_vfx_elapsed += delta
		_vfx_sprite.texture = _vfx_frames[int(_vfx_elapsed * VFX_FPS) % _vfx_frames.size()]
	if _alive >= lifetime:
		_detonate_end_burst()
		_detach_trail()
		queue_free()


func _spawn_muzzle_flash() -> void:
	if not MAGIC_EFFECTS.has(_effect_id):
		return
	var mc := Color(0.35, 0.85, 1.0)
	var mr := 22.0
	if _effect_id == "bolt_charged":
		mc = _tint_color.lerp(Color(0.80, 0.50, 1.0), 0.4)
		mr = 30.0
	elif _effect_id == "bolt_arcane":
		mc = Color(1.0, 0.62, 0.18)
		mr = 28.0
	SkillImpactFx.spawn(global_position, "cast_muzzle", mr, mc)


func _spawn_hit_vfx() -> void:
	match _effect_id:
		"bolt_plain":
			SkillImpactFx.spawn(global_position, "bolt_plain_hit", 26.0, _tint_color)
		"bolt_charged":
			SkillImpactFx.spawn(global_position, "bolt_charged_hit", maxf(_proj_radius * 5.0, 38.0), _tint_color)
		"bolt_arcane":
			SkillImpactFx.spawn(global_position, "bolt_arcane_hit", 28.0, _tint_color)
		"arrow":
			SkillImpactFx.spawn(global_position, "arrow_hit", 16.0)


func _detach_trail() -> void:
	if _trail_line == null and _trail_particles == null:
		return
	if _alive <= 0.0:
		return
	SkillImpactFx.spawn_detached_trail(global_position, _trail_line, _trail_particles)
	_trail_line = null
	_trail_particles = null


## The small splash a bolt like arcane_bolt drops when its flight is over —
## either it reached the natural end of its range (called from
## `_physics_process`) or it used up its last pierce on a second enemy
## (called from `_on_area_entered`, at that enemy's position). Separate from
## the direct-hit resolution, which already happened by the time this runs.
func _detonate_end_burst() -> void:
	var radius := float(end_burst.get("radius", 0.0))
	if radius <= 0.0:
		return
	var space := get_world_2d().direct_space_state
	var shape := CircleShape2D.new()
	shape.radius = radius
	var params := PhysicsShapeQueryParameters2D.new()
	params.shape = shape
	params.transform = Transform2D(0.0, global_position)
	params.collide_with_areas = true
	params.collide_with_bodies = false
	params.collision_mask = 0xFFFFFFFF
	# Otherwise the query finds the projectile's own Area2D shape first.
	params.exclude = [get_rid()]
	for hit in space.intersect_shape(params, 32):
		var area = hit.get("collider")
		if area is Hurtbox and area.has_method("apply_hit") and area.team != team:
			area.apply_hit({
				"damage": float(end_burst.get("damage", 0.0)),
				"poise_damage": float(end_burst.get("poise", 0.0)),
				"knockback": 0.0,
				"hit_stun": 0.08,
				"direction": direction,
				"team": team,
				"source": _source,
			})
	var effect_id := str(end_burst.get("effect", ""))
	if effect_id != "":
		SkillImpactFx.spawn(global_position, effect_id, radius)


func _on_area_entered(area: Area2D) -> void:
	if not area.has_method("apply_hit"):
		return
	var id := area.get_instance_id()
	if _hit_ids.has(id):
		return
	_hit_ids[id] = true
	# Damage falls off per already-pierced enemy (archer charged shot)
	var mult := pow(maxf(0.0, 1.0 - pierce_damage_falloff), _hit_count)
	var hit := {
		"damage": damage * mult,
		"poise_damage": poise_damage * mult,
		"knockback": 0.0,
		"hit_stun": 0.08,
		"direction": direction,
		"team": team,
		"source": _source,
	}
	if area.apply_hit(hit):
		_hit_count += 1
		if _hit_count > pierce:
			# Used up its last pierce — detonates right here instead of only at
			# the natural end of its range (arcane_bolt: "pierce one, explode on
			# whatever stops it next").
			if float(end_burst.get("radius", 0.0)) > 0.0:
				_detonate_end_burst()
			else:
				_spawn_hit_vfx()
			_detach_trail()
			queue_free()
		else:
			_spawn_hit_vfx()


func _on_body_entered(body: Node) -> void:
	# Gatherable nodes (trees/rocks) are handled via their hurtbox, not as walls
	if body.is_in_group("gatherable"):
		return
	# Walls / static world
	if body is StaticBody2D or body is TileMap or body is TileMapLayer:
		_spawn_hit_vfx()
		_detach_trail()
		queue_free()


static func _get_add_mat() -> CanvasItemMaterial:
	if _add_mat == null:
		_add_mat = CanvasItemMaterial.new()
		_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return _add_mat


static func _get_trail_curve() -> Curve:
	if _trail_curve == null:
		_trail_curve = Curve.new()
		_trail_curve.add_point(Vector2(0.0, 0.0))
		_trail_curve.add_point(Vector2(0.55, 0.48))
		_trail_curve.add_point(Vector2(1.0, 1.0))
	return _trail_curve


static func _get_particle_curve() -> Curve:
	if _particle_curve == null:
		_particle_curve = Curve.new()
		_particle_curve.add_point(Vector2(0.0, 0.55))
		_particle_curve.add_point(Vector2(0.20, 1.0))
		_particle_curve.add_point(Vector2(1.0, 0.0))
	return _particle_curve
