shader_type spatial;
render_mode unshaded,cull_disabled;
uniform sampler2D nave : source_color,filter_linear_mipmap;
uniform sampler2D blood : source_color,filter_linear_mipmap;
uniform float eclipse;
uniform float clock;
void fragment(){
	vec2 p=vec2(UV.x,(UV.y-.125)*.52);
	vec3 glass=mix(texture(nave,p).rgb,texture(blood,p).rgb,eclipse);
	float ray=.8+.2*sin(p.x*54.+clock*.8);
	ALBEDO=glass*(1.12+ray*.12);
}
