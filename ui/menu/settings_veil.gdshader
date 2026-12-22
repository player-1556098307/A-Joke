shader_type canvas_item;
render_mode unshaded;

varying vec2 paper_pos;

void vertex() {
	paper_pos = VERTEX;
}

void fragment() {
	float t = dot(UV, vec2(0.87, 0.13));
	vec4 ink = mix(vec4(0.024, 0.118, 0.153, 0.87), vec4(0.067, 0.145, 0.173, 0.53), t);
	float grain = length(mod(paper_pos, 4.0) - vec2(2.0));
	ink.a += (1.0 - ink.a) * 0.25 * (1.0 - smoothstep(0.5, 1.25, grain));
	COLOR = ink;
}
