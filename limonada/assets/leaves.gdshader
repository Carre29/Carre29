shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, diffuse_lambert_wrap;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float s = sin(TIME * 1.4 + w.x * 1.3 + w.z * 1.7) + 0.5 * sin(TIME * 3.1 + w.y * 4.0);
	VERTEX.xz += s * 0.012 * smoothstep(0.2, 1.5, VERTEX.y);
}

void fragment() {
	vec4 c = texture(tex, UV);
	// Los mipmaps adelgazan las hojas de lejos: se compensa aquí.
	// (textureQueryLod no existe en gráficas antiguas, así que se calcula a mano.)
	vec2 dx = dFdx(UV) * 512.0;
	vec2 dy = dFdy(UV) * 512.0;
	float lod = max(0.0, 0.5 * log2(max(max(dot(dx, dx), dot(dy, dy)), 0.0001)));
	ALPHA = c.a * (1.0 + lod * 0.25);
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	ALBEDO = c.rgb;
	ROUGHNESS = 0.9;
	SPECULAR = 0.1;
	BACKLIGHT = c.rgb * 0.5;
	if (!FRONT_FACING) NORMAL = -NORMAL;
}
