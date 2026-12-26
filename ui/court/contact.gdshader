shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never;
void fragment(){
	float r=length((UV-.5)*2.);
	ALBEDO=vec3(.04,.036,.11);
	ALPHA=.32*(1.-smoothstep(.16,.97,r))+.25*(1.-smoothstep(.15,.6,r));
}
