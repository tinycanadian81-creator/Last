shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform float wind_strength : hint_range(0.0, 1.0) = 0.35;
uniform vec2 wind_dir = vec2(0.9, 0.4);
uniform vec3 player_pos = vec3(99999.0, 0.0, 99999.0);

void vertex() {
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = clamp((VERTEX.y + 0.02) / 0.72, 0.0, 1.0);
	float sway = sin(TIME * 2.1 + world_pos.x * 0.8 + world_pos.z * 0.6)
		+ 0.6 * sin(TIME * 3.9 + world_pos.x * 1.7);
	vec2 bend = wind_dir * sway * wind_strength * 0.16;
	// BTR presses grass down; it springs back as the vehicle moves away.
	vec2 to_player = world_pos.xz - player_pos.xz;
	float d = length(to_player);
	float press = smoothstep(3.2, 0.4, d);
	if (d > 0.01) {
		bend += (to_player / d) * press * 0.85;
	}
	VERTEX.x += bend.x * h;
	VERTEX.z += bend.y * h;
	VERTEX.y -= press * h * 0.42;
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	if (tex.a < 0.35) {
		discard;
	}
	ALBEDO = tex.rgb;
	ROUGHNESS = 0.95;
}
