shader_type canvas_item;
render_mode unshaded;

// 战场视口中的实际落点。时钟过零时击中，墨迹向画幅外沿散开。
uniform vec2 contact=vec2(.5);
uniform vec3 face=vec3(-1.,-1.,.1);
uniform float phase=-.38;
uniform vec3 accent:source_color=vec3(.98,.57,.19);
uniform float sign_x=1.;
uniform float aspect=1.78;
const vec3 ink=vec3(.028,.047,.113);
const vec3 paper=vec3(1.,.951,.793);

float grain(vec2 p) {
	vec3 z=fract(p.xyx*vec3(.1031,.103,.0973));
	z+=dot(z,z.yzx+33.33);
	return fract((z.x+z.y)*z.z);
}

void fragment(){
	float hold=smoothstep(-.035,.012,phase)*(1.-smoothstep(.105,.28,phase));
	float framing=smoothstep(-.36,-.08,phase);
	float title=smoothstep(.25,.48,phase);
	vec2 delta=(UV-contact)*vec2(aspect,1.);
	vec2 local=(UV-face.xy)*vec2(aspect,1.)/max(.01,face.z);
	float portrait=1.-smoothstep(.19,.43,length(local));
	local.y-=clamp(local.y,.0,.49);
	float body=1.-smoothstep(.19,.48,length(local));
	float preserve=max(portrait,.76*body)*(1.-smoothstep(.18,.29,phase));
	hold*=1.-.94*preserve;
	float radius=max(length(delta),.001);
	float stroke=grain(vec2(floor(atan(delta.y,delta.x)*79.),5.));
	float streak=pow(stroke,5.)*smoothstep(.18,.75,radius)*(1.-preserve);
	float blink=smoothstep(-.04,.0,phase)*(1.-smoothstep(.0,.08,phase));
	vec2 offset=(UV-contact)*(.004+.008*blink)*hold;
	vec3 rgb=texture(TEXTURE,UV).rgb;
	if(hold>.0){
		rgb.r=texture(TEXTURE,clamp(UV+offset,vec2(.0),vec2(1.))).r;
		rgb.b=texture(TEXTURE,clamp(UV-offset,vec2(.0),vec2(1.))).b;
		float lum=dot(rgb,vec3(.24,.67,.09));
		float dot_screen=length(fract((UV.x*vec2(aspect,aspect)+UV.y*vec2(-1.,1.))*69.)-.5);
		float shade=smoothstep(.225,.292,lum+.072*(dot_screen-.32));
		vec3 poster=mix(ink,mix(accent,paper,smoothstep(.40,.78,lum)),shade);
		rgb=mix(rgb,poster,hold*.48);
		rgb+=blink*(1.-smoothstep(.035,.32,radius))*vec3(.13,.10,.06);
	}
	float vignette=smoothstep(.29,.72,length(UV-.5));
	rgb=mix(rgb,ink,(.46*vignette+.105*framing+.24*hold*smoothstep(.18,.82,radius))*framing*(1.-preserve*.86));
	rgb+=streak*max(hold,.16*framing)*(paper*.18+accent*.16);
	float u=sign_x*(UV.x-.5);
	float rag=grain(floor(UV*vec2(aspect*182.,330.)));
	float edge=UV.y-.46+u*.48+rag*.03;
	float panel=smoothstep(.05,.39,edge+u*.83);
	rgb=mix(rgb,ink,title*panel*.85);
	rgb+=accent*title*panel*(.048+.055*rag);
	float sweep=1.-smoothstep(.02,.11,abs(phase-.343-u*.09+UV.y*.021));
	rgb=mix(rgb,mix(ink,accent*.64,.22*rag),sweep*.97);
	float bar=abs(UV.y-.5)+u*(UV.y>.5?-.016:.016);
	float border=smoothstep(.406,.409,bar+.002*rag);
	rgb=mix(rgb,ink,border*framing);
	rgb+=accent*framing*.68*(1.-smoothstep(.0005,.0025,abs(bar-.409)));
	COLOR=vec4(mix(rgb,ink,smoothstep(1.72,2.04,phase)),1.);
}
