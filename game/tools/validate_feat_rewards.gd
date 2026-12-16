extends Node
## Headless coverage for feat ("hazaña") rewards: FeatRewardDB (the pieces and
## the power budget) and FeatRewardGenerator (the deterministic offer).
## Design: docs/HAZANAS.md.
##
##   Godot_v4.7.1-stable_win64_console.exe --headless --path game \
##       res://tools/validate_feat_rewards.tscn
##
## Exhaustive where it can be: every one of the trigger x effect x modifier x
## drawback combinations is re-checked against the budget and the forbidden
## pairs by an independent re-implementation, not by asking FeatRewardDB.
## Statistical where it has to be: uniqueness, profile bias and wildcard rate
## are measured over many seeds, which is cheap because generation is pure.
##
## Exits 0 when everything passes, 1 otherwise.

const MIN_CHECKS := 50

## Calibration targets (measured, with margin — see docs/HAZANAS.md).
const UNIQUE_PLAYERS := 500
const MIN_UNIQUE_FIRST_OPTIONS := 250
const MIN_COMPLETIONS_PER_EFFECT := 40
const BIAS_SAMPLES := 1500
const WILDCARD_RATE_MIN := 0.16
const WILDCARD_RATE_MAX := 0.24

var _failures: Array = []
var _bad_number := RegEx.create_from_string("(?i)\\b(nan|inf)\\b")
var _checks := 0


func _ready() -> void:
	_run()


func _run() -> void:
	print("== validate_feat_rewards ==")
	_check_table_shape()
	_check_incompatible_pairs()
	_check_exhaustive_budget()
	_check_every_piece_usable()
	_check_option_shape()
	_check_determinism()
	_check_variation_compensated()
	_check_uniqueness()
	_check_profile_bias()
	_check_feat_tags_pull()
	_check_wildcards()
	_check_texts_and_gender()

	_check_ran_enough()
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


func _check_ran_enough() -> void:
	if _checks < MIN_CHECKS:
		_fail("only %d checks ran but at least %d are expected — a section aborted early"
			% [_checks, MIN_CHECKS])


# --- profiles used across sections ---------------------------------------------

func _melee_profile() -> Dictionary:
	return {"melee": 0.6, "defense": 0.25, "area": 0.15}


func _magic_profile() -> Dictionary:
	return {"magic": 0.6, "area": 0.25, "control": 0.15}


func _ranged_profile() -> Dictionary:
	return {"ranged": 0.6, "single": 0.25, "mobility": 0.15}


# --- [1] table ------------------------------------------------------------------

func _check_table_shape() -> void:
	print("\n[1] piece tables")
	var seen := {}
	var dup := []
	for kind in FeatRewardDB.KINDS:
		var tab := FeatRewardDB.table(kind)
		_expect(tab.size() >= 5, "%s table has at least 5 pieces (%d)" % [kind, tab.size()])
		for id in tab:
			if seen.has(id):
				dup.append(id)
			seen[id] = kind
	_expect(dup.is_empty(), "piece ids are unique across kinds %s" % [dup])

	var problems := []
	for kind in FeatRewardDB.KINDS:
		var tab := FeatRewardDB.table(kind)
		for id in tab:
			var p: Dictionary = tab[id]
			var where := "%s '%s'" % [kind, id]
			var cost := int(p.get("cost", 0))
			if kind == "drawback":
				if cost >= 0:
					problems.append("%s: drawback cost must be negative" % where)
			elif cost <= 0:
				problems.append("%s: cost must be positive" % where)
			var tags: Array = p.get("tags", [])
			if tags.is_empty():
				problems.append("%s: no tags" % where)
			for t in tags:
				if not FeatRewardDB.TAGS.has(t):
					problems.append("%s: unknown tag '%s'" % [where, t])
			if str(p.get("text", "")) == "":
				problems.append("%s: no text" % where)
			match kind:
				"trigger":
					if float(p.get("icd", 0.0)) <= 0.0:
						problems.append("%s: icd must be > 0" % where)
					if str(p.get("name", "")) == "":
						problems.append("%s: no name fragment" % where)
				"effect":
					if not ["m", "f"].has(str(p.get("gender", ""))):
						problems.append("%s: gender must be m or f" % where)
					if str(p.get("noun", "")) == "":
						problems.append("%s: no noun" % where)
					if float(p.get("magnitude", 0.0)) <= 0.0:
						problems.append("%s: magnitude must be > 0" % where)
					if not str(p.get("text", "")).contains("{mag}"):
						problems.append("%s: text has no {mag}" % where)
				"modifier":
					var adj: Dictionary = p.get("adj", {})
					if str(adj.get("m", "")) == "" or str(adj.get("f", "")) == "":
						problems.append("%s: needs both adjective forms" % where)
	_expect(problems.is_empty(), "every piece is well formed %s" % [problems])

	var genders := {}
	for id in FeatRewardDB.EFFECTS:
		genders[FeatRewardDB.EFFECTS[id]["gender"]] = true
	_expect(genders.has("m") and genders.has("f"),
		"effects include both genders, so agreement is actually exercised")
	var gendered_adj := 0
	for id in FeatRewardDB.MODIFIERS:
		var adj: Dictionary = FeatRewardDB.MODIFIERS[id]["adj"]
		if adj["m"] != adj["f"]:
			gendered_adj += 1
	_expect(gendered_adj >= 3, "at least 3 modifiers change with gender (%d)" % gendered_adj)


# --- [2] forbidden pairs ------------------------------------------------------------

func _check_incompatible_pairs() -> void:
	print("\n[2] INCOMPATIBLE pairs")
	var problems := []
	var seen := {}
	for pair in FeatRewardDB.INCOMPATIBLE:
		if pair.size() != 2:
			problems.append("%s is not a pair" % [pair])
			continue
		var ka := FeatRewardDB.kind_of(pair[0])
		var kb := FeatRewardDB.kind_of(pair[1])
		if ka == "" or kb == "":
			problems.append("%s names an unknown piece" % [pair])
		elif ka == kb:
			problems.append("%s pairs two %ss, which can never meet" % [pair, ka])
		var key := "|".join([pair[0], pair[1]] if pair[0] < pair[1] else [pair[1], pair[0]])
		if seen.has(key):
			problems.append("%s listed twice" % [pair])
		seen[key] = true
	_expect(problems.is_empty(), "every pair names two existing pieces of different kinds %s" % [problems])
	_expect(FeatRewardDB.INCOMPATIBLE.size() >= 10,
		"at least 10 forbidden pairs (%d)" % FeatRewardDB.INCOMPATIBLE.size())
	_expect(FeatRewardDB.is_incompatible("echo", "silence") and FeatRewardDB.is_incompatible("silence", "echo"),
		"is_incompatible() is symmetric")


# --- [3] exhaustive budget ---------------------------------------------------------

func _check_exhaustive_budget() -> void:
	print("\n[3] exhaustive: every combination")
	var forbidden := {}
	for pair in FeatRewardDB.INCOMPATIBLE:
		forbidden[pair[0] + "|" + pair[1]] = true
		forbidden[pair[1] + "|" + pair[0]] = true

	var total := 0
	var legal := 0
	var mismatches := []
	var over_budget_legal := []
	var by_cost := {}
	for t in FeatRewardDB.TRIGGERS:
		for e in FeatRewardDB.EFFECTS:
			for m in FeatRewardDB.MODIFIERS:
				for d in FeatRewardDB.DRAWBACKS:
					total += 1
					var cost := (int(FeatRewardDB.TRIGGERS[t]["cost"]) + int(FeatRewardDB.EFFECTS[e]["cost"])
						+ int(FeatRewardDB.MODIFIERS[m]["cost"]) + int(FeatRewardDB.DRAWBACKS[d]["cost"]))
					by_cost[cost] = int(by_cost.get(cost, 0)) + 1
					var ids := [t, e, m, d]
					var clash := false
					for i in 4:
						for j in range(i + 1, 4):
							if forbidden.has(ids[i] + "|" + ids[j]):
								clash = true
					var expected := not clash and cost >= FeatRewardDB.BUDGET_MIN and cost <= FeatRewardDB.BUDGET_MAX
					var actual := FeatRewardDB.is_legal(t, e, m, d)
					if expected != actual and mismatches.size() < 5:
						mismatches.append(ids)
					if actual:
						legal += 1
						if cost < FeatRewardDB.BUDGET_MIN or cost > FeatRewardDB.BUDGET_MAX:
							over_budget_legal.append(ids)
	var expected_total := (FeatRewardDB.TRIGGERS.size() * FeatRewardDB.EFFECTS.size()
		* FeatRewardDB.MODIFIERS.size() * FeatRewardDB.DRAWBACKS.size())
	print("       %d combinations, %d legal, by cost %s" % [total, legal, by_cost])
	_expect(total == expected_total, "walked all %d combinations" % expected_total)
	_expect(mismatches.is_empty(), "is_legal() agrees with an independent re-check on all of them %s" % [mismatches])
	_expect(over_budget_legal.is_empty(), "no legal combination falls outside [%d, %d]"
		% [FeatRewardDB.BUDGET_MIN, FeatRewardDB.BUDGET_MAX])
	_expect(FeatRewardDB.legal_combos().size() == legal,
		"legal_combos() lists exactly the %d legal ones (%d)" % [legal, FeatRewardDB.legal_combos().size()])
	_expect(legal >= 600, "enough legal combinations for variety (%d >= 600)" % legal)

	var sum := 0
	for e in FeatRewardDB.EFFECTS:
		sum += FeatRewardDB.completions_for(e).size()
	_expect(sum == legal, "completions_for() partitions the legal set by effect")


# --- [4] every piece reachable -------------------------------------------------------

func _check_every_piece_usable() -> void:
	print("\n[4] no dead pieces")
	var used := {}
	for c in FeatRewardDB.legal_combos():
		for id in c:
			used[id] = int(used.get(id, 0)) + 1
	var unused := []
	for kind in FeatRewardDB.KINDS:
		for id in FeatRewardDB.table(kind):
			if not used.has(id):
				unused.append(id)
	_expect(unused.is_empty(), "every piece appears in at least one legal combination %s" % [unused])

	var thin := []
	for e in FeatRewardDB.EFFECTS:
		var n := FeatRewardDB.completions_for(e).size()
		if n < MIN_COMPLETIONS_PER_EFFECT:
			thin.append("%s=%d" % [e, n])
	_expect(thin.is_empty(), "every effect has >= %d legal completions %s"
		% [MIN_COMPLETIONS_PER_EFFECT, thin])


# --- [5] generated options ---------------------------------------------------------------

func _check_option_shape() -> void:
	print("\n[5] generated options")
	var bad := []
	var dup_effect := 0
	for s in 300:
		var opts := FeatRewardGenerator.generate_options(s * 7919 + 13, "close_call", s % 4,
			_melee_profile(), ["mobility"])
		if opts.size() != 3:
			bad.append("seed %d gave %d options" % [s, opts.size()])
			continue
		var effects := {}
		for o in opts:
			effects[o["effect"]] = true
			if not FeatRewardDB.is_legal(o["trigger"], o["effect"], o["modifier"], o["drawback"]):
				bad.append("illegal %s" % [o])
			if int(o["cost"]) < FeatRewardDB.BUDGET_MIN or int(o["cost"]) > FeatRewardDB.BUDGET_MAX:
				bad.append("cost %d" % o["cost"])
		if effects.size() != 3:
			dup_effect += 1
	_expect(bad.is_empty(), "300 offers: 3 options each, all legal and inside the budget %s" % [bad.slice(0, 3)])
	_expect(dup_effect == 0, "options in one offer never share an effect (%d offers did)" % dup_effect)

	var one := FeatRewardGenerator.generate_options(1, "x", 0, {}, [], 1)
	_expect(one.size() == 1, "count=1 gives one option")
	var all := FeatRewardGenerator.generate_options(1, "x", 0, _melee_profile(), [], 99)
	var all_effects := {}
	for o in all:
		all_effects[o["effect"]] = true
	_expect(all.size() == FeatRewardDB.EFFECTS.size() and all_effects.size() == all.size(),
		"asking for more options than effects stops at one per effect (%d)" % all.size())
	var empty := FeatRewardGenerator.generate_options(42, "x", 0, {}, [], 3)
	_expect(empty.size() == 3, "a fresh character with no profile and no feat tags still gets 3 options")
	var junk := FeatRewardGenerator.generate_options(42, "x", 0, {"not_a_tag": 5.0, "melee": -3.0}, ["nope"], 3)
	_expect(junk.size() == 3, "unknown tags and negative weights are ignored, not fatal")


# --- [6] determinism ------------------------------------------------------------------------

func _check_determinism() -> void:
	print("\n[6] determinism")
	var a := FeatRewardGenerator.generate_options(123456, "last_stand", 2, _magic_profile(), ["defense"])
	var b := FeatRewardGenerator.generate_options(123456, "last_stand", 2, _magic_profile(), ["defense"])
	_expect(a == b, "same inputs give identical options")

	var reordered := {"control": 0.15, "area": 0.25, "magic": 0.6}
	var c := FeatRewardGenerator.generate_options(123456, "last_stand", 2, reordered, ["defense"])
	_expect(a == c, "the profile's key order does not matter")
	var scaled := {"magic": 6.0, "area": 2.5, "control": 1.5}
	var d := FeatRewardGenerator.generate_options(123456, "last_stand", 2, scaled, ["defense"])
	_expect(a == d, "the profile's scale does not matter (it is normalised)")

	var differs := 0
	for s in 50:
		var x := FeatRewardGenerator.generate_options(s, "last_stand", 0, _magic_profile(), [])
		var y := FeatRewardGenerator.generate_options(s, "last_stand", 1, _magic_profile(), [])
		if x != y:
			differs += 1
	_expect(differs >= 45, "the same feat earned again (feat_count+1) gives a new offer (%d/50)" % differs)

	differs = 0
	for s in 50:
		var x := FeatRewardGenerator.generate_options(s, "last_stand", 0, _magic_profile(), [])
		var y := FeatRewardGenerator.generate_options(s, "close_call", 0, _magic_profile(), [])
		if x != y:
			differs += 1
	_expect(differs >= 45, "a different feat gives a different offer (%d/50)" % differs)

	_expect(FeatRewardGenerator.seed_for(1, "a", 0) == FeatRewardGenerator.seed_for(1, "a", 0)
		and FeatRewardGenerator.seed_for(1, "a", 0) != FeatRewardGenerator.seed_for(2, "a", 0),
		"seed_for() is stable and depends on the character seed")
	# Pinned values: a server re-deriving offers must reproduce these exactly.
	_expect(FeatRewardGenerator.seed_for(0, "", 0) == _fnv1a32("0||0"),
		"seed_for() is plain FNV-1a 32 over 'seed|feat|count'")
	var rng := FeatRewardGenerator.Xorshift32.new(1)
	_expect(rng.next_u32() == 270369 and rng.next_u32() == 67634689,
		"Xorshift32 from seed 1 gives the reference xorshift32 sequence")


func _fnv1a32(s: String) -> int:
	var h := 2166136261
	for b in s.to_utf8_buffer():
		h = ((h ^ b) * 16777619) % 4294967296
	return h


# --- [7] variation ----------------------------------------------------------------------------

func _check_variation_compensated() -> void:
	print("\n[7] per-character variation")
	var out_of_range := 0
	var ratio_off := 0
	var lo := 1.0
	var hi := -1.0
	for s in 400:
		for o in FeatRewardGenerator.generate_options(s, "v", 0, _ranged_profile(), []):
			var v := float(o["variation"])
			lo = minf(lo, v)
			hi = maxf(hi, v)
			if absf(v) > FeatRewardDB.VARIATION + 1e-9:
				out_of_range += 1
			var base_ratio := float(FeatRewardDB.EFFECTS[o["effect"]]["magnitude"]) / float(FeatRewardDB.TRIGGERS[o["trigger"]]["icd"])
			var ratio := float(o["magnitude"]) / float(o["icd"])
			if absf(ratio - base_ratio) > 1e-6 * base_ratio:
				ratio_off += 1
	_expect(out_of_range == 0, "variation stays within ±%d %%" % int(FeatRewardDB.VARIATION * 100))
	_expect(lo < -0.1 and hi > 0.1, "variation actually spreads across the range (%.3f .. %.3f)" % [lo, hi])
	_expect(ratio_off == 0, "magnitude / recharge equals the base ratio: variation never changes power over time")


# --- [8] uniqueness -----------------------------------------------------------------------------

func _check_uniqueness() -> void:
	print("\n[8] uniqueness across identical players")
	var firsts := {}
	var offers := {}
	for s in UNIQUE_PLAYERS:
		var seed_value := s * 2654435761 + 97
		var opts := FeatRewardGenerator.generate_options(seed_value, "close_call", 0, _melee_profile(), ["mobility"])
		var o: Dictionary = opts[0]
		firsts["%s|%s|%s|%s" % [o["trigger"], o["effect"], o["modifier"], o["drawback"]]] = true
		var key := ""
		for x in opts:
			key += "%s|%s|%s|%s;" % [x["trigger"], x["effect"], x["modifier"], x["drawback"]]
		offers[key] = true
	print("       %d players with the same build and feat: %d distinct first options, %d distinct offers"
		% [UNIQUE_PLAYERS, firsts.size(), offers.size()])
	_expect(firsts.size() >= MIN_UNIQUE_FIRST_OPTIONS,
		"%d identical players get >= %d distinct first options (%d)" % [UNIQUE_PLAYERS, MIN_UNIQUE_FIRST_OPTIONS, firsts.size()])
	_expect(offers.size() >= UNIQUE_PLAYERS - 5, "nearly every player gets an offer of their own (%d)" % offers.size())


# --- [9] profile bias -----------------------------------------------------------------------------

## Share of NON-wildcard options whose effect carries `tag`.
func _share_with_tag(profile: Dictionary, feat_tags: Array, tag: String) -> float:
	var hit := 0
	var n := 0
	for s in BIAS_SAMPLES:
		for o in FeatRewardGenerator.generate_options(s * 31 + 5, "bias", 0, profile, feat_tags):
			if o["wildcard"]:
				continue
			n += 1
			if FeatRewardDB.EFFECTS[o["effect"]]["tags"].has(tag):
				hit += 1
	return float(hit) / float(maxi(n, 1))


func _check_profile_bias() -> void:
	print("\n[9] profile bias")
	for pair in [["melee", _melee_profile()], ["magic", _magic_profile()], ["ranged", _ranged_profile()]]:
		var tag: String = pair[0]
		var own := _share_with_tag(pair[1], [], tag)
		var neutral := _share_with_tag({}, [], tag)
		print("       '%s' effects: %.1f %% with a %s profile, %.1f %% with no profile"
			% [tag, own * 100.0, tag, neutral * 100.0])
		_expect(own >= neutral * 1.5, "a %s profile is offered clearly more '%s' effects (%.2f vs %.2f)"
			% [tag, tag, own, neutral])
	var melee_in_magic := _share_with_tag(_magic_profile(), [], "melee")
	var melee_in_melee := _share_with_tag(_melee_profile(), [], "melee")
	_expect(melee_in_melee >= melee_in_magic * 2.0,
		"two archetypes get visibly different offers (melee effects %.2f vs %.2f)" % [melee_in_melee, melee_in_magic])


func _check_feat_tags_pull() -> void:
	print("\n[10] the feat's own tags pull too")
	var without := _share_with_tag(_ranged_profile(), [], "defense")
	var with := _share_with_tag(_ranged_profile(), ["defense"], "defense")
	_expect(with > without * 1.2, "a defensive feat shifts a ranged character toward defense (%.2f -> %.2f)"
		% [without, with])
	_expect(with < _share_with_tag({"defense": 1.0}, [], "defense"),
		"but the feat tags never outweigh the profile (share stays below a pure-defense build)")


# --- [11] wildcards -----------------------------------------------------------------------------

func _check_wildcards() -> void:
	print("\n[11] wildcards")
	for pair in [["melee", _melee_profile()], ["magic", _magic_profile()], ["ranged", _ranged_profile()]]:
		var n := 0
		var wild := 0
		var off_profile := 0
		var blended := FeatRewardGenerator.blend_profile(pair[1], [])
		for s in BIAS_SAMPLES:
			# Only the first option: later ones have fewer effects left, so
			# their fallback path would muddy the measured rate.
			var o: Dictionary = FeatRewardGenerator.generate_options(s * 17 + 3, "wild", 0, pair[1], [])[0]
			n += 1
			if o["wildcard"]:
				wild += 1
				if FeatRewardGenerator.affinity(FeatRewardDB.EFFECTS[o["effect"]]["tags"], blended) <= FeatRewardGenerator.WILDCARD_MAX_AFFINITY:
					off_profile += 1
		var rate := float(wild) / float(n)
		print("       %s: %.1f %% wildcards" % [pair[0], rate * 100.0])
		_expect(rate >= WILDCARD_RATE_MIN and rate <= WILDCARD_RATE_MAX,
			"%s: wildcard rate %.3f is near %.2f" % [pair[0], rate, FeatRewardGenerator.WILDCARD_CHANCE])
		_expect(off_profile == wild, "%s: every wildcard effect is really outside the profile" % pair[0])


# --- [12] texts ----------------------------------------------------------------------------------

func _check_texts_and_gender() -> void:
	print("\n[12] texts and gender agreement")
	var problems := []
	# Every legal combination rendered once, at both variation extremes.
	for c in FeatRewardDB.legal_combos():
		for v in [-FeatRewardDB.VARIATION, FeatRewardDB.VARIATION]:
			var o := FeatRewardGenerator._build_option(c[0], c[1], c[2], c[3], v, false)
			var e: Dictionary = FeatRewardDB.EFFECTS[c[1]]
			var adj := str(FeatRewardDB.MODIFIERS[c[2]]["adj"][e["gender"]])
			var name := str(o["name"])
			var text := str(o["text"])
			if not name.begins_with(str(e["noun"]) + " ") or not name.ends_with(", " + adj):
				problems.append("name '%s'" % name)
			if text.contains("{") or text.contains("}") or text.contains("  ") or text.contains(".."):
				problems.append("text '%s'" % text)
			if text.substr(0, 1) != text.substr(0, 1).to_upper() or not text.ends_with("."):
				problems.append("sentence shape '%s'" % text)
			if _bad_number.search(text) != null:
				problems.append("number '%s'" % text)
			if problems.size() > 5:
				break
	_expect(problems.is_empty(), "all %d legal combinations render clean names and texts %s"
		% [FeatRewardDB.legal_combos().size(), problems.slice(0, 5)])

	var f := FeatRewardGenerator._build_option("close_dodge", "aegis", "arcane", "noise", 0.0, false)
	_expect(f["name"] == "Égida del Paso Justo, Arcana", "feminine agreement: '%s'" % f["name"])
	var m := FeatRewardGenerator._build_option("close_dodge", "veil", "arcane", "exhaustion", 0.0, false)
	_expect(m["name"] == "Velo del Paso Justo, Arcano", "masculine agreement: '%s'" % m["name"])
	_expect(FeatRewardGenerator.format_magnitude(0.8, 1) == "0,8", "decimal comma: 0,8")
	print("       sample: %s — %s" % [f["name"], f["text"]])
