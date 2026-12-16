class_name SkillImpactFx
extends Node2D
## High-craft layered particle + GPU shader VFX spawned when skills or
## projectiles land.
##
## Purely presentation, and deliberately after the fact: SkillCaster /
## Projectile have already resolved who got hit by the time this spawns, so
## visuals never alter combat authority (docs/ARQUITECTURA.md).
##
## Every choreographed effect stacks:
##   1) An analytical GPU SDF shader quad (`vfx_burst.gdshader`) for crisp
##      expanding shockwaves, frost rune bursts, roaring fire coronas, spinning
##      whirlwind blade crescents, kinetic slam rings, or descending Smite beams.
##   2) Velocity-aligned additive sparks / ice shards / metallic caltrops
##      (`CPUParticles2D` + `VfxTextures`) with fast initial burst + smooth drag.
##   3) Secondary lingering mist / smoke / arcane glints / rising embers.

const BURST_SHADER := preload("res://assets/shaders/vfx_burst.gdshader")
const FALLBACK_FPS := 24.0

const KNOWN_PARTICLE_FX := {
	"frost_vortex": true,
	"fire_vortex": true,
	"whirlwind_spin": true,
	"shoulder_impact": true,
	"caltrop_burst": true,
	"smite_bolt": true,
	"bolt_plain_hit": true,
	"bolt_charged_hit": true,
	"bolt_arcane_hit": true,
	"arrow_hit": true,
	"cast_muzzle": true,
}

static var _add_mat: CanvasItemMaterial = null
static var _curve_burst: Curve = null
static var _curve_linger: Curve = null
static var _curve_flash: Curve = null

var _effect_id: String = ""
var _radius: float = 48.0
var _tint: Color = Color.WHITE
var _elapsed: float = 0.0
var _shader_duration: float = 0.40
var _total_duration: float = 0.90

var _burst_mat: ShaderMaterial = null
var _burst_quad: ColorRect = null
var _fade_line: Line2D = null
var _fade_line_dur: float = 0.18

# Fallback flipbook sprite playback for any future custom VfxLibrary folder.
var _frames: Array[Texture2D] = []
var _sprite: Sprite2D = null


## Transfers a projectile's world-space ribbon trail and trailing particle
## emitter onto a self-freeing holder so they fade out smoothly after impact
## while the Projectile itself can queue_free() immediately.
static func spawn_detached_trail(pos: Vector2, line: Line2D, particles: CPUParticles2D) -> void:
	if line == null and particles == null:
		return
	var fx := SkillImpactFx.new()
	fx._effect_id = "_detached_trail"
	fx._total_duration = 0.55
	fx.z_index = 5
	Game.spawn_node(fx, pos, null)
	if line != null and is_instance_valid(line):
		if line.get_parent() != null:
			line.get_parent().remove_child(line)
		fx.add_child(line)
		fx._fade_line = line
	if particles != null and is_instance_valid(particles):
		if particles.get_parent() != null:
			particles.get_parent().remove_child(particles)
		particles.emitting = false
		fx.add_child(particles)
		fx._total_duration = maxf(fx._total_duration, particles.lifetime + 0.08)


static func spawn(pos: Vector2, effect_id: String, radius: float = 0.0, tint: Color = Color.WHITE) -> void:
	if effect_id == "":
		return
	var use_particles := KNOWN_PARTICLE_FX.has(effect_id)
	var frames: Array[Texture2D] = []
	if not use_particles:
		frames = VfxLibrary.frames_for(effect_id)
		if frames.is_empty():
			return

	var fx := SkillImpactFx.new()
	fx._effect_id = effect_id
	fx._radius = radius if radius > 0.0 else 44.0
	fx._tint = tint
	fx._frames = frames
	fx.z_index = 6
	if not use_particles and radius > 0.0 and not frames.is_empty():
		var native_radius := frames[0].get_size().x * 0.5
		if native_radius > 0.0:
			fx.scale = Vector2.ONE * (radius / native_radius)
	Game.spawn_node(fx, pos, null)


func _ready() -> void:
	if KNOWN_PARTICLE_FX.has(_effect_id):
		_build_choreography()
	elif not _frames.is_empty():
		_sprite = Sprite2D.new()
		_sprite.centered = true
		_sprite.texture = _frames[0]
		add_child(_sprite)


func _process(delta: float) -> void:
	_elapsed += delta
	if _burst_mat != null:
		var prog := clampf(_elapsed / maxf(_shader_duration, 0.01), 0.0, 1.0)
		_burst_mat.set_shader_parameter("u_progress", prog)
		if _burst_quad != null and _elapsed >= _shader_duration:
			_burst_quad.visible = false

	if _fade_line != null and is_instance_valid(_fade_line):
		var fa := clampf(1.0 - (_elapsed / maxf(_fade_line_dur, 0.01)), 0.0, 1.0)
		_fade_line.modulate.a = fa
		if fa <= 0.01:
			_fade_line.visible = false

	if not _frames.is_empty() and _sprite != null:
		var idx := int(_elapsed * FALLBACK_FPS)
		if idx >= _frames.size():
			queue_free()
			return
		_sprite.texture = _frames[idx]
		return

	if _elapsed >= _total_duration:
		queue_free()


# ----------------------------------------------------------- choreography


func _build_choreography() -> void:
	var r := _radius
	match _effect_id:
		"frost_vortex":
			# Crystalline Blizzard Nova: hexagonal ice rune shockwave + flying shards + sparkles + cold mist
			_add_shader_burst(1, r * 1.18, 0.48,
				Color(0.95, 0.99, 1.0), Color(0.42, 0.90, 1.0), Color(0.10, 0.46, 0.92))
			_add_flash(r * 1.35, Color(0.65, 0.95, 1.0, 0.85), 0.14)
			# Faceted crystalline ice shards bursting outward
			_add_emitter({
				"tex": "ice_shard", "add": true, "amount": 28, "life": 0.48, "expl": 0.95,
				"align": true, "sphere": r * 0.22,
				"vmin": r * 2.2, "vmax": r * 4.4, "damp": r * 6.5,
				"smin": 0.26, "smax": 0.56, "curve": _get_curve_burst(),
				"grad": _grad([0.0, 0.25, 0.72, 1.0], [
					Color(1.0, 1.0, 1.0, 1.0), Color(0.60, 0.94, 1.0, 0.95),
					Color(0.18, 0.62, 0.98, 0.65), Color(0.08, 0.30, 0.78, 0.0)]),
			})
			# Twinkling star frost glints across the AoE
			_add_emitter({
				"tex": "star_flare", "add": true, "amount": 22, "life": 0.68, "expl": 0.80,
				"sphere": r * 0.88, "vmin": 12.0, "vmax": 48.0, "damp": 55.0,
				"grav": Vector2(0.0, -16.0), "ang_vel": 140.0,
				"smin": 0.18, "smax": 0.44, "curve": _get_curve_linger(),
				"grad": _grad([0.0, 0.20, 0.75, 1.0], [
					Color(1.0, 1.0, 1.0, 0.0), Color(0.85, 0.98, 1.0, 1.0),
					Color(0.35, 0.85, 1.0, 0.75), Color(0.15, 0.55, 0.95, 0.0)]),
			})
			# Lingering sub-zero frost mist puffs
			_add_emitter({
				"tex": "smoke_puff", "add": false, "amount": 18, "life": 0.82, "expl": 0.88,
				"sphere": r * 0.55, "vmin": r * 0.45, "vmax": r * 1.15, "damp": r * 1.8,
				"grav": Vector2(0.0, -8.0), "ang_vel": 45.0,
				"smin": 0.45, "smax": 0.92, "curve": _get_curve_linger(),
				"grad": _grad([0.0, 0.18, 0.65, 1.0], [
					Color(0.82, 0.97, 1.0, 0.0), Color(0.72, 0.94, 1.0, 0.42),
					Color(0.38, 0.76, 0.95, 0.24), Color(0.22, 0.52, 0.82, 0.0)]),
			})
			_total_duration = 0.92

		"fire_vortex":
			# Solar Fireball Detonation (Arcane Bolt end_burst)
			_add_shader_burst(2, r * 1.32, 0.42,
				Color(1.0, 0.98, 0.85), Color(1.0, 0.58, 0.14), Color(0.92, 0.18, 0.05))
			_add_flash(r * 1.5, Color(1.0, 0.72, 0.28, 0.95), 0.13)
			# High-velocity molten fire sparks
			_add_emitter({
				"tex": "spark_streak", "add": true, "amount": 32, "life": 0.44, "expl": 0.96,
				"align": true, "sphere": r * 0.25,
				"vmin": r * 2.6, "vmax": r * 5.8, "damp": r * 8.0,
				"smin": 0.28, "smax": 0.62, "curve": _get_curve_burst(),
				"grad": _grad([0.0, 0.22, 0.68, 1.0], [
					Color(1.0, 0.98, 0.86, 1.0), Color(1.0, 0.68, 0.18, 0.96),
					Color(0.95, 0.24, 0.06, 0.68), Color(0.45, 0.05, 0.02, 0.0)]),
			})
			# Billowing flame-lit smoke clouds
			_add_emitter({
				"tex": "smoke_puff", "add": false, "amount": 16, "life": 0.72, "expl": 0.90,
				"sphere": r * 0.42, "vmin": r * 0.6, "vmax": r * 1.6, "damp": r * 2.4,
				"grav": Vector2(0.0, -22.0), "ang_vel": 65.0,
				"smin": 0.36, "smax": 0.78, "curve": _get_curve_linger(),
				"grad": _grad([0.0, 0.16, 0.52, 1.0], [
					Color(1.0, 0.65, 0.22, 0.0), Color(0.95, 0.42, 0.12, 0.48),
					Color(0.28, 0.18, 0.16, 0.30), Color(0.12, 0.10, 0.10, 0.0)]),
			})
			# Rising glowing embers
			_add_emitter({
				"tex": "soft_glow", "add": true, "amount": 18, "life": 0.78, "expl": 0.72,
				"sphere": r * 0.75, "vmin": 18.0, "vmax": 64.0, "damp": 55.0,
				"grav": Vector2(0.0, -36.0),
				"smin": 0.10, "smax": 0.24, "curve": _get_curve_linger(),
				"grad": _grad([0.0, 0.25, 0.75, 1.0], [
					Color(1.0, 0.95, 0.70, 1.0), Color(1.0, 0.55, 0.14, 0.95),
					Color(0.92, 0.20, 0.06, 0.60), Color(0.40, 0.06, 0.02, 0.0)]),
			})
			_total_duration = 0.88

		"whirlwind_spin":
			# Dual 360-degree razor steel-silver & fiery-amber blade vortex
			_add_shader_burst(3, r * 1.15, 0.38,
				Color(1.0, 0.99, 0.95), Color(0.86, 0.92, 1.0), Color(0.92, 0.46, 0.14))
			# Tangential blade sparks whipping around the spin
			_add_emitter({
				"tex": "spark_streak", "add": true, "amount": 32, "life": 0.38, "expl": 0.78,
				"align": true, "sphere": r * 0.78,
				"vmin": r * 1.6, "vmax": r * 3.4, "damp": r * 4.5,
				"smin": 0.24, "smax": 0.54, "curve": _get_curve_burst(),
				"grad": _grad([0.0, 0.25, 0.72, 1.0], [
					Color(1.0, 0.98, 0.88, 1.0), Color(1.0, 0.76, 0.34, 0.95),
					Color(0.92, 0.42, 0.14, 0.60), Color(0.55, 0.18, 0.06, 0.0)]),
			})
			# Kicked-up swirling ground dust clouds
			_add_emitter({
				"tex": "smoke_puff", "add": false, "amount": 16, "life": 0.62, "expl": 0.85,
				"sphere": r * 0.72, "vmin": r * 0.5, "vmax": r * 1.25, "damp": r * 2.2,
				"ang_vel": 95.0, "smin": 0.34, "smax": 0.68, "curve": _get_curve_linger(),
				"grad": _grad([0.0, 0.18, 0.65, 1.0], [
					Color(0.88, 0.82, 0.70, 0.0), Color(0.80, 0.74, 0.62, 0.36),
					Color(0.62, 0.56, 0.46, 0.20), Color(0.45, 0.40, 0.32, 0.0)]),
			})
			_total_duration = 0.72

		"shoulder_impact":
			# Heavy kinetic bash slam shockwave + sparks + impact dust
			_add_shader_burst(5, r * 1.35, 0.34,
				Color(1.0, 0.98, 0.88), Color(1.0, 0.76, 0.34), Color(0.88, 0.42, 0.12))
			_add_flash(r * 1.4, Color(1.0, 0.84, 0.45, 0.90), 0.11)
			_add_emitter({
				"tex": "spark_streak", "add": true, "amount": 26, "life": 0.36, "expl": 0.96,
				"align": true, "sphere": r * 0.25,
				"vmin": r * 2.8, "vmax": r * 6.0, "damp": r * 8.5,
				"smin": 0.28, "smax": 0.58, "curve": _get_curve_burst(),
				"grad": _grad([0.0, 0.25, 0.75, 1.0], [
					Color(1.0, 1.0, 0.90, 1.0), Color(1.0, 0.78, 0.32, 0.95),
					Color(0.90, 0.44, 0.12, 0.60), Color(0.50, 0.20, 0.06, 0.0)]),
			})
			_add_emitter({
				"tex": "smoke_puff", "add": false, "amount": 16, "life": 0.64, "expl": 0.92,
				"sphere": r * 0.35, "vmin": r * 0.9, "vmax": r * 2.2, "damp": r * 3.5,
				"ang_vel": 75.0, "smin": 0.38, "smax": 0.76, "curve": _get_curve_linger(),
				"grad": _grad([0.0, 0.16, 0.60, 1.0], [
					Color(0.88, 0.80, 0.66, 0.0), Color(0.82, 0.74, 0.58, 0.46),
					Color(0.58, 0.50, 0.38, 0.24), Color(0.38, 0.32, 0.25, 0.0)]),
			})
			_total_duration = 0.74

		"caltrop_burst":
			# Metallic spike scatter + crisp steel glint ring + dust
			_add_shader_burst(0, r * 1.12, 0.30,
				Color(1.0, 0.98, 0.90), Color(0.92, 0.86, 0.60), Color(0.62, 0.58, 0.45))
			# Spinning 3-prong metallic caltrops scattering & settling across the zone
			_add_emitter({
				"tex": "metal_spike", "add": false, "amount": 20, "life": 0.82, "expl": 0.95,
				"sphere": r * 0.22, "vmin": r * 1.5, "vmax": r * 3.2, "damp": r * 6.5,
				"ang_vel": 360.0, "smin": 0.42, "smax": 0.68, "curve": _get_curve_linger(),
				"grad": _grad([0.0, 0.12, 0.75, 1.0], [
					Color(1.0, 0.98, 0.88, 1.0), Color(0.86, 0.88, 0.92, 1.0),
					Color(0.72, 0.74, 0.78, 0.90), Color(0.55, 0.58, 0.62, 0.0)]),
			})
			# Crisp metallic flash glints
			_add_emitter({
				"tex": "spark_streak", "add": true, "amount": 18, "life": 0.32, "expl": 0.95,
				"align": true, "sphere": r * 0.45,
				"vmin": r * 1.8, "vmax": r * 3.8, "damp": r * 6.0,
				"smin": 0.22, "smax": 0.45, "curve": _get_curve_burst(),
				"grad": _grad([0.0, 0.35, 1.0], [
					Color(1.0, 1.0, 0.95, 1.0), Color(0.95, 0.88, 0.58, 0.85), Color(0.70, 0.62, 0.40, 0.0)]),
			})
			_add_emitter({
				"tex": "smoke_puff", "add": false, "amount": 10, "life": 0.55, "expl": 0.90,
				"sphere": r * 0.45, "vmin": 20.0, "vmax": 55.0, "damp": 70.0,
				"smin": 0.30, "smax": 0.55, "curve": _get_curve_linger(),
				"grad": _grad([0.0, 0.20, 0.70, 1.0], [
					Color(0.85, 0.80, 0.68, 0.0), Color(0.78, 0.72, 0.60, 0.34),
					Color(0.58, 0.52, 0.42, 0.16), Color(0.45, 0.40, 0.32, 0.0)]),
			})
			_total_duration = 0.90

		"smite_bolt":
			# Celestial Divine Pillar of Light descending from sky + golden shockwave + holy stars!
			_add_smite_pillar(maxf(r, 34.0), 0.44)
			_add_flash(maxf(r * 1.9, 64.0), Color(1.0, 0.96, 0.68, 0.95), 0.15)
			# Explosive golden lightning sparks at base
			_add_emitter({
				"tex": "spark_streak", "add": true, "amount": 28, "life": 0.42, "expl": 0.96,
				"align": true, "sphere": 10.0,
				"vmin": 95.0, "vmax": 230.0, "damp": 320.0,
				"smin": 0.28, "smax": 0.60, "curve": _get_curve_burst(),
				"grad": _grad([0.0, 0.25, 0.70, 1.0], [
					Color(1.0, 1.0, 0.96, 1.0), Color(1.0, 0.90, 0.45, 0.96),
					Color(1.0, 0.66, 0.16, 0.65), Color(0.80, 0.38, 0.05, 0.0)]),
			})
			# Rising divine star glints floating skyward
			_add_emitter({
				"tex": "star_flare", "add": true, "amount": 14, "life": 0.72, "expl": 0.75,
				"sphere": 22.0, "vmin": 14.0, "vmax": 48.0, "damp": 35.0,
				"grav": Vector2(0.0, -58.0), "ang_vel": 110.0,
				"smin": 0.20, "smax": 0.48, "curve": _get_curve_linger(),
				"grad": _grad([0.0, 0.20, 0.75, 1.0], [
					Color(1.0, 1.0, 0.95, 0.0), Color(1.0, 0.97, 0.78, 1.0),
					Color(1.0, 0.82, 0.36, 0.75), Color(0.95, 0.55, 0.12, 0.0)]),
			})
			_total_duration = 0.82

		"bolt_plain_hit":
			# Crisp electric azure-sapphire arcane impact burst (mage basic attack!)
			var mid := Color(0.32, 0.84, 1.0)
			var outer := Color(0.10, 0.42, 0.96)
			_add_shader_burst(0, maxf(r, 24.0), 0.24, Color(0.96, 0.99, 1.0), mid, outer)
			_add_flash(maxf(r * 1.4, 34.0), Color(0.55, 0.90, 1.0, 0.90), 0.10)
			_add_emitter({
				"tex": "spark_streak", "add": true, "amount": 14, "life": 0.28, "expl": 0.96,
				"align": true, "sphere": 4.0,
				"vmin": 65.0, "vmax": 165.0, "damp": 280.0,
				"smin": 0.20, "smax": 0.42, "curve": _get_curve_burst(),
				"grad": _grad([0.0, 0.30, 0.75, 1.0], [
					Color(1.0, 1.0, 1.0, 1.0), Color(0.45, 0.88, 1.0, 0.95),
					Color(0.14, 0.48, 0.98, 0.60), Color(0.06, 0.20, 0.70, 0.0)]),
			})
			_add_emitter({
				"tex": "star_flare", "add": true, "amount": 7, "life": 0.42, "expl": 0.85,
				"sphere": 10.0, "vmin": 18.0, "vmax": 56.0, "damp": 80.0,
				"ang_vel": 160.0, "smin": 0.16, "smax": 0.34, "curve": _get_curve_linger(),
				"grad": _grad([0.0, 0.25, 0.78, 1.0], [
					Color(1.0, 1.0, 1.0, 1.0), Color(0.60, 0.92, 1.0, 0.95),
					Color(0.22, 0.64, 1.0, 0.55), Color(0.10, 0.30, 0.85, 0.0)]),
			})
			_total_duration = 0.50

		"bolt_charged_hit":
			# Dramatic amethyst-violet arcane star impact (mage charged attack!)
			var base_c := _tint if _tint != Color.WHITE else Color(0.74, 0.42, 1.0)
			var mid := base_c.lerp(Color(0.82, 0.55, 1.0), 0.35)
			var outer := base_c.lerp(Color(0.38, 0.14, 0.88), 0.50)
			_add_shader_burst(0, maxf(r, 38.0), 0.32, Color(1.0, 0.96, 1.0), mid, outer)
			_add_flash(maxf(r * 1.6, 52.0), Color(mid.r, mid.g, mid.b, 0.95), 0.13)
			_add_emitter({
				"tex": "spark_streak", "add": true, "amount": 24, "life": 0.38, "expl": 0.96,
				"align": true, "sphere": 6.0,
				"vmin": 95.0, "vmax": 235.0, "damp": 360.0,
				"smin": 0.24, "smax": 0.54, "curve": _get_curve_burst(),
				"grad": _grad([0.0, 0.25, 0.72, 1.0], [
					Color(1.0, 0.98, 1.0, 1.0), Color(mid.r, mid.g, mid.b, 0.98),
					Color(outer.r, outer.g, outer.b, 0.68), Color(0.22, 0.06, 0.55, 0.0)]),
			})
			_add_emitter({
				"tex": "star_flare", "add": true, "amount": 12, "life": 0.56, "expl": 0.82,
				"sphere": 16.0, "vmin": 22.0, "vmax": 78.0, "damp": 90.0,
				"ang_vel": 180.0, "smin": 0.20, "smax": 0.46, "curve": _get_curve_linger(),
				"grad": _grad([0.0, 0.22, 0.75, 1.0], [
					Color(1.0, 0.98, 1.0, 1.0), Color(0.92, 0.72, 1.0, 0.96),
					Color(mid.r, mid.g, mid.b, 0.62), Color(outer.r, outer.g, outer.b, 0.0)]),
			})
			_total_duration = 0.64

		"bolt_arcane_hit":
			# Fiery pierce splash when Arcane Bolt punches through a target
			_add_shader_burst(0, maxf(r, 28.0), 0.24,
				Color(1.0, 0.98, 0.85), Color(1.0, 0.62, 0.16), Color(0.92, 0.22, 0.06))
			_add_flash(maxf(r * 1.4, 38.0), Color(1.0, 0.74, 0.28, 0.90), 0.10)
			_add_emitter({
				"tex": "spark_streak", "add": true, "amount": 18, "life": 0.30, "expl": 0.96,
				"align": true, "sphere": 5.0,
				"vmin": 80.0, "vmax": 190.0, "damp": 300.0,
				"smin": 0.22, "smax": 0.46, "curve": _get_curve_burst(),
				"grad": _grad([0.0, 0.28, 0.75, 1.0], [
					Color(1.0, 0.98, 0.86, 1.0), Color(1.0, 0.64, 0.16, 0.96),
					Color(0.92, 0.20, 0.05, 0.62), Color(0.40, 0.06, 0.02, 0.0)]),
			})
			_total_duration = 0.40

		"arrow_hit":
			# Clean physical arrow impact glint + tiny dust pop
			_add_shader_burst(0, 16.0, 0.18,
				Color(1.0, 1.0, 0.94), Color(0.95, 0.88, 0.68), Color(0.75, 0.66, 0.48))
			_add_emitter({
				"tex": "spark_streak", "add": true, "amount": 10, "life": 0.22, "expl": 0.96,
				"align": true, "sphere": 3.0,
				"vmin": 60.0, "vmax": 140.0, "damp": 260.0,
				"smin": 0.16, "smax": 0.32, "curve": _get_curve_burst(),
				"grad": _grad([0.0, 0.40, 1.0], [
					Color(1.0, 1.0, 0.92, 1.0), Color(0.98, 0.86, 0.56, 0.85), Color(0.70, 0.55, 0.30, 0.0)]),
			})
			_total_duration = 0.30

		"cast_muzzle":
			# Snappy magical cast muzzle flare at staff tip when launching bolts
			var mc := _tint if _tint != Color.WHITE else Color(0.45, 0.88, 1.0)
			_add_flash(maxf(r, 26.0), Color(mc.r, mc.g, mc.b, 0.85), 0.13)
			_add_emitter({
				"tex": "star_flare", "add": true, "amount": 6, "life": 0.24, "expl": 0.95,
				"sphere": 5.0, "vmin": 24.0, "vmax": 72.0, "damp": 140.0,
				"ang_vel": 200.0, "smin": 0.14, "smax": 0.32, "curve": _get_curve_burst(),
				"grad": _grad([0.0, 0.35, 1.0], [
					Color(1.0, 1.0, 1.0, 1.0), Color(mc.r, mc.g, mc.b, 0.90), Color(mc.r, mc.g, mc.b, 0.0)]),
			})
			_total_duration = 0.32


# --------------------------------------------------------------- builders


func _add_shader_burst(mode: int, half_size: float, duration: float,
		core_col: Color, mid_col: Color, outer_col: Color) -> void:
	_shader_duration = duration
	_burst_mat = ShaderMaterial.new()
	_burst_mat.shader = BURST_SHADER
	_burst_mat.set_shader_parameter("u_mode", mode)
	_burst_mat.set_shader_parameter("u_progress", 0.0)
	_burst_mat.set_shader_parameter("u_core_color", Vector3(core_col.r, core_col.g, core_col.b))
	_burst_mat.set_shader_parameter("u_mid_color", Vector3(mid_col.r, mid_col.g, mid_col.b))
	_burst_mat.set_shader_parameter("u_outer_color", Vector3(outer_col.r, outer_col.g, outer_col.b))

	_burst_quad = ColorRect.new()
	_burst_quad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_burst_quad.color = Color.WHITE
	_burst_quad.position = Vector2(-half_size, -half_size)
	_burst_quad.size = Vector2(half_size * 2.0, half_size * 2.0)
	_burst_quad.material = _burst_mat
	add_child(_burst_quad)


func _add_smite_pillar(base_radius: float, duration: float) -> void:
	_shader_duration = duration
	_burst_mat = ShaderMaterial.new()
	_burst_mat.shader = BURST_SHADER
	_burst_mat.set_shader_parameter("u_mode", 4)
	_burst_mat.set_shader_parameter("u_progress", 0.0)
	_burst_mat.set_shader_parameter("u_core_color", Vector3(1.0, 1.0, 0.95))
	_burst_mat.set_shader_parameter("u_mid_color", Vector3(1.0, 0.88, 0.38))
	_burst_mat.set_shader_parameter("u_outer_color", Vector3(0.95, 0.56, 0.12))

	var w := base_radius * 3.4
	var h := 260.0
	_burst_quad = ColorRect.new()
	_burst_quad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_burst_quad.color = Color.WHITE
	# Impact point sits at UV = (0.5, 0.82), so shift top-left accordingly.
	_burst_quad.position = Vector2(-w * 0.5, -h * 0.82)
	_burst_quad.size = Vector2(w, h)
	_burst_quad.material = _burst_mat
	add_child(_burst_quad)


func _add_flash(radius_px: float, col: Color, life: float) -> void:
	var p := CPUParticles2D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = 1
	p.lifetime = life
	p.texture = VfxTextures.get_tex("soft_glow")
	p.material = _get_add_mat()
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = 0.0
	p.initial_velocity_max = 0.0
	var sc := (radius_px * 2.0) / 64.0
	p.scale_amount_min = sc
	p.scale_amount_max = sc
	p.scale_amount_curve = _get_curve_flash()
	p.color_ramp = _grad([0.0, 0.35, 1.0], [col, Color(col.r, col.g, col.b, col.a * 0.5), Color(col.r, col.g, col.b, 0.0)])
	p.emitting = true
	add_child(p)


func _add_emitter(cfg: Dictionary) -> void:
	var p := CPUParticles2D.new()
	p.one_shot = true
	p.explosiveness = float(cfg.get("expl", 0.92))
	p.amount = int(cfg.get("amount", 16))
	p.lifetime = float(cfg.get("life", 0.45))
	p.lifetime_randomness = 0.25
	p.texture = VfxTextures.get_tex(str(cfg.get("tex", "soft_glow")))
	if bool(cfg.get("add", true)):
		p.material = _get_add_mat()

	var sphere := float(cfg.get("sphere", 0.0))
	if sphere > 0.0:
		p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = sphere

	p.direction = Vector2.RIGHT
	p.spread = 180.0
	p.gravity = cfg.get("grav", Vector2.ZERO)
	p.initial_velocity_min = float(cfg.get("vmin", 40.0))
	p.initial_velocity_max = float(cfg.get("vmax", 120.0))
	var damp := float(cfg.get("damp", 0.0))
	if damp > 0.0:
		p.damping_min = damp * 0.75
		p.damping_max = damp * 1.25

	if bool(cfg.get("align", false)):
		p.particle_flag_align_y = true
	else:
		p.angle_min = -180.0
		p.angle_max = 180.0
		var av := float(cfg.get("ang_vel", 0.0))
		if av > 0.0:
			p.angular_velocity_min = -av
			p.angular_velocity_max = av

	p.scale_amount_min = float(cfg.get("smin", 0.25))
	p.scale_amount_max = float(cfg.get("smax", 0.55))
	if cfg.has("curve"):
		p.scale_amount_curve = cfg["curve"]
	if cfg.has("grad"):
		p.color_ramp = cfg["grad"]

	p.emitting = true
	add_child(p)


static func _get_add_mat() -> CanvasItemMaterial:
	if _add_mat == null:
		_add_mat = CanvasItemMaterial.new()
		_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return _add_mat


static func _get_curve_burst() -> Curve:
	if _curve_burst == null:
		_curve_burst = Curve.new()
		_curve_burst.add_point(Vector2(0.0, 0.35))
		_curve_burst.add_point(Vector2(0.14, 1.0))
		_curve_burst.add_point(Vector2(0.65, 0.55))
		_curve_burst.add_point(Vector2(1.0, 0.0))
	return _curve_burst


static func _get_curve_linger() -> Curve:
	if _curve_linger == null:
		_curve_linger = Curve.new()
		_curve_linger.add_point(Vector2(0.0, 0.30))
		_curve_linger.add_point(Vector2(0.22, 1.0))
		_curve_linger.add_point(Vector2(0.80, 0.85))
		_curve_linger.add_point(Vector2(1.0, 0.15))
	return _curve_linger


static func _get_curve_flash() -> Curve:
	if _curve_flash == null:
		_curve_flash = Curve.new()
		_curve_flash.add_point(Vector2(0.0, 1.0))
		_curve_flash.add_point(Vector2(0.45, 0.65))
		_curve_flash.add_point(Vector2(1.0, 0.0))
	return _curve_flash


static func _grad(offsets: Array, colors: Array) -> Gradient:
	var g := Gradient.new()
	var offs := PackedFloat32Array()
	var cols := PackedColorArray()
	for o in offsets:
		offs.append(float(o))
	for c in colors:
		cols.append(c as Color)
	g.offsets = offs
	g.colors = cols
	return g
