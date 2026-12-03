shader_type canvas_item;
// Trees and plants lean gently in the wind. The bottom of the sprite stays
// put and the top moves, offset by where the sprite stands so neighbours
// don't move in lockstep.

uniform float amount = 1.2;
uniform float speed = 1.1;

void vertex() {
	vec2 world = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xy;
	float top = 1.0 - UV.y;
	float wave = sin(TIME * speed + world.x * 0.07 + world.y * 0.05)
		+ 0.4 * sin(TIME * speed * 2.3 + world.x * 0.13);
	VERTEX.x += wave * amount * top * top;
}
