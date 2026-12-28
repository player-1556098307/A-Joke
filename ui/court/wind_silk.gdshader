shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
uniform float clock;
uniform float gust;
uniform vec3 ripple;
varying float fold;
float stitch(float d,float width) {
	float aa=max(.002,.68*fwidth(d));
	return 1.-smoothstep(width-aa,width+aa,abs(d));
}
void vertex() {
	// 风压和落点都按世界坐标计算，旗杆一侧锁死，行波迟一拍到达下摆。
	vec2 world=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;
	vec2 delta=world-ripple.xy;
	float phase=clock*2.63-world.x*.73+world.y*.44-UV.y*4.16;
	float wave=sin(phase)+.28*sin(phase*1.74-UV.x);
	float force=ripple.z*exp(-length(delta)*.186);
	fold=sin(UV.x*10.+wave*.84-UV.y*2.4);
	float bend=UV.y*(.38+.62*UV.y);
	VERTEX.x+=bend*((.126+gust*.4)*wave+.22*gust+force*sign(delta.x));
	VERTEX.z+=UV.y*(.053*fold+(.095+gust*.189)*cos(phase-UV.y*1.4));
	VERTEX.y+=bend*.055*wave*wave;
}
void fragment(){
	vec2 p=(UV-.5)*vec2(1.,3.);
	p.y+=.16;
	vec3 silk=vec3(.018,.064,.202);
	float emblem=stitch(length(p)-.292,.024);
	emblem=max(emblem,stitch(abs(p.x)+abs(p.y)*.53,.113));
	emblem=max(emblem,stitch(abs(p.x)-.425,.012));
	emblem=max(emblem,stitch(abs(UV.y-.5)-.462,.008));
	vec3 gold=vec3(.93,.69,.32);
	ALBEDO=mix(silk,gold,emblem)*(.89+.13*fold);
	EMISSION=ALBEDO*.23+vec3(.018,.027,.053)*smoothstep(.17,.96,fold);
}
