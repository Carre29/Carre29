shader_type sky;
render_mode use_quarter_res_pass;

uniform float dusk = 0.0;
uniform float night = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) {
	float v = 0.0, a = 0.5;
	for (int i = 0; i < 6; i++) { v += a * noise(p); p = p * 2.03 + 11.7; a *= 0.5; }
	return v;
}

void sky() {
	float h = max(EYEDIR.y, 0.0);
	vec3 c = mix(vec3(0.98, 0.78, 0.56), vec3(0.80, 0.70, 0.74), smoothstep(0.0, 0.16, h));
	c = mix(c, vec3(0.36, 0.48, 0.72), smoothstep(0.08, 0.75, h));
	if (EYEDIR.y > 0.01) {
		vec2 p = EYEDIR.xz / (EYEDIR.y + 0.12) * 1.1;
		float d = fbm(p + vec2(3.1, 0.4));
		float lit = fbm(p + vec2(3.1, 0.4) + LIGHT0_DIRECTION.xz * 0.12);
		float cloud = smoothstep(0.50, 0.74, d) * smoothstep(0.01, 0.16, EYEDIR.y);
		c = mix(c, mix(vec3(1.0, 0.90, 0.78), vec3(0.80, 0.66, 0.68), smoothstep(0.42, 0.75, lit)), cloud * 0.75);
	}
	float s = max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0);
	c += LIGHT0_COLOR * (pow(s, 900.0) * 6.0 + pow(s, 12.0) * 0.10);
	if (EYEDIR.y < 0.0) c = mix(c, vec3(0.60, 0.52, 0.44), smoothstep(0.0, -0.08, EYEDIR.y));
	// Atardecer más rojo y noche azul con estrellas.
	c = mix(c, c * vec3(1.12, 0.78, 0.62), dusk * (1.0 - h * 0.6));
	vec3 dark = mix(vec3(0.10, 0.11, 0.20), vec3(0.015, 0.022, 0.06), pow(h, 0.5));
	vec2 g = EYEDIR.xz / (EYEDIR.y + 0.25) * 42.0;
	float star = step(0.985, hash(floor(g))) * smoothstep(0.35, 0.0, length(fract(g) - 0.5)) * smoothstep(0.05, 0.35, EYEDIR.y);
	COLOR = mix(c, dark + star * vec3(0.8, 0.85, 1.0), night);
}
