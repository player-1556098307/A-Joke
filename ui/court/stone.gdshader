shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;

uniform sampler2D slab : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 impact = vec3(0.,0.,0.);
uniform vec3 impact_color:source_color=vec3(.03,.56,1.);
uniform vec2 impact_axis=vec2(1.,0.);
uniform vec4 spill=vec4(0.);
uniform vec4 spill_tint:source_color=vec4(1.);
uniform float scar=0.;
uniform vec3 chakra = vec3(0.,0.,0.);
uniform float clock=0.;
uniform float night=0.;
uniform bool sanctum=false;
uniform float eclipse=0.;
varying vec2 ground;

float line(float x, float w) {
	float aa=clamp(fwidth(x)*.65,.002,.041);
	return 1.-smoothstep(w-aa,w+aa,abs(x));
}
void vertex(){
	ground=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;
}
void fragment(){
	vec2 p=ground;
	vec2 uv=p/vec2(7.8,9.);
	vec3 stone=texture(slab,uv).rgb;
	float d=length(p);
	float a=atan(p.y,p.x+0.00001);
	float oct=abs(fract(a*4./PI+.5)-.5);
	float sector=abs(fract(a*16./PI+.5)-.5);
	float outer=max(abs(p.x)-8.7,abs(p.y)-6.4);
	float band=max(line(d-4.85,.24),line(outer,.17));
	float gold=max(max(line(d-4.49,.024),line(d-5.21,.029)),max(line(outer-.12,.022),line(outer+.12,.018)));
	gold=max(gold,line(d-4.85,.024));
	float gem=abs(d-4.85)+oct*2.95;
	gold=max(gold,line(gem-.29,.033));
	gold=max(gold,1.-smoothstep(.13,.15,gem));
	gold=max(gold,line(sector,.035)*line(d-4.85,.095));
	float grain=dot(stone,vec3(.25,.61,.14));
	float fleck=smoothstep(.65,.912,grain);
	float ink=max(line(d-1.4,.035),line(d-1.54,.016));
	float fan=abs(fract(a*2./PI+.5)-.5);
	ink=max(ink,line(d-(1.24-2.1*fan),.065)*smoothstep(.3,.7,d));
	ink=max(ink,line(d-.335,.07));
	// 暖光与云影略过浅色石板，拓印色随原画石纹起伏，避免一层亮金浮在砖缝上。
	float clouds=sin(p.x*.71+p.y*.37-clock*.17)+.67*sin(p.y*.86-p.x*.295+clock*.11);
	float sun=smoothstep(-.56,.52,clouds+.51*fleck)*(1.-night);
	float border=smoothstep(.68,1.12,max(abs(p.x)*.11,abs(p.y)*.141));
	vec3 base=(stone*1.18-.148)*mix(vec3(.565,.643,.739),vec3(.663,.689,.723),sun);
	base*=1.-.13*border;
	if(sanctum){
		base*=mix(vec3(.33,.29,.435),vec3(.4,.225,.337),eclipse);
		float aisle=p.x+.296*p.y;
		float glass=smoothstep(.05,.91,cos(aisle*1.82))*(1.-smoothstep(2.,7.6,abs(aisle)));
		base+=glass*(.36+.37*fleck)*mix(vec3(.081,.068,.126),vec3(.144,.047,.042),eclipse);
	}
	base=mix(base,vec3(.102,.162,.225)+stone*.14,band*.81+ink*.31);
	vec3 brass=mix(vec3(.49,.345,.219),vec3(.899,.677,.354),fleck);
	base=mix(base,brass,gold*(.58+.28*fleck));
	vec3 light_fx=vec3(0.);
	if(spill.w>0.){
		vec2 offset=p-spill.xy;
		float height=clamp(spill.z,.34,2.72);
		float spot=1./(1.+dot(offset,offset)*1.72/(height*height));
		light_fx+=spill_tint.rgb*spill.w*spot*(.074+.093*fleck+.082*gold)/(1.+.48*height);
	}
	if(scar>0.){
		vec2 hit=p-impact.xy;
		float r=length(hit);
		// 受力方向的半月形反光先扫过，主裂隙顺势延伸，短分支和亮边随后熄灭。
		vec2 along=vec2(dot(hit,impact_axis),dot(hit,vec2(-impact_axis.y,impact_axis.x)));
		float forward=smoothstep(-.74,.68,along.x/max(r,.01));
		float sweep=line(r-impact.z*(3.36+forward*.82),.068+impact.z*.051)*sin(PI*impact.z);
		light_fx+=impact_color*sweep*forward*(.15+.216*fleck);
		if(r<3.){
			along.x*=mix(1.34,.72,forward);
			float radius=length(along);
			float turn=atan(along.y,along.x+.0001);
			float rays=turn*4./PI+.112*sin(turn*3.)+.041*sin(turn*5.);
			float branch=floor(rays+.5);
			// atan 的两个端点属于同一条裂隙，折点与分叉方向必须共用种子。
			float seed=mod(branch,8.);
			float zig=abs(fract(radius*(1.42+.55*fract(seed*.31))+seed*.318)-.5)-.25;
			float fissure=(rays-branch)*max(radius,.16)+.236*zig*smoothstep(.1,.45,radius)+.056*(grain-.82);
			float reach=1.4+.33*cos(seed*1.9)+forward*.24;
			float growth=1.-smoothstep(reach-.49,reach,radius+max(0.,.31-impact.z)*5.4);
			float root=line(fissure,.027);
			float fork=line(fissure+.35*sign(cos(seed*2.))*(radius-.55),.013)*smoothstep(.54,.62,radius);
			float mask=max(root,fork*.83)*growth*scar;
			float lip=line(fissure+.049,.015)*growth*scar;
			base=mix(base,vec3(.054,.059,.11),mask*.79)+vec3(.057,.049,.043)*lip;
			light_fx+=impact_color*(.48*mask+.22*lip)*(1.-smoothstep(.12,.89,impact.z));
		}
	}
	if(chakra.z>0.){
		vec2 delta=p-chakra.xy;
		float whirl=.5+.5*cos(atan(delta.x,delta.y+.0001)*5.+length(delta)*7.+clock*9.);
		light_fx+=vec3(.03,.56,1.)*(.09+.38*whirl*whirl*whirl)*exp(-length(delta)*1.55)*chakra.z;
	}
	ALBEDO=base;
	EMISSION=light_fx+gold*vec3(.142,.08,.024)*(.125+.58*night);
	if(sanctum)EMISSION+=mix(vec3(.057,.021,.115),vec3(.147,.035,.04),eclipse)*(.7+.24*sin(clock*1.3+d*2.));
	ROUGHNESS=mix(.92,.68,gold*fleck);
	SPECULAR=.19;
}
