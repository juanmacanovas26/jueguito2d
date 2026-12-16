class_name FeatRewardDB
extends RefCounted
## The pieces a feat ("hazaña") reward is assembled from, as data.
## Design: docs/HAZANAS.md.
##
## A reward is exactly one piece of each kind:
##
##   trigger   WHEN it fires       ("cuando esquivás un golpe en el último instante")
##   effect    WHAT it does        ("te cubre una égida que absorbe ...")
##   modifier  an extra twist      ("y además te devuelve algo de maná")
##   drawback  what it costs you   ("Pero durante 3 s no recuperás estamina")
##
## POWER BUDGET. Every piece carries an integer `cost`; drawbacks are negative.
## A combination is legal only if the four costs add up to a value inside
## [BUDGET_MIN, BUDGET_MAX] and no two of its pieces appear together in
## INCOMPATIBLE. That is the "same power for everyone, different shape" rule
## (docs/GDD.md, horizontal power): the generator can only ever hand out legal
## combinations, and validate_feat_rewards walks every one of them.
##
## PER-CHARACTER VARIATION. Each generated reward also gets a variation in
## [-VARIATION, +VARIATION] that scales the effect's magnitude AND the trigger's
## internal recharge by the same factor, so magnitude / recharge — the power
## over time — never moves. Two characters with the same pieces still feel
## different without either being stronger.
##
## Every archetype tag (melee / ranged / magic) is carried by three effects
## (melee: aegis, surge, cleave; ranged: veil, mark, sting; magic: burst,
## chain, echo) plus sap for nobody in particular, so no archetype is offered
## its own kind of reward noticeably less often than another.
##
## TAGS use one shared vocabulary (TAGS) so the same words can describe the
## player's style profile, SkillDB abilities and feats themselves.
##
## SERVER NOTE: this table, like the feat conditions, must never ship to the
## client once there is a server. The client only ever receives the rendered
## name/text of the options it is offered.
##
## Ids are unique ACROSS kinds, so INCOMPATIBLE can name any two pieces.

const BUDGET_MIN := 7
const BUDGET_MAX := 8
const VARIATION := 0.15

const KINDS := ["trigger", "effect", "modifier", "drawback"]

## The shared tag vocabulary. Order matters: anything that iterates tags
## (profile normalisation, hashing) walks this array, never a Dictionary's
## insertion order, so results do not depend on how a caller built its input.
const TAGS := [
	"melee", "ranged", "magic",
	"area", "single",
	"control", "mobility", "defense", "sustain", "burst",
]

## `icd` is the base internal recharge, in seconds. Rarer triggers cost less
## and recharge slower.
const TRIGGERS := {
	"last_breath": {
		"cost": 1, "tags": ["defense", "sustain"], "icd": 90.0,
		"text": "cuando te quedás con menos de un quinto de la vida",
		"name": "del Último Aliento",
	},
	"close_dodge": {
		"cost": 3, "tags": ["mobility"], "icd": 20.0,
		"text": "cuando esquivás un golpe en el último instante",
		"name": "del Paso Justo",
	},
	"clean_block": {
		"cost": 2, "tags": ["defense", "melee"], "icd": 25.0,
		"text": "cuando bloqueás un golpe justo a tiempo",
		"name": "de la Guardia Firme",
	},
	"interrupt": {
		"cost": 2, "tags": ["control"], "icd": 30.0,
		"text": "cuando le cortás un lanzamiento a un enemigo",
		"name": "del Grito Cortado",
	},
	"dangerous_kill": {
		"cost": 1, "tags": ["burst"], "icd": 45.0,
		"text": "cuando derribás a un enemigo que podía matarte",
		"name": "del Cazador",
	},
	"long_shot": {
		"cost": 3, "tags": ["ranged", "single"], "icd": 15.0,
		"text": "cuando acertás un golpe desde lejos",
		"name": "de la Mira Lejana",
	},
	"moving_spell": {
		"cost": 2, "tags": ["magic", "single"], "icd": 18.0,
		"text": "cuando acertás un hechizo a un enemigo en movimiento",
		"name": "del Blanco Móvil",
	},
}

## `noun` + `gender` ("m"/"f") name the reward and pick the modifier's
## adjective form. `{mag}` in `text` is replaced by the varied magnitude,
## formatted with `mag_decimals` decimals (decimal comma, rioplatense).
const EFFECTS := {
	"aegis": {
		"cost": 4, "tags": ["defense", "melee"], "noun": "Égida", "gender": "f",
		"magnitude": 18.0, "mag_decimals": 0,
		"text": "te cubre una égida que absorbe daño equivalente al {mag} % de tu vida",
	},
	"veil": {
		"cost": 5, "tags": ["mobility", "ranged"], "noun": "Velo", "gender": "m",
		"magnitude": 0.8, "mag_decimals": 1,
		"text": "un velo te vuelve intocable durante {mag} s",
	},
	"burst": {
		"cost": 4, "tags": ["area", "burst", "magic"], "noun": "Estallido", "gender": "m",
		"magnitude": 120.0, "mag_decimals": 0,
		"text": "estalla a tu alrededor una onda que inflige el {mag} % de tu daño base",
	},
	"mark": {
		"cost": 3, "tags": ["single", "burst", "ranged"], "noun": "Marca", "gender": "f",
		"magnitude": 40.0, "mag_decimals": 0,
		"text": "el enemigo más cercano queda marcado y tu próximo golpe contra él inflige un {mag} % más de daño",
	},
	"surge": {
		"cost": 3, "tags": ["mobility", "melee"], "noun": "Impulso", "gender": "m",
		"magnitude": 35.0, "mag_decimals": 0,
		"text": "te recorre un impulso que te da un {mag} % más de velocidad durante 3 s",
	},
	"chain": {
		"cost": 4, "tags": ["control", "magic"], "noun": "Cadena", "gender": "f",
		"magnitude": 1.2, "mag_decimals": 1,
		"text": "una cadena espectral inmoviliza al enemigo más cercano durante {mag} s",
	},
	"echo": {
		"cost": 5, "tags": ["magic", "area"], "noun": "Eco", "gender": "m",
		"magnitude": 50.0, "mag_decimals": 0,
		"text": "tu última habilidad se repite sola con el {mag} % de su potencia",
	},
	"sap": {
		"cost": 4, "tags": ["sustain"], "noun": "Savia", "gender": "f",
		"magnitude": 15.0, "mag_decimals": 0,
		"text": "te recorre una savia que te cura el {mag} % de tu vida en 4 s",
	},
	"sting": {
		"cost": 3, "tags": ["ranged", "single"], "noun": "Aguijón", "gender": "m",
		"magnitude": 90.0, "mag_decimals": 0,
		"text": "sale disparado un aguijón hacia el enemigo más cercano que inflige el {mag} % de tu daño base",
	},
	"cleave": {
		"cost": 4, "tags": ["melee", "area"], "noun": "Tajo", "gender": "m",
		"magnitude": 110.0, "mag_decimals": 0,
		"text": "un tajo en arco golpea a todos los que tenés delante con el {mag} % de tu daño base",
	},
}

## `adj` holds both forms; the effect's gender picks one ("Égida ..., Arcana",
## "Velo ..., Arcano"). Invariable adjectives repeat the same word.
const MODIFIERS := {
	"bloody": {
		"cost": 3, "tags": ["sustain", "melee"],
		"adj": {"m": "Sangriento", "f": "Sangrienta"},
		"text": "y además cada golpe que des en los 3 s siguientes te devuelve algo de vida",
	},
	"frozen": {
		"cost": 2, "tags": ["control", "magic"],
		"adj": {"m": "Helado", "f": "Helada"},
		"text": "y además deja una escarcha que ralentiza a los enemigos cercanos",
	},
	"swift": {
		"cost": 2, "tags": ["mobility"],
		"adj": {"m": "Veloz", "f": "Veloz"},
		"text": "y además te da un instante de velocidad extra",
	},
	"wide": {
		"cost": 2, "tags": ["area"],
		"adj": {"m": "Amplio", "f": "Amplia"},
		"text": "y además abarca un área mayor",
	},
	"tenacious": {
		"cost": 1, "tags": ["defense", "sustain"],
		"adj": {"m": "Tenaz", "f": "Tenaz"},
		"text": "y además te deja firme: nada te derriba durante 2 s",
	},
	"precise": {
		"cost": 2, "tags": ["single", "ranged"],
		"adj": {"m": "Certero", "f": "Certera"},
		"text": "y además tu siguiente golpe es crítico seguro",
	},
	"heavy": {
		"cost": 1, "tags": ["melee", "control"],
		"adj": {"m": "Pesado", "f": "Pesada"},
		"text": "y además empuja hacia atrás a los enemigos cercanos",
	},
	"arcane": {
		"cost": 1, "tags": ["magic"],
		"adj": {"m": "Arcano", "f": "Arcana"},
		"text": "y además te devuelve algo de maná",
	},
}

## Tags on a drawback name what it hurts. The generator does not weight
## drawbacks by profile (a reward should not systematically punish your own
## build, nor systematically spare it); the tags are for INCOMPATIBLE and docs.
const DRAWBACKS := {
	"bloodletting": {"cost": -2, "tags": ["sustain"], "text": "te cuesta un 5 % de tu vida al activarse"},
	"exhaustion": {"cost": -1, "tags": ["melee", "mobility"], "text": "durante 3 s no recuperás estamina"},
	"silence": {"cost": -2, "tags": ["magic"], "text": "durante 2 s no podés lanzar hechizos"},
	"sluggish": {"cost": -2, "tags": ["mobility"], "text": "durante 3 s te movés más lento"},
	"broken_guard": {"cost": -1, "tags": ["defense", "melee"], "text": "durante 3 s no podés bloquear"},
	"exposed": {"cost": -3, "tags": ["defense"], "text": "durante 4 s recibís un 15 % más de daño"},
	"blinded": {"cost": -2, "tags": ["ranged"], "text": "durante 2 s no podés disparar"},
	"noise": {"cost": -1, "tags": ["defense"], "text": "los enemigos cercanos se fijan en vos"},
	"mind_drain": {"cost": -1, "tags": ["magic"], "text": "te cuesta 15 de maná al activarse"},
}

## Pairs that may never share a reward: they cancel each other out, stack
## into something degenerate, or make the text contradict itself.
const INCOMPATIBLE := [
	["aegis", "exposed"],               # shield then take more damage: cancels out
	["echo", "silence"],                # repeats your skill, then forbids casting
	["sting", "blinded"],               # fires a projectile, then forbids shooting
	["surge", "sluggish"],              # speed up, then slow down
	["veil", "noise"],                  # untargetable yet drawing every enemy
	["last_breath", "bloodletting"],    # costs life on a low-life trigger: self-kill loop
	["clean_block", "broken_guard"],    # disables its own trigger
	["moving_spell", "silence"],        # disables its own trigger
	["long_shot", "blinded"],           # disables its own trigger
	["bloody", "sap"],                  # stacked sustain
	["frozen", "chain"],                # stacked crowd control
	["heavy", "chain"],                 # pushes away what it just rooted
	["wide", "mark"],                   # single-target mark over an area
	["precise", "mark"],                # two guaranteed boosts on one hit: one-shot
	["swift", "surge"],                 # stacked speed: endless kiting
	["arcane", "mind_drain"],           # gives mana, takes mana
]

static var _legal_cache: Array = []
static var _by_effect_cache: Dictionary = {}


static func table(kind: String) -> Dictionary:
	match kind:
		"trigger": return TRIGGERS
		"effect": return EFFECTS
		"modifier": return MODIFIERS
		"drawback": return DRAWBACKS
	return {}


static func piece(kind: String, id: String) -> Dictionary:
	return table(kind).get(id, {})


static func kind_of(id: String) -> String:
	for kind in KINDS:
		if table(kind).has(id):
			return kind
	return ""


static func combo_cost(trigger: String, effect: String, modifier: String, drawback: String) -> int:
	return (int(TRIGGERS[trigger]["cost"]) + int(EFFECTS[effect]["cost"])
		+ int(MODIFIERS[modifier]["cost"]) + int(DRAWBACKS[drawback]["cost"]))


static func is_incompatible(a: String, b: String) -> bool:
	for pair in INCOMPATIBLE:
		if (pair[0] == a and pair[1] == b) or (pair[0] == b and pair[1] == a):
			return true
	return false


static func is_legal(trigger: String, effect: String, modifier: String, drawback: String) -> bool:
	if not (TRIGGERS.has(trigger) and EFFECTS.has(effect)
			and MODIFIERS.has(modifier) and DRAWBACKS.has(drawback)):
		return false
	var cost := combo_cost(trigger, effect, modifier, drawback)
	if cost < BUDGET_MIN or cost > BUDGET_MAX:
		return false
	var ids := [trigger, effect, modifier, drawback]
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			if is_incompatible(ids[i], ids[j]):
				return false
	return true


## Every legal [trigger, effect, modifier, drawback], in table order.
## Computed once; the tables are const.
static func legal_combos() -> Array:
	if _legal_cache.is_empty():
		for t in TRIGGERS:
			for e in EFFECTS:
				for m in MODIFIERS:
					for d in DRAWBACKS:
						if is_legal(t, e, m, d):
							_legal_cache.append([t, e, m, d])
	return _legal_cache


## effect id -> Array of legal [trigger, modifier, drawback] completions.
static func completions_for(effect: String) -> Array:
	if _by_effect_cache.is_empty():
		for e in EFFECTS:
			_by_effect_cache[e] = []
		for c in legal_combos():
			_by_effect_cache[c[1]].append([c[0], c[2], c[3]])
	return _by_effect_cache.get(effect, [])
