shader_type canvas_item;
// Like hit_flash, for creatures that glow on their own (ignores lighting).
render_mode unshaded;

uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 tint : source_color = vec4(1.0);

void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR * tint;
	c.rgb = mix(c.rgb, vec3(1.0, 0.97, 0.9), flash);
	COLOR = c;
}
