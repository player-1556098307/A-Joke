shader_type canvas_item;
render_mode unshaded;

uniform bool header = false;
uniform vec2 canvas = vec2(960.,540.);
uniform sampler2D world : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D whale : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 accent : source_color;
uniform vec4 pigment : source_color;
uniform int scene_id;
uniform float expanded;

float band(float x, float start, float end, float aa) {
	return smoothstep(start-aa,start+aa,x) - smoothstep(end-aa,end+aa,x);
}

// 鱼身与尾鳍在水面两侧套用深浅两种印色。
float fish(vec2 p, float size, float aa) {
	vec2 v = p/size;
	float d = length(v*vec2(1.,2.65))-1.;
	float fin = max(v.x+.71+abs(v.y)*1.18,-1.48-v.x-abs(v.y)*.32);
	return 1.-smoothstep(-aa,aa,min(d,fin)*size);
}

// 局部压暗文字下方，中央留给人物和主题原色。
void fragment() {
	float x = UV.x + .035 * (UV.y - .5);
	float left = .71 * (1. - smoothstep(.28, .429, x));
	float right = .84 * smoothstep(.53, .69, x);
	float foot = .85 * smoothstep(.74, 1., UV.y);
	float top = header ? .72 * (1. - smoothstep(.065, .17, UV.y)) : 0.;
	COLOR.a *= 1. - (1. - max(left, right)) * (1. - foot) * (1. - top);

	// 展开立绘时，套印圆窗随人物向右移，让出左上方的主题主景。
	float radius = min(canvas.x*(.116+.017*expanded),canvas.y*(header ? .19 : .218));
	vec2 center = canvas*vec2(.493,header ? .453 : .466)+vec2(67.,-8.)*expanded;
	vec2 p = (UV*canvas-center)/radius;
	if (abs(p.x)<1.18 && abs(p.y)<1.2) {
		float aa = .65/radius;
		vec2 q = vec2(dot(p,vec2(.936,-.352)),dot(p,vec2(.352,.936)));
		float join = q.y-.40;
		// 水面让出波口，倒悬的云城沿透视梯级裁开。
		if (scene_id==1) join += .048*sin(q.x*9.)-.07*(1.-smoothstep(.1,.72,abs(p.x)));
		if (scene_id==3) join = p.y-.43+floor(p.x*4.)*.16;
		float lower = step(0.,join);
		float r = length(q+vec2(.076,-.018)*lower);
		float edge = 1.-lower*.078;
		float disk = 1. - smoothstep(edge-aa,edge+aa,r);
		disk *= smoothstep(.024-aa,.024+aa,abs(join));
		vec2 uv = vec2(.5+q.x*.3,.52-q.y*.455);
		// 窗内塔尖朝下，与背景中上升的高塔相对。
		if (scene_id==2) uv = vec2(.525+.34*(p.x-.72),.86-p.y*.92);
		vec3 reflection = texture(world,uv).rgb;
		vec3 print_ink = pigment.rgb;
		vec3 light = accent.rgb;
		vec3 paper = vec3(1.,.941,.795);
		// 双层油墨用近似色，避免互补色在光晕里混成灰色。
		if (scene_id==0) {
			print_ink = mix(print_ink,vec3(.32,.66,.97),reflection.r);
		} else if (scene_id==1) {
			print_ink = mix(vec3(1.,.624,.31),vec3(.94,.258,.187),clamp(q.y+1.,0.,1.));
			reflection = mix(reflection,light,.18);
		} else if (scene_id==2) {
			float ray = smoothstep(-.04,.04,cos(atan(q.y,q.x)*15.));
			print_ink = mix(vec3(.92,.212,.145),vec3(1.,.58,.25),ray*.82);
		} else {
			print_ink = mix(print_ink,vec3(.98,.51,.64),reflection.g);
		}
		vec3 color = mix(print_ink,mix(reflection,pigment.rgb,.18),lower);
		vec2 cell = fract(q*radius/5.5)-.5;
		float halftone = 1.-smoothstep(.17,.32,length(cell));
		color = mix(color,paper,.31*halftone*smoothstep(.49,1.,abs(q.x)));
		// 套印偏差集中在圆窗边缘，斜切面在左右界面之前收笔。
		float trim = band(join,.023,.048,aa)*disk*smoothstep(.17,.47,abs(p.x));
		float rim = band(r,edge+.044,edge+.102,aa)*smoothstep(.06,.10,-q.x)*smoothstep(.07,.10,-join);
		float arc = band(r,edge+.04,edge+.052,aa)*smoothstep(.06,.1,q.x)*(1.-smoothstep(.24,.38,p.y));
		vec4 layer = vec4(color,.94*disk);
		layer = mix(layer,vec4(light,1.),max(trim,rim));
		layer = mix(layer,vec4(paper,.94),arc);
		if (scene_id==0) {
			vec2 image = (p-vec2(-.607,.755))*vec2(2.07,-5.30)+.5;
			float echo = texture(whale,clamp(image,0.,1.)).a;
			layer = mix(layer,vec4(paper,.87),echo);
		}
		if (scene_id==1) {
			float school = max(fish(p-vec2(-.442,-.799),.057,aa),fish(p-vec2(-.318,-.888),.045,aa));
			school = max(school,fish(p-vec2(-.29,-.811),.037,aa));
			layer = mix(layer,vec4(.08,.105,.21,.94),school);
		}
		COLOR = mix(COLOR,layer,smoothstep(.0,.5,layer.a));
	}
}
