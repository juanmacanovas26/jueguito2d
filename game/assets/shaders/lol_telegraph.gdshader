shader_type canvas_item;
render_mode blend_mix;
// League-of-Legends-authentic GPU SDF committed ground AoE telegraph shader.
// Matches lol_indicator.gdshader: dark outer contrast halo, frosted translucent
// blast zone, smooth expanding inner countdown disc with luminous leading rim,
// crisp outer double border, and clean white-tinted detonation flash.

uniform float u_radius = 48.0;
uniform float u_pad = 16.0;
uniform float u_progress = 0.0;
uniform float u_linger = 0.0;
uniform vec3 u_color = vec3(0.45, 0.75, 1.0);

vec4 blend_over(vec4 dst, vec3 src_rgb, float src_a) {
	float sa = clamp(src_a, 0.0, 1.0);
	float out_a = sa + dst.a * (1.0 - sa);
	float safe_a = max(out_a, 0.00001);
	vec3 out_rgb = (src_rgb * sa + dst.rgb * (dst.a * (1.0 - sa))) / safe_a;
	return vec4(out_rgb, out_a);
}

void fragment() {
	float half_box = u_radius + u_pad;
	vec2 p = (UV - vec2(0.5)) * (2.0 * half_box);
	float r = length(p);
	float d = r - u_radius;

	float fade = clamp(1.0 - u_linger, 0.0, 1.0);
	vec3 bright = mix(u_color, vec3(1.0), 0.58);
	vec3 shadow = u_color * 0.12;

	vec4 col = vec4(0.0);

	// 1) Dark outer contrast shadow halo
	col = blend_over(col, shadow, exp(-max(d, 0.0) * 0.50) * smoothstep(-1.0, 0.8, d) * 0.55 * fade);

	// 2) Full static blast zone tint
	float inside = smoothstep(0.8, -0.8, d);
	col = blend_over(col, u_color, 0.14 * inside * fade);

	// 3) Expanding inner countdown disc + luminous leading Fresnel rim
	float fill_r = u_radius * clamp(u_progress, 0.0, 1.0);
	float d_in = r - fill_r;
	float in_fill = smoothstep(0.8, -0.8, d_in) * inside;
	float lead_fresnel = exp(-max(-d_in, 0.0) / 14.0) * in_fill;
	col = blend_over(col, mix(u_color, bright, lead_fresnel * 0.42), (0.18 + 0.34 * lead_fresnel) * in_fill * fade);
	if (fill_r > 2.0) {
		col = blend_over(col, bright, smoothstep(1.8, 0.3, abs(d_in)) * 0.92 * inside * fade);
	}

	// 4) Crisp outer boundary + soft bloom
	col = blend_over(col, u_color, exp(-abs(d) * 0.25) * 0.34 * fade);
	col = blend_over(col, bright, smoothstep(1.8, 0.35, abs(d)) * 0.96 * fade);

	// 5) Crisp detonation flash as the hit resolves
	if (u_linger > 0.001) {
		col = blend_over(col, vec3(1.0), 0.36 * inside * fade);
		float flash_r = u_radius * (1.0 + 0.10 * u_linger);
		col = blend_over(col, bright, smoothstep(2.6, 0.4, abs(r - flash_r)) * 0.90 * fade);
	}

	if (col.a <= 0.002) {
		discard;
	}
	COLOR = col;
}
