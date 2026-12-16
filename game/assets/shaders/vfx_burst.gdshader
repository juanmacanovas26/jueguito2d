shader_type canvas_item;
render_mode blend_mix;
// Analytical GPU SDF burst & slash VFX shader for SkillImpactFx.
// Uses rich-chroma emissive alpha compositing (blend_mix) so fire-crimson,
// arcane-violet, frost-sapphire, metallic steel, and royal gold keep full
// AAA saturation over bright green grass as well as dark dungeon floors.
//
// u_mode:
//   0 = SHOCKWAVE / MAGIC HIT (crisp expanding ring + core flash)
//   1 = FROST_NOVA (hexagonal frost rune ring + expanding ice shockwave + ground chill)
//   2 = FIRE_BURST (roaring turbulent fireball corona + double heat shockwave)
//   3 = WHIRLWIND (high-speed dual 360-degree razor crescent slash trails)
//   4 = SMITE_PILLAR (descending divine vertical beam + radiant ground shockwave)
//   5 = SHOULDER_SHOCK (heavy kinetic slam ring + radial pressure streaks)

const float K_PI = 3.14159265359;

uniform int u_mode = 0;
uniform float u_progress = 0.0; // 0..1 normalized lifetime
uniform vec3 u_core_color = vec3(1.0, 1.0, 1.0);
uniform vec3 u_mid_color = vec3(0.32, 0.82, 1.0);
uniform vec3 u_outer_color = vec3(0.08, 0.36, 0.92);

float ease_out_cubic(float x) {
	float inv = 1.0 - clamp(x, 0.0, 1.0);
	return 1.0 - inv * inv * inv;
}

float ease_out_expo(float x) {
	return (x >= 1.0) ? 1.0 : 1.0 - pow(2.0, -9.0 * x);
}

vec3 color_ramp(float mid_m, float core_m) {
	vec3 c = mix(u_outer_color, u_mid_color, clamp(mid_m, 0.0, 1.0));
	return mix(c, u_core_color, clamp(core_m, 0.0, 1.0));
}

void fragment() {
	float t = clamp(u_progress, 0.0, 1.0);
	vec2 p = (UV - vec2(0.5)) * 2.0;
	float r = length(p);
	float ang = atan(p.y, p.x);

	vec3 col = vec3(0.0);
	float alpha = 0.0;

	if (u_mode == 0) {
		// 0: Crisp magic / arrow / caltrop impact shockwave + radiant star flash
		float e = ease_out_cubic(t);
		float ring_r = mix(0.14, 0.92, e);
		float thick = mix(0.14, 0.032, t);
		float ring = exp(-pow((r - ring_r) / max(thick, 0.01), 2.0)) * (1.0 - t * 0.92);
		float ring_core = exp(-pow((r - ring_r) / max(thick * 0.38, 0.008), 2.0)) * (1.0 - t);
		float core = exp(-r * r * 11.0) * pow(1.0 - t, 2.1);
		float ray_glint = (exp(-abs(p.y) * 14.0) * exp(-abs(p.x) * 3.2)
			+ exp(-abs(p.x) * 14.0) * exp(-abs(p.y) * 3.2)) * pow(1.0 - t, 2.0) * 0.80;
		alpha = clamp(ring * 0.92 + core + ray_glint, 0.0, 1.0);
		col = color_ramp(ring * 0.85 + core * 0.6, core * 0.95 + ring_core * 0.65 + ray_glint * 0.85);

	} else if (u_mode == 1) {
		// 1: FROST_NOVA — crystalline hexagonal rune burst + double ice shockwave
		float e = ease_out_expo(t);
		float fade = smoothstep(1.0, 0.32, t);
		float r1 = mix(0.10, 0.94, e);
		float w1 = mix(0.12, 0.032, t);
		float wave1 = exp(-pow((r - r1) / w1, 2.0)) * (1.0 - t * 0.85);
		float wave_core = exp(-pow((r - r1) / (w1 * 0.35), 2.0)) * (1.0 - t * 0.85);
		float hex_a = mod(ang + K_PI / 6.0, K_PI / 3.0) - K_PI / 6.0;
		float hex_r = r * cos(hex_a);
		float rune_edge = smoothstep(0.042, 0.008, abs(hex_r - 0.72 * e)) * fade * 0.90;
		float spoke_d = abs(sin(ang * 3.0)) * r;
		float spokes = smoothstep(0.055, 0.006, spoke_d) * smoothstep(0.94 * e, 0.14 * e, r) * smoothstep(0.04, 0.18, r) * pow(1.0 - t, 1.3);
		float glaze = smoothstep(0.92 * e, 0.15, r) * 0.38 * fade;
		float flash = exp(-r * r * 7.5) * pow(1.0 - t, 2.5);
		alpha = clamp(wave1 * 0.94 + rune_edge * 0.88 + spokes * 0.85 + glaze + flash, 0.0, 1.0);
		col = color_ramp(wave1 * 0.85 + rune_edge * 0.9 + spokes * 0.75, flash * 1.0 + wave_core * 0.75 + rune_edge * 0.55 + spokes * 0.55);

	} else if (u_mode == 2) {
		// 2: FIRE_BURST — rich scorching molten crimson-orange fireball detonation!
		float e = ease_out_cubic(t);
		float fade = pow(1.0 - t, 1.15);
		float turb = 0.5 + 0.5 * sin(ang * 7.0 + t * 8.0 + r * 6.0) * cos(ang * 4.0 - t * 6.0);
		float fire_r = r - (turb - 0.5) * 0.17;
		float fireball = smoothstep(mix(0.32, 0.96, e), 0.12, fire_r) * fade;
		float ring_r = mix(0.16, 0.94, ease_out_expo(t));
		float shock = exp(-pow((fire_r - ring_r) / mix(0.15, 0.04, t), 2.0)) * (1.0 - t * 0.9);
		float core = exp(-r * r * 8.5) * pow(1.0 - t, 1.9);
		alpha = clamp(fireball * 0.92 + shock * 0.95 + core, 0.0, 1.0);
		col = color_ramp(fireball * (0.35 + 0.65 * turb) + shock * 0.85, core * 1.0 + shock * 0.45);

	} else if (u_mode == 3) {
		// 3: WHIRLWIND — high-speed dual razor steel & fiery-gold crescent blade slashes!
		float spin = t * 10.5;
		float fade = smoothstep(0.0, 0.12, t) * smoothstep(1.0, 0.42, t);
		float blade_band = smoothstep(0.36, 0.72, r) * smoothstep(0.98, 0.82, r);
		float a1 = fract((ang - spin) / (2.0 * K_PI));
		float a2 = fract((ang - spin + K_PI) / (2.0 * K_PI));
		float arc1 = smoothstep(0.24, 0.98, a1) * smoothstep(1.0, 0.94, a1);
		float arc2 = smoothstep(0.34, 0.98, a2) * smoothstep(1.0, 0.94, a2);
		float slash = max(arc1, arc2 * 0.88) * blade_band;
		float razor = max(pow(arc1, 2.2), pow(arc2, 2.2)) * exp(-pow((r - 0.86) / 0.045, 2.0));
		float inner_vortex = exp(-pow((r - 0.54) / 0.08, 2.0)) * (0.35 + 0.35 * sin(ang * 2.0 - spin * 1.4)) * 0.45;
		alpha = clamp((slash * 0.95 + razor + inner_vortex) * fade, 0.0, 1.0);
		col = color_ramp(slash * 0.85 + razor * 0.5, razor * 0.95);

	} else if (u_mode == 4) {
		// 4: SMITE_PILLAR — royal gold & white descending divine pillar + ground shockwave!
		vec2 impact_uv = vec2(0.5, 0.82);
		vec2 dp = UV - impact_uv;
		float gr = length(vec2(dp.x * 2.6, dp.y * 5.2));
		float e = ease_out_expo(t);
		float ring_r = mix(0.08, 0.96, e);
		float ground_ring = exp(-pow((gr - ring_r) / mix(0.14, 0.032, t), 2.0)) * (1.0 - t * 0.92);
		float ground_flash = exp(-gr * gr * 5.5) * pow(1.0 - t, 2.0);

		float above = smoothstep(impact_uv.y + 0.04, impact_uv.y - 0.02, UV.y);
		float top_fade = smoothstep(0.0, 0.14, UV.y);
		float beam_w = mix(0.13, 0.022, pow(t, 0.7));
		float crackle = sin(UV.y * 38.0 - t * 28.0) * 0.012 * (1.0 - t);
		float bx = abs(dp.x + crackle);
		float beam_outer = exp(-pow(bx / max(beam_w * 2.4, 0.01), 2.0)) * above * top_fade * (1.0 - t * 0.92);
		float beam_core = exp(-pow(bx / max(beam_w * 0.72, 0.008), 2.0)) * above * top_fade * pow(1.0 - t, 1.2);

		alpha = clamp(beam_outer * 0.92 + beam_core + ground_ring * 0.92 + ground_flash, 0.0, 1.0);
		col = color_ramp(beam_outer * 0.85 + ground_ring * 0.85 + ground_flash * 0.5, beam_core * 0.95 + ground_flash * 0.85);

	} else if (u_mode == 5) {
		// 5: SHOULDER_SHOCK — heavy kinetic orange-amber slam ring + radial pressure lines
		float e = ease_out_expo(t);
		float ring_r = mix(0.14, 0.95, e);
		float thick = mix(0.16, 0.032, t);
		float wave = exp(-pow((r - ring_r) / thick, 2.0)) * (1.0 - t * 0.92);
		float wave2 = exp(-pow((r - ring_r * 0.68) / (thick * 0.8), 2.0)) * pow(1.0 - t, 1.4) * 0.70;
		float rays = pow(0.5 + 0.5 * sin(ang * 12.0 + 0.4), 6.0) * smoothstep(0.95 * e, 0.25 * e, r) * smoothstep(0.08, 0.22, r) * pow(1.0 - t, 1.6);
		float flash = exp(-r * r * 8.0) * pow(1.0 - t, 2.2);
		alpha = clamp(wave * 0.94 + wave2 * 0.85 + rays * 0.80 + flash, 0.0, 1.0);
		col = color_ramp(wave * 0.85 + rays * 0.80 + wave2 * 0.5, flash * 0.95 + wave * 0.35);
	}

	if (alpha <= 0.003) {
		discard;
	}
	COLOR = vec4(col, alpha);
}
