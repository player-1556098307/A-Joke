shader_type canvas_item;
render_mode unshaded;
uniform float progress : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float sweep = UV.x + 0.25 * UV.y - mix(-0.36, 1.65, progress);
	float veil = smoothstep(-0.36, 0.35, sweep);
	float shine = 1.0 - smoothstep(0.0, 0.14, abs(sweep));
	vec3 midnight = mix(vec3(0.024, 0.052, 0.126), vec3(0.10, 0.23, 0.36), 1.0 - UV.y);
	COLOR = vec4(mix(midnight, vec3(0.75, 0.9, 1.0), shine * 0.28), 0.79 * veil);
}
