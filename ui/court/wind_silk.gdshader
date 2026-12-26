shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
uniform float clock;
uniform float gust;
uniform vec3 ripple;
void vertex() {
	vec2 delta=VERTEX.xz-ripple.xy;
	float wave=sin(clock*3.5-VERTEX.x*1.4+UV.y*4.2);
	float force=ripple.z*exp(-length(delta)*.16);
	VERTEX.x+=UV.y*((.18+gust*.54)*wave+.21*gust+force*sign(delta.x));
	VERTEX.z+=UV.y*(.125+gust*.24)*cos(clock*2.28+UV.y*8.);
}
void fragment(){
	vec2 p=(UV-.5)*vec2(1.,3.);
	p.y+=.16;
	vec3 silk=vec3(.018,.064,.202);
	float emblem=step(abs(length(p)-.292),.024);
	emblem=max(emblem,step(abs(p.x)+abs(p.y)*.53,.113));
	emblem=max(emblem,step(abs(abs(p.x)-.425),.012));
	emblem=max(emblem,step(abs(abs(UV.y-.5)-.462),.008));
	vec3 gold=vec3(1.,.685,.209);
	ALBEDO=mix(silk,gold,emblem)*(.84+.17*sin(UV.x*22.));
	EMISSION=ALBEDO*.21;
}
