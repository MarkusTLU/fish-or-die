shader_type canvas_item;
render_mode unshaded;

uniform float surface_y = 107.0;
varying vec2 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;

}

void fragment() {
	float wave = sin(TIME * 1.3 + world_position.x * 0.11) * 0.42
		+ sin(TIME * 0.7 - world_position.x * 0.05) * 0.28;
	float depth = world_position.y - surface_y - wave;
	if (depth >= 0.0) {
		float fade = clamp(depth / 45.0, 0.0, 1.0);
		vec3 water = mix(vec3(0.165, 0.290, 0.388), vec3(0.110, 0.212, 0.298), fade);
		COLOR.rgb = mix(COLOR.rgb * 0.78, water, mix(0.38, 0.78, fade));
	}
}
