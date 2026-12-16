class_name SkillTelegraph
extends Node2D
## The warning circle a ground AoE puts down before it lands.
##
## Purely presentation: it never decides who gets hit. SkillCaster resolves the
## hit on its own timer, so what you see and what lands agree, but the visual is
## not the authority (docs/ARQUITECTURA.md).
##
## Rendered via `lol_telegraph.gdshader` to match League of Legends ground
## telegraphs (dark outer contrast halo, frosted blast zone, smooth expanding
## countdown disc with luminous leading edge, and crisp detonation flash).

const TELEGRAPH_SHADER := preload("res://assets/shaders/lol_telegraph.gdshader")
const GLOW_PAD := 18.0

var _radius: float = 48.0
var _delay: float = 0.5
var _elapsed: float = 0.0
var _color: Color = Color(1.0, 0.45, 0.35, 0.35)
var _mat: ShaderMaterial = null


## Drops a telegraph into the world. Goes through Game.spawn per the contract.
static func spawn(pos: Vector2, radius: float, delay: float, color: Color) -> SkillTelegraph:
	var t := SkillTelegraph.new()
	t._radius = radius
	t._delay = maxf(delay, 0.01)
	t._color = color
	t.z_index = -3
	Game.spawn_node(t, pos, null)
	return t


func _ready() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = TELEGRAPH_SHADER
	_mat.set_shader_parameter("u_radius", _radius)
	_mat.set_shader_parameter("u_pad", GLOW_PAD)
	_mat.set_shader_parameter("u_color", Vector3(_color.r, _color.g, _color.b))
	_mat.set_shader_parameter("u_progress", 0.0)
	_mat.set_shader_parameter("u_linger", 0.0)

	var half_box := _radius + GLOW_PAD
	var quad := ColorRect.new()
	quad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	quad.color = Color.WHITE
	quad.position = Vector2(-half_box, -half_box)
	quad.size = Vector2(half_box * 2.0, half_box * 2.0)
	quad.material = _mat
	add_child(quad)


func _process(delta: float) -> void:
	_elapsed += delta
	if _mat != null:
		var prog := clampf(_elapsed / _delay, 0.0, 1.0)
		var linger := clampf((_elapsed - _delay) / 0.12, 0.0, 1.0) if _elapsed >= _delay else 0.0
		_mat.set_shader_parameter("u_progress", prog)
		_mat.set_shader_parameter("u_linger", linger)
	if _elapsed >= _delay + 0.12:
		queue_free()
