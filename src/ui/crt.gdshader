// Cheap CRT overlay: scanlines, grain, vignette and a slow rolling band.
// Draws only darkening on top of the UI (no screen read), so it stays inexpensive.
shader_type canvas_item;

uniform float line_strength = 0.09;
uniform float noise_strength = 0.035;
uniform float vignette_strength = 0.42;
uniform float band_strength = 0.035;
uniform float alarm = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	float line = step(0.5, fract(FRAGCOORD.y * 0.5));
	float n = hash(floor(FRAGCOORD.xy / 2.0) + vec2(floor(TIME * 24.0) * 7.31, 0.0));
	vec2 d = UV - vec2(0.5);
	float vig = smoothstep(0.38, 0.85, length(d * vec2(1.05, 1.0)));
	float band = 1.0 - smoothstep(0.0, 0.05, abs(fract(UV.y * 0.6 - TIME * 0.035) - 0.5));
	float a = line_strength * line + noise_strength * n + vignette_strength * vig + band_strength * band;
	vec3 tint = mix(vec3(0.0, 0.015, 0.008), vec3(0.35, 0.02, 0.0), alarm * vig);
	a += alarm * vig * 0.25 * (0.5 + 0.5 * sin(TIME * 5.0));
	COLOR = vec4(tint, clamp(a, 0.0, 0.85));
}
