shader_type canvas_item;
// Remaps LPC base human skin tones to match non-human race palettes (Orc green,
// Lizard scales, Minotaur brown fur, Skeleton bone, Vampire pale moonlight)
// while preserving crisp pixel-art shading and dark outlines.

uniform vec3 u_dark_tone = vec3(0.14, 0.34, 0.17);
uniform vec3 u_mid_tone = vec3(0.24, 0.56, 0.28);
uniform vec3 u_light_tone = vec3(0.46, 0.78, 0.44);
uniform float u_strength = 1.0;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	if (tex.a <= 0.01) {
		discard;
	}
	float lum = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
	// Preserve very dark pixel-art outlines cleanly while tinting slightly toward race dark tone.
	float outline_keep = smoothstep(0.08, 0.26, lum);
	vec3 mapped;
	if (lum < 0.52) {
		float t = clamp((lum - 0.12) / 0.40, 0.0, 1.0);
		mapped = mix(u_dark_tone, u_mid_tone, t);
	} else {
		float t = clamp((lum - 0.52) / 0.40, 0.0, 1.0);
		mapped = mix(u_mid_tone, u_light_tone, t);
	}
	vec3 final_rgb = mix(tex.rgb * 0.45 + u_dark_tone * 0.35, mapped, outline_keep);
	COLOR = vec4(mix(tex.rgb, final_rgb, u_strength), tex.a) * COLOR;
}
