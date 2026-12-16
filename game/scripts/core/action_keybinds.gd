class_name ActionKeybinds
extends RefCounted
## Persistent World-of-Warcraft-style keybind configuration for all 24 visible
## Action Bar slots (0..11 Main Bar, 12..23 Upper Bar; Pages 2-3 reuse 0..11).
##
## Supports any key plus optional Shift / Ctrl / Alt modifiers, deduplicates
## conflicts automatically, syncs slots 0..3 with InputMap ("skill_1".."skill_4")
## so player.gd and SkillBar never disagree, and saves to user://keybinds.json.

const SAVE_PATH := "user://keybinds.json"
const SLOT_COUNT := 24

const MODIFIER_KEYS: Array[int] = [
	KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META, KEY_CAPSLOCK,
]

static var _loaded: bool = false
static var capturing: bool = false
static var _suppress_until_msec: int = 0
## int slot_idx (0..23) -> Dictionary { "keycode": int, "shift": bool, "ctrl": bool, "alt": bool }
static var _bindings: Dictionary = {}


static func mark_input_consumed() -> void:
	_suppress_until_msec = Time.get_ticks_msec() + 140


static func is_input_suppressed() -> bool:
	return capturing or Time.get_ticks_msec() < _suppress_until_msec


static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	_bindings = _default_bindings()
	_load_from_disk()
	_sync_core_input_map()


static func _default_bindings() -> Dictionary:
	var out: Dictionary = {}
	var main_keys: Array[int] = [
		KEY_Z, KEY_X, KEY_C, KEY_V,
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8,
	]
	for i in range(12):
		out[i] = {"keycode": main_keys[i], "shift": false, "ctrl": false, "alt": false}
	var upper_keys: Array[int] = [
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6,
		KEY_7, KEY_8, KEY_9, KEY_0, KEY_MINUS, KEY_EQUAL,
	]
	for i in range(12):
		out[12 + i] = {"keycode": upper_keys[i], "shift": true, "ctrl": false, "alt": false}
	return out


static func reset_defaults() -> void:
	_loaded = true
	_bindings = _default_bindings()
	_sync_core_input_map()
	save_to_disk()


static func is_modifier_only(keycode: int) -> bool:
	return MODIFIER_KEYS.has(keycode)


static func get_binding(slot_idx: int) -> Dictionary:
	ensure_loaded()
	if not _bindings.has(slot_idx):
		return {}
	return (_bindings[slot_idx] as Dictionary).duplicate()


static func set_binding(slot_idx: int, keycode: int, shift: bool, ctrl: bool, alt: bool) -> void:
	ensure_loaded()
	if slot_idx < 0 or slot_idx >= SLOT_COUNT:
		return
	if keycode == KEY_NONE or is_modifier_only(keycode):
		return
	# Clear any other slot currently using this exact key + modifier combo.
	for other_k: Variant in _bindings.keys():
		var oi: int = int(other_k)
		if oi == slot_idx:
			continue
		var ob: Dictionary = _bindings[oi] as Dictionary
		if _binding_equals(ob, keycode, shift, ctrl, alt):
			_bindings[oi] = {}
	_bindings[slot_idx] = {
		"keycode": keycode,
		"shift": shift,
		"ctrl": ctrl,
		"alt": alt,
	}
	_sync_core_input_map()
	save_to_disk()


static func clear_binding(slot_idx: int) -> void:
	ensure_loaded()
	if slot_idx < 0 or slot_idx >= SLOT_COUNT:
		return
	_bindings[slot_idx] = {}
	_sync_core_input_map()
	save_to_disk()


## Returns the bound slot_idx (0..23) matching `kev`, or -1 if none.
static func match_event(kev: InputEventKey, min_slot: int = 0) -> int:
	ensure_loaded()
	var kc: int = kev.physical_keycode if kev.physical_keycode != 0 else kev.keycode
	for i in range(min_slot, SLOT_COUNT):
		var b: Dictionary = _bindings.get(i, {}) as Dictionary
		if b.is_empty():
			continue
		if _binding_equals(b, kc, kev.shift_pressed, kev.ctrl_pressed, kev.alt_pressed):
			return i
	return -1


static func _binding_equals(b: Dictionary, keycode: int, shift: bool, ctrl: bool, alt: bool) -> bool:
	if b.is_empty():
		return false
	return (
		int(b.get("keycode", 0)) == keycode
		and bool(b.get("shift", false)) == shift
		and bool(b.get("ctrl", false)) == ctrl
		and bool(b.get("alt", false)) == alt
	)


## Compact WoW keycap text shown in the top-right corner of each SkillSlot
## (e.g. "Z", "1", "S1", "CQ", "AE", "CS2").
static func short_label(slot_idx: int) -> String:
	ensure_loaded()
	var b: Dictionary = _bindings.get(slot_idx, {}) as Dictionary
	if b.is_empty():
		return ""
	var prefix: String = ""
	if bool(b.get("ctrl", false)):
		prefix += "C"
	if bool(b.get("alt", false)):
		prefix += "A"
	if bool(b.get("shift", false)):
		prefix += "S"
	var kc: int = int(b.get("keycode", 0))
	return prefix + _short_key_name(kc)


## Full readable label for the Keybinds configuration window (e.g. "Shift + 1").
static func full_label(slot_idx: int) -> String:
	ensure_loaded()
	var b: Dictionary = _bindings.get(slot_idx, {}) as Dictionary
	if b.is_empty():
		return "Sin tecla"
	var parts: Array[String] = []
	if bool(b.get("ctrl", false)):
		parts.append("Ctrl")
	if bool(b.get("alt", false)):
		parts.append("Alt")
	if bool(b.get("shift", false)):
		parts.append("Shift")
	var kc: int = int(b.get("keycode", 0))
	parts.append(OS.get_keycode_string(kc as Key))
	return " + ".join(parts)


static func _short_key_name(kc: int) -> String:
	match kc:
		KEY_MINUS:
			return "-"
		KEY_EQUAL:
			return "="
		KEY_BRACKETLEFT:
			return "["
		KEY_BRACKETRIGHT:
			return "]"
		KEY_SPACE:
			return "SP"
		KEY_TAB:
			return "TB"
		KEY_QUOTELEFT:
			return "~"
	var txt: String = OS.get_keycode_string(kc as Key)
	if txt.length() > 3:
		return txt.substr(0, 3)
	return txt


## Keeps Godot's InputMap actions "skill_1".."skill_4" synced with slots 0..3
## so player.gd's _handle_skill_input() respects custom keybinds natively.
static func _sync_core_input_map() -> void:
	for i in range(4):
		var act: String = "skill_%d" % (i + 1)
		if not InputMap.has_action(act):
			continue
		var b: Dictionary = _bindings.get(i, {}) as Dictionary
		InputMap.action_erase_events(act)
		if b.is_empty():
			continue
		var ev: InputEventKey = InputEventKey.new()
		var kc: int = int(b.get("keycode", 0))
		ev.keycode = KEY_NONE
		ev.physical_keycode = kc as Key
		ev.shift_pressed = bool(b.get("shift", false))
		ev.ctrl_pressed = bool(b.get("ctrl", false))
		ev.alt_pressed = bool(b.get("alt", false))
		InputMap.action_add_event(act, ev)


static func save_to_disk() -> void:
	var payload: Dictionary = {}
	for i in range(SLOT_COUNT):
		var b: Dictionary = _bindings.get(i, {}) as Dictionary
		payload[str(i)] = b
	var f: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(payload, "\t"))
	f.close()


static func _load_from_disk() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var raw: String = f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var d: Dictionary = parsed as Dictionary
	for k: Variant in d.keys():
		var idx: int = int(str(k))
		if idx < 0 or idx >= SLOT_COUNT:
			continue
		var entry: Variant = d[k]
		if typeof(entry) == TYPE_DICTIONARY:
			var ed: Dictionary = entry as Dictionary
			if ed.is_empty():
				_bindings[idx] = {}
			else:
				_bindings[idx] = {
					"keycode": int(ed.get("keycode", 0)),
					"shift": bool(ed.get("shift", false)),
					"ctrl": bool(ed.get("ctrl", false)),
					"alt": bool(ed.get("alt", false)),
				}
