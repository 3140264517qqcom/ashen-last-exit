shader_type canvas_item;

// Film look: grain, vignette, split-tone, plus red/tear distortion during scares.
uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform float grain_strength : hint_range(0.0, 0.3) = 0.065;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.56;
uniform float saturation : hint_range(0.0, 1.5) = 0.93;
uniform float danger : hint_range(0.0, 1.0) = 0.0;
uniform float distortion : hint_range(0.0, 1.0) = 0.0;
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform float darkness : hint_range(0.0, 1.0) = 0.0;
uniform float fade_white : hint_range(0.0, 1.0) = 0.0;

float hash21(vec2 value) {
	return fract(sin(dot(value, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 centered = uv - 0.5;
	float radius = length(centered);

	// Subtle lens warp (stronger while hunted / jumpscared)
	if (distortion > 0.001) {
		float wobble = sin(uv.y * 31.0 + TIME * 9.0) * 0.006 + sin(uv.x * 19.0 - TIME * 7.3) * 0.005;
		uv += centered * wobble * distortion;
		uv += vec2(sin(uv.y * 80.0 + TIME * 24.0), cos(uv.x * 63.0 - TIME * 20.0)) * 0.0025 * distortion;
	}
	float ab = 0.0008 + danger * 0.0018 + distortion * 0.0035;
	vec3 color;
	color.r = texture(screen_texture, uv + vec2(ab, 0.0)).r;
	color.g = texture(screen_texture, uv).g;
	color.b = texture(screen_texture, uv - vec2(ab, 0.0)).b;

	// grade
	float lum = dot(color, vec3(0.299, 0.587, 0.114));
	color = mix(vec3(lum), color, saturation);
	color = (color - 0.5) * 1.035 + 0.5;
	// teal shadows / warm highs
	color += vec3(-0.012, 0.008, 0.012) * (1.0 - smoothstep(0.0, 0.45, lum));
	color += vec3(0.018, 0.006, -0.014) * smoothstep(0.55, 1.0, lum);
	// danger pushes toward blood red at the edges
	float edge = smoothstep(0.2, 0.75, radius);
	color = mix(color, vec3(color.r * 1.35 + 0.04, color.g * 0.26, color.b * 0.23), danger * (0.25 + 0.6 * edge));
	// film grain
	float grain = hash21(FRAGCOORD.xy + vec2(TIME * 91.0, TIME * 47.0)) - 0.5;
	color += grain * (grain_strength + distortion * 0.06) * (0.4 + 0.7 * (1.0 - lum));
	// vignette
	color *= 1.0 - edge * vignette_strength * (0.72 + 0.22 * danger);
	// flash (white / red full-screen hit)
	color = mix(color, vec3(1.0, 0.86, 0.74), flash * 0.7);
	color = mix(color, vec3(1.0), fade_white);
	color *= (1.0 - darkness);
	COLOR = vec4(clamp(color, vec3(0.0), vec3(1.0)), 1.0);
}
