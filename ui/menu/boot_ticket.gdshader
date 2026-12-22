shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

uniform float progress : hint_range(0,1);
uniform vec3 ticket_pose = vec3(0.0, 0.0, 1.0);
uniform sampler2D clouds : source_color, filter_linear_mipmap, repeat_disable;

// 换算到未倾斜的票面坐标，打孔线位于中心两侧 248 个单位。
void fragment() {
	vec2 page = vec2(960.0,540.0);
	vec2 d = (UV - .5) * page;
	mat2 to_paper = mat2(vec2(.9945219, .1045285), vec2(-.1045285, .9945219));
	// 票底先换成原云海，外围日轮和斜带稍后隐去，避免收票时露出重影。
	vec2 margin = max(abs(to_paper*d)-vec2(331.0,122.0),vec2(0.0));
	float clear = .13 + .24*smoothstep(0.0,70.0,length(margin));
	vec3 day = mix(texture(TEXTURE,UV).rgb,texture(clouds,UV).rgb,smoothstep(.03,clear,progress));
	float t = clamp((progress-.03)/.67,0.0,1.0);
	float sky = 1.0 - mix(t,smoothstep(0.0,1.0,t),.25);
	vec2 q = to_paper * ((d-ticket_pose.xy)/ticket_pose.z);
	bool stub = abs(q.x)>248.0;
	float split = smoothstep(.13,.49,progress);
	if (stub) q.x -= sign(q.x)*split*64.0;
	vec2 corner = abs(q) - vec2(327.0,111.0);
	float edge = max(max(corner.x,corner.y),17.0-length(corner));
	edge = max(edge,17.0-length(abs(q)-vec2(327.0,0.0)));
	edge = max(edge,10.0-length(abs(q)-vec2(248.0,111.0)));
	float ticket = 1.0 - smoothstep(1.0,2.0,edge);
	if (stub && split>0.0) {
		ticket *= smoothstep(247.5,248.5,abs(q.x)) * (1.0-smoothstep(.17,.49,progress));
	}
	ticket *= 1.0-smoothstep(.73,1.0,progress);
	sky *= 1.0-ticket;
	vec3 paper = texture(TEXTURE, (transpose(to_paper)*q)/page+.5).rgb;
	COLOR = vec4(paper*ticket+day*sky, ticket+sky);
}
