shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;

// Procedural flame tongues (replaces the old 3x3 sprite atlas): layered
// value-noise tongues rise, narrow and flicker; wind leans the flame.
// INSTANCE_CUSTOM: x = phase, y = flicker speed, z = alpha, w = layer (0 core..1 outer)

uniform vec2 wind_lean = vec2(0.12, 0.0);
uniform float intensity = 1.0;

varying float v_phase;
varying float v_speed;
varying float v_alpha;
varying float v_layer;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	v_phase = INSTANCE_CUSTOM.x;
	v_speed = INSTANCE_CUSTOM.y > 0.01 ? INSTANCE_CUSTOM.y : 10.5;
	v_alpha = INSTANCE_CUSTOM.z > 0.0 ? INSTANCE_CUSTOM.z : 1.0;
	v_layer = INSTANCE_CUSTOM.w;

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
	vec2 uv = vec2(UV.x, 1.0 - UV.y); // uv.y = height above the base
	float t = TIME * (0.85 + v_speed * 0.06) + v_phase * 7.31;
	uv.x -= wind_lean.x * uv.y * uv.y;
	float rise = t * (1.6 - v_layer * 0.5);
	float n = noise(vec2(uv.x * 5.0 + v_phase * 13.0, uv.y * 3.2 - rise)) * 0.62
		+ noise(vec2(uv.x * 11.0 - v_phase * 7.0, uv.y * 6.5 - rise * 1.7)) * 0.38;
	float width = mix(0.46, 0.05, pow(uv.y, 1.35)) * (1.0 - v_layer * 0.22);
	float sway = (n - 0.5) * 0.34 * uv.y + sin(t * 6.0 + uv.y * 9.0) * 0.035 * uv.y;
	float d = abs(uv.x - 0.5 + sway);
	float body = smoothstep(width, width * 0.25, d);
	float tip = smoothstep(1.0, 0.55 + n * 0.45, uv.y);
	float flame = body * tip;
	float flicker = 0.82 + 0.30 * noise(vec2(v_phase * 31.0, t * 3.4));
	flame *= flicker;
	if (flame < 0.02) {
		discard;
	}
	float heat = clamp(flame * 1.5 - uv.y * 0.55 - v_layer * 0.25, 0.0, 1.0);
	vec3 col = mix(vec3(0.72, 0.14, 0.02), vec3(1.0, 0.48, 0.08), smoothstep(0.0, 0.55, heat));
	col = mix(col, vec3(1.0, 0.88, 0.45), smoothstep(0.55, 0.92, heat));
	col = mix(col, vec3(1.0, 0.99, 0.92), smoothstep(0.92, 1.0, heat));
	ALBEDO = col * COLOR.rgb * intensity;
	ALPHA = clamp(flame * 1.35, 0.0, 1.0) * v_alpha * COLOR.a;
}
