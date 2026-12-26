shader_type canvas_item;
render_mode unshaded;

#include "res://ui/four_light.gdshaderinc"
uniform float aspect = 1.77778;
uniform sampler2D arrival : source_color, filter_linear_mipmap;
uniform float progress : hint_range(0.0, 1.0);
uniform bool reverse;

void fragment() {
	// 对齐三幅画的地平线，横向超宽时多留一些天空。
	float ratio = TEXTURE_PIXEL_SIZE.y/TEXTURE_PIXEL_SIZE.x;
	vec2 uv = (UV-vec2(.5,.22))*min(vec2(1.),vec2(aspect/ratio,ratio/aspect))+vec2(.5,.22);
	vec3 c = texture(TEXTURE,uv).rgb;
	if(progress>0.){
		float x = reverse ? 1.-UV.x : UV.x;
		float d = x+UV.y*.21-mix(-.24,1.46,progress);
		c = mix(c,texture(arrival,uv).rgb,1.-smoothstep(-.21,.21,d));
		c += vec3(1.,.85,.53)*.09*(1.-smoothstep(0.,.11,abs(d)));
	}
	float value = dot(c,vec3(.23,.68,.09));
	vec3 n = normalize(vec3(-dFdx(value)*1.45,1.,dFdy(value)*1.45));
	if(dot(lamp_energy,lamp_energy)>0. && uv.y>.318){
		vec3 light = receive(c*c,floor_at(UV,aspect),n,22.);
		c = mix(c,sqrt(light),smoothstep(.318,.366,uv.y));
	}
	COLOR = vec4(c,1.);
}
