shader_type canvas_item;
render_mode unshaded;
// A thin, slowly drifting ground mist, anchored to the world so it doesn't
// slide with the camera.

uniform vec4 tint : source_color = vec4(0.55, 0.62, 0.75, 1.0);
uniform float density = 0.07;

varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) {
	float v = 0.0, a = 0.5;
	for (int i = 0; i < 4; i++) { v += a * noise(p); p *= 2.03; a *= 0.5; }
	return v;
}

void fragment() {
	vec2 p = world * 0.012;
	float n = fbm(p + vec2(TIME * 0.035, TIME * 0.01));
	n *= fbm(p * 1.7 - vec2(TIME * 0.02, -TIME * 0.015) + 4.0);
	float a = smoothstep(0.12, 0.45, n) * density;
	COLOR = vec4(tint.rgb, a);
}
