class_name CharacterVisual
extends Node2D
## The character's whole presentation layer, composed as an LPC paperdoll.
##
## It owns: which animation is playing, which frame it is on, which direction is
## shown, and the stack of layers that make up the character. It owns none of
## the simulation: it never reads input, never touches physics, never decides a
## direction. The owner (player.gd) tells it what the simulation already decided:
##
##     visual.set_direction(facing_dir)      # resolved by CharacterFacing
##     visual.play(&"attack", true, 0.36)    # 0.36s = the real gameplay window
##     visual.set_equipment("armor", "iron_armor")
##
## ONE AUTHORITATIVE CLOCK
## There is a single (animation, direction, frame) triple and every layer is
## written from it in the same pass, so a helmet can never lag a frame behind
## the head wearing it.
##
## LAYERS ARE DYNAMIC
## Unlike a fixed body/armour/weapon stack, LPC pieces declare their own zPos,
## and one piece can contribute several layers at different depths (a sword
## draws partly behind the body and partly in front of it). So the stack is
## rebuilt per animation from the data and sorted by zPos; the sprite nodes are
## just a pool. Nothing here hardcodes a draw order.
##
## The frame NEVER drives gameplay. Damage, hitbox windows and i-frames are
## time-based in player.gd and know nothing about this node — see
## docs/ARQUITECTURA.md.

## Sprite pool size. LPC's heaviest combination (full armour plus a weapon that
## splits front/back) sits well under this.
const MAX_LAYERS := 24

## Drawn above every composed layer and never touched by composition: hit flash,
## buffs, poison, selection rings, auras.
const EFFECTS_Z := 1000

const SKIN_SHADER := preload("res://assets/shaders/lpc_skin.gdshader")

## Maps non-human LPC head pieces to matching body skin palettes [dark, mid, light, tint_head].
## Ensures picking Orc, Lizard, Minotaur, Skeleton, or Vampire recolors the whole
## body (arms, hands, neck, torso, legs) to match the race's head seamlessly.
const RACE_SKIN_PALETTES := {
	"head/Orc male": [Color(0.11, 0.28, 0.14), Color(0.20, 0.50, 0.24), Color(0.38, 0.72, 0.38), false],
	"head/Orc female": [Color(0.11, 0.28, 0.14), Color(0.20, 0.50, 0.24), Color(0.38, 0.72, 0.38), false],
	"head/Lizard male": [Color(0.10, 0.30, 0.13), Color(0.19, 0.58, 0.25), Color(0.40, 0.80, 0.38), false],
	"head/Lizard female": [Color(0.10, 0.30, 0.13), Color(0.19, 0.58, 0.25), Color(0.40, 0.80, 0.38), false],
	"head/Minotaur": [Color(0.28, 0.12, 0.10), Color(0.54, 0.25, 0.20), Color(0.76, 0.44, 0.34), false],
	"head/Minotaur female": [Color(0.28, 0.12, 0.10), Color(0.54, 0.25, 0.20), Color(0.76, 0.44, 0.34), false],
	"head/Skeleton": [Color(0.48, 0.46, 0.42), Color(0.78, 0.77, 0.68), Color(0.95, 0.94, 0.86), false],
	"head/Vampire": [Color(0.46, 0.44, 0.52), Color(0.76, 0.74, 0.82), Color(0.92, 0.90, 0.96), true],
}

static var _race_skin_mats: Dictionary = {}

## Equipment slots this character composes, matching Player.get_visual_loadout().
const SLOTS := ["armor", "legs", "feet", "arms", "gloves", "shoulders",
		"wrists", "helmet", "weapon", "secondary"]

signal animation_finished(anim: StringName)

## Per-animation FPS and end behaviour. Frame COUNTS come from the art itself.
@export var visual_set: CharacterVisualSet

## LPC piece keys that make up the naked character.
@export var body_type: String = "male"
@export var body_piece: String = "body/Body Color"
@export var head_piece: String = "head/Human Male"
@export var hair_piece: String = "hair/Spiked"
@export var eyebrows_piece: String = ""
@export var beard_piece: String = ""

## Shifts the art so the character's feet land where it actually stands. LPC
## frames put the feet near the bottom of the 64px box.
@export var feet_offset: Vector2 = Vector2(0, -8)

@export var autoplay: StringName = &"idle"
## LPC's idle sheet alternates 2 frames (a bobbing/breathing cycle). Keeping
## this false holds frame 0 cleanly when standing still, while still preserving
## the art's frame_count metadata for tools/tests.
@export var animate_idle: bool = false

var _sprites: Array[Sprite2D] = []
var _effects: Sprite2D = null
var _equipment: Dictionary = {}

var _dir: CharacterFacing.Direction = CharacterFacing.Direction.SOUTH
var _anim_id: StringName = &""
var _anim: CharacterAnimation = null
var _time: float = 0.0
var _frame: int = 0
var _frame_count: int = 1
var _speed_scale: float = 1.0
var _duration: float = 0.0
var _finished_emitted: bool = false
var _tint: Color = Color.WHITE
var _last_key: String = ""


func _ready() -> void:
	_build_pool()
	LpcLibrary.load_index()
	if visual_set == null:
		push_error("[CharacterVisual] no visual_set assigned on %s" % get_path())
		return
	play(autoplay, true)


func _process(delta: float) -> void:
	if _anim == null:
		return
	if _anim_id == &"idle" and not animate_idle:
		if _frame != 0:
			_frame = 0
		_refresh()
		return
	_time += delta * _speed_scale
	var count: int = maxi(1, _frame_count)
	var raw := int(_time * _anim.fps)
	var next := _frame
	match _anim.finish:
		CharacterAnimation.Finish.LOOP:
			if raw >= count and _anim.fps > 0.0:
				_time = fmod(_time, float(count) / _anim.fps)
				raw = int(_time * _anim.fps)
			next = raw % count
		CharacterAnimation.Finish.HOLD_LAST:
			next = mini(raw, count - 1)
			if raw >= count:
				_emit_finished_once()
		CharacterAnimation.Finish.RETURN_TO_IDLE:
			if raw >= count:
				_emit_finished_once()
				play(visual_set.fallback_animation, true)
				return
			next = raw
	if next != _frame:
		_frame = next
	_refresh()


# ---------------------------------------------------------------- public API


## Set the logical direction. Resolved by gameplay (CharacterFacing) and handed
## down — this node never derives it from a vector, so the sprite and the
## simulation can never disagree about which way the character faces.
func set_direction(d: CharacterFacing.Direction) -> void:
	if d == _dir:
		return
	_dir = d
	_invalidate()


func get_direction() -> CharacterFacing.Direction:
	return _dir


## Play an animation.
## restart  - force it back to frame 0 even if it is already playing.
## duration - the real gameplay window in seconds this has to fit into (attack
##            window, dodge duration...). Playback speed is scaled to match.
##            0 keeps the authored FPS.
func play(anim_id: StringName, restart: bool = false, duration: float = 0.0) -> void:
	if visual_set == null:
		return
	var anim := visual_set.resolve_animation(anim_id)
	if anim == null:
		push_error("[CharacterVisual] unknown animation '%s' and no fallback" % anim_id)
		return
	if anim.id == _anim_id and not restart:
		_duration = duration
		_sync_timeline()
		return
	_anim_id = anim.id
	_anim = anim
	_duration = duration
	_time = 0.0
	_frame = 0
	_finished_emitted = false
	_sync_timeline()
	_invalidate()


func get_animation_id() -> StringName:
	return _anim_id


func get_frame() -> int:
	return _frame


func get_frame_count() -> int:
	return _frame_count


## Jump to a specific frame and hold it. For tools and paused inspection.
func seek_frame(index: int) -> void:
	if _anim == null:
		return
	_frame = clampi(index, 0, _frame_count - 1)
	_time = float(_frame) / maxf(_anim.fps, 0.001)
	_invalidate()


## Show a piece of equipment in a slot, or clear it with "".
## visual_state is the item key from ItemDB; LpcEquipment maps it to an LPC
## piece. An item with no mapping simply draws nothing.
func set_equipment(slot: String, visual_state: String) -> void:
	var piece_key := LpcEquipment.piece_for(slot, visual_state)
	if str(_equipment.get(slot, "")) == piece_key:
		return
	_equipment[slot] = piece_key
	_invalidate()


func get_equipment_piece(slot: String) -> String:
	return str(_equipment.get(slot, ""))


## Swap the naked character underneath the gear (character creator, races, gender...).
func set_appearance(body: String, head: String, hair: String, p_body_type: String = "",
		p_eyebrows: String = "", p_beard: String = "") -> void:
	body_piece = body
	head_piece = head
	hair_piece = hair
	if p_body_type != "":
		body_type = p_body_type
	eyebrows_piece = p_eyebrows
	beard_piece = p_beard
	_sync_timeline()
	_invalidate()


## Tint the character. Deliberately does not touch the effects layer, whose own
## colours must survive.
func set_tint(c: Color) -> void:
	if c == _tint:
		return
	_tint = c
	for s in _sprites:
		s.modulate = c


## The Sprite2D other systems can hang status/aura visuals on.
func get_effects_layer() -> Sprite2D:
	return _effects


# ------------------------------------------------------------------ internal


func _build_pool() -> void:
	for i in MAX_LAYERS:
		var s := Sprite2D.new()
		s.name = "Layer%02d" % i
		s.centered = true
		s.offset = feet_offset
		s.visible = false
		add_child(s)
		_sprites.append(s)
	_effects = Sprite2D.new()
	_effects.name = "Effects"
	_effects.centered = true
	_effects.offset = feet_offset
	_effects.z_index = EFFECTS_Z
	_effects.visible = false
	add_child(_effects)


## Every piece that makes up the character right now. Order does not matter —
## the layers carry their own zPos.
##
## Hair is dropped while a helmet is on: LPC hair is drawn to sit on a bare
## head, so under a helm it pokes straight through the metal.
func _active_pieces() -> Array:
	var out: Array = [body_piece, head_piece]
	if eyebrows_piece != "" and not _helmet_hides_hair():
		out.append(eyebrows_piece)
	if beard_piece != "" and not _helmet_hides_hair():
		out.append(beard_piece)
	if hair_piece != "" and not _helmet_hides_hair():
		out.append(hair_piece)
	for slot in SLOTS:
		var key := str(_equipment.get(slot, ""))
		if key != "" and not LpcEquipment.is_hidden_on_body(key):
			out.append(key)
	return out


func _helmet_hides_hair() -> bool:
	return str(_equipment.get("helmet", "")) != ""


## The body defines the timeline; every other layer follows it.
func _sync_timeline() -> void:
	if _anim == null:
		return
	var count := LpcLibrary.frame_count(body_piece, _anim_id)
	_frame_count = maxi(1, count if count > 0 else _anim.frame_count)
	_speed_scale = 1.0
	if _duration > 0.0:
		var nominal := _anim.nominal_duration(_frame_count)
		if nominal > 0.0:
			_speed_scale = nominal / _duration
	if _frame >= _frame_count:
		_frame = _frame_count - 1


## Force the next _refresh() to redraw. Needed when something other than
## (animation, direction, frame) changed — swapping gear does not move the
## clock, so without this the new art would not appear until the next tick, and
## never at all while idle.
func _invalidate() -> void:
	_last_key = ""
	_refresh()


## Writes every layer from the single (animation, direction, frame) triple.
func _refresh() -> void:
	if _anim == null or _sprites.is_empty():
		return
	var key := "%s|%d|%d|%s|%s|%s|%s|%s|%d" % [_anim_id, _dir, _frame, body_type, head_piece, hair_piece, eyebrows_piece, beard_piece, _equipment.hash()]
	if key == _last_key:
		return
	_last_key = key

	var skin_mat := _skin_material_for(head_piece)
	var tint_head := RACE_SKIN_PALETTES.has(head_piece) and bool(RACE_SKIN_PALETTES[head_piece][3])

	var layers: Array = []
	for piece_key in _active_pieces():
		var pk := str(piece_key)
		var use_skin := (skin_mat != null) and (pk == body_piece or (tint_head and pk == head_piece))
		for layer in LpcLibrary.layers_for(pk, _anim_id, body_type):
			layers.append({"layer": layer, "skin": use_skin})
	layers.sort_custom(func(a, b): return int(a["layer"].get("z", 0)) < int(b["layer"].get("z", 0)))

	var used := 0
	for entry in layers:
		if used >= MAX_LAYERS:
			push_warning("[CharacterVisual] over %d layers; raise MAX_LAYERS" % MAX_LAYERS)
			break
		var layer: Dictionary = entry["layer"]
		var tex := LpcLibrary.frame_texture(layer, _dir, _frame)
		if tex == null:
			continue
		var s := _sprites[used]
		s.texture = tex
		s.z_index = int(layer.get("z", 0))
		s.modulate = _tint
		s.material = skin_mat if bool(entry["skin"]) else null
		s.visible = true
		used += 1
	for i in range(used, MAX_LAYERS):
		_sprites[i].texture = null
		_sprites[i].material = null
		_sprites[i].visible = false


static func _skin_material_for(p_head_piece: String) -> ShaderMaterial:
	if not RACE_SKIN_PALETTES.has(p_head_piece):
		return null
	if _race_skin_mats.has(p_head_piece):
		return _race_skin_mats[p_head_piece]
	var pal: Array = RACE_SKIN_PALETTES[p_head_piece]
	var c_dark: Color = pal[0]
	var c_mid: Color = pal[1]
	var c_light: Color = pal[2]
	var mat := ShaderMaterial.new()
	mat.shader = SKIN_SHADER
	mat.set_shader_parameter("u_dark_tone", Vector3(c_dark.r, c_dark.g, c_dark.b))
	mat.set_shader_parameter("u_mid_tone", Vector3(c_mid.r, c_mid.g, c_mid.b))
	mat.set_shader_parameter("u_light_tone", Vector3(c_light.r, c_light.g, c_light.b))
	mat.set_shader_parameter("u_strength", 1.0)
	_race_skin_mats[p_head_piece] = mat
	return mat


func _emit_finished_once() -> void:
	if _finished_emitted:
		return
	_finished_emitted = true
	animation_finished.emit(_anim_id)
