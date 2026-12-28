shader_type canvas_item;
render_mode unshaded;

// 只采样战场自身的视口，名牌、出拳和倒计时在镜头调色后绘制。
uniform vec4 source; // 投影中心、半径（按屏高）、光强
uniform vec3 tint : source_color;
uniform vec4 beat; // 蓄势、距接触秒数、冲击强度、折射类别
uniform float aspect;

float hash(float i) {
	return fract(52.982*fract(i*.06711+.00583));
}

void fragment(){
	vec2 ratio=vec2(aspect,1.);
	vec2 v=(UV-source.xy)*ratio;
	float r=max(.001,length(v));
	float size=max(.012,source.z);
	float d=r/size;
	float windup=beat.x;
	float t=beat.y;
	float snap=beat.z*(1.-smoothstep(.012,.092,t))*step(0.,t);
	float drive=windup*smoothstep(-.236,-.112,t)*(1.-smoothstep(-.015,.105,t));
	float after=step(0.,t)*(1.-smoothstep(.05,.36,t));
	vec2 uv=UV;
	if(beat.w>.5 && d<1.65){
		float envelope=source.w*(1.-smoothstep(.52,1.65,d))*smoothstep(.18,.72,d);
		if(beat.w<1.5){
			// 热气上升，折射限于火冠的上半部。
			float plume=smoothstep(-.4,.22,-v.y/size);
			uv.x+=sin(v.y*99.+t*23.+sin(v.x*76.+t*15.))*envelope*plume*.0022/aspect;
		}else if(beat.w<2.5){
			float shell=1.-smoothstep(.0,.19,abs(d-.73-.55*clamp(t*4.,0.,1.)));
			uv+=v/ratio/r*shell*envelope*.0037;
		}else{
			float band=hash(floor((v.y+v.x*.32)*44.+t*14.));
			uv.x+=step(.72,band)*(band-.84)*.036*envelope/aspect;
		}
	}
	vec3 rgb=texture(TEXTURE,clamp(uv,vec2(.0005),vec2(.9995))).rgb;
	float falloff=smoothstep(.13,.78,length((UV-vec2(.5,.46))*vec2(aspect*.66,1.)));
	float edge=smoothstep(.14,.62,r);
	float luma=dot(rgb,vec3(.22,.67,.11));
	// 蓝紫暗部与暖色亮部，保留浅衣纹理。
	rgb=mix(rgb,rgb*vec3(.89,.93,1.02)+vec3(.015,.017,.058)*(1.-luma),windup);
	rgb*=1.-windup*(.38*falloff+.11*edge);
	float wrap=(1.-smoothstep(.02,1.6,d))*source.w;
	rgb+=(1.-rgb)*tint*wrap*(.11+.13*after);
	if(snap>0. || drive>.0){
		float a=atan(v.y,v.x+.00001);
		float cell=a*87.;
		float seed=hash(floor(cell));
		float brush=(1.-smoothstep(.0,.18,abs(fract(cell)-.5)))*smoothstep(.68,.98,seed);
		float ink=brush*smoothstep(.18+.24*hash(floor(cell)+3.),.79,r);
		rgb=mix(rgb,mix(vec3(.02,.038,.113),vec3(.99,.958,.847),step(.84,seed)),ink*(.7*drive+.7*snap));
		if(snap>0.){
			float grain=smoothstep(.32,.54,length(fract(UV*ratio*132.)-.5));
			float level=luma+.045*(grain-.5);
			vec3 light=mix(tint,vec3(1.,.975,.87),smoothstep(.44,.83,level));
			vec3 cel=mix(vec3(.023,.035,.094),light,smoothstep(.202,.29,level));
			rgb=mix(rgb,cel,snap*(.31+.23*edge));
		}
	}
	COLOR=vec4(rgb,1.);
}
