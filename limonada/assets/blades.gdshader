shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
uniform sampler2D tex : source_color, repeat_disable;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float up = 1.0 - UV.y;
	VERTEX.x += up * up * 0.03 * sin(TIME * 1.7 + w.x * 0.9 + w.z * 1.3);
	NORMAL = vec3(0.0, 1.0, 0.0);
	COLOR = INSTANCE_CUSTOM;
}

void fragment() {
	vec4 c = texture(tex, UV);
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	ALBEDO = c.rgb * mix(0.55, 1.05, 1.0 - UV.y) * COLOR.rgb;
	ROUGHNESS = 0.9;
	SPECULAR = 0.15;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}
