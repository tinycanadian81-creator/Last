shader_type canvas_item;

// RESTAND grade: vignette + grain, optional pixel-art pixelation.
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.42;
uniform float grain_strength : hint_range(0.0, 0.2) = 0.045;
uniform float pixel_size : hint_range(0.0, 8.0) = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 uv = UV;
	float d = distance(uv, vec2(0.5, 0.46));
	float vig = smoothstep(0.42, 0.92, d) * vignette_strength;
	float grain = (hash(uv * vec2(1920.0, 1080.0) + fract(TIME) * 371.0) - 0.5) * grain_strength;
	if (pixel_size > 1.0) {
		vec2 res = vec2(textureSize(screen_texture, 0));
		vec2 puv = (floor(SCREEN_UV * res / pixel_size) + 0.5) * pixel_size / res;
		vec3 col = texture(screen_texture, puv).rgb;
		col = mix(col, col * vec3(1.04, 0.98, 0.92), 0.35);
		COLOR = vec4(col * (1.0 - vig) + grain, 1.0);
	} else {
		// CAS-like sharpening upscaler: adaptive render scale stays crisp.
		vec2 res = vec2(textureSize(screen_texture, 0));
		vec2 px = 1.0 / res;
		vec3 c = texture(screen_texture, SCREEN_UV).rgb;
		vec3 blur = (texture(screen_texture, SCREEN_UV + vec2(px.x, 0.0)).rgb
			+ texture(screen_texture, SCREEN_UV - vec2(px.x, 0.0)).rgb
			+ texture(screen_texture, SCREEN_UV + vec2(0.0, px.y)).rgb
			+ texture(screen_texture, SCREEN_UV - vec2(0.0, px.y)).rgb) * 0.25;
		vec3 col = c + (c - blur) * 0.55;
		COLOR = vec4(col * (1.0 - vig) + grain, 1.0);
	}
}
