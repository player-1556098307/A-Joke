shader_type canvas_item;

// At 16–21 px the unadjusted mip level softens the narrow cuts in the seals.
varying vec4 ink_tint;

void vertex() {
	ink_tint = COLOR;
}

void fragment() {
	COLOR = ink_tint * texture(TEXTURE, UV, -0.64);
}
