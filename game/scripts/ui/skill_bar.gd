extends Control
class_name SkillBar
## World-of-Warcraft-faithful 2x12 Multi-Row Action Bar + 3-Page Switcher
## (24 visible slots; 48 total capacity across Pages 1-3).
##
## Features:
## - Shift + Drag & Drop (or Shift + Click) directly on the bar to move/swap skills
## - 1-click skill assignment from the Grimorio (K)
## - Right-click any slot to unassign it
## - Fully customizable keybinds (single keys + Shift/Ctrl/Alt combos) via ActionKeybinds
## - Quick Keybind Mode: hover any slot on the bar and press any key/combo to bind it!
## - Keeps `_slots` strictly synced to occupied slots for validate_equipment.gd

signal assignment_changed
signal keybinds_changed

const SLOT_SCENE := preload("res://scenes/ui/skill_slot.tscn")
const SLOTS_PER_ROW := 12
const MAX_PAGES := 3

@onready var _upper_row: HBoxContainer = $BarsVBox/UpperRow
@onready var _row: HBoxContainer = $BarsVBox/MainWrap/SlotRow
@onready var _page_up_btn: Button = $BarsVBox/MainWrap/PagerCol/PageUpBtn
@onready var _page_label: Label = $BarsVBox/MainWrap/PagerCol/PageLabel
@onready var _page_down_btn: Button = $BarsVBox/MainWrap/PagerCol/PageDownBtn

var _player: Node = null
## Occupied slots in exact loadout order (checked by validate_equipment.gd).
var _slots: Array[SkillSlot] = []
var _main_slots: Array[SkillSlot] = []
var _upper_slots: Array[SkillSlot] = []
var _current_loadout: Array = []
var _last_bar_version: int = -1
var _page: int = 0

## Assignment / Shift-move state
var _assigning_skill_id: String = ""
var _moving_from_slot: int = -1

## Quick Keybind Mode (hover any slot + press key/combo to bind live!)
var _quick_bind_mode: bool = false
var _hovered_bind_idx: int = -1


func _ready() -> void:
	ActionKeybinds.ensure_loaded()
	_build_fixed_grid()
	if _page_up_btn:
		UiTheme.style_micro_button(_page_up_btn, false)
		_page_up_btn.pressed.connect(_change_page.bind(-1))
	if _page_down_btn:
		UiTheme.style_micro_button(_page_down_btn, false)
		_page_down_btn.pressed.connect(_change_page.bind(1))
	_update_page_label()


func _build_fixed_grid() -> void:
	for i in range(SLOTS_PER_ROW):
		var up_slot: SkillSlot = SLOT_SCENE.instantiate()
		_upper_row.add_child(up_slot)
		up_slot.slot_index = SLOTS_PER_ROW + i
		up_slot.bind_index = SLOTS_PER_ROW + i
		up_slot.setup("", ActionKeybinds.short_label(SLOTS_PER_ROW + i))
		up_slot.slot_pressed.connect(_on_slot_pressed)
		up_slot.slot_dropped.connect(_on_slot_dropped)
		up_slot.slot_hovered.connect(_on_slot_hovered)
		_upper_slots.append(up_slot)

	for i in range(SLOTS_PER_ROW):
		var main_slot: SkillSlot = SLOT_SCENE.instantiate()
		_row.add_child(main_slot)
		main_slot.slot_index = i
		main_slot.bind_index = i
		main_slot.setup("", ActionKeybinds.short_label(i))
		main_slot.slot_pressed.connect(_on_slot_pressed)
		main_slot.slot_dropped.connect(_on_slot_dropped)
		main_slot.slot_hovered.connect(_on_slot_hovered)
		_main_slots.append(main_slot)


func begin_assign_skill(skill_id: String) -> void:
	set_quick_bind_mode(false)
	_moving_from_slot = -1
	_assigning_skill_id = skill_id
	_set_all_assign_highlights(skill_id != "")
	assignment_changed.emit()


func cancel_assign_skill() -> void:
	if _assigning_skill_id == "" and _moving_from_slot < 0:
		return
	_assigning_skill_id = ""
	_moving_from_slot = -1
	_set_all_assign_highlights(false)
	assignment_changed.emit()


func is_assigning() -> bool:
	return _assigning_skill_id != ""


func assigning_skill_id() -> String:
	return _assigning_skill_id


func set_quick_bind_mode(on: bool) -> void:
	if _quick_bind_mode == on:
		return
	if on:
		cancel_assign_skill()
	_quick_bind_mode = on
	ActionKeybinds.capturing = on
	for slot: SkillSlot in _main_slots:
		slot.set_quick_bind_mode(on)
	for slot: SkillSlot in _upper_slots:
		slot.set_quick_bind_mode(on)
	keybinds_changed.emit()


func is_quick_bind_mode() -> bool:
	return _quick_bind_mode


func refresh_keybind_labels() -> void:
	for i in range(SLOTS_PER_ROW):
		_main_slots[i].set_key_label(ActionKeybinds.short_label(i))
		_upper_slots[i].set_key_label(ActionKeybinds.short_label(SLOTS_PER_ROW + i))
	# Rebuild tooltips cleanly too
	_apply_layout(_current_loadout)


func _set_all_assign_highlights(on: bool) -> void:
	for slot: SkillSlot in _main_slots:
		slot.set_assign_highlight(on)
	for slot: SkillSlot in _upper_slots:
		slot.set_assign_highlight(on)


func _on_slot_hovered(bind_idx: int, entered: bool) -> void:
	if entered:
		_hovered_bind_idx = bind_idx
	elif _hovered_bind_idx == bind_idx:
		_hovered_bind_idx = -1


func _process(_delta: float) -> void:
	var p: Node = _get_player()
	visible = p != null
	if p == null:
		return
	var loadout: Array = p.known_abilities
	var bar_ver: int = int(p.get("action_bar_version")) if "action_bar_version" in p else 0
	if loadout != _current_loadout or bar_ver != _last_bar_version:
		_last_bar_version = bar_ver
		_rebuild(loadout)
	for slot: SkillSlot in _main_slots:
		if slot.skill_id != "":
			slot.update(p.skills, p.aimer)
	for slot: SkillSlot in _upper_slots:
		if slot.skill_id != "":
			slot.update(p.skills, p.aimer)


func _input(event: InputEvent) -> void:
	# Quick Keybind Mode captures any key/combo while hovering a slot on the bar!
	if not _quick_bind_mode or not visible:
		return
	if not (event is InputEventKey):
		return
	var kev: InputEventKey = event as InputEventKey
	if not kev.pressed or kev.echo:
		return
	var kc: int = kev.physical_keycode if kev.physical_keycode != 0 else kev.keycode
	if kc == KEY_ESCAPE:
		set_quick_bind_mode(false)
		ActionKeybinds.mark_input_consumed()
		Game.toast("Modo rapido de atajos finalizado")
		get_viewport().set_input_as_handled()
		return
	if _hovered_bind_idx < 0:
		return
	if ActionKeybinds.is_modifier_only(kc):
		return
	if kc == KEY_BACKSPACE or kc == KEY_DELETE:
		ActionKeybinds.clear_binding(_hovered_bind_idx)
		ActionKeybinds.mark_input_consumed()
		refresh_keybind_labels()
		Game.toast("Ranura %d: sin tecla" % (_hovered_bind_idx + 1))
		keybinds_changed.emit()
		get_viewport().set_input_as_handled()
		return
	ActionKeybinds.set_binding(_hovered_bind_idx, kc, kev.shift_pressed, kev.ctrl_pressed, kev.alt_pressed)
	ActionKeybinds.mark_input_consumed()
	refresh_keybind_labels()
	Game.toast("Ranura %d -> [%s]" % [_hovered_bind_idx + 1, ActionKeybinds.full_label(_hovered_bind_idx)])
	keybinds_changed.emit()
	get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if Game.build_mode or not visible or _quick_bind_mode:
		return
	if not (event is InputEventKey):
		return
	var kev: InputEventKey = event as InputEventKey
	if not kev.pressed or kev.echo:
		return
	if kev.keycode == KEY_ESCAPE and is_assigning():
		cancel_assign_skill()
		return
	if is_assigning():
		return

	# Slots 0..3 are fired by player.gd via synced InputMap ("skill_1".."skill_4")
	# across all 3 pages; SkillBar triggers slots 4..23 directly!
	var matched: int = ActionKeybinds.match_event(kev, 4)
	if matched < 0:
		return
	var target_slot: SkillSlot = _main_slots[matched] if matched < SLOTS_PER_ROW else _upper_slots[matched - SLOTS_PER_ROW]
	if target_slot != null and target_slot.skill_id != "":
		_trigger_skill(target_slot.skill_id)
		get_viewport().set_input_as_handled()


func _on_slot_dropped(from_slot_idx: int, to_slot_idx: int) -> void:
	var p: Node = _get_player()
	if p == null or Game.build_mode:
		return
	if p.has_method("swap_or_move_action_slot") and bool(p.call("swap_or_move_action_slot", from_slot_idx, to_slot_idx)):
		_last_bar_version = -1
		assignment_changed.emit()


func _on_slot_pressed(slot_idx: int, skill_id: String, right_click: bool, shift_held: bool) -> void:
	var p: Node = _get_player()
	if p == null or Game.build_mode or _quick_bind_mode:
		return

	# 1. Active assignment or Shift-move mode: click destination slot to place/swap!
	if is_assigning():
		if right_click:
			cancel_assign_skill()
			return
		if _moving_from_slot >= 0 and p.has_method("swap_or_move_action_slot"):
			if bool(p.call("swap_or_move_action_slot", _moving_from_slot, slot_idx)):
				var sname_m: String = str(SkillDB.get_skill(_assigning_skill_id).get("name", _assigning_skill_id))
				Game.toast("%s movida a [%s]" % [sname_m, label_for_slot(slot_idx)])
		elif p.has_method("assign_action_slot") and bool(p.call("assign_action_slot", slot_idx, _assigning_skill_id)):
			var sname: String = str(SkillDB.get_skill(_assigning_skill_id).get("name", _assigning_skill_id))
			Game.toast("%s colocada en [%s]" % [sname, label_for_slot(slot_idx)])
		cancel_assign_skill()
		_last_bar_version = -1
		return

	# 2. Shift + Left-Click on an occupied slot picks it up to move/swap (WoW style!)
	if shift_held and not right_click and skill_id != "":
		_moving_from_slot = slot_idx
		_assigning_skill_id = skill_id
		_set_all_assign_highlights(true)
		var sname_s: String = str(SkillDB.get_skill(skill_id).get("name", skill_id))
		Game.toast("Moviendo %s — elegi ranura destino (o ESC)" % sname_s)
		assignment_changed.emit()
		return

	# 3. Right-click on an occupied slot clears that slot
	if right_click:
		if skill_id != "" and p.has_method("clear_action_slot"):
			p.call("clear_action_slot", slot_idx)
			_last_bar_version = -1
			assignment_changed.emit()
		return

	# 4. Normal left-click arms/toggles the skill
	if skill_id != "":
		_trigger_skill(skill_id)


func _trigger_skill(skill_id: String) -> void:
	if skill_id == "" or Game.build_mode:
		return
	var p: Node = _get_player()
	if p == null:
		return
	var aimer: SkillAimer = p.get("aimer") as SkillAimer
	var caster: SkillCaster = p.get("skills") as SkillCaster
	if aimer == null or caster == null:
		return
	if aimer.is_aiming() and aimer.current_skill() == skill_id:
		aimer.cancel()
		return
	if not caster.is_ready(skill_id):
		return
	aimer.arm(skill_id)


func _change_page(delta_page: int) -> void:
	_page = posmod(_page + delta_page, MAX_PAGES)
	var p: Node = _get_player()
	if p != null:
		p.set_meta("action_bar_page", _page)
	_update_page_label()
	_apply_layout(_current_loadout)


func _update_page_label() -> void:
	if _page_label:
		_page_label.text = str(_page + 1)


func _get_player() -> Node:
	if _player and is_instance_valid(_player):
		return _player
	_player = Game.get_local_player()
	return _player


func _rebuild(loadout: Array) -> void:
	_current_loadout = loadout.duplicate()
	_apply_layout(_current_loadout)


func _apply_layout(loadout: Array) -> void:
	_slots.clear()
	var p: Node = _get_player()
	var has_custom: bool = p != null and p.has_method("get_action_slot")

	var main_offset: int = 0 if _page == 0 else (24 + (_page - 1) * SLOTS_PER_ROW)
	for i in range(SLOTS_PER_ROW):
		var slot_idx: int = main_offset + i
		var sid: String = ""
		if has_custom:
			sid = str(p.call("get_action_slot", slot_idx))
		elif slot_idx < loadout.size():
			sid = str(loadout[slot_idx])
		_main_slots[i].slot_index = slot_idx
		_main_slots[i].bind_index = i
		_main_slots[i].setup(sid, ActionKeybinds.short_label(i))
		_main_slots[i].set_assign_highlight(is_assigning())
		_main_slots[i].set_quick_bind_mode(_quick_bind_mode)
		if sid != "":
			_slots.append(_main_slots[i])

	for i in range(SLOTS_PER_ROW):
		var slot_idx: int = SLOTS_PER_ROW + i
		var sid: String = ""
		if has_custom:
			sid = str(p.call("get_action_slot", slot_idx))
		elif slot_idx < loadout.size():
			sid = str(loadout[slot_idx])
		_upper_slots[i].slot_index = slot_idx
		_upper_slots[i].bind_index = SLOTS_PER_ROW + i
		_upper_slots[i].setup(sid, ActionKeybinds.short_label(SLOTS_PER_ROW + i))
		_upper_slots[i].set_assign_highlight(is_assigning())
		_upper_slots[i].set_quick_bind_mode(_quick_bind_mode)
		if sid != "":
			_slots.append(_upper_slots[i])


static func label_for_slot(slot_idx: int) -> String:
	if slot_idx < 0:
		return ""
	if slot_idx < SLOTS_PER_ROW:
		var lbl: String = ActionKeybinds.short_label(slot_idx)
		return lbl if lbl != "" else ("R%d" % (slot_idx + 1))
	if slot_idx < SLOTS_PER_ROW * 2:
		var lbl2: String = ActionKeybinds.short_label(slot_idx)
		return lbl2 if lbl2 != "" else ("R%d" % (slot_idx + 1))
	var page_num: int = 2 + (slot_idx - 24) / SLOTS_PER_ROW
	var col_idx: int = (slot_idx - 24) % SLOTS_PER_ROW
	var base_lbl: String = ActionKeybinds.short_label(col_idx)
	return "P%d-%s" % [page_num, base_lbl if base_lbl != "" else str(col_idx + 1)]
