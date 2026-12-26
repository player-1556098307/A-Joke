shader_type canvas_item;
render_mode unshaded;

uniform vec3 eye;
uniform float age;
uniform float aspect;
uniform float direction=1.;
uniform float center=.51;
uniform vec3 accent:source_color;
const vec3 ink=vec3(.026,.053,.12);

float grain(vec2 p){
	return fract(51.981*fract(dot(p,vec2(.0671,.00584))));
}
void fragment(){
	float t=clamp(age/.375,0.,1.);
	float gate=smoothstep(0.,.19,t)*(1.-smoothstep(.71,1.,t));
	vec2 p=vec2((UV.x-.5)*aspect,UV.y-center);
	// 三条不齐的斜切墨边，头像只从当前角色在原画中的眼位取样。
	float s=p.x*direction;
	float band=p.y+s*.108;
	float noise=grain(vec2(floor(s*420.),37.));
	float rim=abs(band)-.142*gate+.026*s;
	float d=(s+.214)-.13*pow(1.-t,3.)+.054*t;
	vec2 crop=vec2(d*direction,p.y-.023)*(.99-.16*t);
	float zoom=eye.z*1.19;
	vec2 uv=eye.xy+crop*zoom;
	vec4 art=texture(TEXTURE,clamp(uv,vec2(.001),vec2(.999)));
	float vignette=1.-smoothstep(.255,.387,abs(d));
	float speed=grain(vec2(floor(band*360.),8.));
	float streak=pow(speed,6.)*smoothstep(-.4,.6,s+.14*sin(t*4.+speed*50.));
	float dots=1.-smoothstep(.14,.37,length(fract(p*92.)-.5));
	vec3 color=mix(ink,accent,(.11+.42*max(0.,1.-abs(d)*1.2))+.19*dots);
	color+=streak*accent*.65;
	color=mix(color,art.rgb*(1.+.11*accent),art.a*vignette);
	color=mix(color,ink,smoothstep(-.020,-.010,rim));
	color+=accent*(1.-smoothstep(.002,.006,abs(rim+.007)));
	color+=vec3(.96,.89,.58)*(1.-smoothstep(.0,.002,abs(rim+.014)));
	color+=accent*pow(max(0.,1.-abs(8.*band)),5.)*.17;
	float wipe=1.-smoothstep(-.1,.073,abs(s+.32)-gate*1.37+noise*.055);
	float edge=1.-smoothstep(-.001,.003,rim);
	COLOR=vec4(color,edge*wipe*gate);
}
