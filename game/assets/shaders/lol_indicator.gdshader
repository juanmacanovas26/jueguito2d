shader_type canvas_item;
render_mode blend_mix;
// League-of-Legends-authentic GPU SDF spell targeting & range indicator shader.
//
// Evaluates exact analytical signed-distance fields in world-pixel coordinates
// for every SkillDB.IndicatorShape, giving sub-pixel anti-aliased frosted-glass
// sapphire-cyan geometry, dark-navy outer contrast halos (so indicators pop
// sharply on bright grass), smooth inward Fresnel luminescence, beveled
// spearhead arrowheads with luminous inner V-flares, and crimson blocked shift.
//
// Shape indices match SkillDB.IndicatorShape:
//   0 = LINE, 1 = CONE, 2 = CIRCLE_AOE, 3 = SELF_AOE,
//   4 = RING_AOE, 5 = DASH, 6 = TARGET, 7 = VECTOR

const float K_PI = 3.14159265359;

uniform vec2 u_rect_pos = vec2(0.0);
uniform vec2 u_rect_size = vec2(512.0);

uniform int u_shape = 0;
uniform vec2 u_origin = vec2(0.0);
uniform vec2 u_target = vec2(100.0, 0.0);
uniform vec2 u_dir = vec2(1.0, 0.0);

uniform float u_cast_range = 200.0;
uniform float u_radius = 48.0;
uniform float u_inner_radius = 24.0;
uniform float u_half_width = 13.5;
uniform float u_length = 220.0;
uniform float u_spread = 0.55;
uniform float u_end_radius = 0.0;
uniform int u_proj_count = 1;

uniform float u_out_of_range = 0.0;
uniform float u_blocked = 0.0;
uniform float u_has_lock = 0.0;
uniform float u_time = 0.45;

// Up to 6 live enemy ground lock-on rings (fixed uniforms for universal GLSL ES 3.0 safety).
uniform int u_lock_count = 0;
uniform vec2 u_lock0 = vec2(0.0);
uniform vec2 u_lock1 = vec2(0.0);
uniform vec2 u_lock2 = vec2(0.0);
uniform vec2 u_lock3 = vec2(0.0);
uniform vec2 u_lock4 = vec2(0.0);
uniform vec2 u_lock5 = vec2(0.0);

vec4 blend_over(vec4 dst, vec3 src_rgb, float src_a) {
	float sa = clamp(src_a, 0.0, 1.0);
	float out_a = sa + dst.a * (1.0 - sa);
	float safe_a = max(out_a, 0.00001);
	vec3 out_rgb = (src_rgb * sa + dst.rgb * (dst.a * (1.0 - sa))) / safe_a;
	return vec4(out_rgb, out_a);
}

float sd_segment(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / max(dot(ba, ba), 0.00001), 0.0, 1.0);
	return length(pa - ba * h);
}

void get_palette(float blk, out vec3 c_shadow, out vec3 c_fill, out vec3 c_glow, out vec3 c_rim, out vec3 c_hot) {
	c_shadow = mix(vec3(0.01, 0.08, 0.18), vec3(0.16, 0.01, 0.02), blk);
	c_fill   = mix(vec3(0.06, 0.44, 0.82), vec3(0.78, 0.09, 0.12), blk);
	c_glow   = mix(vec3(0.18, 0.74, 1.00), vec3(1.00, 0.24, 0.22), blk);
	c_rim    = mix(vec3(0.72, 0.95, 1.00), vec3(1.00, 0.78, 0.76), blk);
	c_hot    = mix(vec3(0.96, 0.99, 1.00), vec3(1.00, 0.96, 0.95), blk);
}

vec4 eval_range_ring(vec2 p, vec2 ox, float R, float aim_ang, bool subtle, float out_of_range,
		vec3 c_shadow, vec3 c_fill, vec3 c_glow, vec3 c_rim, vec3 c_hot) {
	if (R <= 1.0) {
		return vec4(0.0);
	}
	vec2 dp = p - ox;
	float r = length(dp);
	float d = r - R;
	float am = subtle ? 0.42 : 1.0;

	vec4 col = vec4(0.0);
	// 1) Dark outer contrast halo
	float sh_a = exp(-max(d, 0.0) * 0.55) * smoothstep(-1.0, 0.6, d) * 0.42 * am;
	col = blend_over(col, c_shadow, sh_a);

	// 2) Faint interior tint + smooth inward rim haze
	float inside = smoothstep(0.8, -0.8, d);
	float band_w = max(R * 0.16, 14.0);
	float rim_in = exp(-max(-d, 0.0) / band_w) * inside;
	float fill_a = (0.032 + 0.22 * pow(rim_in, 1.7)) * inside * am;
	col = blend_over(col, mix(c_fill, c_glow, rim_in * 0.5), fill_a);

	// 3) Soft outer bloom
	col = blend_over(col, c_glow, exp(-abs(d) * 0.28) * 0.28 * am);

	// 4) Delicate etched inner ring (~4.5px inside)
	col = blend_over(col, c_rim, smoothstep(1.1, 0.2, abs(d + 4.5)) * 0.24 * am);

	// 5) Crisp outer border
	col = blend_over(col, c_rim, smoothstep(1.55, 0.35, abs(d)) * 0.88 * am);

	// 6) Dynamic directional highlight gliding along the range rim toward the cursor
	if (!subtle) {
		float ang = atan(dp.y, dp.x);
		float ang_diff = abs(atan(sin(ang - aim_ang), cos(ang - aim_ang)));
		float span = mix(0.24, 0.42, out_of_range);
		float hi_ang = smoothstep(span, 0.0, ang_diff);
		float hi_line = smoothstep(2.2, 0.3, abs(d)) * hi_ang * mix(0.45, 0.95, out_of_range);
		col = blend_over(col, c_hot, hi_line);
	}
	return col;
}

vec4 eval_aoe_circle(vec2 p, vec2 cx, float R, bool show_center, float time_s,
		vec3 c_shadow, vec3 c_fill, vec3 c_glow, vec3 c_rim, vec3 c_hot) {
	vec2 dp = p - cx;
	float r = length(dp);
	float d = r - R;

	vec4 col = vec4(0.0);
	// 1) Dark outer contrast shadow halo
	float sh_a = exp(-max(d, 0.0) * 0.50) * smoothstep(-1.0, 0.8, d) * 0.54;
	col = blend_over(col, c_shadow, sh_a);

	// 2) Frosted sapphire interior + rich radial inner Fresnel glow
	float inside = smoothstep(0.8, -0.8, d);
	float rim_w = max(R * 0.36, 13.0);
	float fresnel = exp(-max(-d, 0.0) / rim_w) * inside;
	float fill_a = (0.18 + 0.38 * pow(fresnel, 1.40)) * inside;
	col = blend_over(col, mix(c_fill, c_glow, fresnel * 0.62), fill_a);

	// 3) Subtle outward breathing wave
	float wt = fract(time_s * 0.65);
	float wr = R * (0.18 + 0.80 * wt);
	float wave = smoothstep(3.5, 0.0, abs(r - wr)) * (1.0 - wt) * 0.22 * inside;
	col = blend_over(col, c_rim, wave);

	// 4) Soft outer bloom
	col = blend_over(col, c_glow, exp(-abs(d) * 0.26) * 0.32);

	// 5) Delicate concentric inner etched ring (~82% radius)
	float ir = max(R - 7.0, R * 0.82);
	col = blend_over(col, c_rim, smoothstep(1.1, 0.25, abs(r - ir)) * 0.32 * inside);

	// 6) 4 sleek tiny inward cardinal notches on the outer rim
	float ang = atan(dp.y, dp.x);
	float card_ang = abs(mod(ang + K_PI * 0.25, K_PI * 0.5) - K_PI * 0.25);
	float card_px = card_ang * max(r, 1.0);
	float notch_len = clamp(R * 0.12, 4.0, 7.0);
	float in_notch_r = smoothstep(R - notch_len - 1.0, R - notch_len, r) * smoothstep(R + 0.5, R - 0.5, r);
	float notch = smoothstep(1.3, 0.3, card_px) * in_notch_r * 0.72;
	col = blend_over(col, c_hot, notch);

	// 7) Razor-sharp frosted white-ice outer rim
	col = blend_over(col, c_rim, smoothstep(1.75, 0.35, abs(d)) * 0.96);
	col = blend_over(col, c_hot, smoothstep(0.95, 0.1, abs(d)) * 0.65);

	// 8) Delicate LoL center reticle
	if (show_center) {
		float cr = clamp(R * 0.14, 5.0, 8.5);
		float c_ring = smoothstep(1.15, 0.25, abs(r - cr)) * 0.52;
		float c_dot = smoothstep(2.4, 1.2, r) * 0.88;
		col = blend_over(col, c_hot, max(c_ring, c_dot));
	}
	return col;
}

vec4 eval_line_missile(vec2 p, vec2 ox, vec2 dir, float start_off, float len_val, float hw, float time_s,
		vec3 c_shadow, vec3 c_fill, vec3 c_glow, vec3 c_rim, vec3 c_hot) {
	if (len_val < 8.0) {
		return vec4(0.0);
	}
	vec2 rp = p - ox;
	float lx = rp.x * dir.x + rp.y * dir.y;
	float ly = -rp.x * dir.y + rp.y * dir.x;
	float aly = abs(ly);

	float head_len = min(len_val * 0.52, clamp(hw * 2.05, 22.0, 38.0));
	float wing_hw = hw * 1.38;
	float x_start = start_off;
	float x_tip = start_off + len_val;
	float x_neck = x_tip - head_len;

	// 1) Shaft SDF with rounded rear cradle
	float shaft_cx = 0.5 * (x_start + x_neck);
	float shaft_hl = max(0.5 * (x_neck - x_start), 1.0);
	vec2 q = vec2(abs(lx - shaft_cx) - shaft_hl, aly - hw);
	float d_shaft = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0);
	float d_rear_cap = length(vec2(lx - (x_start + hw * 0.65), ly)) - hw;
	if (lx < x_start + hw * 0.65) {
		d_shaft = d_rear_cap;
	}

	// 2) Sleek LoL beveled spearhead SDF
	vec2 e1 = vec2(x_tip - (x_neck - 3.0), -wing_hw);
	vec2 n1 = normalize(vec2(-e1.y, e1.x));
	float d_lead = (lx - x_tip) * n1.x + aly * n1.y;

	vec2 e2 = vec2(-3.0, wing_hw);
	vec2 n2 = normalize(vec2(-e2.y, e2.x));
	float d_back = (lx - x_neck) * n2.x + aly * n2.y;

	float d_head = max(d_lead, d_back);
	if (lx > x_tip && d_lead > 0.0) {
		d_head = length(vec2(lx - x_tip, aly));
	}
	if (lx < x_neck - 3.0 && aly > wing_hw) {
		d_head = length(vec2(lx - (x_neck - 3.0), aly - wing_hw));
	}

	float d = min(d_shaft, d_head);
	float base_fade = smoothstep(x_start - 2.0, x_start + 16.0, lx);

	vec4 col = vec4(0.0);
	// 1) Dark outer contrast halo
	float sh_a = exp(-max(d, 0.0) * 0.48) * smoothstep(-1.0, 0.8, d) * 0.58 * base_fade;
	col = blend_over(col, c_shadow, sh_a);

	// 2) Frosted sapphire body + lateral Fresnel + longitudinal brightness ramp
	float inside = smoothstep(0.8, -0.8, d);
	float long_t = clamp((lx - x_start) / max(len_val, 1.0), 0.0, 1.0);
	float long_grad = 0.58 + 0.58 * pow(long_t, 0.80);
	float fresnel = exp(-max(-d, 0.0) / max(hw * 0.78, 8.0)) * inside;
	float fill_a = (0.18 + 0.40 * pow(fresnel, 1.30)) * long_grad * inside * base_fade;
	col = blend_over(col, mix(c_fill, c_glow, fresnel * 0.60), fill_a);

	// 3) Subtle animated frosted energy sheen gliding forward
	float v_wave_pos = mod((lx + aly * 0.55) - time_s * 95.0, 58.0);
	float sheen = smoothstep(15.0, 0.0, abs(v_wave_pos - 29.0)) * inside
		* smoothstep(0.08, 0.28, long_t) * smoothstep(0.95, 0.76, long_t) * 0.18;
	col = blend_over(col, c_rim, sheen);

	// 4) Soft outer bloom
	col = blend_over(col, c_glow, exp(-abs(d) * 0.25) * 0.36 * base_fade);

	// 5) Delicate inner parallel etched rail
	col = blend_over(col, c_rim, smoothstep(1.0, 0.2, abs(d + 3.8)) * inside * 0.26 * long_grad * base_fade);

	// 6) Signature LoL glowing spearhead nose bloom + inner white-ice V-flare
	float nose_dist = length(vec2((lx - (x_tip - head_len * 0.38)) * 0.85, aly * 1.15));
	col = blend_over(col, c_rim, exp(-nose_dist / max(hw * 0.95, 10.0)) * inside * 0.52);

	float d_chev = sd_segment(vec2(lx, aly), vec2(x_tip - 5.0, 0.0), vec2(x_neck + 2.0, hw * 0.85));
	col = blend_over(col, c_glow, exp(-d_chev * 0.24) * 0.56 * inside);
	col = blend_over(col, c_hot, smoothstep(2.2, 0.4, d_chev) * 0.82 * inside);

	// 7) Razor-sharp frosted white-ice outer border
	col = blend_over(col, c_rim, smoothstep(1.75, 0.35, abs(d)) * 0.96 * base_fade);
	col = blend_over(col, c_hot, smoothstep(0.95, 0.1, abs(d)) * 0.65 * base_fade);
	return col;
}

vec4 eval_cone(vec2 p, vec2 ox, vec2 dir, float len_val, float spread, int proj_count, float time_s,
		vec3 c_shadow, vec3 c_fill, vec3 c_glow, vec3 c_rim, vec3 c_hot) {
	vec2 rp = p - ox;
	float lx = rp.x * dir.x + rp.y * dir.y;
	float ly = -rp.x * dir.y + rp.y * dir.x;
	float aly = abs(ly);
	float r = length(rp);
	float ang = atan(aly, lx);
	float half_s = spread * 0.5;
	float r_in = 14.0;

	float cs = cos(half_s);
	float ss = sin(half_s);
	float d_outer = r - len_val;
	float d_inner = r_in - r;
	float proj = clamp(lx * cs + aly * ss, r_in, len_val);
	float d_ray = length(vec2(lx - cs * proj, aly - ss * proj));
	float perp_side = -lx * ss + aly * cs;
	float d_inside = max(max(d_outer, d_inner), perp_side);
	float d_out_arc = (ang <= half_s) ? max(d_outer, d_inner) : d_ray;
	float d = (d_inside < 0.0) ? d_inside : min(d_out_arc, d_ray);

	float apex_fade = smoothstep(r_in - 2.0, r_in + 18.0, r);
	vec4 col = vec4(0.0);

	// 1) Dark outer contrast halo
	float sh_a = exp(-max(d, 0.0) * 0.48) * smoothstep(-1.0, 0.8, d) * 0.56 * apex_fade;
	col = blend_over(col, c_shadow, sh_a);

	// 2) Smooth radial frosted fill + all-edge Fresnel glow
	float inside = smoothstep(0.8, -0.8, d);
	float rad_t = clamp((r - r_in) / max(len_val - r_in, 1.0), 0.0, 1.0);
	float fresnel = exp(-max(-d, 0.0) / 17.0) * inside;
	float arc_boost = pow(rad_t, 2.1) * 0.28 * inside;
	float fill_a = (0.14 + 0.16 * rad_t + 0.36 * pow(fresnel, 1.30) + arc_boost) * inside * apex_fade;
	col = blend_over(col, mix(c_fill, c_glow, clamp(fresnel * 0.62 + arc_boost, 0.0, 0.85)), fill_a);

	// 3) Sweeping outward energy wave arc
	float wt = fract(time_s * 0.72);
	float wr = r_in + (len_val - r_in) * wt;
	col = blend_over(col, c_rim, smoothstep(6.0, 0.0, abs(r - wr)) * (1.0 - wt) * 0.24 * inside * apex_fade);

	// 4) Delicate concentric inner arc ~7.5px inside outer rim
	col = blend_over(col, c_rim, smoothstep(1.15, 0.25, abs(r - (len_val - 7.5))) * inside * 0.36);

	// 5) Subtle integrated projectile trajectory lines + rim tip ticks (Ashe W style)
	if (proj_count > 1) {
		for (int i = 0; i < 8; i++) {
			if (i >= proj_count) {
				break;
			}
			float pa = -half_s + spread * (float(i) / float(proj_count - 1));
			float pc = cos(pa);
			float ps = sin(pa);
			float pr = clamp(lx * pc + ly * ps, r_in + 6.0, len_val - 4.0);
			float dp = length(vec2(lx - pc * pr, ly - ps * pr));
			if (i > 0 && i < proj_count - 1) {
				col = blend_over(col, c_rim, smoothstep(1.4, 0.2, dp) * (0.20 + 0.28 * rad_t) * inside * apex_fade);
			}
			vec2 tip_v = vec2(pc, ps) * (len_val - 2.0);
			vec2 dtv = vec2(lx, ly) - tip_v;
			float tlx = dtv.x * pc + dtv.y * ps;
			float tly = abs(-dtv.x * ps + dtv.y * pc);
			float d_tick = sd_segment(vec2(tlx, tly), vec2(0.0, 0.0), vec2(-8.5, 4.5));
			col = blend_over(col, c_hot, smoothstep(1.5, 0.25, d_tick) * 0.85);
		}
	}

	// 6) Soft outer bloom + razor-sharp white-ice border
	col = blend_over(col, c_glow, exp(-abs(d) * 0.25) * 0.36 * apex_fade);
	col = blend_over(col, c_rim, smoothstep(1.75, 0.35, abs(d)) * 0.96 * apex_fade);
	col = blend_over(col, c_hot, smoothstep(0.95, 0.1, abs(d)) * 0.65 * apex_fade);
	return col;
}

vec4 eval_ring_aoe(vec2 p, vec2 ox, float r_in, float r_out, float time_s,
		vec3 c_shadow, vec3 c_fill, vec3 c_glow, vec3 c_rim, vec3 c_hot) {
	vec2 dp = p - ox;
	float r = length(dp);
	float mid_r = 0.5 * (r_in + r_out);
	float half_b = max(0.5 * (r_out - r_in), 4.0);
	float d = abs(r - mid_r) - half_b;

	vec4 col = vec4(0.0);
	col = blend_over(col, c_fill, smoothstep(r_in + 1.0, r_in - 1.0, r) * 0.04);
	col = blend_over(col, c_shadow, exp(-max(d, 0.0) * 0.52) * smoothstep(-1.0, 0.8, d) * 0.52);

	float inside = smoothstep(0.8, -0.8, d);
	float fresnel = exp(-max(-d, 0.0) / max(half_b * 0.55, 8.0)) * inside;
	float outer_bias = clamp((r - r_in) / max(r_out - r_in, 1.0), 0.0, 1.0);
	float fill_a = (0.14 + 0.34 * pow(fresnel, 1.3) + 0.12 * outer_bias) * inside;
	col = blend_over(col, mix(c_fill, c_glow, fresnel * 0.65), fill_a);

	float ang = atan(dp.y, dp.x);
	float sweep = pow(0.5 + 0.5 * sin(ang * 2.0 - time_s * 2.4), 3.0);
	col = blend_over(col, c_rim, sweep * 0.14 * inside);

	col = blend_over(col, c_glow, exp(-abs(d) * 0.28) * 0.32);
	col = blend_over(col, c_rim, smoothstep(1.7, 0.35, abs(d)) * 0.95);
	col = blend_over(col, c_hot, smoothstep(0.95, 0.1, abs(d)) * 0.62);
	return col;
}

vec4 eval_target_reticle(vec2 p, vec2 tx, float r_base, float locked, float time_s,
		vec3 c_shadow, vec3 c_fill, vec3 c_glow, vec3 c_hot) {
	vec2 dp = p - tx;
	float r = length(dp);
	float ang = atan(dp.y, dp.x);

	vec3 sh = mix(c_shadow, vec3(0.14, 0.08, 0.01), locked);
	vec3 fl = mix(c_fill,   vec3(0.85, 0.58, 0.12), locked);
	vec3 gl = mix(c_glow,   vec3(1.00, 0.80, 0.28), locked);
	vec3 ht = mix(c_hot,    vec3(1.00, 0.96, 0.78), locked);

	float pulse_r = r_base + locked * 1.5 * sin(time_s * 6.0);
	float d = r - pulse_r;
	vec4 col = vec4(0.0);
	col = blend_over(col, sh, exp(-max(d, 0.0) * 0.55) * smoothstep(-1.0, 0.8, d) * 0.52);

	float inside = smoothstep(0.8, -0.8, d);
	float fresnel = exp(-max(-d, 0.0) / 8.0) * inside;
	col = blend_over(col, fl, (0.12 + 0.24 * fresnel) * inside);
	col = blend_over(col, gl, exp(-abs(d) * 0.30) * 0.34);
	col = blend_over(col, ht, smoothstep(1.5, 0.3, abs(d)) * 0.90);

	float rot = time_s * mix(0.5, 1.2, locked);
	float local_ang = abs(mod(ang - rot + K_PI * 0.25, K_PI * 0.5) - K_PI * 0.25);
	float br_arc = smoothstep(0.32, 0.24, local_ang) * smoothstep(1.6, 0.3, abs(r - (pulse_r + 4.0))) * 0.95;
	float tick_px = local_ang * max(r, 1.0);
	float br_tick = smoothstep(1.2, 0.25, tick_px) * smoothstep(pulse_r - 4.0, pulse_r - 3.0, r)
		* smoothstep(pulse_r + 6.5, pulse_r + 5.5, r) * 0.92;
	col = blend_over(col, ht, max(br_arc, br_tick));
	return col;
}

vec4 eval_enemy_lock(vec2 p, vec2 ex) {
	float r = length(p - ex);
	float d = r - 16.0;
	vec4 col = vec4(0.0);
	col = blend_over(col, vec3(0.14, 0.08, 0.01), exp(-max(d, 0.0) * 0.65) * smoothstep(-1.0, 0.7, d) * 0.45);
	col = blend_over(col, vec3(1.00, 0.80, 0.26), smoothstep(0.7, -0.7, d) * 0.14);
	col = blend_over(col, vec3(1.00, 0.80, 0.26), exp(-abs(d) * 0.35) * 0.35);
	col = blend_over(col, vec3(1.00, 0.96, 0.78), smoothstep(1.4, 0.25, abs(d)) * 0.90);
	return col;
}

void fragment() {
	vec2 wp = u_rect_pos + UV * u_rect_size;
	vec3 c_shadow, c_fill, c_glow, c_rim, c_hot;
	get_palette(u_blocked, c_shadow, c_fill, c_glow, c_rim, c_hot);

	float aim_ang = atan(u_dir.y, u_dir.x);
	vec4 out_col = vec4(0.0);

	if (u_shape == 0) {
		// LINE (Ezreal Q / Morgana Q / Arcane Bolt)
		vec4 r1 = eval_range_ring(wp, u_origin, u_length, aim_ang, true, 0.0, c_shadow, c_fill, c_glow, c_rim, c_hot);
		out_col = blend_over(out_col, r1.rgb, r1.a);
		float arrow_len = (u_end_radius > 0.0 && u_length > u_end_radius + 26.0)
			? (u_length - u_end_radius - 12.0) : (u_length - 10.0);
		vec4 r2 = eval_line_missile(wp, u_origin, u_dir, 10.0, arrow_len, u_half_width, u_time, c_shadow, c_fill, c_glow, c_rim, c_hot);
		out_col = blend_over(out_col, r2.rgb, r2.a);
		if (u_end_radius > 0.0) {
			vec4 r3 = eval_aoe_circle(wp, u_origin + u_dir * u_length, u_end_radius, false, u_time, c_shadow, c_fill, c_glow, c_rim, c_hot);
			out_col = blend_over(out_col, r3.rgb, r3.a);
		}
	} else if (u_shape == 1) {
		// CONE (Ashe W / Annie W / Multishot)
		vec4 r1 = eval_range_ring(wp, u_origin, u_length, aim_ang, true, 0.0, c_shadow, c_fill, c_glow, c_rim, c_hot);
		out_col = blend_over(out_col, r1.rgb, r1.a);
		vec4 r2 = eval_cone(wp, u_origin, u_dir, u_length, u_spread, u_proj_count, u_time, c_shadow, c_fill, c_glow, c_rim, c_hot);
		out_col = blend_over(out_col, r2.rgb, r2.a);
	} else if (u_shape == 2) {
		// CIRCLE_AOE (Lux E / Brand W / Frost Nova / Caltrops)
		vec4 r1 = eval_range_ring(wp, u_origin, u_cast_range, aim_ang, false, u_out_of_range, c_shadow, c_fill, c_glow, c_rim, c_hot);
		out_col = blend_over(out_col, r1.rgb, r1.a);
		vec4 r2 = eval_aoe_circle(wp, u_target, u_radius, true, u_time, c_shadow, c_fill, c_glow, c_rim, c_hot);
		out_col = blend_over(out_col, r2.rgb, r2.a);
	} else if (u_shape == 3) {
		// SELF_AOE (Garen E / Neeko R / Whirlwind)
		vec4 r1 = eval_aoe_circle(wp, u_origin, u_radius, false, u_time, c_shadow, c_fill, c_glow, c_rim, c_hot);
		out_col = blend_over(out_col, r1.rgb, r1.a);
	} else if (u_shape == 4) {
		// RING_AOE (Darius Q sweetspot)
		vec4 r1 = eval_ring_aoe(wp, u_origin, u_inner_radius, u_radius, u_time, c_shadow, c_fill, c_glow, c_rim, c_hot);
		out_col = blend_over(out_col, r1.rgb, r1.a);
	} else if (u_shape == 5) {
		// DASH (Lucian E / Malphite R / Shoulder Bash)
		vec4 r1 = eval_range_ring(wp, u_origin, u_cast_range, aim_ang, false, u_out_of_range, c_shadow, c_fill, c_glow, c_rim, c_hot);
		out_col = blend_over(out_col, r1.rgb, r1.a);
		vec2 delta = u_target - u_origin;
		float dist = length(delta);
		vec2 ddir = (dist > 0.001) ? (delta / dist) : u_dir;
		float dash_len = dist - u_radius - 12.0;
		if (dash_len > 10.0) {
			vec4 r2 = eval_line_missile(wp, u_origin, ddir, 10.0, dash_len, u_half_width, u_time, c_shadow, c_fill, c_glow, c_rim, c_hot);
			out_col = blend_over(out_col, r2.rgb, r2.a);
		}
		vec4 r3 = eval_aoe_circle(wp, u_target, u_radius, true, u_time, c_shadow, c_fill, c_glow, c_rim, c_hot);
		out_col = blend_over(out_col, r3.rgb, r3.a);
	} else if (u_shape == 6) {
		// TARGET (Veigar R / Annie Q / Point-and-Click)
		vec4 r1 = eval_range_ring(wp, u_origin, u_cast_range, aim_ang, false, u_out_of_range, c_shadow, c_fill, c_glow, c_rim, c_hot);
		out_col = blend_over(out_col, r1.rgb, r1.a);
		vec2 lock_pt = (u_has_lock > 0.5 && u_lock_count > 0) ? u_lock0 : u_target;
		vec4 r2 = eval_target_reticle(wp, lock_pt, max(u_radius, 16.0), u_has_lock * (1.0 - u_blocked), u_time, c_shadow, c_fill, c_glow, c_hot);
		out_col = blend_over(out_col, r2.rgb, r2.a);
	} else if (u_shape == 7) {
		// VECTOR (Viktor E / Rumble R)
		vec4 r1 = eval_range_ring(wp, u_origin, u_cast_range, aim_ang, false, u_out_of_range, c_shadow, c_fill, c_glow, c_rim, c_hot);
		out_col = blend_over(out_col, r1.rgb, r1.a);
		vec4 r2 = eval_line_missile(wp, u_target, u_dir, 0.0, u_length, u_half_width, u_time, c_shadow, c_fill, c_glow, c_rim, c_hot);
		out_col = blend_over(out_col, r2.rgb, r2.a);
		vec4 r3 = eval_aoe_circle(wp, u_target, 8.0, false, u_time, c_shadow, c_fill, c_glow, c_rim, c_hot);
		out_col = blend_over(out_col, r3.rgb, r3.a);
	}

	// Live subtle gold ground rings under enemies inside the live aim area (except TARGET which locks directly).
	if (u_shape != 6 && u_blocked < 0.5 && u_lock_count > 0) {
		if (u_lock_count >= 1) { vec4 lk = eval_enemy_lock(wp, u_lock0); out_col = blend_over(out_col, lk.rgb, lk.a); }
		if (u_lock_count >= 2) { vec4 lk = eval_enemy_lock(wp, u_lock1); out_col = blend_over(out_col, lk.rgb, lk.a); }
		if (u_lock_count >= 3) { vec4 lk = eval_enemy_lock(wp, u_lock2); out_col = blend_over(out_col, lk.rgb, lk.a); }
		if (u_lock_count >= 4) { vec4 lk = eval_enemy_lock(wp, u_lock3); out_col = blend_over(out_col, lk.rgb, lk.a); }
		if (u_lock_count >= 5) { vec4 lk = eval_enemy_lock(wp, u_lock4); out_col = blend_over(out_col, lk.rgb, lk.a); }
		if (u_lock_count >= 6) { vec4 lk = eval_enemy_lock(wp, u_lock5); out_col = blend_over(out_col, lk.rgb, lk.a); }
	}

	if (out_col.a <= 0.002) {
		discard;
	}
	COLOR = out_col;
}
