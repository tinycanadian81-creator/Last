shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;

uniform float wind_strength : hint_range(0.0, 1.0) = 0.35;
uniform vec2 wind_dir = vec2(0.9, 0.4);
varying float hgt;

void vertex() {
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = clamp(VERTEX.y / 8.0, 0.0, 1.0);
	hgt = h;
	float sway = sin(TIME * 1.4 + world_pos.x * 0.35 + world_pos.z * 0.27)
		+ 0.5 * sin(TIME * 2.7 + world_pos.x * 0.9);
	float amt = sway * wind_strength * h * h * 0.22;
	VERTEX.x += wind_dir.x * amt;
	VERTEX.z += wind_dir.y * amt;
	VERTEX.y -= abs(amt) * 0.25;
}

void fragment() {
	// Tree GLBs carry all-white vertex colours, so this tint IS the albedo.
	// It used to be multiplied by 2.2, which blew the crown out to pale
	// neon/white under the RESTAND grade. Keep it in a natural range.
	vec3 tint = mix(vec3(0.30, 0.22, 0.15), vec3(0.15, 0.31, 0.13), hgt);
	ALBEDO = COLOR.rgb * tint;
	ROUGHNESS = 0.95;
}
