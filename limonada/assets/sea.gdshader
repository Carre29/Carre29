shader_type spatial;

void fragment() {
	vec3 w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float a = cos(w.x * 1.1 + TIME) + cos(w.x * 0.6 + w.z * 1.7 + TIME * 1.3) + 0.5 * cos(w.x * 3.1 - w.z * 2.3 + TIME * 2.0);
	float b = cos(w.z * 1.4 + TIME * 1.1) + cos(w.z * 0.7 - w.x * 1.2 + TIME * 0.8) + 0.5 * cos(w.z * 3.3 + w.x * 2.0 + TIME * 1.7);
	NORMAL = normalize((VIEW_MATRIX * vec4(a * 0.05, 1.0, b * 0.05, 0.0)).xyz);
	ALBEDO = vec3(0.02, 0.20, 0.27);
	ROUGHNESS = 0.08;
	SPECULAR = 0.6;
}
