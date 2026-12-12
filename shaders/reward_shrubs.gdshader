shader_type canvas_item;
render_mode unshaded;

uniform sampler2D lawn_state : filter_nearest, repeat_disable;
varying vec3 shrub;

void vertex() {
	vec3 state = texture(lawn_state, INSTANCE_CUSTOM.xy).rgb;
	float alive = step(0.25, state.g) * (1.0 - step(0.5, max(state.r, state.b)));
	shrub = vec3(INSTANCE_CUSTOM.zw, step(0.75, state.g));

	VERTEX.y -= 15.0;
	float tip = clamp(1.0 - UV.y, 0.0, 1.0);
	VERTEX.x += sin(TIME * 1.65 + shrub.x * 6.283) * 1.3 * tip * tip;
	VERTEX *= alive;
}

float oval(vec2 p, vec2 center, vec2 radius) {
	float d = length((p - center) / radius);
	return 1.0 - smoothstep(0.84, 1.0, d);
}

float leaf(vec2 p, vec2 center, vec2 direction, vec2 radius) {
	vec2 q = p - center;
	return oval(vec2(dot(q, direction), dot(q, vec2(-direction.y, direction.x))), vec2(0.0), radius);
}

vec4 blossom(vec2 p, vec2 center, float radius, vec3 petal, vec3 heart) {
	vec2 q = (p - center) / radius;
	float d = length(q);
	float ring = 0.80 + 0.20 * cos(5.0 * atan(q.y, q.x + 0.0001));
	float outline = 1.0 - smoothstep(ring - 0.10, ring + 0.08, d);
	vec3 color = mix(petal * 0.79, petal, smoothstep(0.12, 0.72, d));
	color = mix(color, heart, 1.0 - smoothstep(0.21, 0.34, d));
	return vec4(color, outline);
}

void fragment() {
	vec2 p = UV;
	if (shrub.x > 0.5) {
		p.x = 1.0 - p.x;
	}
	float shadow = oval(p, vec2(0.50, 0.92), vec2(0.38, 0.075)) * 0.35;
	float trunk = (1.0 - smoothstep(0.018, 0.048, abs(p.x - 0.51 + (p.y - 0.70) * 0.2)))
		* smoothstep(0.43, 0.51, p.y) * (1.0 - smoothstep(0.91, 0.98, p.y));
	float dark = max(oval(p, vec2(0.49, 0.63), vec2(0.34, 0.25)), oval(p, vec2(0.54, 0.37), vec2(0.27, 0.21)));
	float middle = max(leaf(p, vec2(0.34, 0.53), vec2(0.77, 0.64), vec2(0.25, 0.13)),
		leaf(p, vec2(0.68, 0.61), vec2(0.73, -0.68), vec2(0.24, 0.13)));
	float light = max(leaf(p, vec2(0.56, 0.38), vec2(0.65, -0.76), vec2(0.24, 0.13)),
		leaf(p, vec2(0.69, 0.29), vec2(0.79, -0.61), vec2(0.19, 0.10)));
	vec3 color = vec3(0.12, 0.27, 0.15);
	color = mix(color, vec3(0.33, 0.32, 0.17), trunk);
	color = mix(color, mix(vec3(0.19, 0.38, 0.21), vec3(0.25, 0.43, 0.19), shrub.y), dark);
	color = mix(color, vec3(0.35, 0.53, 0.24), middle);
	color = mix(color, mix(vec3(0.47, 0.65, 0.27), vec3(0.60, 0.76, 0.33), shrub.y), light);
	float alpha = max(max(shadow, trunk), max(dark, max(middle, light)));
	vec3 petal = mix(vec3(1.0, 0.79, 0.28), vec3(1.0, 0.53, 0.70), shrub.z);
	vec3 heart = mix(vec3(0.57, 0.32, 0.12), vec3(1.0, 0.86, 0.36), shrub.z);
	vec4 flower = blossom(p, vec2(0.42, 0.31), mix(0.17, 0.23, shrub.y), petal, heart);
	vec4 bud = blossom(p, vec2(0.70, 0.55), 0.114, mix(petal, vec3(1.0, 0.96, 0.79), 0.43), heart);
	flower.a *= step(0.21, shrub.y);
	bud.a *= step(0.73, shrub.y);
	color = mix(color, flower.rgb, flower.a);
	color = mix(color, bud.rgb, bud.a);
	float plant_alpha = max(alpha, max(flower.a, bud.a));
	vec3 glow_color = mix(vec3(1.0, 0.86, 0.42), vec3(1.0, 0.64, 0.85), shrub.z);
	// Each flash stays between the leaves. Neighboring shrubs use different phases and speeds.
	float cycle = fract(TIME * mix(0.38, 0.68, shrub.y) + shrub.x);
	float pulse = smoothstep(0.04, 0.16, cycle) * (1.0 - smoothstep(0.19, 0.48, cycle));
	float intensity = pulse * step(0.28, shrub.y);
	vec2 spark_pos = vec2(mix(0.36, 0.63, shrub.x), mix(0.61, 0.48, cycle));
	vec2 delta = abs(p - spark_pos);
	float softness = 1.0 - smoothstep(0.03, 0.26, length(delta));
	float horizontal = 1.0 - smoothstep(0.28, 1.0, dot(delta, vec2(5.0, 27.0)));
	float vertical = 1.0 - smoothstep(0.28, 1.0, dot(delta, vec2(26.0, 4.3)));
	float bead = 1.0 - smoothstep(0.048, 0.092, length(delta));
	float core = max(bead, max(horizontal, vertical));
	float leaves = smoothstep(0.05, 0.80, max(dark, max(middle, light)));
	vec3 lit = mix(color, glow_color, softness * leaves * intensity * 0.83);
	lit = mix(lit, mix(glow_color, vec3(1.0), 0.82), core * leaves * intensity);
	COLOR = vec4(lit, plant_alpha);
}
