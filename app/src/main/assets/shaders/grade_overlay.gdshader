shader_type canvas_item;

// RESTAND-style grade overlay: vignette + fine film grain over the 3D view.
// The desaturation/contrast itself lives in the Environment adjustments.

uniform float vignette_strength : hint_range(0.0, 1.0) = 0.42;
uniform float grain_strength : hint_range(0.0, 0.2) = 0.045;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 uv = UV;
	float d = distance(uv, vec2(0.5, 0.46));
	float vig = smoothstep(0.42, 0.92, d) * vignette_strength;
	float grain = (hash(uv * vec2(1920.0, 1080.0) + fract(TIME) * 371.0) - 0.5) * grain_strength;
	COLOR = vec4(vec3(grain), vig);
}
