shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
// Agua de piscina: ondas suaves con dos ruidos de senos y brillos que se mueven.
varying vec3 at;
void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 p = at.xz;
	float t = TIME;
	float a = sin(p.x * 3.1 + t * 1.3) + sin(p.y * 3.7 - t * 1.1) + sin((p.x + p.y) * 2.3 + t * 0.9);
	float b = sin(p.x * 7.3 - t * 1.9 + a) * sin(p.y * 6.7 + t * 1.6 + a);
	float net = smoothstep(0.72, 1.0, abs(b));
	ALBEDO = mix(vec3(0.03, 0.42, 0.62), vec3(0.45, 0.92, 1.0), net * 0.55 + 0.08 * a);
	ALPHA = 0.62 + 0.25 * net;
	ROUGHNESS = 0.08;
	METALLIC = 0.0;
	SPECULAR = 0.6;
	EMISSION = vec3(0.02, 0.10, 0.14) * (0.6 + net);
}
