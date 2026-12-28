shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform sampler2D peaks : source_color, filter_linear_mipmap;
uniform vec2 sun_uv=vec2(.43,.21);
uniform float warmth=0.;
uniform float night=0.;
uniform float clock=0.;
uniform float exposure=0.;
varying vec3 eye;
float hash(vec2 p){return fract(sin(dot(p,vec2(137.586,41.71)))*7315.197);}
void vertex(){
	eye=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz-CAMERA_POSITION_WORLD;
}
void fragment(){
	vec3 ray=normalize(eye);
	float azimuth=atan(ray.x,-ray.z);
	vec2 uv=vec2(.462+.514*atan(azimuth),.19-1.52*ray.y);
	uv=clamp(uv,vec2(.001),vec2(.999));
	vec3 day=texture(peaks,uv).rgb;
	float skyline=smoothstep(.03,.42,uv.y);
	// 低机位会看到原画上边界以外的天空。保留渐变，山峦向远处逐层收灰。
	float high=smoothstep(.11,.48,ray.y);
	day=mix(day*vec3(.965,.96,.978),vec3(.63,.76,.89),.064+.125*skyline);
	day=mix(day,vec3(.105,.184,.405),high*.71);
	vec3 dusk=mix(day*vec3(.46,.33,.68)+vec3(.19,.041,.036),day*vec3(.91,.62,.46)+vec3(.31,.108,.026),skyline);
	vec3 dark=day*vec3(.114,.15,.4)+vec3(.011,.017,.058);
	vec2 cell=uv*vec2(480.,140.);
	float star=hash(floor(cell));
	dark+=vec3(.63,.82,1.)*(1.-smoothstep(.01,.24,length(fract(cell)-.5)))*step(.918,star)*(.68+.32*sin(star*3100.+clock*1.5))*(1.-skyline);
	vec3 rgb=mix(mix(day,dusk,warmth),dark,night);
	vec2 rel=(uv-sun_uv)*vec2(3.02,1.);
	float dist=length(rel);
	vec3 light=mix(vec3(1.,.87,.56),vec3(1.,.49,.16),warmth);
	light=mix(light,vec3(.55,.73,1.),night);
	float haze=(.28+warmth*.25)*exp(-dist*4.)+.62*exp(-dist*16.);
	rgb+=light*max(vec3(0.),1.-rgb)*haze*(1.-night*.69);
	rgb=mix(rgb,mix(vec3(1.,.99,.85),vec3(.74,.92,1.),night),1.-smoothstep(.025,.029,dist));
	ALBEDO=rgb*(1.-.17*exposure);
}
