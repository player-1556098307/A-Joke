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
const int IMMUNE=22;
const int WAKE=23;
const int LANCE=24;
const int STORM=25;
const int THUNDER=26;
const int DRAGON=27;
const int TWIN=28;
const int PISTON=29;
const int PRISM=30;
const int MOTH=31;
const int FORGE=32;
const int BLESSING=33;
const int GATE=34;
const int PETALS=35;
const int PALMS=36;
const int CHIME=37;
const int SEVER=38;
const int VERDICT=39;
const int CRUSH=40;
const int RIFT=41;
const int SHADOW=42;
const int SOLAR=43;
const int COIL=44;
const int BARRAGE=45;
const int ROAR=46;
const int CLAW=47;
const int ECLIPSE=48;
const int DRILL=49;
const int GIANT=50;
const int DUSK=51;
const int REAP=52;
const int SPRING=53;
const int ABYSS=54;
const int REWIND=55;
const int PINION=56;
const int INSCRIBE=57;
const int UNSEAL=58;
const int TIMBER=59;
const int TOAD=60;
const int CLEAVE=61;
const int DRAWCUT=62;
const vec3 Y=vec3(0.,1.,0.);
const vec3 IVORY=vec3(1.,.986,.845);
const vec3 SUN=vec3(1.,.78,.16);
const vec3 NAVY=vec3(.04,.08,.22);
const vec3 ICE=vec3(.51,.98,1.);
// 正数控制笔锋高光，负数选择有独立横截面的笔触。
const float INK_STROKE=-1.;
const float WHIRL=-2.;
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
// 羽尖留一处折断，外羽细、主羽宽，轮廓与电芯沿同一截面变化。
float quill(float u,float lane){
	float notch=smoothstep(.0,.077,abs(u-.35-.1*lane));
	return sqrt(taper(u))*(1.-.9*u)*(.72+.37*mod(lane,2.))*(.46+.54*notch);
}
// 主干每帧只取少量折角，次级折断振幅小。各分支沿同一根主干采样。
float bolt(float u,float beat){
	float t=u*(5.+floor(4.*seed(beat+.25)))+.36;
	float j=floor(t);
	float main_zig=mix(seed(beat+j*1.71),seed(beat+(j+1.)*1.71),fract(t))-.5;
	float fork=seed(floor(u*20.+.5)+beat*1.38)-.5;
	return (main_zig+.21*fork)*sqrt(taper(u));
}
void fragment(){
	float edge=abs(UV.y);
	float aa=min(.29,.54*fwidth(edge));
	vec3 tint=paint.rgb;
	float line=1.-smoothstep(.18-aa,.29+aa+.11*max(0.,heat),edge);
	vec3 core=mix(tint,IVORY,max(0.,heat)*line);
	vec3 ink=mix(NAVY,tint,.31);
	ALBEDO=mix(core,ink,smoothstep(.68-aa,.78+aa,edge)*(.61+.32*heat));
	if(heat<WHIRL+.1){
		// 圆盘经网格压扁后仍保留旋转的冷白涡核。
		vec2 p=vec2(UV.y*sqrt(taper(UV.x)),UV.x*2.-1.);
		float r=length(p);
		float band=sin(atan(p.y,p.x+.0001)*3.+r*9.+paint.r*31.);
		float foam=smoothstep(.21,.67,1.-r+.37*band);
		ALBEDO=mix(vec3(.02,.39,.86),vec3(.87,1.,1.),foam);
		edge=r;
	}else if(heat<INK_STROKE+.1){
		// 烈焰与高速破墨沿长边劈开，避免每条笔触都出现圆管式的亮脊。
		float cut=fract(UV.x*2.8+UV.y*.27);
		float rip=abs(cut-.5)*.56*UV.x;
		edge+=rip;
		ALBEDO=tint*mix(.64,1.12,smoothstep(-.42,-.29,UV.y+rip));
	}
	ALPHA=clamp(paint.a,0.,1.)*(1.-smoothstep(.92-aa,.99+aa,edge));
}
