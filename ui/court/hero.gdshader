shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
uniform sampler2D sheet : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 cell=vec4(0.,0.,.25,.5);
uniform float face=1.;
// 不透明度、曝光、夜色、受击闪白。
uniform vec4 levels=vec4(1.,1.,0.,0.);
uniform float radiance=0.;
uniform vec4 source=vec4(0.);
uniform vec4 light_tint : source_color=vec4(1.);
uniform float phase=0.;
uniform vec2 blink=vec2(0.);
uniform float crest=0.;
uniform float shield_lift=0.;
uniform float edge_bias=0.;
uniform bool fire=false;
uniform bool medallion=false;
void vertex(){
	// 跪姿左膝和拳面承重，盾面保留厚度，抬高低于支点的金属尖端。
	VERTEX.y+=shield_lift*smoothstep(.606,.731,UV.x)*smoothstep(.53,.73,UV.y);
	// 姿势和权重始终以朝右的绑定空间求解，连同网格镜像。
	VERTEX.x*=face;
	NORMAL.x*=face;
}
void fragment() {
	vec2 local=UV;
	vec2 at=cell.xy+mix(vec2(.005),vec2(.995),local)*cell.zw;
	vec2 key=mix(vec2(-.37,.8),source.xy,smoothstep(.0,.29,source.w));
	vec2 delta=key*vec2(face,-1.)*cell.zw*clamp(1.45*fwidth(local),vec2(.007),vec2(.02));
	vec4 ink;
	float edge;
	// 眨眼只替换头部。轮廓也按两格分别采样，避免跨格求导在衣领上产生亮线。
	if(blink.y>0. && !medallion) {
		vec2 body=at-vec2(cell.x,0.);
		vec2 eye=clamp(at-vec2(blink.x*cell.z,0.),cell.xy+.005*cell.zw,cell.xy+.995*cell.zw);
		float collar=smoothstep(blink.y-.025,blink.y+.025,UV.y);
		if(crest>0.)collar=max(collar,1.-smoothstep(crest-.035,crest+.035,UV.y));
		ink=mix(texture(sheet,eye,-.24),texture(sheet,body,-.24),collar);
		edge=1.-mix(texture(sheet,eye+delta,-.24).a,texture(sheet,body+delta,-.24).a,collar);
	} else {
		ink=texture(sheet,at,-.24);
		edge=medallion?0.:1.-texture(sheet,at+delta,-.24).a;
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
	if(levels.x<1.){
		vec2 chip=floor(UV*vec2(89.,72.));
		float grain=fract(52.982*fract(dot(chip,vec2(.06711,.00584))));
		reveal+=(grain-.5)*.121*sin(levels.x*3.14159);
	}
	ALPHA=ink.a*step(reveal,0.);
	ALPHA_SCISSOR_THRESHOLD=.5;
	// 保留原画明暗，只让面向主光的轮廓和转折面接住技能色。
	// 镜像会反转三角形绕序。场景光与手绘受光都要使用面向镜头的同一组法线。
	vec3 n=normalize(NORMAL)*sign(NORMAL.z);
	NORMAL=n;
	float top=smoothstep(.12,.23,dot(n.xy,vec2(-.36,.92)));
	float wrap=smoothstep(-.13,.32,dot(n,source.xyz));
	float side=smoothstep(-.12,.23,dot((local-.5)*vec2(face,-1.),source.xy));
	vec3 headroom=1.-ink.rgb*.79;
	ALBEDO=ink.rgb*.41;
	EMISSION=ink.rgb*(.813-.115*levels.z+.047*top);
	EMISSION+=headroom*mix(vec3(1.,.82,.56),vec3(.59,.74,1.),levels.z)*edge*.19;
	// 深色石像和魔甲借冷天光提亮受光侧，白衣在浅石板前保住墨线。
	EMISSION+=edge*(max(edge_bias,0.)*vec3(.57,.86,1.)+min(edge_bias,0.)*EMISSION);
	EMISSION+=headroom*light_tint.rgb*source.w*(.16*wrap+(.18+.072*radiance)*side+.51*edge);
	EMISSION+=headroom*vec3(1.,.87,.48)*min(.5,levels.w);
	if(levels.x<1. && reveal>-.046) EMISSION+=vec3(1.,.67,.13)*(1.+reveal/.046);
	if(fire) {
		float heat=smoothstep(.21,.55,ink.r-ink.b)+edge*.7;
		EMISSION+=vec3(1.,.17,.026)*(.072+heat*(.23+.06*sin(phase*9.4-UV.y*11.)));
	}
	ALBEDO*=levels.y;
	EMISSION*=levels.y;
	ROUGHNESS=.94;
}
