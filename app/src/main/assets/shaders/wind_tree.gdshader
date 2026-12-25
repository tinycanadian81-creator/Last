shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;

uniform float wind_strength : hint_range(0.0, 1.0) = 0.35;
uniform vec2 wind_dir = vec2(0.9, 0.4);

void vertex() {
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = clamp(VERTEX.y / 8.0, 0.0, 1.0);
	float sway = sin(TIME * 1.4 + world_pos.x * 0.35 + world_pos.z * 0.27)
		+ 0.5 * sin(TIME * 2.7 + world_pos.x * 0.9);
	float amt = sway * wind_strength * h * h * 0.22;
	VERTEX.x += wind_dir.x * amt;
	VERTEX.z += wind_dir.y * amt;
	VERTEX.y -= abs(amt) * 0.25;
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.95;
}
