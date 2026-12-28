shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never;
uniform vec4 soles=vec4(.16,-.16,0.,1.);
uniform float opacity=1.;
uniform bool tip=false;
uniform sampler2D brush : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
// x 为普通金圈、标记朱圈或无圈，y 为给状态图标让位的窄圈。
uniform vec2 ring=vec2(0.);
varying vec2 ground;
varying vec2 stroke;
void vertex(){
	stroke=VERTEX.xz/vec2(1.02,.49)+.5;
	if(ring.x!=0.){
		VERTEX.x*=1.21;
		VERTEX.z=VERTEX.z*mix(1.96,1.17,ring.y)+mix(.035,-.09,ring.y);
	}
	ground=VERTEX.xz;
}
float occlusion(vec2 p,float x){
	vec2 foot=(p-vec2(x,.0))*vec2(7.8,15.7);
	return 1.-smoothstep(.16,1.,dot(foot,foot));
}
void fragment(){
	vec2 p=ground;
	float airborne=smoothstep(.001,.12,soles.z);
	float cast=1.-smoothstep(.035,1.,length(p*vec2(2.23,5.45)));
	float dark=soles.w<0.?.0:max(occlusion(p,soles.x)*soles.w,occlusion(p,soles.y));
	vec3 shadow=vec3(.029,.027,.079);
	float alpha=cast*mix(.405,.236,airborne)+.56*dark*(1.-airborne);
	if(ring.x!=0.){
		vec2 uv=(vec2(122.,216.)+stroke*vec2(122.,44.))/vec2(400.,352.);
		vec4 ink=texture(brush,uv,-.23);
		if(ring.x<0.)ink.rgb*=vec3(1.,.475,.345);
		// 近鞋底的笔锋被投影压暗，人物自身由深度测试遮挡。
		float paint=ink.a*.97*(1.-alpha);
		shadow=(shadow*alpha+ink.rgb*paint)/max(.0001,alpha+paint);
		alpha+=paint;
	}
	if(tip){
		float d=length(p);
		shadow=mix(vec3(.018,.028,.055),vec3(.36,1.,.83),1.-smoothstep(.03,.36,d));
		alpha=(1.-smoothstep(.08,.89,d))*.81;
	}
	ALBEDO=shadow;
	ALPHA=opacity*alpha;
}
