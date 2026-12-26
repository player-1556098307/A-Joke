shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
uniform vec3 hue:source_color;
uniform float intensity=0.;
void fragment(){
	vec2 p=(UV-.5)*2.;
	float d=length(p);
	float flare=exp(-abs(p.y+p.x*.056)*64.-abs(p.x)*2.65);
	float glow=exp(-d*3.4)+exp(-d*d*18.)*.7;
	ALBEDO=mix(hue,vec3(1.),.36*flare);
	ALPHA=(1.-smoothstep(.68,1.,d))*(glow+.61*flare)*intensity;
}
