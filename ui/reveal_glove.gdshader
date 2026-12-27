shader_type canvas_item;

// A one-screen-pixel rim for the small reveal. The full-size cards keep the original ink.
varying vec4 tint;
void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 pixel = fwidth(UV);
	vec4 glove = texture(TEXTURE, UV);
	float edge = max(
		max(texture(TEXTURE, UV + vec2(pixel.x, 0.0)).a, texture(TEXTURE, UV - vec2(pixel.x, 0.0)).a),
		max(texture(TEXTURE, UV + vec2(0.0, pixel.y)).a, texture(TEXTURE, UV - vec2(0.0, pixel.y)).a)
	);
	COLOR = tint * vec4(mix(vec3(1.0, 0.961, 0.83), glove.rgb, glove.a), max(glove.a, edge));
}
