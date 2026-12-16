class_name Skills
extends Node
## Progression-by-use engine (docs/GDD.md "Progresión y farm" -> Skills).
## Character power is the sum of these points. The character level (LevelDB)
## lives here too because every gain() feeds it, but all it gives is max HP. Each skill rises by being used (see the gain()
## call sites in player.gd, resource_node.gd, chase_mob.gd), with diminishing
## returns as it nears its own cap, and a shared budget across every skill so
## specializing means sacrificing something else (GDD's "cap total de skills
## activas").

signal skill_changed(skill_id: String, points: float, delta: float)
## XP moved (every activity that gives XP). level is the level after it.
signal xp_changed(xp: float, level: int)
## Crossed one or more levels: old_level -> level.
signal level_changed(level: int, old_level: int)

## Per-skill ceiling (GDD: "Niveles 1-100 (soft cap + endgame)").
const SKILL_CAP := 100.0
## Shared ceiling across every skill combined (GDD: "cap total ... orden de
## ~700 pts, número exacto por calibrar" — this is that number, still a
## placeholder to tune once there is more than a handful of skills).
const TOTAL_CAP := 700.0

## Old saves had a "vitality" skill (it fed max HP from inside the budget).
## load_snapshot() turns it into character level; it is not a skill anymore.
const LEGACY_VITALITY_ID := "vitality"

## Display name per skill id. Also doubles as "every skill id the game knows
## about today" for anything that wants to list them (HUD, tools).
const NAMES := {
	"heavy_swords": "Espadas Pesadas",
	"spellcraft": "Hechicería",
	"archery": "Puntería",
	"woodcutting": "Tala",
	"mining": "Minería",
	"blacksmithing": "Herrería",
}

## skill_id -> points (0..SKILL_CAP). An id absent from this dictionary is
## implicitly at 0 — get_points() handles that, nothing else should read
## `points` directly.
@export var points: Dictionary = {}

## Character level progress (LevelDB). xp is the total since level 1.
var xp := 0.0
var level := 1
## Daily variety bonus: which day (days since the Unix epoch, UTC) the
## bonus_used counters belong to, and XP already doubled per activity.
var bonus_day := -1
var bonus_used: Dictionary = {}
## Tests set this to pin "today"; -1 = the real clock.
var day_override := -1
## Set by load_snapshot() from an old save's vitality, consumed by
## load_level_snapshot() when the save has no level of its own.
var _legacy_vitality := 0.0


func get_points(skill_id: String) -> float:
	return float(points.get(skill_id, 0.0))


func total_points() -> float:
	var total := 0.0
	for v in points.values():
		total += float(v)
	return total


## Grants up to `amount` raw uses of `skill_id`, scaled down by that skill's
## own diminishing returns and by whatever's left of the shared TOTAL_CAP
## budget. Returns the points actually granted — 0.0 if the skill or the
## whole budget is already maxed, which callers can use to skip a toast.
##
## It also gives character XP for the activity, even when the skill or the
## budget is maxed: a capped crafter still levels by crafting. `afk` marks
## auto-farm, which gives LevelDB.AFK_XP_FACTOR of the XP.
func gain(skill_id: String, amount: float, afk := false) -> float:
	var granted := _gain_raw(skill_id, amount)
	gain_xp(LevelDB.activity_of(skill_id), LevelDB.base_xp(skill_id, amount, afk))
	return granted


## Adds XP for one activity kind, doubled while that kind's daily variety
## bonus lasts. Returns the XP actually added (0 at the level cap).
func gain_xp(kind: String, base: float) -> float:
	if kind == "" or base <= 0.0:
		return 0.0
	var room := float(LevelDB.max_xp()) - xp
	if room <= 0.0:
		return 0.0
	_roll_bonus_day()
	var cap := float(LevelDB.ACTIVITIES.get(kind, {}).get("daily_bonus", 0))
	var used := float(bonus_used.get(kind, 0.0))
	# The bonus doubles only the part of `base` that still fits in the pool.
	var boosted := minf(base, maxf(0.0, cap - used))
	bonus_used[kind] = used + boosted
	var added := minf(base + boosted * (LevelDB.VARIETY_MULTIPLIER - 1.0), room)
	_set_xp(xp + added)
	return added


## XP left in today's variety bonus for `kind`.
func bonus_left(kind: String) -> float:
	_roll_bonus_day()
	var cap := float(LevelDB.ACTIVITIES.get(kind, {}).get("daily_bonus", 0))
	return maxf(0.0, cap - float(bonus_used.get(kind, 0.0)))


## XP into the current level and XP that level needs (0 at the cap).
func level_progress() -> Vector2:
	return Vector2(xp - LevelDB.total_xp_for(level), LevelDB.xp_to_next(level))


func _set_xp(value: float) -> void:
	xp = clampf(value, 0.0, float(LevelDB.max_xp()))
	var old_level := level
	level = LevelDB.level_for_xp(xp)
	xp_changed.emit(xp, level)
	if level != old_level:
		level_changed.emit(level, old_level)


func _roll_bonus_day() -> void:
	var today := day_override if day_override >= 0 else int(Time.get_unix_time_from_system() / 86400.0)
	if today != bonus_day:
		bonus_day = today
		bonus_used.clear()


func _gain_raw(skill_id: String, amount: float) -> float:
	if amount <= 0.0 or skill_id == "":
		return 0.0
	var current := get_points(skill_id)
	if current >= SKILL_CAP:
		return 0.0
	# Diminishing returns: the first points come fast, the last few before
	# the cap are slow. Floored at 5% so a dedicated grind can still finish
	# it off instead of asymptotically never arriving.
	var efficiency := clampf(1.0 - current / SKILL_CAP, 0.05, 1.0)
	var effective: float = amount * efficiency
	effective = minf(effective, SKILL_CAP - current)
	var budget: float = TOTAL_CAP - total_points()
	effective = minf(effective, maxf(0.0, budget))
	if effective <= 0.0:
		return 0.0
	var new_points := current + effective
	points[skill_id] = new_points
	skill_changed.emit(skill_id, new_points, effective)
	return effective


## For SaveSystem.
func get_snapshot() -> Dictionary:
	return points.duplicate()


## For SaveSystem. Clamps rather than trusting the file blindly, so a
## hand-edited or stale save can't hand a skill negative or over-cap points.
## A save with no "skills" key (old level/xp saves, pre-progression-by-use)
## just starts every skill at 0 — see docs/GDD.md's roadmap note.
func load_snapshot(data: Dictionary) -> void:
	points.clear()
	_legacy_vitality = 0.0
	for skill_id in data:
		var v := clampf(float(data[skill_id]), 0.0, SKILL_CAP)
		if str(skill_id) == LEGACY_VITALITY_ID:
			# Not a skill anymore: frees its share of the budget and becomes
			# level in load_level_snapshot().
			_legacy_vitality = v
			continue
		if v > 0.0:
			points[str(skill_id)] = v


## For SaveSystem (saved under "level", next to "skills").
func get_level_snapshot() -> Dictionary:
	return {"xp": xp, "bonus_day": bonus_day, "bonus_used": bonus_used.duplicate()}


## For SaveSystem. Call after load_snapshot(): a save from before the level
## existed has no "level" key, and its old vitality becomes the level that
## keeps at least the HP it gave, so nobody loses HP on the update.
func load_level_snapshot(data: Dictionary) -> void:
	var loaded_xp := float(data.get("xp", -1.0))
	if loaded_xp < 0.0:
		loaded_xp = float(LevelDB.total_xp_for(LevelDB.legacy_level_for_vitality(_legacy_vitality)))
	bonus_day = int(data.get("bonus_day", -1))
	bonus_used = {}
	var used: Variant = data.get("bonus_used", {})
	if used is Dictionary:
		for k in used:
			bonus_used[str(k)] = maxf(0.0, float(used[k]))
	xp = clampf(loaded_xp, 0.0, float(LevelDB.max_xp()))
	level = LevelDB.level_for_xp(xp)
	xp_changed.emit(xp, level)


static func label_for(skill_id: String) -> String:
	return str(NAMES.get(skill_id, skill_id))
