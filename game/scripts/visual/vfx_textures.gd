class_name VfxTextures
extends RefCounted
## Cached, high-craft procedural particle & orb textures generated once at runtime.
##
## Giving every CPUParticles2D emitter crisp, specialized sprites (soft Gaussian
## glow, velocity-aligned needle sparks, 4-point arcane star flares, faceted ice
## shards, organic smoke puffs, metallic caltrop spikes) is what separates
## polished ARPG/MOBA VFX from flat squares or bare dots — with zero external
## PNG bloat and instant compatibility across Forward+, Mobile, Compatibility,
## and headless test runs.

static var _cache: Dictionary = {}


static func get_tex(kind: String) -> ImageTexture:
	if _cache.has(kind):
		return _cache[kind]
	var img: Image
	match kind:
		"soft_glow":
			img = _make_soft_glow(64)
		"spark_streak":
			img = _make_spark_streak(20, 64)
		"star_flare":
			img = _make_star_flare(64)
		"smoke_puff":
			img = _make_smoke_puff(64)
		"ice_shard":
			img = _make_ice_shard(28, 64)
		"metal_spike":
			img = _make_metal_spike(32)
		"orb_core":
			img = _make_orb_core(64)
		_:
			img = _make_soft_glow(64)
	var tex := ImageTexture.create_from_image(img)
	_cache[kind] = tex
	return tex


## Smooth Gaussian radial light glow (hot center fading softly to 0 at edges).
static func _make_soft_glow(sz: int) -> Image:
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half := float(sz) * 0.5
	for y in sz:
		for x in sz:
			var dx := (float(x) + 0.5 - half) / half
			var dy := (float(y) + 0.5 - half) / half
			var r2 := dx * dx + dy * dy
			if r2 >= 1.0:
				continue
			var edge_fade := clampf(1.0 - r2, 0.0, 1.0)
			var a := exp(-r2 * 4.2) * edge_fade
			var core := exp(-r2 * 14.0)
			var c := clampf(0.82 + 0.18 * core, 0.0, 1.0)
			img.set_pixel(x, y, Color(c, c, c, clampf(a, 0.0, 1.0)))
	return img


## Elongated hot needle/diamond streak pointing along +Y (matches CPUParticles2D
## `particle_flag_align_y = true` so sparks always align cleanly along velocity).
static func _make_spark_streak(w: int, h: int) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var hw := float(w) * 0.5
	var hh := float(h) * 0.5
	for y in h:
		for x in w:
			var nx := (float(x) + 0.5 - hw) / hw
			var ny := (float(y) + 0.5 - hh) / hh
			# Taper thickness cleanly toward both ends, slightly fuller near leading tip (+Y).
			var taper := clampf(1.0 - absf(ny - 0.12) / 1.12, 0.0, 1.0)
			taper = pow(taper, 1.35)
			if taper <= 0.001:
				continue
			var d_x := absf(nx) / maxf(taper, 0.01)
			if d_x >= 1.0:
				continue
			var a := pow(1.0 - d_x, 1.8) * pow(taper, 0.5)
			var hot := exp(-(d_x * d_x * 6.0 + (ny - 0.15) * (ny - 0.15) * 2.0))
			var v := clampf(0.75 + 0.25 * hot, 0.0, 1.0)
			img.set_pixel(x, y, Color(v, v, v, clampf(a, 0.0, 1.0)))
	return img


## Crisp 4-point arcane star glint with soft radiant core.
static func _make_star_flare(sz: int) -> Image:
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half := float(sz) * 0.5
	for y in sz:
		for x in sz:
			var dx := (float(x) + 0.5 - half) / half
			var dy := (float(y) + 0.5 - half) / half
			var r := sqrt(dx * dx + dy * dy)
			if r >= 1.0:
				continue
			var ray_h := exp(-absf(dy) * 14.0) * exp(-absf(dx) * 3.0)
			var ray_v := exp(-absf(dx) * 14.0) * exp(-absf(dy) * 3.0)
			var diag := exp(-absf(dx - dy) * 18.0) * exp(-absf(dx + dy) * 5.0) * 0.35 \
				+ exp(-absf(dx + dy) * 18.0) * exp(-absf(dx - dy) * 5.0) * 0.35
			var core := exp(-(r * r) * 12.0)
			var a := clampf((maxf(maxf(ray_h, ray_v), diag) + core) * (1.0 - r), 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	return img


## Soft organic billowing puff (frost mist, fire smoke, impact dust).
static func _make_smoke_puff(sz: int) -> Image:
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half := float(sz) * 0.5
	var lobes: Array[Vector3] = [
		Vector3(0.0, 0.0, 0.56),
		Vector3(-0.24, -0.14, 0.42),
		Vector3(0.26, -0.10, 0.40),
		Vector3(-0.14, 0.22, 0.38),
		Vector3(0.20, 0.20, 0.36),
	]
	for y in sz:
		for x in sz:
			var nx := (float(x) + 0.5 - half) / half
			var ny := (float(y) + 0.5 - half) / half
			var density := 0.0
			for lobe: Vector3 in lobes:
				var d: float = Vector2(nx - lobe.x, ny - lobe.y).length() / lobe.z
				if d < 1.0:
					density += pow(1.0 - d * d, 2.0) * 0.52
			var edge := clampf(1.0 - (nx * nx + ny * ny), 0.0, 1.0)
			var a := clampf(density * edge, 0.0, 1.0)
			if a > 0.004:
				# Subtle top-left highlight so smoke/frost mist has soft volume.
				var shade := clampf(0.86 - ny * 0.14 - nx * 0.08, 0.65, 1.0)
				img.set_pixel(x, y, Color(shade, shade, shade, a))
	return img


## Sharp faceted crystalline diamond shard pointing along +Y (for Frost Nova).
static func _make_ice_shard(w: int, h: int) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var hw := float(w) * 0.5
	var hh := float(h) * 0.5
	for y in h:
		for x in w:
			var nx := (float(x) + 0.5 - hw) / hw
			var ny := (float(y) + 0.5 - hh) / hh
			# Elongated kite diamond: sharper tip at top (-Y), shorter tail (+Y).
			var half_w := (1.0 - absf(ny + 0.18) / 0.82) if ny < -0.18 else (1.0 - (ny + 0.18) / 1.18)
			half_w = clampf(half_w, 0.0, 1.0)
			var ax := absf(nx)
			if half_w <= 0.001 or ax > half_w:
				continue
			var edge_aa := clampf((half_w - ax) * 6.0, 0.0, 1.0)
			# Faceted specular ridge down the middle (+bright left facet, cool right facet).
			var ridge := exp(-ax * 5.0)
			var facet := 1.0 if nx < 0.0 else 0.78
			var lum := clampf(facet * 0.78 + ridge * 0.30, 0.0, 1.0)
			img.set_pixel(x, y, Color(lum, lum, 1.0, edge_aa))
	return img


## Crisp metallic 3-prong caltrop / steel shard (for Caltrops burst).
static func _make_metal_spike(sz: int) -> Image:
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half := float(sz) * 0.5
	var tips: Array[Vector2] = [
		Vector2(0.0, -0.88),
		Vector2(-0.76, 0.58),
		Vector2(0.76, 0.58),
	]
	for y in sz:
		for x in sz:
			var p := Vector2((float(x) + 0.5 - half) / half, (float(y) + 0.5 - half) / half)
			var best_cov := 0.0
			var best_lum := 0.75
			for tip: Vector2 in tips:
				var seg_len: float = tip.length()
				var dir: Vector2 = tip / seg_len
				var proj := clampf(p.dot(dir), 0.0, seg_len)
				var t := proj / seg_len
				var perp_d := (p - dir * proj).length()
				var thick := lerpf(0.24, 0.04, t)
				if perp_d < thick:
					var cov := clampf((thick - perp_d) * 14.0, 0.0, 1.0)
					if cov > best_cov:
						best_cov = cov
						best_lum = lerpf(0.62, 1.0, t)
			if best_cov > 0.01:
				img.set_pixel(x, y, Color(best_lum, best_lum, minf(best_lum + 0.06, 1.0), best_cov))
	return img


## Luminous magic projectile core orb (used as FxSprite texture so validate_visuals passes
## and layered with vfx_orb.gdshader for live plasma motion).
static func _make_orb_core(sz: int) -> Image:
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half := float(sz) * 0.5
	for y in sz:
		for x in sz:
			var dx := (float(x) + 0.5 - half) / half
			var dy := (float(y) + 0.5 - half) / half
			var r := sqrt(dx * dx + dy * dy)
			if r >= 1.0:
				continue
			var halo := exp(-r * r * 3.8) * (1.0 - r)
			var core := smoothstep(0.46, 0.08, r)
			var a := clampf(halo * 0.85 + core * 0.95, 0.0, 1.0)
			var v := clampf(0.70 + 0.30 * core, 0.0, 1.0)
			img.set_pixel(x, y, Color(v, v, v, a))
	return img
