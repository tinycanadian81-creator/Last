shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;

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
	// Soft radial smoke puff without texture fetch overhead.
	vec2 uv = UV * 2.0 - 1.0;
	float r2 = dot(uv, uv);
	float puff = clamp(1.0 - r2, 0.0, 1.0);
	puff = puff * puff;
	float alpha = puff * COLOR.a;
	if (alpha < 0.01) {
		discard;
	}
	ALBEDO = COLOR.rgb;
	ALPHA = alpha;
}
