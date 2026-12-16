extends Node
## Single seam for save/load, same spirit as the Game autoload's spawn
## contract (see docs/ARQUITECTURA.md) — all persistence goes through here so
## the format only has to change in one place.
##
## Supports BOTH:
##   - Legacy / Modo Test single save (`user://savegame.json`, active_slot == -1)
##   - Production multi-slot character roster (`user://characters/slot_N.json`),
##     with UNLOCKED_SLOTS open and the rest locked for account expansion.

const TEST_SAVE_PATH := "user://savegame.json"
const CHAR_DIR := "user://characters"
const TOTAL_SLOTS := 6
const UNLOCKED_SLOTS := 3

## Not a const: the validate_save test suite points this at a throwaway file
## for the duration of its run, so it can exercise the real file I/O without
## ever touching (or clobbering) an actual player's save.
var save_path: String = TEST_SAVE_PATH

## Set before changing scene into a world zone; the zone reads and clears it.
var pending_load: bool = false

## Populated by Character Creator before entering the world for the first time.
var pending_new_character: Dictionary = {}

## -1 = Modo Test (legacy save_path); 0..TOTAL_SLOTS-1 = production character slot.
var active_slot: int = -1

## True when running in Modo Test; false for a production character slot.
var test_mode: bool = true


func has_save() -> bool:
	return FileAccess.file_exists(save_path)


func has_test_save() -> bool:
	return FileAccess.file_exists(TEST_SAVE_PATH)


func delete_save() -> void:
	if has_save():
		DirAccess.remove_absolute(save_path)


func is_slot_unlocked(slot_idx: int) -> bool:
	return slot_idx >= 0 and slot_idx < UNLOCKED_SLOTS


func slot_path(slot_idx: int) -> String:
	return "%s/slot_%d.json" % [CHAR_DIR, slot_idx]


func enter_test_mode(load_existing: bool) -> void:
	active_slot = -1
	test_mode = true
	save_path = TEST_SAVE_PATH
	pending_new_character = {}
	pending_load = load_existing


func select_slot_for_play(slot_idx: int) -> bool:
	if not is_slot_unlocked(slot_idx):
		return false
	var path := slot_path(slot_idx)
	if not FileAccess.file_exists(path):
		return false
	active_slot = slot_idx
	test_mode = false
	save_path = path
	pending_new_character = {}
	pending_load = true
	return true


func create_character_in_slot(slot_idx: int, profile: Dictionary) -> bool:
	if not is_slot_unlocked(slot_idx):
		return false
	DirAccess.make_dir_recursive_absolute(CHAR_DIR)
	var path := slot_path(slot_idx)
	var initial := {
		"name": str(profile.get("name", "Aventurero")),
		"body_type": str(profile.get("body_type", "male")),
		"head_piece": str(profile.get("head_piece", "head/Human Male")),
		"hair_piece": str(profile.get("hair_piece", "hair/Spiked")),
		"eyebrows_piece": str(profile.get("eyebrows_piece", "")),
		"beard_piece": str(profile.get("beard_piece", "")),
		"kit": int(profile.get("kit", 0)),
		"gold": 25,
		"skills": {},
		"equipped": profile.get("equipped", {}),
		"zone": "res://scenes/world/praderas_del_alba.tscn",
	}
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(initial))
	file.close()

	active_slot = slot_idx
	test_mode = false
	save_path = path
	pending_new_character = profile.duplicate(true)
	pending_load = false
	return true


func delete_character_slot(slot_idx: int) -> void:
	var path := slot_path(slot_idx)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	if active_slot == slot_idx:
		active_slot = -1
		save_path = TEST_SAVE_PATH


func list_character_slots() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in TOTAL_SLOTS:
		var unlocked := is_slot_unlocked(i)
		var path := slot_path(i)
		var data := _read_json(path) if unlocked and FileAccess.file_exists(path) else {}
		out.append({
			"index": i,
			"unlocked": unlocked,
			"occupied": not data.is_empty(),
			"data": data,
		})
	return out


## Pulls save data from the local player and the current zone and writes it
## to disk. Returns false if there is nothing to save yet (no zone loaded).
func save_game() -> bool:
	var player := Game.get_local_player()
	if player == null or not player.has_method("get_save_data"):
		return false
	var data: Dictionary = player.get_save_data()
	var world := Game.get_world()
	data["zone"] = world.scene_file_path if world else ""
	if save_path.begins_with(CHAR_DIR):
		DirAccess.make_dir_recursive_absolute(CHAR_DIR)
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data))
	file.close()
	return true


## Returns the saved data, or {} if there is no save or it can't be parsed.
func load_data() -> Dictionary:
	return _read_json(save_path)


func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var text := file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	return parsed if parsed is Dictionary else {}
