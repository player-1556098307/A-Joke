shader_type canvas_item;
render_mode unshaded;
uniform sampler2D arrival : source_color, filter_linear_mipmap;
uniform float progress : hint_range(0.0, 1.0);
uniform bool reverse;

void fragment() {
	// 两张地砖透视相同的场景沿一道斜光交替。角色和按键始终位于上层。
	float x = reverse ? 1.0 - UV.x : UV.x;
	float d = x + UV.y * 0.21 - mix(-0.24, 1.46, progress);
	float fade = 1.0 - smoothstep(-0.21, 0.21, d);
	vec3 before = texture(TEXTURE, UV).rgb;
	vec3 after = texture(arrival, UV).rgb;
	float gleam = 1.0 - smoothstep(0.0, 0.085, abs(d));
	float line = 1.0 - smoothstep(0.0, 0.004, abs(d-0.035));
	COLOR = vec4(mix(before, after, fade)+vec3(1.0,0.89,0.62)*(gleam*0.16+line*0.20), 1.0);
}
