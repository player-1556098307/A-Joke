shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

// 每个实例携带 2×2 图集的图格、相对接触时刻、透明度和笔触相位。
uniform sampler2D spirits : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D rites : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D accents : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D techniques : source_color, filter_linear_mipmap, repeat_disable;
varying vec4 stamp;

void vertex(){
	stamp=INSTANCE_CUSTOM;
	int id=int(stamp.x*16.+.5);
	float age=stamp.y-.5;
	float wave=stamp.w*6.28+age*17.;
	if(id<4){
		// 鬃毛和末端火舌随风掀起。眉眼和吻部保持原比例。
		float tail=1.-smoothstep(.06,.63,UV.x);
		VERTEX.y+=.057*tail*sin(wave+UV.x*6.+UV.y*4.);
		VERTEX.z+=.085*(1.-tail)-.07*tail*cos(wave+UV.y*5.);
	}else if(id==5){
		// 翅根是铰链，左右两半各自在三维空间内合拢和舒展。
		float side=UV.x-.5;
		float angle=.41+.36*sin(wave+1.18*UV.y);
		VERTEX.x=side*cos(angle);
		VERTEX.z=abs(side)*sin(angle);
	}else if(id==4){
		VERTEX.z+=.053*sin(PI*UV.x);
	}else if(id==7){
		float extension=smoothstep(.14,.28,abs(UV.x-.5))*(1.-smoothstep(.55,.71,UV.y));
		VERTEX.y+=.093*extension*sin(12.*age+.24);
		VERTEX.z+=.13*extension;
	}else if(id==8){
		float rise=1.-smoothstep(.0,.91,UV.y);
		VERTEX.x+=.084*rise*sin(wave*1.47+UV.y*8.);
		VERTEX.y+=.053*rise*cos(wave*1.2+UV.x*6.);
		VERTEX.z+=.12*rise*sin(wave+UV.x*4.);
	}else if(id==9){
		float lift=smoothstep(.0,.24,age)*(1.-UV.y);
		VERTEX.y+=.17*lift;
		VERTEX.x+=.13*lift*sin(wave+UV.y*4.);
	}else if(id==11){
		VERTEX.z+=sin(PI*UV.y)*.31;
	}else if(id==13){
		VERTEX.z+=.062*sin(wave+UV.y*5.)*abs(UV.x-.5);
	}else if(id==14){
		VERTEX.z+=.17*sin(PI*UV.y);
	}
}

void fragment(){
	int id=int(stamp.x*16.+.5);
	float age=stamp.y-.5;
	float incoming=smoothstep(-.37,-.1,age);
	float decay=smoothstep(.087,.43,age);
	vec2 quadrant=vec2(float(id%2),float((id%4)/2));
	vec2 local=UV;
	float roll=sin(18.*UV.y+12.*age)+.46*cos(31.*UV.x-24.*age);
	if(id<4)local.y+=roll*.011*(1.-smoothstep(.16,.55,UV.x));
	if(id==8)local.x+=roll*.019*(1.-UV.y);
	vec2 uv=(clamp(local,vec2(.006),vec2(.994))+quadrant)*.5;
	vec4 pigment;
	if(id<4)pigment=texture(spirits,uv);
	else if(id<8)pigment=texture(rites,uv);
	else if(id<12)pigment=texture(accents,uv);
	else pigment=texture(techniques,uv);
	vec2 pad=min(local,1.-local);
	float trim=smoothstep(.005,.031,min(pad.x,pad.y));
	if(id==7 && stamp.w>.5)trim*=1.-smoothstep(.16,.35,abs(UV.x-.5));
	if(id==13){
		float seam=.5+.014*sin(local.y*37.);
		trim*=stamp.w>.5?step(seam,local.x):1.-step(seam,local.x);
	}
	float field=(id<4 || id>=9)?UV.x:1.-UV.y;
	if(id==5)field=1.-abs(UV.x*2.-1.);
	if(id==13)field=.84;
	if(id==15)field=1.-UV.y;
	float grain=sin(UV.y*66.+UV.x*9.+stamp.w*5.);
	float noise=roll*.078+grain*.044+.027*sin(UV.y*157.-UV.x*28.);
	float border=field+noise+.14-(1.-incoming+decay)*1.34;
	float spark=1.-smoothstep(.025,.14,abs(border));
	float flash=1.-smoothstep(.012,.084,abs(age));
	vec3 shine=mix(COLOR.rgb,vec3(1.),.31);
	if(id<4){
		vec2 eye=vec2(.78,id==0?.602:.50);
		float focus=1.-smoothstep(.014,.081,distance(local,eye));
		pigment.rgb+=shine*focus*(.23+.33*flash);
		if(id==2 && stamp.w>.7)pigment.rgb=mix(pigment.rgb*vec3(1.,1.39,.78),shine,.19);
	}
	if(id==10 || id==11){
		float light=dot(pigment.rgb,vec3(.27,.59,.14));
		pigment.rgb=mix(pigment.rgb,COLOR.rgb*light,.41);
	}
	if(id==14){
		vec2 rim=vec2(.0045,0.);
		float outline=max(texture(techniques,uv+rim.xy).a,texture(techniques,uv-rim.xy).a);
		outline=max(outline,max(texture(techniques,uv+rim.yx).a,texture(techniques,uv-rim.yx).a));
		pigment.rgb=mix(vec3(.15,.054,.013),pigment.rgb,smoothstep(.14,.62,pigment.a));
		pigment.a=max(pigment.a,outline*.78);
	}
	ALBEDO=mix(pigment.rgb,shine,.68*spark+.17*flash);
	ALPHA=pigment.a*trim*stamp.z*smoothstep(-.037,.035,border);
}
