shader_type canvas_item;
// A slow swirl of coloured alchemical smoke for the title screen.

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) {
	float v = 0.0, a = 0.5;
	for (int i = 0; i < 5; i++) { v += a * noise(p); p = p * 2.02 + 3.1; a *= 0.5; }
	return v;
}

void fragment() {
	vec2 uv = UV * vec2(1.7778, 1.0);
	vec2 c = vec2(0.889, 0.33);
	vec2 d = uv - c;
	float r = length(d);
	float ang = atan(d.y, d.x) + TIME * 0.05 + 1.5 / (r + 0.35);
	vec2 sw = vec2(cos(ang), sin(ang)) * r;
	float n = fbm(sw * 3.0 + TIME * 0.04);
	float n2 = fbm(sw * 5.0 - TIME * 0.03 + 7.0);
	vec3 deep = vec3(0.03, 0.02, 0.05);
	vec3 teal = vec3(0.05, 0.22, 0.24);
	vec3 violet = vec3(0.22, 0.08, 0.3);
	vec3 ember = vec3(0.6, 0.25, 0.06);
	vec3 col = mix(deep, teal, smoothstep(0.35, 0.8, n));
	col = mix(col, violet, smoothstep(0.5, 0.9, n2) * 0.7);
	col += ember * pow(smoothstep(0.6, 0.95, n * n2 * 1.6), 2.0) * 0.8;
	col *= smoothstep(1.4, 0.2, r);
	// pixelate to match the game's resolution
	COLOR = vec4(col, 1.0);
}
