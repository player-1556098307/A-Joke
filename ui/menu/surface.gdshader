shader_type canvas_item;
render_mode unshaded;

// 同一个波峰决定水面反光与水下折射的起点。
uniform float phase;
uniform bool storm = false;
varying vec4 tint;
void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 p = UV;
	float t = phase;
	if (storm) {
		vec2 d = p - vec2(.525, .516);
		float edge = smoothstep(.055, .22, abs(d.x)) * smoothstep(.26, .53, p.y);
		float gust = sin(d.x * 14.0 + p.y * 9.0 - t * .63);
		float curl = sin(p.y * 22.0 + gust * 1.4 + t * .46);
		vec2 wind = vec2(.031 * gust + .012 * curl, .021 * curl - .013 * gust);
		vec4 sky = texture(TEXTURE, clamp(p + edge * wind, vec2(.002), vec2(.998)));
		sky.rgb *= vec3(1.0 + .16 * gust, 1.0 + .12 * curl, 1.0 - .07 * gust);
		sky.rgb += vec3(.085,.013,.026) * edge * (1.0 + curl);
		COLOR = sky * tint;
	} else {
		float x = p.x + (p.x - .48) * .05 * sin(t * .63);
		float swell = sin(x * 22.0 + t * 1.32) + .52 * sin(x * 45.0 - t * 1.04);
		float ripple = sin(71.0 * x + 5.0 * swell + t * 1.72);
		float surface = 1.0 - smoothstep(.04, .19, p.y);
		vec2 refracted = vec2(x + .011 * swell + .005 * ripple * surface,
			p.y + (.014 * swell + .006 * ripple) * surface);
		vec4 rays = texture(TEXTURE, clamp(refracted,vec2(.001),vec2(.999)));
		float source_x = .48 + (x - .48) / (1.0 + p.y * 1.35);
		float shafts = sin(59.0 * source_x + t * .61 + .83 * sin(23.0 * source_x - t));
		float streak = pow(max(0.0, shafts), 6.0) * (1.0 - p.y);
		rays.a = clamp(rays.a * (.84 + .27 * shafts) + .15 * streak + .095 * surface * (1.0 + ripple),0.0,1.0);
		rays.rgb = mix(rays.rgb,vec3(.72,1.0,.9),.6);
		COLOR = rays * tint;
	}
}
