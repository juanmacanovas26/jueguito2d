extends Node
## Headless coverage for the character level (LevelDB + Skills' level state):
## the XP table, HP per level, which activities give XP and how much, the
## daily variety bonus, AFK auto-farm, level-up signals and the cap, save
## round trip and the migration from the old Vitality skill, and the player
## wiring (max HP, full heal on level up, auto-farm through a real vein).
##
##   Godot_v4.7.1-stable_win64_console.exe --headless --path game \
##       res://tools/validate_level.tscn
##
## Exits 0 when everything passes, 1 otherwise.

const PLAYER_SCENE := "res://scenes/player/player.tscn"
const RESOURCE_NODE_SCENE := "res://scenes/world/resource_node.tscn"
const MIN_CHECKS := 65

var _failures: Array = []
var _checks := 0
var _sections := 0
## Skills nodes made by the pure checks, freed at the end.
var _made: Array[Node] = []


func _ready() -> void:
	print("== validate_level ==")
	_check_table()
	_check_activities()
	_check_gain_gives_xp()
	_check_daily_bonus()
	_check_level_up_and_cap()
	_check_save_and_migration()
	await _check_player()
	await _check_auto_farm()
	for n in _made:
		n.free()

	if _checks < MIN_CHECKS:
		_fail("only %d checks ran but at least %d are expected — a section aborted early" % [_checks, MIN_CHECKS])
	print("\n-- %d checks, %d failures --" % [_checks, _failures.size()])
	for f in _failures:
		print("FAIL: " + f)
	print("RESULT: " + ("PASS" if _failures.is_empty() else "FAIL"))
	get_tree().quit(0 if _failures.is_empty() else 1)


func _ok(label: String) -> void:
	_checks += 1
	print("  ok   " + label)


func _fail(label: String) -> void:
	_checks += 1
	_failures.append(label)
	print("  FAIL " + label)


func _expect(cond: bool, label: String) -> void:
	if cond:
		_ok(label)
	else:
		_fail(label)


func _section(name: String) -> void:
	_sections += 1
	print("\n[%d] %s" % [_sections, name])


func _skills() -> Skills:
	var s := Skills.new()
	s.day_override = 100
	_made.append(s)
	return s


# ------------------------------------------------------------------ checks


func _check_table() -> void:
	_section("XP table and HP per level (LevelDB)")
	_expect(LevelDB.MAX_LEVEL == 50, "the first level cap is 50")
	_expect(LevelDB.XP_TO_NEXT.size() == LevelDB.MAX_LEVEL - 1,
		"one XP row per level step (%d rows)" % LevelDB.XP_TO_NEXT.size())
	var rising := true
	for i in range(1, LevelDB.XP_TO_NEXT.size()):
		if LevelDB.XP_TO_NEXT[i] <= LevelDB.XP_TO_NEXT[i - 1]:
			rising = false
	_expect(LevelDB.XP_TO_NEXT[0] > 0 and rising, "every level costs more XP than the one before")
	_expect(LevelDB.total_xp_for(1) == 0, "level 1 needs no XP")
	_expect(LevelDB.total_xp_for(3) == LevelDB.XP_TO_NEXT[0] + LevelDB.XP_TO_NEXT[1], "total_xp_for() adds the rows")
	_expect(LevelDB.level_for_xp(0.0) == 1, "0 XP is level 1")
	_expect(LevelDB.level_for_xp(LevelDB.XP_TO_NEXT[0] - 0.01) == 1, "one XP short stays at level 1")
	_expect(LevelDB.level_for_xp(LevelDB.XP_TO_NEXT[0]) == 2, "exactly the row reaches level 2")
	_expect(LevelDB.level_for_xp(LevelDB.max_xp()) == LevelDB.MAX_LEVEL, "max_xp() is the cap")
	_expect(LevelDB.level_for_xp(LevelDB.max_xp() * 10.0) == LevelDB.MAX_LEVEL, "more XP never passes the cap")
	_expect(LevelDB.xp_to_next(LevelDB.MAX_LEVEL) == 0, "the cap needs no more XP")
	_expect(is_equal_approx(LevelDB.hp_for(1), 100.0), "level 1 has 100 HP")
	_expect(is_equal_approx(LevelDB.hp_for(50), 296.0), "level 50 has 296 HP (moderate: about 3x)")
	_expect(LevelDB.hp_for(LevelDB.MAX_LEVEL) < LevelDB.hp_for(1) * 3.5,
		"the cap keeps HP within 3.5x of level 1, so skills still decide fights")

	# Pacing at the calibration estimate (~50 XP per minute of active play):
	# first levels in minutes, the cap in the low hundreds of hours.
	var minutes_to := func(level: int) -> float: return LevelDB.total_xp_for(level) / 50.0
	_expect(minutes_to.call(2) <= 2.0, "level 2 in under 2 minutes (%.1f)" % minutes_to.call(2))
	_expect(minutes_to.call(5) <= 20.0, "level 5 in under 20 minutes (%.1f)" % minutes_to.call(5))
	var hours_cap: float = minutes_to.call(LevelDB.MAX_LEVEL) / 60.0
	_expect(hours_cap >= 100.0 and hours_cap <= 300.0, "the cap takes 100-300 h of active play (%.0f)" % hours_cap)


func _check_activities() -> void:
	_section("Every skill belongs to an activity, and activities pay alike")
	for skill_id in Skills.NAMES:
		var kind := LevelDB.activity_of(str(skill_id))
		_expect(LevelDB.ACTIVITIES.has(kind), "%s gives XP as '%s'" % [skill_id, kind])
	for skill_id in LevelDB.SKILL_ACTIVITY:
		_expect(Skills.NAMES.has(skill_id), "SKILL_ACTIVITY row %s is a real skill" % skill_id)
	for kind in LevelDB.ACTIVITIES:
		var row: Dictionary = LevelDB.ACTIVITIES[kind]
		_expect(str(row.get("label", "")) != "" and float(row.get("xp_per_use", 0)) > 0.0
			and int(row.get("daily_bonus", -1)) >= 0, "activity %s has a label, XP per use and a bonus pool" % kind)

	# Active play per minute, at the game's own numbers: a mob kill (skill_gain
	# 18) about every 20 s, a manual gathering hit every 0.6 s (hit_cooldown).
	var combat_per_min := LevelDB.base_xp("heavy_swords", 18.0) * 3.0
	var gather_per_min := LevelDB.base_xp("mining", 1.0) * 100.0
	var afk_per_min := LevelDB.base_xp("mining", 1.0, true) * 100.0
	_expect(gather_per_min / combat_per_min > 0.5 and gather_per_min / combat_per_min < 2.0,
		"gathering and combat give similar XP per minute (%.0f vs %.0f)" % [gather_per_min, combat_per_min])
	_expect(afk_per_min <= gather_per_min / 3.0,
		"auto-farm gives at most a third of active gathering (%.0f vs %.0f per min)" % [afk_per_min, gather_per_min])
	_expect(LevelDB.base_xp("not_a_skill", 10.0) == 0.0, "an unknown skill gives no XP")


func _check_gain_gives_xp() -> void:
	_section("Skills.gain() feeds XP, even with the skill maxed")
	var s := _skills()
	var pool := s.bonus_left("combat")
	s.bonus_used["combat"] = pool  # spend the bonus to see the plain rate
	s.gain("archery", 10.0)
	_expect(is_equal_approx(s.xp, LevelDB.base_xp("archery", 10.0)), "10 uses of archery give their base XP")

	var capped := _skills()
	capped.points["mining"] = Skills.SKILL_CAP
	capped.bonus_used["gathering"] = capped.bonus_left("gathering")
	var granted := capped.gain("mining", 10.0)
	_expect(granted == 0.0, "a maxed skill gains no points")
	_expect(capped.xp > 0.0, "...but still gives character XP")

	var afk := _skills()
	afk.bonus_used["gathering"] = afk.bonus_left("gathering")
	afk.gain("mining", 10.0, true)
	_expect(is_equal_approx(afk.xp, LevelDB.base_xp("mining", 10.0) * LevelDB.AFK_XP_FACTOR),
		"auto-farm gives AFK_XP_FACTOR of the XP")


func _check_daily_bonus() -> void:
	_section("Daily variety bonus: the first XP of each activity counts double")
	var s := _skills()
	var pool := float(LevelDB.ACTIVITIES["combat"]["daily_bonus"])
	var added := s.gain_xp("combat", 100.0)
	_expect(is_equal_approx(added, 100.0 * LevelDB.VARIETY_MULTIPLIER), "inside the pool XP is doubled")
	added = s.gain_xp("combat", pool)  # 100 left in the pool, then plain
	_expect(is_equal_approx(added, pool + (pool - 100.0) * (LevelDB.VARIETY_MULTIPLIER - 1.0)),
		"a gain that crosses the end of the pool only doubles the part inside it")
	_expect(s.bonus_left("combat") == 0.0, "the combat pool is spent")
	added = s.gain_xp("combat", 50.0)
	_expect(is_equal_approx(added, 50.0), "past the pool XP is plain")
	added = s.gain_xp("gathering", 50.0)
	_expect(is_equal_approx(added, 50.0 * LevelDB.VARIETY_MULTIPLIER),
		"another activity still has its own full pool")
	s.day_override += 1
	_expect(is_equal_approx(s.bonus_left("combat"), pool), "a new day refills every pool")


func _check_level_up_and_cap() -> void:
	_section("Level-up signals and the cap")
	var s := _skills()
	var ups: Array = []
	s.level_changed.connect(func(l, old): ups.append([l, old]))
	s.gain_xp("combat", LevelDB.XP_TO_NEXT[0] / LevelDB.VARIETY_MULTIPLIER)
	_expect(s.level == 2 and ups == [[2, 1]], "crossing one row levels up once (1 -> 2)")
	s.bonus_used["combat"] = 99999.0
	s.gain_xp("combat", float(LevelDB.total_xp_for(6) - s.xp))
	_expect(s.level == 6 and ups.size() == 2 and ups[1] == [6, 2], "a big gain jumps several levels in one signal (2 -> 6)")
	var progress := s.level_progress()
	_expect(is_equal_approx(progress.x, 0.0) and progress.y == LevelDB.xp_to_next(6), "level_progress() starts the new level at 0")
	s.gain_xp("combat", float(LevelDB.max_xp()) * 2.0)
	_expect(s.level == LevelDB.MAX_LEVEL and is_equal_approx(s.xp, LevelDB.max_xp()), "XP stops at the cap")
	_expect(s.gain_xp("combat", 100.0) == 0.0, "no XP is added at the cap")
	_expect(s.level_progress().y == 0.0, "the cap reports no next level")


func _check_save_and_migration() -> void:
	_section("Save round trip and the old Vitality skill")
	var s := _skills()
	s.gain_xp("crafting", 500.0)
	var snap := s.get_level_snapshot()
	var s2 := _skills()
	s2.load_level_snapshot(snap)
	_expect(is_equal_approx(s2.xp, s.xp) and s2.level == s.level, "xp and level survive a save")
	_expect(is_equal_approx(s2.bonus_left("crafting"), s.bonus_left("crafting")), "today's bonus use survives a save")

	var old := _skills()
	old.load_snapshot({"vitality": 40.0, "mining": 10.0})
	_expect(not old.points.has("vitality"), "an old save's vitality is not a skill anymore")
	_expect(is_equal_approx(old.total_points(), 10.0), "...so it no longer eats the 700 budget")
	old.load_level_snapshot({})
	var old_hp := 100.0 + 40.0 * LevelDB.LEGACY_HP_PER_VITALITY
	_expect(LevelDB.hp_for(old.level) >= old_hp, "vitality 40 becomes a level with at least its old %.0f HP (level %d, %.0f HP)"
		% [old_hp, old.level, LevelDB.hp_for(old.level)])
	_expect(LevelDB.hp_for(old.level - 1) < old_hp, "...and not more levels than needed")

	var fresh := _skills()
	fresh.load_snapshot({"mining": 5.0})
	fresh.load_level_snapshot({})
	_expect(fresh.level == 1 and fresh.xp == 0.0, "an old save without vitality starts at level 1")

	var bad := _skills()
	bad.load_level_snapshot({"xp": -50.0})
	_expect(bad.level == 1 and bad.xp == 0.0, "a negative XP in the file is treated as missing")
	bad.load_level_snapshot({"xp": 1e12})
	_expect(bad.level == LevelDB.MAX_LEVEL and is_equal_approx(bad.xp, LevelDB.max_xp()), "an absurd XP clamps to the cap")


func _check_player() -> void:
	_section("Player: max HP from the level, full heal on level up, saves")
	var p = load(PLAYER_SCENE).instantiate()
	add_child(p)
	await get_tree().physics_frame
	p.progression.day_override = 100
	_expect(is_equal_approx(p.health.max_hp, LevelDB.hp_for(1)), "a new character has level 1 HP")

	p.health.hp = 10.0
	p.mana = 0.0
	p.stamina = 0.0
	p.progression.gain_xp("combat", float(LevelDB.total_xp_for(3)))
	_expect(p.progression.level >= 2, "the player leveled up")
	_expect(is_equal_approx(p.health.max_hp, LevelDB.hp_for(p.progression.level)), "max HP follows the level")
	_expect(is_equal_approx(p.health.hp, p.health.max_hp), "leveling up refills HP")
	_expect(is_equal_approx(p.mana, p.MAX_MANA) and is_equal_approx(p.stamina, p.MAX_STAMINA),
		"...and mana and stamina")

	var data: Dictionary = p.get_save_data()
	_expect(data.has("level") and is_equal_approx(float(data["level"]["xp"]), p.progression.xp), "the save carries the level")

	# An old save: vitality in "skills", no "level" key.
	var legacy := data.duplicate(true)
	legacy.erase("level")
	legacy["skills"] = {"vitality": 60.0}
	legacy["hp"] = 9999.0
	p.apply_save_data(legacy)
	_expect(p.health.max_hp >= 100.0 + 60.0 * LevelDB.LEGACY_HP_PER_VITALITY,
		"loading an old save keeps at least the HP its vitality gave (%.0f)" % p.health.max_hp)
	p.free()


func _check_auto_farm() -> void:
	_section("Auto-farm on a real vein gives less XP than manual hits")
	var p = load(PLAYER_SCENE).instantiate()
	add_child(p)
	await get_tree().physics_frame
	p.progression.day_override = 100
	p.progression.bonus_used["gathering"] = p.progression.bonus_left("gathering")
	var vein = load(RESOURCE_NODE_SCENE).instantiate()
	vein.visual_type = "vein"
	vein.immortal = true
	vein.manual_bonus_chance = 0.0
	add_child(vein)
	await get_tree().physics_frame

	var before: float = p.progression.xp
	vein.gather(true, p)
	var manual: float = p.progression.xp - before
	vein._cooldown_t = 0.0
	before = p.progression.xp
	vein.gather(false, p)
	var auto: float = p.progression.xp - before
	_expect(manual > 0.0, "a manual hit gives XP (%.2f)" % manual)
	_expect(is_equal_approx(auto, manual * LevelDB.AFK_XP_FACTOR), "an auto-farm hit gives AFK_XP_FACTOR of it (%.2f)" % auto)
	vein.free()
	p.free()
