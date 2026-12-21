shader_type canvas_item;
render_mode unshaded;

uniform float progress : hint_range(0,1);

// 换算到未倾斜的票面坐标，打孔线位于中心两侧 248 个单位。
void fragment() {
	vec2 page = vec2(960.0,540.0);
	vec2 d = (UV - .5) * page;
	mat2 to_paper = mat2(vec2(.9945219, .1045285), vec2(-.1045285, .9945219));
	vec2 q = to_paper * d;
	float side = abs(q.x);
	float split = smoothstep(.35,.72,progress);
	float mask = 1.0;
	if (side > 248.0 && split>0.0) {
		q.x -= sign(q.x)*split*114.0;
		mask = smoothstep(247.5,248.5,abs(q.x)) * (1.0 - split);
	}
	vec2 corner = abs(q) - vec2(327.0,111.0);
	float edge = max(max(corner.x,corner.y),17.0-length(corner));
	edge = max(edge,17.0-length(abs(q)-vec2(327.0,0.0)));
	edge = max(edge,10.0-length(abs(q)-vec2(248.0,111.0)));
	float ticket = 1.0 - smoothstep(-.7,1.0,edge);
	// 天空沿票面斜轴揭开，避免两套背景全屏叠色。
	float cut = mix(376.0,-376.0,smoothstep(.01,.35,progress));
	float sky = 1.0 - smoothstep(cut-30.0,cut+30.0,q.y);
	mask *= max(sky,ticket) * (1.0 - smoothstep(.78,1.0,progress));
	vec4 printed = texture(TEXTURE, (transpose(to_paper) * q) / page + .5);
	COLOR = vec4(printed.rgb,printed.a*mask);
}
