shader_type canvas_item;
render_mode blend_mix;
// Animated rich-chroma plasma/arcane/fire orb shader for magic projectiles.
// Uses blend_mix (emissive alpha compositing) rather than pure blend_add so
// violet, fire-orange, and sapphire magic keep full color saturation over
// bright green grass instead of washing out to yellow/white.

uniform vec3 u_core_color = vec3(0.98, 0.99, 1.0);
uniform vec3 u_mid_color = vec3(0.18, 0.72, 1.0);
uniform vec3 u_outer_color = vec3(0.06, 0.26, 0.88);
uniform float u_spin_speed = 5.0;
uniform float u_intensity = 1.15;
uniform float u_style = 0.0; // 0 = arcane orb, 1 = charged star orb, 2 = solar fire comet

void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.0;
	// Teardrop elongation along travel axis (+X in Projectile local space)
	vec2 ep = vec2(p.x * 0.80 - 0.08, p.y * 1.14);
	float r = length(ep);
	if (r >= 1.05) {
		discard;
	}

	float ang = atan(ep.y, ep.x);
	float t = TIME * u_spin_speed;

	float swirl1 = 0.5 + 0.5 * sin(ang * 3.0 - t + r * 6.5);
	float swirl2 = 0.5 + 0.5 * sin(ang * 5.0 + t * 1.3 - r * 9.0);
	float energy = mix(swirl1, swirl2, 0.45);

	float core = exp(-r * r * 16.0);
	float plasma_r = r - (energy - 0.5) * 0.14;
	float body = smoothstep(0.68, 0.16, plasma_r);
	float halo = exp(-r * r * 3.6) * smoothstep(1.02, 0.52, r);

	float flare = 0.0;
	if (u_style > 0.5 && u_style < 1.5) {
		float ca = cos(t * 0.45);
		float sa = sin(t * 0.45);
		vec2 rp = vec2(p.x * ca - p.y * sa, p.x * sa + p.y * ca);
		float rx = exp(-abs(rp.y) * 14.0) * exp(-abs(rp.x) * 2.6);
		float ry = exp(-abs(rp.x) * 14.0) * exp(-abs(rp.y) * 2.6);
		flare = (rx + ry) * 0.72 * smoothstep(1.0, 0.15, r);
	}

	float flame_tail = 0.0;
	if (u_style > 1.5) {
		float tail_mask = smoothstep(0.28, -0.88, p.x) * exp(-abs(p.y) * 3.4);
		float lick = 0.5 + 0.5 * sin(p.x * 12.0 + t * 2.2 + p.y * 8.0);
		flame_tail = tail_mask * (0.45 + 0.55 * lick) * smoothstep(1.02, 0.30, r);
	}

	// Smooth chroma ramp: saturated outer aura -> vibrant mid plasma -> crisp white-hot core
	float heat = clamp(core * 1.15 + flare * 0.55, 0.0, 1.0);
	float mid_w = clamp(body * (0.65 + 0.40 * energy) + flame_tail * 0.45 + flare * 0.55, 0.0, 1.0);
	vec3 col = mix(u_outer_color, u_mid_color, mid_w);
	col = mix(col, u_core_color, smoothstep(0.25, 0.88, heat));

	float alpha = clamp(halo * 0.78 + body * 0.96 + core + flare * 0.78 + flame_tail * 0.72, 0.0, 1.0);
	COLOR = vec4(col * u_intensity, alpha);
}
