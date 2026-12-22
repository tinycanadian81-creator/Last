shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;

uniform sampler2D fire_atlas : source_color, filter_linear_mipmap;
uniform vec2 grid_size = vec2(3.0, 3.0);

varying float v_frame;
varying float v_alpha;

void vertex() {
	// INSTANCE_CUSTOM: x = phase, y = fps, z = alpha, w = unused
	float phase = INSTANCE_CUSTOM.x;
	float fps = INSTANCE_CUSTOM.y > 0.01 ? INSTANCE_CUSTOM.y : 10.5;
	v_alpha = INSTANCE_CUSTOM.z > 0.0 ? INSTANCE_CUSTOM.z : 1.0;
	float total_frames = grid_size.x * grid_size.y;
	v_frame = mod(floor(TIME * fps + phase), total_frames);

	float sx = max(0.0001, length(MODEL_MATRIX[0].xyz));
	float sy = max(0.0001, length(MODEL_MATRIX[1].xyz));
	float sz = max(0.0001, length(MODEL_MATRIX[2].xyz));
	vec3 right_xz = vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z);
	vec3 right_v = normalize(right_xz + vec3(0.0001, 0.0, 0.0));
	vec3 up_v = vec3(0.0, 1.0, 0.0);
	vec3 fwd_v = normalize(cross(right_v, up_v));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(right_v * sx, 0.0),
		vec4(up_v * sy, 0.0),
		vec4(fwd_v * sz, 0.0),
		MODEL_MATRIX[3]
	);
}

void fragment() {
	float col = mod(v_frame, grid_size.x);
	float row = floor(v_frame / grid_size.x);
	vec2 tile_uv = (UV + vec2(col, row)) / grid_size;
	vec4 tex = texture(fire_atlas, tile_uv);
	float alpha = tex.a * v_alpha * COLOR.a;
	if (alpha < 0.03) {
		discard;
	}
	ALBEDO = tex.rgb * COLOR.rgb;
	ALPHA = alpha;
}
