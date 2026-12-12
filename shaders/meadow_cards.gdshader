shader_type canvas_item;
render_mode unshaded;

uniform sampler2D lawn_state : filter_nearest, repeat_disable;
uniform sampler2D blade_mask : filter_linear, repeat_disable;
uniform vec2 chunk_origin;
uniform float chunk_size;
varying vec4 root_style;

void vertex() {
	vec2 root = INSTANCE_CUSTOM.xy;
	vec3 state = texture(lawn_state, root).rgb;
	vec2 world_root = chunk_origin + root * chunk_size;
	float phase = INSTANCE_CUSTOM.z;
	float gust = 0.5 + 0.5 * sin(dot(world_root, vec2(0.017, 0.012)) - TIME * 2.0);
	float height = 1.0 - UV.y;
	float bend = gust * 8.5 + sin(TIME * 2.1 + phase * 6.28) * 1.05;
	VERTEX += vec2(bend, abs(bend) * 0.38) * height * height;
	float keep = 1.0 - step(0.5, max(state.r, state.b));
	VERTEX *= keep;
	root_style = vec4(phase, state.g, gust, INSTANCE_CUSTOM.w);
}

void fragment() {
	vec2 uv = UV;
	uv.x = mix(uv.x, 1.0 - uv.x, step(0.5, root_style.w));
	vec2 blade = texture(blade_mask, uv).rg;
	vec3 root = mix(vec3(0.25, 0.46, 0.17), vec3(0.32, 0.52, 0.19), root_style.x);
	vec3 tip = mix(vec3(0.40, 0.60, 0.22), vec3(0.56, 0.72, 0.32), root_style.x);
	tip += root_style.z * vec3(0.038, 0.040, 0.013);
	vec3 grass = mix(root, tip, blade.g);

	COLOR = vec4(grass, blade.r * 0.93);
}
