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
## Options in one offer never share an effect, so the choice is between
## different things, not between variants of the same one.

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


## Returns up to `count` option dictionaries (fewer only if there are fewer
## effects than `count`). Each option:
##   trigger, effect, modifier, drawback   piece ids
##   cost        int, inside FeatRewardDB's budget
##   variation   float in [-VARIATION, +VARIATION]
##   magnitude   effect magnitude * (1 + variation)
##   icd         trigger recharge * (1 + variation)
##   wildcard    true if picked from outside the profile
##   name, text  what the player reads
## `profile` and `feat_tags` may be empty. Unknown tags are ignored.
static func generate_options(character_seed: int, feat_id: String, feat_count: int,
		profile: Dictionary, feat_tags: Array, count := 3) -> Array[Dictionary]:
	var rng := Xorshift32.new(seed_for(character_seed, feat_id, feat_count))
	var aff := _affinities(blend_profile(profile, feat_tags))

	var options: Array[Dictionary] = []
	var used_effects: Array[String] = []
	while options.size() < count and used_effects.size() < FeatRewardDB.EFFECTS.size():
		var wildcard := rng.randf() < WILDCARD_CHANCE
		var effect := _pick_effect(rng, aff, wildcard, used_effects)
		used_effects.append(effect)
		var completion := _pick_completion(rng, aff, wildcard, effect)
		var variation := (rng.randf() * 2.0 - 1.0) * FeatRewardDB.VARIATION
		options.append(_build_option(completion[0], effect, completion[1], completion[2],
			variation, wildcard))
	return options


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
	var p := _normalized(profile)
	var f_raw := {}
	for t in feat_tags:
		f_raw[str(t)] = 1.0
	var f := _normalized(f_raw)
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


## 0..1: how close a piece is to the blended profile — its best tag's
## weight relative to the profile's top tag. Using the best tag (not a sum)
## keeps pieces with many tags from being favoured just for having them.
static func affinity(tags: Array, blended: Dictionary) -> float:
	var top := 0.0
	for t in FeatRewardDB.TAGS:
		top = maxf(top, float(blended[t]))
	if top <= 0.0:
		return 0.0
	var best := 0.0
	for t in tags:
		best = maxf(best, float(blended.get(str(t), 0.0)))
	return best / top


static func _normalized(weights: Dictionary) -> Dictionary:
	var out := {}
	var total := 0.0
	for t in FeatRewardDB.TAGS:
		var w := maxf(0.0, float(weights.get(t, 0.0)))
		out[t] = w
		total += w
	if total > 0.0:
		for t in FeatRewardDB.TAGS:
			out[t] = out[t] / total
	return out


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
	for kind in ["trigger", "effect", "modifier"]:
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
		"trigger": trigger, "effect": effect, "modifier": modifier, "drawback": drawback,
		"cost": FeatRewardDB.combo_cost(trigger, effect, modifier, drawback),
		"variation": variation,
		"magnitude": magnitude,
		"icd": icd,
		"wildcard": wildcard,
		"name": name,
		"text": text,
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
