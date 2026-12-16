class_name StyleProfile
extends RefCounted
## How a character fights, as a distribution over a shared tag vocabulary.
## Design: docs/HAZANAS.md ("Perfil de estilo").
##
## Derived only from what the character already has, never stored:
##   - combat skill points (SKILL_TAGS): heavy_swords -> melee, ...
##   - the tags of every ability it knows (SkillDB rows' "tags")
## Later, a moving average of combat events (dodges, blocks, fighting range)
## will join as a third source — counted only against enemies that can kill
## you, never training dummies.
##
## Consumers:
##   - Player._discovery_candidates(): the "1 de 3" roll leans toward abilities
##     that fit the profile (replaces the old same-kit weighting).
##   - FeatRewardGenerator: feat offers lean toward it too.
##
## Client-safe: the vocabulary and this derivation can ship to the client.
## The feat piece table (FeatRewardDB) and feat conditions must not.

## The shared vocabulary. Order matters: everything iterates this array, never
## a Dictionary's insertion order, so results don't depend on how a caller
## built its input.
const TAGS := [
	"melee", "ranged", "magic",
	"area", "single",
	"control", "mobility", "defense", "sustain", "burst",
]

## Combat skill -> the tags its points feed. Gathering/crafting skills and
## vitality say nothing about fighting style, so they are absent.
const SKILL_TAGS := {
	"heavy_swords": {"melee": 1.0},
	"spellcraft": {"magic": 1.0},
	"archery": {"ranged": 1.0},
}

## A skill at its cap (Skills.SKILL_CAP) contributes this much weight.
const SKILL_WEIGHT := 1.0
## Each known ability contributes this much weight, split evenly across its
## tags (so an ability with many tags does not count for more).
const ABILITY_WEIGHT := 0.25


## Returns tag -> weight over TAGS, summing to 1 (all zeros if there is
## nothing to go on). Unknown skill ids and abilities are ignored.
static func build(skill_points: Dictionary, known_abilities: Array) -> Dictionary:
	var raw := {}
	for t in TAGS:
		raw[t] = 0.0
	for skill_id in SKILL_TAGS:
		var pts := clampf(float(skill_points.get(skill_id, 0.0)), 0.0, Skills.SKILL_CAP)
		var share := SKILL_WEIGHT * pts / Skills.SKILL_CAP
		var tags: Dictionary = SKILL_TAGS[skill_id]
		for t in tags:
			raw[t] += share * float(tags[t])
	for ability in known_abilities:
		var tags := SkillDB.tags_of(str(ability))
		if tags.is_empty():
			continue
		for t in tags:
			if raw.has(t):
				raw[t] += ABILITY_WEIGHT / float(tags.size())
	return normalized(raw)


## Clamps negatives to 0, ignores unknown tags and scales to sum 1.
static func normalized(weights: Dictionary) -> Dictionary:
	var out := {}
	var total := 0.0
	for t in TAGS:
		var w := maxf(0.0, float(weights.get(t, 0.0)))
		out[t] = w
		total += w
	if total > 0.0:
		for t in TAGS:
			out[t] = out[t] / total
	return out


## The heaviest tag, "" if the profile is empty. Ties go to TAGS order.
static func top_tag(profile: Dictionary) -> String:
	var best := ""
	var best_w := 0.0
	for t in TAGS:
		var w := float(profile.get(t, 0.0))
		if w > best_w:
			best_w = w
			best = t
	return best


## 0..1: how close something with `tags` is to `profile` — the weight of its
## best tag relative to the profile's top tag. The best tag, not a sum, so
## things with many tags are not favoured just for having them.
static func affinity(tags: Array, profile: Dictionary) -> float:
	var top := 0.0
	for t in TAGS:
		top = maxf(top, float(profile.get(t, 0.0)))
	if top <= 0.0:
		return 0.0
	var best := 0.0
	for t in tags:
		best = maxf(best, float(profile.get(str(t), 0.0)))
	return best / top
