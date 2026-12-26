// 各通道共用带状网格，由实例数据控制时相、类型、强度与变化种子。
const int BASIC=0;
const int FIRE=1;
const int VOLT=2;
const int WOOD=3;
const int CUT=4;
const int STAR=5;
const int GOLD=6;
const int TIDE=7;
const int MARK=8;
const int BLINK=9;
const int GUARD=10;
const int HEAL=11;
const int CLONE=12;
const int CHARGE=13;
const int PARRY=14;
const int WARD=15;
const int COUNTER=16;
const int BELL=17;
const int PRESSURE=18;
const int COMET=19;
const int ARSENAL=20;
const int PINWHEEL=21;
const vec3 Y=vec3(0.,1.,0.);
const vec3 IVORY=vec3(1.,.986,.845);
const vec3 SUN=vec3(1.,.78,.16);
const vec3 NAVY=vec3(.04,.08,.22);
const vec3 ICE=vec3(.51,.98,1.);
varying vec4 paint;
varying float heat;

float seed(float key){
	return fract(key*(key*13.7317+.317));
}
vec3 radial(float a){
	return vec3(cos(a),0.,sin(a));
}
float taper(float u){
	return max(0.,4.*u*(1.-u));
}
void fragment(){
	float edge=abs(UV.y);
	vec3 tint=paint.rgb;
	float line=1.-smoothstep(.16,.38+.13*heat,edge);
	vec3 core=mix(tint,IVORY,max(0.,heat)*line);
	vec3 ink=mix(NAVY,tint,.54);
	ALBEDO=mix(core,ink,smoothstep(.70,.84,edge)*(.62+.35*heat));
	ALPHA=clamp(paint.a,0.,1.)*(1.-smoothstep(.89,1.,edge));
}
