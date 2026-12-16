class_name FeatRewardGenerator
extends RefCounted
## Builds the options offered when a feat ("hazaña") fires. Design:
## docs/HAZANAS.md. Pieces and budget: FeatRewardDB.
##
## DETERMINISTIC on purpose: the same (character_seed, feat_id, feat_count,
## profile, feat_tags) always yields the same options, on any machine. The
## randomness comes from a hand-rolled FNV-1a hash + xorshift32 stream instead
## of Godot's RandomNumberGenerator so a server written in anything else can
## re-derive the exact options and reject a client that claims another one.
## That is what makes it unfarmable: knowing what fires a feat tells you
## nothing about what YOUR character gets, and asking again gives the same
## answer.
##
## TWO STAGES per option:
##   1. pick the EFFECT, weighted toward the style profile — or, with
##      WILDCARD_CHANCE, pick one the profile has nothing to do with;
##   2. pick a legal [trigger, modifier, drawback] completing that effect.
## Picking the effect first keeps cheap effects (fewer legal completions)
## from being starved: how often an effect is offered depends on the
## character, not on how many combinations happen to fit the budget.
##
## ABILITY MODS (second shape, FeatRewardDB.ABILITY_MODS): when the character
## knows abilities a mod fits, a non-wildcard option becomes an ability mod
## with ABILITY_MOD_CHANCE — at most ABILITY_MOD_MAX_PER_OFFER per offer, so
## the classic effects stay the backbone. Wildcards never are ability mods:
## a mod on something you already use is the opposite of "from outside".
## With no fitting known ability, no extra random draw happens, so offers are
## exactly what they would be without the ability-mod shape.
##
## Options in one offer never share an effect (or ability mod), so the choice
## is between different things, not between variants of the same one.

## Share of options that ignore the profile and come from outside it.
const WILDCARD_CHANCE := 0.2
## How hard the profile pulls: a piece whose best tag is the profile's top
## tag weighs 1 + PROFILE_PULL; one with no tag in the profile weighs 1.
const PROFILE_PULL := 4.0
## Share of the blended profile that comes from the feat's own tags (what
## the player just did), the rest from the character's style profile.
const FEAT_TAG_SHARE := 0.25
## A wildcard effect must have a normalised affinity at most this high.
const WILDCARD_MAX_AFFINITY := 0.25
## Chance that a non-wildcard option is an ability mod, when one fits.
const ABILITY_MOD_CHANCE := 0.35
const ABILITY_MOD_MAX_PER_OFFER := 1


## Returns up to `count` option dictionaries (fewer only if there are fewer
## effects than `count`). Each option:
##   kind        "effect" or "ability_mod"
##   trigger, effect           piece ids ("" for an ability mod)
##   ability, ability_mod      SkillDB id and mod id ("" for an effect)
##   modifier, drawback        piece ids
##   cost        int, inside FeatRewardDB's budget
##   variation   float in [-VARIATION, +VARIATION]
##   magnitude   effect/mod magnitude * (1 + variation)
##   icd         trigger/mod recharge * (1 + variation)
##   wildcard    true if picked from outside the profile
##   name, text  what the player reads
## `profile` (StyleProfile.build()), `feat_tags` and `known_abilities` may be
## empty. Unknown tags and abilities are ignored; ability order is irrelevant.
static func generate_options(character_seed: int, feat_id: String, feat_count: int,
		profile: Dictionary, feat_tags: Array, count := 3,
		known_abilities: Array = []) -> Array[Dictionary]:
	var rng := Xorshift32.new(seed_for(character_seed, feat_id, feat_count))
	var aff := _affinities(blend_profile(profile, feat_tags))
	var mod_pairs := fitting_mods(known_abilities)

	var options: Array[Dictionary] = []
	var used_effects: Array[String] = []
	var used_mods: Array[String] = []
	while options.size() < count and used_effects.size() < FeatRewardDB.EFFECTS.size():
		var wildcard := rng.randf() < WILDCARD_CHANCE
		if not wildcard and used_mods.size() < ABILITY_MOD_MAX_PER_OFFER:
			var open_pairs := mod_pairs.filter(func(pair): return not used_mods.has(pair[1]))
			if not open_pairs.is_empty() and rng.randf() < ABILITY_MOD_CHANCE:
				var pair: Array = _pick_mod_pair(rng, aff, open_pairs)
				used_mods.append(pair[1])
				var mod_completion := _pick_mod_completion(rng, aff, pair[1])
				var mod_variation := (rng.randf() * 2.0 - 1.0) * FeatRewardDB.VARIATION
				options.append(_build_mod_option(pair[0], pair[1], mod_completion[0],
					mod_completion[1], mod_variation))
				continue
		var effect := _pick_effect(rng, aff, wildcard, used_effects)
		used_effects.append(effect)
		var completion := _pick_completion(rng, aff, wildcard, effect)
		var variation := (rng.randf() * 2.0 - 1.0) * FeatRewardDB.VARIATION
		options.append(_build_option(completion[0], effect, completion[1], completion[2],
			variation, wildcard))
	return options


## Every [ability, mod] where the character knows `ability` and `mod` fits
## it and has at least one legal completion, in a canonical order (sorted
## ability ids, then table order) so the caller's ordering never matters.
static func fitting_mods(known_abilities: Array) -> Array:
	var abilities: Array[String] = []
	for a in known_abilities:
		var id := str(a)
		if SkillDB.has_skill(id) and not abilities.has(id):
			abilities.append(id)
	abilities.sort()
	var pairs := []
	for a in abilities:
		for mod in FeatRewardDB.ABILITY_MODS:
			if FeatRewardDB.mod_fits(mod, a) and not FeatRewardDB.ability_completions_for(mod).is_empty():
				pairs.append([a, str(mod)])
	return pairs


## FNV-1a (32-bit) over a canonical string. Never 0, since xorshift32 is
## stuck at 0.
static func seed_for(character_seed: int, feat_id: String, feat_count: int) -> int:
	var h := 0x811C9DC5
	for b in ("%d|%s|%d" % [character_seed, feat_id, feat_count]).to_utf8_buffer():
		h = ((h ^ b) * 0x01000193) & 0xFFFFFFFF
	return h if h != 0 else 0x9E3779B9


## Mixes the character's profile with the feat's tags into one distribution
## over FeatRewardDB.TAGS, summing to 1 (or all zeros if both are empty).
static func blend_profile(profile: Dictionary, feat_tags: Array) -> Dictionary:
	var p := StyleProfile.normalized(profile)
	var f_raw := {}
	for t in feat_tags:
		f_raw[str(t)] = 1.0
	var f := StyleProfile.normalized(f_raw)
	var p_share := 1.0 - FEAT_TAG_SHARE
	var f_share := FEAT_TAG_SHARE
	if _total(p) == 0.0:
		p_share = 0.0
		f_share = 1.0
	elif _total(f) == 0.0:
		p_share = 1.0
		f_share = 0.0
	var out := {}
	for t in FeatRewardDB.TAGS:
		out[t] = p[t] * p_share + f[t] * f_share
	return out


## 0..1: how close a piece is to the blended profile. See
## StyleProfile.affinity().
static func affinity(tags: Array, blended: Dictionary) -> float:
	return StyleProfile.affinity(tags, blended)


static func _total(weights: Dictionary) -> float:
	var total := 0.0
	for t in FeatRewardDB.TAGS:
		total += float(weights[t])
	return total


## piece id -> affinity, for every trigger, effect and modifier. Computed once
## per offer: affinity() walks the tag vocabulary, and stage 2 would otherwise
## repeat it for every completion of every option.
static func _affinities(blended: Dictionary) -> Dictionary:
	var out := {}
	for kind in ["trigger", "effect", "modifier", "ability_mod"]:
		var tab := FeatRewardDB.table(kind)
		for id in tab:
			out[id] = affinity(tab[id]["tags"], blended)
	return out


static func _pick_effect(rng: Xorshift32, aff: Dictionary, wildcard: bool,
		used: Array[String]) -> String:
	var ids: Array[String] = []
	var weights: Array[float] = []
	for id in FeatRewardDB.EFFECTS:
		var e := str(id)
		if used.has(e):
			continue
		var a := float(aff[e])
		if wildcard:
			if a <= WILDCARD_MAX_AFFINITY:
				ids.append(e)
				weights.append(1.0)
		else:
			ids.append(e)
			weights.append(1.0 + PROFILE_PULL * a)
	if ids.is_empty():
		# Profile covers every remaining effect: the least related one is the
		# wildcard.
		var lowest := INF
		for id in FeatRewardDB.EFFECTS:
			var e := str(id)
			if used.has(e):
				continue
			if float(aff[e]) < lowest:
				lowest = float(aff[e])
				ids.clear()
				ids.append(e)
		weights.clear()
		weights.append(1.0)
	return ids[_weighted_index(rng, weights)]


static func _pick_completion(rng: Xorshift32, aff: Dictionary, wildcard: bool,
		effect: String) -> Array:
	var completions := FeatRewardDB.completions_for(effect)
	var weights: Array[float] = []
	weights.resize(completions.size())
	for i in completions.size():
		var c: Array = completions[i]
		if wildcard:
			weights[i] = 1.0
		else:
			weights[i] = (1.0 + PROFILE_PULL * float(aff[c[0]])) * (1.0 + PROFILE_PULL * float(aff[c[1]]))
	return completions[_weighted_index(rng, weights)]


static func _pick_mod_pair(rng: Xorshift32, aff: Dictionary, pairs: Array) -> Array:
	var weights: Array[float] = []
	for pair in pairs:
		weights.append(1.0 + PROFILE_PULL * float(aff[pair[1]]))
	return pairs[_weighted_index(rng, weights)]


static func _pick_mod_completion(rng: Xorshift32, aff: Dictionary, mod: String) -> Array:
	var completions := FeatRewardDB.ability_completions_for(mod)
	var weights: Array[float] = []
	for c in completions:
		weights.append(1.0 + PROFILE_PULL * float(aff[c[0]]))
	return completions[_weighted_index(rng, weights)]


static func _weighted_index(rng: Xorshift32, weights: Array[float]) -> int:
	var total := 0.0
	for w in weights:
		total += w
	var roll := rng.randf() * total
	var acc := 0.0
	for i in weights.size():
		acc += weights[i]
		if roll < acc:
			return i
	return weights.size() - 1


static func _build_option(trigger: String, effect: String, modifier: String, drawback: String,
		variation: float, wildcard: bool) -> Dictionary:
	var t: Dictionary = FeatRewardDB.TRIGGERS[trigger]
	var e: Dictionary = FeatRewardDB.EFFECTS[effect]
	var m: Dictionary = FeatRewardDB.MODIFIERS[modifier]
	var d: Dictionary = FeatRewardDB.DRAWBACKS[drawback]
	var magnitude := float(e["magnitude"]) * (1.0 + variation)
	var icd := float(t["icd"]) * (1.0 + variation)
	var gender := str(e["gender"])
	var name := "%s %s, %s" % [e["noun"], t["name"], m["adj"][gender]]
	var effect_text := str(e["text"]).replace("{mag}", format_magnitude(magnitude, int(e["mag_decimals"])))
	var trigger_text := str(t["text"])
	var text := "%s%s, %s, %s. Pero %s." % [
		trigger_text.substr(0, 1).to_upper(), trigger_text.substr(1),
		effect_text, m["text"], d["text"]]
	return {
		"kind": "effect",
		"trigger": trigger, "effect": effect, "ability": "", "ability_mod": "",
		"modifier": modifier, "drawback": drawback,
		"cost": FeatRewardDB.combo_cost(trigger, effect, modifier, drawback),
		"variation": variation,
		"magnitude": magnitude,
		"icd": icd,
		"wildcard": wildcard,
		"name": name,
		"text": text,
	}


static func _build_mod_option(ability: String, mod: String, modifier: String, drawback: String,
		variation: float) -> Dictionary:
	var a := SkillDB.get_skill(ability)
	var row: Dictionary = FeatRewardDB.ABILITY_MODS[mod]
	var m: Dictionary = FeatRewardDB.MODIFIERS[modifier]
	var d: Dictionary = FeatRewardDB.DRAWBACKS[drawback]
	var ability_name := str(a.get("name", ability))
	var magnitude := float(row["magnitude"]) * (1.0 + variation)
	var mod_text := str(row["text"]).replace("{mag}", format_magnitude(magnitude, int(row["mag_decimals"])))
	return {
		"kind": "ability_mod",
		"trigger": "", "effect": "", "ability": ability, "ability_mod": mod,
		"modifier": modifier, "drawback": drawback,
		"cost": FeatRewardDB.ability_combo_cost(mod, modifier, drawback),
		"variation": variation,
		"magnitude": magnitude,
		"icd": float(row["icd"]) * (1.0 + variation),
		"wildcard": false,
		"name": "%s de %s, %s" % [row["noun"], ability_name, m["adj"][str(row["gender"])]],
		"text": "Cuando usás %s, %s, %s. Pero %s." % [ability_name, mod_text, m["text"], d["text"]],
	}


## Rioplatense number format: decimal comma.
static func format_magnitude(value: float, decimals: int) -> String:
	if decimals <= 0:
		return str(roundi(value))
	return (("%." + str(decimals) + "f") % value).replace(".", ",")


## Tiny portable PRNG (Marsaglia xorshift32). Only shifts, xors and a 32-bit
## mask, so it reproduces bit-for-bit in any language.
class Xorshift32:
	var state: int

	func _init(seed_value: int) -> void:
		state = seed_value & 0xFFFFFFFF
		if state == 0:
			state = 0x9E3779B9

	func next_u32() -> int:
		var x := state
		x = x ^ ((x << 13) & 0xFFFFFFFF)
		x = x ^ (x >> 17)
		x = x ^ ((x << 5) & 0xFFFFFFFF)
		state = x
		return x

	## [0, 1)
	func randf() -> float:
		return float(next_u32()) / 4294967296.0
