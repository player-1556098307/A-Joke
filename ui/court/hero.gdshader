shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
uniform sampler2D sheet : source_color, filter_linear_mipmap;
uniform vec4 cell=vec4(0.,0.,.25,.5);
uniform float face=1.;
// 不透明度、曝光、夜色、受击闪白。
uniform vec4 levels=vec4(1.,1.,0.,0.);
uniform float radiance=0.;
uniform float phase=0.;
uniform vec2 blink=vec2(0.);
uniform bool fire=false;
uniform bool medallion=false;
void vertex(){
	// 姿势和权重始终以朝右的绑定空间求解，连同网格镜像。
	VERTEX.x*=face;
}
void fragment() {
	vec2 local=UV;
	vec2 at=cell.xy+mix(vec2(.005),vec2(.995),local)*cell.zw;
	vec4 ink=texture(sheet,at);
	// 眨眼只替换同一张原画中的头部，保留站姿的手臂和脚跟。
	if(blink.y>0. && !medallion) {
		vec4 body=texture(sheet,at-vec2(cell.x,0.));
		vec4 head=texture(sheet,at-vec2(blink.x*cell.z,0.));
		ink=mix(head,body,smoothstep(blink.y-.025,blink.y+.025,UV.y));
	}
	if(medallion){
		vec2 d=local-.5;
		float r=length(d);
		vec3 gold=mix(vec3(.88,.34,.09),vec3(1.,.85,.48),.5+.5*cos(atan(d.y,d.x)*3.+phase*1.7));
		if(r>.413) ink=vec4(.03,.027,.09,1.);
		if(abs(r-.432)<.013 || (abs(r-.474)<.009 && abs(d.x*d.y)>.022)) ink=vec4(gold,1.);
		if(r>.46 && abs(d.x*d.y)<.022)ink.a=0.;
		float star=abs(max(abs(d.x),abs(d.y))-.453)+1.6*min(abs(d.x),abs(d.y));
		if(r>.49)ink.a=0.;
		if(star<.046)ink=vec4(gold,1.);
	}
	float reveal=UV.y-levels.x;
	ALPHA=ink.a*step(reveal,0.);
	ALPHA_SCISSOR_THRESHOLD=.5;
	ALBEDO=ink.rgb*.59;
	EMISSION=ink.rgb*(.79-levels.z*.13)+vec3(1.,.89,.4)*levels.w+vec3(.04,.49,1.)*radiance*pow(local.x,3.)*.72;
	if(levels.x<1. && reveal>-.1) EMISSION+=vec3(1.,.79,.13);
	if(fire) EMISSION+=vec3(1.,.13,.024)*(.13+.34*pow(abs(2.*local.x-1.),2.)+.07*sin(phase*9.4));
	ALBEDO*=levels.y;
	EMISSION*=levels.y;
	ROUGHNESS=.94;
}
