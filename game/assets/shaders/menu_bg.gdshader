shader_type canvas_item;
// Atmospheric dark-fantasy MMORPG menu backdrop: deep twilight obsidian-slate
// radial vignette, subtle warm hearth/torch glow at the bottom horizon, soft
// drifting arcane mist, and gently rising golden embers.

uniform vec3 u_top_color = vec3(0.045, 0.055, 0.085);
uniform vec3 u_mid_color = vec3(0.085, 0.095, 0.135);
uniform vec3 u_warm_color = vec3(0.20, 0.13, 0.07);
uniform vec3 u_ember_color = vec3(1.0, 0.76, 0.34);

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	vec2 uv = UV;
	float t = TIME;

	// Vertical twilight-to-hearth gradient
	vec3 bg = mix(u_top_color, u_mid_color, smoothstep(0.0, 0.65, uv.y));
	float horizon = exp(-pow((uv.y - 0.96) * 2.4, 2.0)) * exp(-pow((uv.x - 0.5) * 1.4, 2.0));
	bg = mix(bg, u_warm_color, horizon * 0.55);

	// Soft drifting atmospheric mist
	float m1 = noise(vec2(uv.x * 3.8 + t * 0.025, uv.y * 2.6 - t * 0.015));
	float m2 = noise(vec2(uv.x * 7.2 - t * 0.018, uv.y * 5.0 - t * 0.022));
	float mist = (m1 * 0.65 + m2 * 0.35) * smoothstep(0.15, 0.95, uv.y);
	bg += vec3(0.06, 0.075, 0.11) * mist * 0.45;

	// Subtle rising golden hearth embers (2 parallax layers)
	float ember_acc = 0.0;
	for (int layer = 0; layer < 2; layer++) {
		float scale = (layer == 0) ? 16.0 : 28.0;
		float speed = (layer == 0) ? 0.045 : 0.075;
		vec2 gv = vec2(uv.x * scale + sin(uv.y * 4.0 + t * 0.6 + float(layer)) * 0.25, (uv.y + t * speed) * scale);
		vec2 id = floor(gv);
		vec2 f = fract(gv) - vec2(0.5);
		float rnd = hash21(id + float(layer) * 37.0);
		if (rnd > 0.72) {
			vec2 jitter = vec2(hash21(id + 11.3) - 0.5, hash21(id + 29.7) - 0.5) * 0.55;
			float d = length(f - jitter);
			float twinkle = 0.55 + 0.45 * sin(t * (2.5 + rnd * 4.0) + rnd * 20.0);
			float spark = exp(-d * d * 48.0) * twinkle * smoothstep(0.05, 0.85, uv.y);
			ember_acc += spark * ((layer == 0) ? 0.75 : 0.45);
		}
	}
	bg += u_ember_color * ember_acc;

	// Classic cinematic dark vignette around screen edges
	vec2 vc = uv - vec2(0.5);
	float vig = smoothstep(0.88, 0.22, length(vc * vec2(1.15, 1.05)));
	bg *= mix(0.42, 1.0, vig);

	COLOR = vec4(bg, 1.0);
}
