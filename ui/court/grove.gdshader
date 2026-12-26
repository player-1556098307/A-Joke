shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
uniform sampler2D branches : source_color, filter_linear_mipmap;
uniform float clock;
uniform float gust;
uniform vec3 ripple;
uniform float sunlight=1.;
void vertex(){
	float phase=VERTEX.x*1.04+VERTEX.z*.68;
	float pulse=sin(clock*1.75+phase)+.46*sin(clock*2.6+phase*2.3+VERTEX.y*1.44);
	float sweep=(.091+gust*.29)*pulse;
	vec2 delta=VERTEX.xz-ripple.xy;
	float d=length(delta);
	float response=ripple.z*exp(-.17*d)*sin(clock*8.-d*1.6);
	VERTEX.x+=sweep;
	VERTEX.y+=.066*sin(phase*2.1+clock*2.4)+sweep*.37+response*.47;
	VERTEX.xz+=delta*.108*response;
}
void fragment(){
	vec4 tint=texture(branches,UV);
	ALPHA=tint.a;
	ALPHA_SCISSOR_THRESHOLD=.50;
	vec3 leaves=tint.rgb*COLOR.rgb;
	ALBEDO=leaves*.77;
	EMISSION=leaves*(.085+sunlight*.26);
	ROUGHNESS=.96;
}
