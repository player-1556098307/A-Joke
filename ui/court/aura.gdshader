shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
uniform vec3 hue:source_color;
uniform float intensity=0.;
void fragment(){
	vec2 p=(UV-.5)*2.;
	float d=length(p);
	float flare=exp(-abs(p.y+p.x*.056)*72.-abs(p.x)*3.1);
	float glow=exp(-d*d*7.)*.54+exp(-d*5.)*.39;
	ALBEDO=mix(hue,vec3(1.),.4*flare);
	ALPHA=(1.-smoothstep(.65,1.,d))*(glow+.41*flare)*intensity;
}
