shader_type canvas_item;
render_mode unshaded;

uniform vec3 eye;
uniform float age;
uniform float aspect;
uniform float direction=1.;
uniform float center=.51;
uniform bool panel=false;
uniform float panorama=2.5;
uniform vec3 accent:source_color;
const vec3 ink=vec3(.026,.053,.12);

float grain(vec2 p){
	return fract(51.981*fract(dot(p,vec2(.0671,.00584))));
}
void fragment(){
	float t=clamp(age/.375,0.,1.);
	if(panel){
		vec2 p=vec2((UV.x-.5)*direction,UV.y-.467);
		float enter=smoothstep(0.,.19,t);
		float leave=smoothstep(.735,1.,t);
		float edge=p.y+p.x*.044;
		float cut=abs(edge)-.303;
		float grain_y=grain(vec2(floor(edge*402.),11.));
		float ramp=p.x+.48+.22*p.y+.085*grain_y;
		float open=smoothstep(-.19,.0,enter*1.46-.26-ramp);
		float close=smoothstep(-.19,.0,leave*1.46-.26-ramp);
		float fit=max(aspect/panorama,.645);
		vec2 uv=p*vec2(aspect/panorama,1.)/fit;
		uv=vec2(.5)+uv*mix(1.,.949,t)+vec2(.05*(1.-enter)-.055*leave,-.012*t);
		vec3 color=texture(TEXTURE,clamp(uv,.0,1.)).rgb;
		float stroke=pow(grain_y,9.)*smoothstep(-.08,.45,abs(p.x));
		color+=stroke*(.12+.5*(1.-enter+leave))*mix(accent,vec3(1.),.24);
		float rough=grain(vec2(floor(p.x*248.),.37))*.0018;
		color=mix(color,ink,smoothstep(-.006,.002,cut+rough));
		color+=accent*.86*(1.-smoothstep(.001,.006,abs(cut+rough)));
		color+=vec3(.96,.79,.48)*(1.-smoothstep(.0,.002,abs(cut+.013)));
		float glint=1.-smoothstep(.0,.036,abs(ramp-enter*1.46+.19));
		COLOR=vec4(color+accent*glint*.5,open*(1.-close));
	}else{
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
}
