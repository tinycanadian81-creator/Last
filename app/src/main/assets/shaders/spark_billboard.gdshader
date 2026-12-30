shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

// Round additive spark/flash billboard (replaces the old emissive
// BoxMesh cubes that read as square flashes). Radial falloff with a
// hot core; COLOR.a carries the life fade from EffectsPool.

void vertex() {
	float sx = max(0.0001, length(MODEL_MATRIX[0].xyz));
	float sy = max(0.0001, length(MODEL_MATRIX[1].xyz));
	float sz = max(0.0001, length(MODEL_MATRIX[2].xyz));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(INV_VIEW_MATRIX[0].xyz * sx, 0.0),
		vec4(INV_VIEW_MATRIX[1].xyz * sy, 0.0),
		vec4(INV_VIEW_MATRIX[2].xyz * sz, 0.0),
		MODEL_MATRIX[3]
	);
}

void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	float r2 = dot(uv, uv);
	float fall = clamp(1.0 - r2, 0.0, 1.0);
	float core = pow(fall, 6.0);
	float glow = pow(fall, 1.6);
	float a = (glow * 0.55 + core) * COLOR.a;
	if (a < 0.01) {
		discard;
	}
	ALBEDO = COLOR.rgb * (0.75 + core * 1.6);
	ALPHA = clamp(a, 0.0, 1.0);
}
