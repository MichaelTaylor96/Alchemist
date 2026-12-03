shader_type canvas_item;
// Full-screen finishing pass: soft bloom, colour grade, vignette, film
// grain, plus a few effects other code drives through Fx (damage flash,
// chromatic aberration, a low-health pulse).

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float bloom_strength = 0.55;
uniform float bloom_threshold = 0.55;
uniform float vignette = 0.42;
uniform float grain = 0.035;
uniform float chroma = 0.0;          // 0..1, set by Fx.chroma()
uniform vec4 flash_color : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform float danger = 0.0;          // 0..1, red edge pulse at low health
uniform float saturation = 1.08;
uniform vec3 lift = vec3(0.012, 0.01, 0.03);
uniform vec3 gain = vec3(1.04, 1.0, 0.96);

vec3 bright(vec3 c) {
	float l = max(c.r, max(c.g, c.b));
	return c * smoothstep(bloom_threshold, 1.0, l);
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - 0.5;
	vec3 col;
	if (chroma > 0.001) {
		vec2 off = c * chroma * 0.012;
		col.r = texture(screen_tex, uv + off).r;
		col.g = texture(screen_tex, uv).g;
		col.b = texture(screen_tex, uv - off).b;
	} else {
		col = texture(screen_tex, uv).rgb;
	}
	// Bloom from a few blurred mip levels.
	vec3 b = bright(textureLod(screen_tex, uv, 1.5).rgb) * 0.5
		+ bright(textureLod(screen_tex, uv, 2.5).rgb) * 0.8
		+ bright(textureLod(screen_tex, uv, 3.5).rgb) * 1.0
		+ bright(textureLod(screen_tex, uv, 4.5).rgb) * 0.9;
	col += b * bloom_strength * 0.4;
	// Grade.
	col = col * gain + lift * (1.0 - col);
	float l = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(l), col, saturation);
	// Vignette, slightly oval to match the screen.
	float v = smoothstep(0.85, 0.2, length(c * vec2(1.0, 0.8)) * (1.0 + vignette));
	col *= mix(1.0, v, vignette * 1.6);
	// Danger pulse.
	float edge = smoothstep(0.25, 0.75, length(c * vec2(1.0, 0.8)) * 1.3);
	col = mix(col, vec3(0.55, 0.02, 0.05), edge * danger * (0.55 + 0.25 * sin(TIME * 6.0)));
	// Grain.
	col += (hash(uv * 640.0 + fract(TIME) * 37.0) - 0.5) * grain;
	col = mix(col, flash_color.rgb, flash_color.a);
	COLOR = vec4(col, 1.0);
}
