shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform sampler2D sheet : source_color, filter_linear_mipmap;
uniform vec4 cell;
uniform float face;
uniform vec3 tint : source_color;
uniform vec2 trail;
uniform bool is_clone;

void vertex(){
	VERTEX.x*=face;
}

void fragment(){
	float age=trail.x;
	vec2 local=mix(vec2(.006),vec2(.994),UV);
	vec4 art=texture(sheet,cell.xy+local*cell.zw);
	float light=dot(art.rgb,vec3(.26,.61,.13));
	float grain=fract(sin(floor((UV.y+.05*UV.x)*96.)*41.73)*274.1);
	float cut=UV.x+.46*grain-age*1.32;
	float veil=smoothstep(.05,.24,cut)*(1.-smoothstep(.14,1.,age));
	vec3 ink=mix(vec3(.035,.045,.12),tint,.19+.73*smoothstep(.31,.59,light));
	ALBEDO=mix(ink,tint+.12,1.-smoothstep(.18,.35,cut));
	ALPHA=art.a*veil*.51*trail.y;
	if(is_clone){
		float reveal=smoothstep(.0,.22,age)*(1.-smoothstep(.57,.94,age));
		float smoke=smoothstep(.0,.22,.86-age+UV.y*.23+grain*.07);
		ALBEDO=mix(art.rgb,ink,.43);
		ALPHA=art.a*reveal*smoke*.69;
	}
}
