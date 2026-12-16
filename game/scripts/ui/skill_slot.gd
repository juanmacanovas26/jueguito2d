class_name SkillSlot
extends Control
## World-of-Warcraft-style HD action bar slot:
## - 3D sculpted bezel (or recessed empty socket when unassigned)
## - Top-right customizable keybind tag, bottom-left resource cost + OOM cue
## - Radial cooldown sweep + bold countdown + LoL cyan armed glow
## - Shift + Drag & Drop (and Shift + Click) to move/swap skills directly on bar
## - Quick Keybind hover highlight for instant hover+keypress binding

signal slot_clicked(skill_id: String)
signal slot_pressed(slot_index: int, skill_id: String, right_click: bool, shift_held: bool)
signal slot_dropped(from_slot_index: int, to_slot_index: int)
signal slot_hovered(bind_index: int, entered: bool)

const SIZE := 42
const COL_MANA := Color(0.42, 0.82, 1.0, 0.98)
const COL_STAMINA := Color(0.44, 0.94, 0.56, 0.98)
const COL_CANT_AFFORD := Color(1.0, 0.36, 0.34, 0.98)

static var _disc_tex: Texture2D = null

@onready var _bg: ColorRect = get_node_or_null("Bg")
@onready var _icon: TextureRect = $Icon
@onready var _cooldown: TextureProgressBar = $CooldownOverlay
@onready var _count: Label = $CountLabel
@onready var _key: Label = $KeyLabel
@onready var _border: Control = $Border
@onready var _cost_bg: ColorRect = get_node_or_null("CostBg")
@onready var _cost_label: Label = get_node_or_null("CostLabel")

var skill_id: String = ""
## Logical ability slot index (0..47 across pages).
var slot_index: int = -1
## Keybind slot index (0..23: 0..11 main bar, 12..23 upper bar).
var bind_index: int = -1

var _was_ready: bool = true
var _armed: bool = false
var _assign_highlight: bool = false
var _quick_bind_mode: bool = false
var _can_afford: bool = true
var _hovered: bool = false
var _mana_cost: float = 0.0
var _stamina_cost: float = 0.0
var _flash_tween: Tween = null
var _glow_tween: Tween = null


func _ready() -> void:
	pivot_offset = Vector2(float(SIZE) * 0.5, float(SIZE) * 0.5)
	if _cooldown:
		_cooldown.texture_progress = _get_disc_tex()
		_cooldown.max_value = 1.0
		_cooldown.step = 0.0
		_cooldown.fill_mode = TextureProgressBar.FILL_CLOCKWISE
		_cooldown.self_modulate = Color(0.02, 0.03, 0.05, 0.78)
	if _border:
		_border.draw.connect(_on_border_draw)
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and (mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT):
			var is_right: bool = (mb.button_index == MOUSE_BUTTON_RIGHT)
			var shift_held: bool = mb.shift_pressed
			if _quick_bind_mode:
				accept_event()
				return
			# When Shift+Left is held on an occupied slot, let Godot start a drag
			# smoothly if the player moves the mouse; clicking without dragging
			# still emits slot_pressed on mouse release below or via assign mode.
			if not is_right and shift_held and skill_id != "" and not _assign_highlight:
				return
			if _assign_highlight or skill_id != "":
				slot_pressed.emit(slot_index, skill_id, is_right, shift_held)
				if not is_right and skill_id != "" and not _assign_highlight and not shift_held:
					slot_clicked.emit(skill_id)
				accept_event()
		elif not mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and mb.shift_pressed:
			# Shift + quick click (without drag) picks up / drops the ability!
			if not _quick_bind_mode and (skill_id != "" or _assign_highlight):
				slot_pressed.emit(slot_index, skill_id, false, true)
				accept_event()


## World-of-Warcraft Shift + Left-Click Drag & Drop directly on the Action Bar!
func _get_drag_data(_at_position: Vector2) -> Variant:
	if skill_id == "" or _quick_bind_mode or not Input.is_key_pressed(KEY_SHIFT):
		return null
	var preview: Control = Control.new()
	var tex_rect: TextureRect = TextureRect.new()
	tex_rect.texture = SkillIcons.get_icon(skill_id)
	tex_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tex_rect.custom_minimum_size = Vector2(42.0, 42.0)
	tex_rect.size = Vector2(42.0, 42.0)
	tex_rect.position = Vector2(-21.0, -21.0)
	tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tex_rect.modulate = Color(1.0, 1.0, 1.0, 0.92)
	preview.add_child(tex_rect)
	set_drag_preview(preview)
	return {"type": "action_slot", "from_slot": slot_index, "skill_id": skill_id}


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	if typeof(data) != TYPE_DICTIONARY:
		return false
	var d: Dictionary = data as Dictionary
	return str(d.get("type", "")) == "action_slot" and int(d.get("from_slot", -1)) != slot_index


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	if typeof(data) != TYPE_DICTIONARY:
		return
	var d: Dictionary = data as Dictionary
	var from_idx: int = int(d.get("from_slot", -1))
	if from_idx >= 0 and slot_index >= 0 and from_idx != slot_index:
		slot_dropped.emit(from_idx, slot_index)


func set_assign_highlight(on: bool) -> void:
	if _assign_highlight == on:
		return
	_assign_highlight = on
	if _border:
		_border.queue_redraw()


func set_quick_bind_mode(on: bool) -> void:
	if _quick_bind_mode == on:
		return
	_quick_bind_mode = on
	if _border:
		_border.queue_redraw()


func set_key_label(key_label: String) -> void:
	if _key:
		_key.text = key_label
		_key.add_theme_color_override("font_color",
			Color(0.96, 0.90, 0.72, 0.96) if skill_id != "" else Color(0.62, 0.58, 0.50, 0.52))


func setup(id: String, key_label: String) -> void:
	skill_id = id
	set_key_label(key_label)

	if id == "":
		if _icon:
			_icon.texture = null
			_icon.visible = false
		if _bg:
			_bg.visible = false
		if _cooldown:
			_cooldown.value = 0.0
			_cooldown.visible = false
		if _count:
			_count.visible = false
		_mana_cost = 0.0
		_stamina_cost = 0.0
		_update_cost_badge(true)
		var bind_txt: String = key_label if key_label != "" else "Sin tecla"
		tooltip_text = "Ranura vacia [%s]\nShift + arrastrar desde otra ranura o asignar desde el Grimorio (K)" % bind_txt
		_was_ready = true
		_can_afford = true
		_set_armed(false)
		if _border:
			_border.queue_redraw()
		return

	if _bg:
		_bg.visible = true
	if _icon:
		_icon.visible = true
		_icon.texture = SkillIcons.get_icon(id)
		_icon.modulate = Color.WHITE
	if _cooldown:
		_cooldown.visible = true
		_cooldown.value = 0.0

	var def: Dictionary = SkillDB.get_skill(id)
	_mana_cost = float(def.get("mana_cost", 0.0))
	_stamina_cost = float(def.get("stamina_cost", 0.0))
	_update_cost_badge(true)

	var sname: String = str(def.get("name", id))
	var cd: float = float(def.get("cooldown", 0.0))
	var cost_txt: String = "Sin costo"
	if _mana_cost > 0.0 and _stamina_cost > 0.0:
		cost_txt = "%d MP / %d ST" % [int(round(_mana_cost)), int(round(_stamina_cost))]
	elif _mana_cost > 0.0:
		cost_txt = "%d Mana" % int(round(_mana_cost))
	elif _stamina_cost > 0.0:
		cost_txt = "%d Energia" % int(round(_stamina_cost))
	var key_disp: String = ("  [%s]" % key_label) if key_label != "" else ""
	tooltip_text = "%s%s\nEnfriamiento: %.1fs  |  Costo: %s\nShift + arrastrar para mover  |  Click derecho para quitar" % [sname, key_disp, cd, cost_txt]

	_was_ready = true
	_can_afford = true
	_set_armed(false)
	if _border:
		_border.queue_redraw()


func update(caster: SkillCaster, aimer: SkillAimer) -> void:
	if skill_id == "" or caster == null:
		return
	var def: Dictionary = SkillDB.get_skill(skill_id)
	var total: float = maxf(0.01, float(def.get("cooldown", 1.0)))
	var left: float = caster.cooldown_left(skill_id)
	if _cooldown:
		_cooldown.value = clampf(left / total, 0.0, 1.0)
	var show_count: bool = left > 0.3
	if _count:
		_count.visible = show_count
		if show_count:
			_count.text = str(ceili(left))

	var ready: bool = caster.is_ready(skill_id)
	if ready and not _was_ready:
		_flash_ready()
	_was_ready = ready

	var affordable: bool = true
	var owner_node: Node = caster.get_parent()
	if owner_node != null:
		if _mana_cost > 0.0 and "mana" in owner_node:
			if float(owner_node.get("mana")) < _mana_cost:
				affordable = false
		if _stamina_cost > 0.0 and "stamina" in owner_node:
			if float(owner_node.get("stamina")) < _stamina_cost:
				affordable = false
	if affordable != _can_afford:
		_can_afford = affordable
		_update_cost_badge(affordable)
		if _border:
			_border.queue_redraw()
	if _icon:
		if not affordable:
			_icon.modulate = Color(0.56, 0.50, 0.52, 0.85)
		elif not ready:
			_icon.modulate = Color(0.75, 0.78, 0.84, 0.95)
		else:
			_icon.modulate = Color.WHITE

	var armed: bool = aimer != null and aimer.is_aiming() and aimer.current_skill() == skill_id
	if armed != _armed:
		_set_armed(armed)


func _update_cost_badge(affordable: bool) -> void:
	if _cost_label == null or _cost_bg == null:
		return
	var has_cost: bool = skill_id != "" and (_mana_cost > 0.0 or _stamina_cost > 0.0)
	_cost_label.visible = has_cost
	_cost_bg.visible = has_cost
	if not has_cost:
		return
	var val: int = int(round(_mana_cost if _mana_cost > 0.0 else _stamina_cost))
	_cost_label.text = str(val)
	if not affordable:
		_cost_label.add_theme_color_override("font_color", COL_CANT_AFFORD)
	elif _mana_cost > 0.0:
		_cost_label.add_theme_color_override("font_color", COL_MANA)
	else:
		_cost_label.add_theme_color_override("font_color", COL_STAMINA)


func _on_mouse_entered() -> void:
	_hovered = true
	slot_hovered.emit(bind_index, true)
	if _border:
		_border.queue_redraw()


func _on_mouse_exited() -> void:
	_hovered = false
	slot_hovered.emit(bind_index, false)
	if _border:
		_border.queue_redraw()


func _set_armed(on: bool) -> void:
	_armed = on
	if _glow_tween:
		_glow_tween.kill()
		_glow_tween = null
	if _border == null:
		return
	if on:
		_glow_tween = create_tween().set_loops()
		_glow_tween.tween_property(_border, "modulate:a", 0.58, 0.45)
		_glow_tween.tween_property(_border, "modulate:a", 1.0, 0.45)
	else:
		_border.modulate.a = 1.0
	_border.queue_redraw()


func _flash_ready() -> void:
	if _flash_tween:
		_flash_tween.kill()
	scale = Vector2(1.16, 1.16)
	_flash_tween = create_tween()
	_flash_tween.tween_property(self, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK)


func _on_border_draw() -> void:
	var s: float = float(SIZE)
	var full: Rect2 = Rect2(0.0, 0.0, s, s)

	# Empty WoW action socket
	if skill_id == "":
		_border.draw_texture_rect(UiTheme.TEX_SLOT_EMPTY_HD, full, false)
		if _quick_bind_mode:
			var qcol: Color = Color(0.36, 0.90, 1.0, 0.95) if _hovered else Color(0.36, 0.84, 1.0, 0.42)
			if _hovered:
				_border.draw_rect(Rect2(1.0, 1.0, s - 2.0, s - 2.0), Color(0.30, 0.85, 1.0, 0.28), true)
			_border.draw_rect(Rect2(1.0, 1.0, s - 2.0, s - 2.0), qcol, false, 2.2 if _hovered else 1.4)
		elif _assign_highlight:
			_border.draw_rect(Rect2(1.0, 1.0, s - 2.0, s - 2.0), Color(0.98, 0.84, 0.40, 0.22), true)
			_border.draw_rect(Rect2(1.0, 1.0, s - 2.0, s - 2.0), Color(1.0, 0.88, 0.48, 0.95), false, 2.0)
		elif _hovered:
			_border.draw_rect(Rect2(1.0, 1.0, s - 2.0, s - 2.0), Color(0.86, 0.70, 0.36, 0.35), false, 1.5)
		return

	# HD sculpted metallic WoW action-slot bezel
	var tint: Color = Color.WHITE
	if not _can_afford:
		tint = Color(1.0, 0.55, 0.52, 1.0)
	elif _hovered or _assign_highlight:
		tint = Color(1.18, 1.12, 0.96, 1.0)
	_border.draw_texture_rect(UiTheme.TEX_SLOT_FRAME_HD, full, false, tint)

	if _quick_bind_mode:
		var qcol2: Color = Color(0.36, 0.92, 1.0, 0.98) if _hovered else Color(0.36, 0.84, 1.0, 0.48)
		if _hovered:
			_border.draw_rect(Rect2(1.0, 1.0, s - 2.0, s - 2.0), Color(0.30, 0.85, 1.0, 0.26), true)
		_border.draw_rect(Rect2(1.0, 1.0, s - 2.0, s - 2.0), qcol2, false, 2.2 if _hovered else 1.4)
		return

	if _assign_highlight:
		_border.draw_rect(Rect2(1.0, 1.0, s - 2.0, s - 2.0), Color(1.0, 0.86, 0.42, 0.95), false, 2.0)
		return

	if _armed:
		var ring: Color = SkillAimer.RETICLE_COLOR
		_border.draw_rect(full.grow(1.5), Color(ring.r, ring.g, ring.b, 0.24), true)
		_border.draw_rect(Rect2(1.0, 1.0, s - 2.0, s - 2.0), Color(ring.r, ring.g, ring.b, 0.98), false, 2.5)
		_border.draw_rect(Rect2(3.0, 3.0, s - 6.0, s - 6.0), Color(0.88, 0.98, 1.0, 0.72), false, 1.0)


static func _get_disc_tex() -> Texture2D:
	if _disc_tex:
		return _disc_tex
	var img: Image = Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var half: float = float(SIZE) * 0.5
	var r_sq: float = half * half
	for y in range(SIZE):
		for x in range(SIZE):
			var dx: float = float(x) + 0.5 - half
			var dy: float = float(y) + 0.5 - half
			if dx * dx + dy * dy <= r_sq:
				img.set_pixel(x, y, Color.WHITE)
	_disc_tex = ImageTexture.create_from_image(img)
	return _disc_tex
