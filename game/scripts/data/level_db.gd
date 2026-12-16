class_name LevelDB
extends RefCounted
## Character level: the one "traditional" number, and all it gives is max HP.
## Every activity raises it (combat, gathering, crafting, and the professions
## to come), so a crafter can survive a gathering trip without a combat
## grind. Power still comes from skills: HP alone does not win a fight.
## Design and calibration: docs/GDD.md "Nivel de personaje".
##
## Replaces the old Vitality skill, which did the same job from INSIDE the
## 700-point skill budget (it ate up to 100 of it without the player choosing).

## First cap. Raise it with content (an expansion); never lower it.
const MAX_LEVEL := 50

## Max HP at level 1, and what each level adds: 100 at 1, 296 at 50. Kept
## moderate on purpose: if level 50 had ten times the HP of level 10, the
## level would be the only number that matters.
const HP_BASE := 100.0
const HP_PER_LEVEL := 4.0

## XP to go from level N to N+1, one row per level (index 0 = 1 -> 2).
## Generated once from round(20 * N^1.9, tens), then tuned by hand as rows.
## Fast at first so the first levels come every few minutes, slow at the end.
## At ~50 XP/min of active play (calibration estimate): level 5 in ~11 min,
## 10 in ~1.5 h, 20 in ~13 h, 50 in ~190 h, minus the daily variety bonus.
const XP_TO_NEXT: Array[int] = [
	30, 70, 160, 280, 430, 600, 810, 1040, 1300, 1590,
	1900, 2250, 2620, 3010, 3430, 3880, 4350, 4850, 5380, 5930,
	6500, 7110, 7730, 8380, 9060, 9760, 10490, 11240, 12010, 12810,
	13630, 14480, 15350, 16250, 17170, 18110, 19080, 20070, 21090, 22130,
	23190, 24280, 25390, 26520, 27680, 28860, 30060, 31290, 32540,
]

## Kinds of activity that give XP. xp_per_use multiplies the raw "uses" a
## Skills.gain() call carries (a mob kill is 18, a gathering hit 1, a craft
## 3), so each kind lands near the same XP per minute of active play.
## daily_bonus: the first this-many XP of each kind per day count double
## (VARIETY_MULTIPLIER) — doing different things is the fastest way up.
const ACTIVITIES := {
	"combat": {"label": "Combate", "xp_per_use": 1.0, "daily_bonus": 300},
	"gathering": {"label": "Recolección", "xp_per_use": 0.4, "daily_bonus": 300},
	"crafting": {"label": "Artesanía", "xp_per_use": 4.0, "daily_bonus": 300},
}

## Which activity each skill trains. A skill missing here gives no XP.
const SKILL_ACTIVITY := {
	"heavy_swords": "combat",
	"spellcraft": "combat",
	"archery": "combat",
	"woodcutting": "gathering",
	"mining": "gathering",
	"blacksmithing": "crafting",
}

## Auto-farm (G on an immortal node) gives this share of the XP: AFK must
## never be the cheapest way up.
const AFK_XP_FACTOR := 0.25
const VARIETY_MULTIPLIER := 2.0

## Old saves: Vitality points become the level whose HP is at least the HP
## that Vitality gave (old rule: 100 + 1.5 per point), so nobody loses HP.
const LEGACY_HP_PER_VITALITY := 1.5


static func xp_to_next(level: int) -> int:
	if level < 1 or level >= MAX_LEVEL:
		return 0
	return XP_TO_NEXT[level - 1]


## XP needed to reach `level` from level 1 with 0 XP.
static func total_xp_for(level: int) -> int:
	var total := 0
	for l in range(1, clampi(level, 1, MAX_LEVEL)):
		total += XP_TO_NEXT[l - 1]
	return total


static func max_xp() -> int:
	return total_xp_for(MAX_LEVEL)


static func level_for_xp(xp: float) -> int:
	var level := 1
	var need := 0.0
	while level < MAX_LEVEL:
		need += XP_TO_NEXT[level - 1]
		if xp < need:
			break
		level += 1
	return level


static func hp_for(level: int) -> float:
	return HP_BASE + float(clampi(level, 1, MAX_LEVEL) - 1) * HP_PER_LEVEL


static func activity_of(skill_id: String) -> String:
	return str(SKILL_ACTIVITY.get(skill_id, ""))


## Base XP (before the daily bonus) for `amount` raw uses of `skill_id`.
static func base_xp(skill_id: String, amount: float, afk := false) -> float:
	var kind := activity_of(skill_id)
	if kind == "" or amount <= 0.0:
		return 0.0
	var xp := amount * float(ACTIVITIES[kind]["xp_per_use"])
	return xp * AFK_XP_FACTOR if afk else xp


static func legacy_level_for_vitality(points: float) -> int:
	var hp := HP_BASE + maxf(points, 0.0) * LEGACY_HP_PER_VITALITY
	return clampi(1 + ceili((hp - HP_BASE) / HP_PER_LEVEL - 0.0001), 1, MAX_LEVEL)
