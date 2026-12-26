shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;

uniform sampler2D slab : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 impact = vec3(0.,0.,0.);
uniform vec3 impact_color:source_color=vec3(.03,.56,1.);
uniform float scar=0.;
uniform vec3 chakra = vec3(0.,0.,0.);
uniform float clock=0.;
uniform float night=0.;
uniform bool sanctum=false;
uniform float eclipse=0.;
varying vec2 ground;

float line(float x, float w) {
	float aa = max(fwidth(x)*0.65,.002);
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
	float chip=sin(p.x*47.+p.y*2.)*sin(p.y*31.-p.x*6.);
	float ink=max(line(d-1.4,.035),line(d-1.54,.016));
	float fan=abs(fract(a*2./PI+.5)-.5);
	ink=max(ink,line(d-(1.24-2.1*fan),.065)*smoothstep(.3,.7,d));
	ink=max(ink,line(d-.335,.07));
	float light=sin(p.x*.55+p.y*.37+clock*.25)+sin(-p.y*.86+clock*.2);
	float caustic=1.-smoothstep(.82,1.65,light)*.16;
	vec3 base=stone*vec3(.69,.743,.814)*caustic;
	if(sanctum){
		base*=mix(vec3(.28,.24,.39),vec3(.36,.19,.29),eclipse);
		float glass=pow(.5+.5*cos(p.x*3.4+p.y*.82),5.);
		base+=glass*vec3(.08,.035,.12);
	}
	base=mix(base,vec3(.125,.193,.262)+stone*.12,band*.92+ink*.38);
	base=mix(base,vec3(.94,.63,.23)*(.92+.045*chip),gold*.94);
	vec3 light_fx=vec3(0.);
	if(scar>0.){
		vec2 hit=p-impact.xy;
		float r=length(hit);
		float sweep=line(r-impact.z*4.6,.054+impact.z*.045)*sin(PI*impact.z);
		light_fx+=impact_color*sweep*.87;
		if(r<3.){
			// 半径相关的折线和次生裂片。蓝白、赤金等余烬均从落点取色。
			float turn=atan(hit.y,hit.x+.0001);
			float fork=turn*6.+.54*sin(turn*4.+1.)+.39*sin(r*10.+turn*2.);
			float reach=1.64+.48*cos(fork*1.5)+.35*sin(turn*3.);
			float growth=1.-smoothstep(reach-.38,reach,r+max(0.,.22-impact.z)*5.);
			float crack=abs(fract(fork/PI+.5)-.5)*max(r,.25);
			float mask=line(crack,.075-.028*r)*growth*scar;
			base=mix(base,vec3(.086,.086,.156),mask*.89);
			light_fx+=impact_color*mask*(1.-smoothstep(.14,1.,impact.z))*.92;
		}
	}
	if(chakra.z>0.){
		vec2 delta=p-chakra.xy;
		float whirl=.5+.5*cos(atan(delta.x,delta.y+.0001)*5.+length(delta)*7.+clock*9.);
		light_fx+=vec3(.03,.56,1.)*(.24+.76*whirl*whirl*whirl)*exp(-length(delta)*1.55)*chakra.z;
	}
	ALBEDO=base;
	EMISSION=light_fx+gold*vec3(.17,.088,.013)*(.18+.68*night);
	if(sanctum)EMISSION+=mix(vec3(.057,.021,.115),vec3(.147,.035,.04),eclipse)*(.7+.24*sin(clock*1.3+d*2.));
	ROUGHNESS=mix(.83,.48,gold);
	SPECULAR=.24;
}
