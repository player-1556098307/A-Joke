shader_type spatial;
render_mode unshaded;

uniform float life;
uniform int shape;
const int FIELD=20;
const int CRYSTAL=30;
const int BELL=37;
varying vec3 local;

void vertex(){
	local=VERTEX;
	if(shape==FIELD){
		float delay=.027*local.z;
		float rise=smoothstep(.0,.21,life-delay);
		VERTEX.y-=(1.-rise)*2.16;
	}
}

void fragment(){
	float value=dot(normalize(NORMAL),normalize(vec3(-.42,.71,.59)));
	float light=.54+.26*step(.08,value)+.26*step(.61,value);
	float edge=1.-smoothstep(.0,.19,abs(dot(normalize(NORMAL),VIEW)));
	float glint=1.-smoothstep(.026,.085,abs(local.y+.28*local.x+1.-abs(life)*5.6));
	vec3 color=COLOR.rgb*light;
	color+=vec3(.97,.79,.22)*(.27*edge+.41*glint);
	if(shape==BELL){
		float band=abs(local.y-.455);
		if(band<.195){
			// 钟腰的菱花和交错的金属凹槽。
			float angle=atan(local.z,local.x+.0001);
			float box=abs(fract(angle*4./PI+.5)-.5)+band*2.21;
			float line=1.-smoothstep(.029,.054,abs(box-.39));
			color=mix(color,vec3(.22,.063,.017),1.-smoothstep(.31,.38,box));
			color=mix(color,vec3(1.,.73,.26)*light,max(line,1.-smoothstep(.14,.19,box)));
		}
		color+=vec3(.31,.19,.062)*pow(max(.0,value),11.);
	}else if(shape==CRYSTAL){
		float a=atan(local.z,local.x+.0001);
		float facet=abs(fract(a*3./PI+.5)-.5);
		float halo=smoothstep(.28,.33,length(local.xz));
		float flash=1.-smoothstep(.018,.109,abs(local.y+.46*facet-.17));
		vec3 glass=mix(color,vec3(.19,.026,.48),.27+.41*facet);
		glass+=vec3(.49,.28,.53)*flash+vec3(.36,.15,.38)*smoothstep(.43,.499,facet);
		color=mix(glass,vec3(1.,.88,.56),halo);
	}else{
		color+=vec3(.26,.36,.45)*pow(max(.0,value),9.);
	}
	if(life>.49){
		// 斜向烧蚀的单一金边，避免规则网格噪声在镜头拉近时暴露。
		float drift=sin(23.*local.x+17.*local.y+4.*life)+.47*cos(local.y*41.-local.x*28.);
		float boundary=.31*local.y+.29+.12*local.x+.054*drift-2.63*(life-.49);
		if(boundary<0.)discard;
		color+=vec3(.93,.65,.16)*(1.-smoothstep(.006,.051,boundary));
	}
	ALBEDO=color;
}
