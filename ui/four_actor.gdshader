shader_type canvas_item;
render_mode unshaded;

#include "res://ui/four_light.gdshaderinc"
uniform vec3 sun;
uniform vec3 key_color;
uniform vec3 feet;
uniform vec2 extent;
uniform vec2 sprite_origin;
uniform float facing = 1.;

// 取当前帧内的透明轮廓和明度变化近似表面朝向；采样不能跨到相邻姿势。
vec2 atlas_uv(vec2 st) {
	return sprite_origin+clamp(st,vec2(.008),vec2(.992))*vec2(.25,.5);
}

float relief(vec4 pixel) {
	return pixel.a*(.82+.18*dot(pixel.rgb,vec3(.23,.68,.09)));
}

void fragment() {
	if(COLOR.a>.01){
		vec2 p=(UV-sprite_origin)*vec2(4.,2.);
		vec2 d=vec2(.044,0.);
		float x=relief(textureLod(TEXTURE,atlas_uv(p-d),3.3))-relief(textureLod(TEXTURE,atlas_uv(p+d),3.3));
		float y=relief(textureLod(TEXTURE,atlas_uv(p+d.yx),3.3))-relief(textureLod(TEXTURE,atlas_uv(p-d.yx),3.3));
		vec3 n=normalize(vec3(facing*(1.35*x+1.62*(p.x-.5)),1.1*y+.62*(.49-p.y),.56));
		float rim=pow(1.-max(0.,n.z),1.9)*max(dot(n,sun)+.2,0.);
		vec3 c=COLOR.rgb*COLOR.rgb;
		c *= vec3(.84,.86,.91)+key_color*(.18+.55*max(0.,dot(n,sun)));
		c += key_color*(.23*rim);
		vec3 point=feet+vec3(facing*(p.x-.5),extent.y-p.y,0.)*extent.x;
		COLOR.rgb=sqrt(receive(c,point,n,14.));
	}
}
