shader_type spatial;
render_mode unshaded;
uniform float phase;
uniform int family=7;
void vertex(){
	if(family==1){
		vec3 v=VERTEX;
		float rolling=sin(v.x*6.+v.y*5.+phase*17.)*sin(v.z*7.-phase*9.);
		VERTEX*=1.+rolling*.089;
		VERTEX.y+=.09*v.y*v.y*(.6+rolling);
	}
}
void fragment(){
	vec3 n=normalize(NORMAL);
	float face=clamp(dot(n,VIEW),0.,1.);
	float radius=length(n.xy);
	float a=atan(n.y,n.x+.00001);
	float rim=1.-face;
	float edge=smoothstep(.57,.86,rim);
	float twist=phase*8.4;
	if(family==1){
		// 升温的条带在球面上回卷，保留暗红轮廓和浅色火核。
		float flow=sin(n.y*7.-twist+sin(n.z*9.+twist*.7)*.9);
		float fold=sin(n.x*7.+n.z*4.+flow*2.+twist*.47);
		float heat=face*.75+flow*.15+fold*.115-n.y*.09;
		vec3 coal=mix(vec3(.57,.018,.036),vec3(.98,.153,.018),smoothstep(.22,.27,heat));
		vec3 gold=mix(vec3(1.,.57,.025),vec3(1.,.94,.53),smoothstep(.72,.78,heat));
		ALBEDO=mix(mix(coal,gold,smoothstep(.46,.50,heat)),vec3(.65,.03,.017),edge*.81);
	}else if(family==5){
		float ring=.5+.5*cos(a*4.+radius*11.+twist);
		vec3 inner=mix(vec3(.047,.02,.16),vec3(.34,.045,.71),.5*ring+.5*rim);
		float beam=pow(abs(sin(a*2.+phase*4.)),9.);
		float star=1.-smoothstep(.07,.12,radius-.57*beam);
		ALBEDO=mix(inner,vec3(1.,.8,1.),star)+vec3(.35,.07,.81)*ring*ring*rim+edge*vec3(1.,.7,.84);
	}else{
		float swirl=sin(a*3.+radius*10.+twist+.5*sin(radius*18.-twist));
		float crossing=sin(a*5.-radius*21.+twist*1.28);
		float flow=pow(.5+.5*swirl,4.)+pow(.5+.5*crossing,12.)*.66;
		float energy=smoothstep(.31,.59,flow+pow(face,8.)*.77);
		vec3 ice=mix(vec3(.034,.095,.53),vec3(.012,.67,.88),.18+.78*face);
		ALBEDO=mix(mix(ice,vec3(.89,1.,1.),energy),vec3(.56,.96,1.),edge);
	}
}
