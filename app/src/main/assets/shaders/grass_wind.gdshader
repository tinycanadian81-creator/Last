shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;

uniform float wind_strength : hint_range(0.0, 1.0) = 0.22;
uniform float wind_speed : hint_range(0.1, 6.0) = 2.1;
uniform vec2 wind_dir = vec2(0.92, 0.39);
uniform float roughness_val : hint_range(0.0, 1.0) = 0.88;

void vertex() {
	// Grass blade height factor: bottom anchored at local y <= -0.30, top sways freely.
	float h = clamp((VERTEX.y + 0.325) / 0.65, 0.0, 1.0);
	float sway_weight = h * h;
	vec3 world_origin = MODEL_MATRIX[3].xyz;
	float phase = dot(world_origin.xz, vec2(0.19, 0.13));
	float gust = sin(TIME * wind_speed + phase) * 0.72 + sin(TIME * (wind_speed * 2.15) + phase * 1.7) * 0.28;
	vec2 dir = normalize(wind_dir + vec2(0.0001, 0.0));
	float bend = gust * wind_strength * sway_weight;
	VERTEX.x += dir.x * bend;
	VERTEX.z += dir.y * bend;
	VERTEX.y -= abs(bend) * 0.18;
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = roughness_val;
	METALLIC = 0.0;
}
