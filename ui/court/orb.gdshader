shader_type spatial;
render_mode unshaded;
uniform float phase;
uniform int family=7;
void vertex(){
	if(family==1){
		vec3 v=VERTEX;
		float rolling=sin(v.x*6.+v.y*5.+phase*17.)*sin(v.z*7.-phase*9.);
		VERTEX*=1.+rolling*.061;
	}
}
void fragment(){
	vec3 n=normalize(NORMAL);
	float face=clamp(dot(n,VIEW),0.,1.);
	float radius=length(n.xy);
	float a=atan(n.y,n.x+.00001);
	float rim=1.-face;
	float edge=smoothstep(.63,.97,rim);
	float twist=phase*8.4;
	if(family==1){
		float flow=sin(n.y*7.-twist+sin(n.z*11.+twist*.7)*.75);
		float fold=sin(n.x*8.+n.z*4.+flow*2.+twist*.47);
		float heat=face*.78+flow*.12+fold*.145;
		vec3 coal=mix(vec3(.72,.07,.025),vec3(1.,.32,.035),smoothstep(.1,.33,heat));
		vec3 gold=mix(vec3(1.,.64,.08),vec3(1.,.97,.65),smoothstep(.6,.95,heat));
		ALBEDO=mix(coal,gold,smoothstep(.38,.42,heat))+edge*vec3(.27,.21,.03);
	}else if(family==5){
		float ring=.5+.5*cos(a*4.+radius*11.+twist);
		vec3 inner=mix(vec3(.047,.02,.16),vec3(.34,.045,.71),.5*ring+.5*rim);
		float beam=pow(abs(sin(a*2.+phase*4.)),9.);
		float star=1.-smoothstep(.07,.12,radius-.57*beam);
		ALBEDO=mix(inner,vec3(1.,.8,1.),star)+vec3(.35,.07,.81)*ring*ring*rim+edge*vec3(1.,.7,.84);
	}else{
		float swirl=sin(a*3.+radius*10.+twist+.5*sin(radius*18.-twist));
		float crossing=sin(a*5.-radius*21.+twist*1.28);
		float flow=pow(.5+.5*swirl,6.)+pow(.5+.5*crossing,18.)*.66;
		float energy=smoothstep(.22,1.,flow+pow(face,8.)*.91);
		vec3 ice=mix(vec3(.05,.24,.96),vec3(.066,.74,1.),face);
		ALBEDO=mix(ice,vec3(.92,1.,1.),energy)+edge*vec3(.45,.87,1.);
	}
}
