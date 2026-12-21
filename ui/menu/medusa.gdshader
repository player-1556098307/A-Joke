shader_type canvas_item;
render_mode unshaded;

uniform float phase;
varying vec4 tint;
void vertex() {
	tint = COLOR;
}
void fragment() {
	vec2 p = UV;
	float tail = smoothstep(.36,.93,p.y);
	float pulse = sin(phase);
	p.x += (p.x - .5) * (.095 * pulse) * (1.0 - tail);
	p.x += tail * (.043 * sin(phase * .63 - 12.5 * p.y) + .015 * sin(24.0 * p.y - phase));
	p.y += (p.y - .38) * .09 * pulse * (1.0 - tail);
	COLOR = tint * texture(TEXTURE, clamp(p,vec2(.001),vec2(.999)));
}
