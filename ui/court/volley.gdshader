shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, skip_vertex_transform;
#include "res://ui/court/brush.gdshaderinc"

void vertex(){
	float u=VERTEX.x, side=VERTEX.y, i=VERTEX.z;
	UV=vec2(u,side);
	int kind=int(INSTANCE_CUSTOM.y*32.+.5);
	float load=clamp(INSTANCE_CUSTOM.x*2.,0.,1.);
	float t=max(0.,INSTANCE_CUSTOM.x*2.-1.);
	float phase=INSTANCE_CUSTOM.x*8.+INSTANCE_CUSTOM.w;
	float r=seed(i+INSTANCE_CUSTOM.w), phi=i*2.4+phase;
	float swell=taper(u);
	vec3 head=MODEL_MATRIX[3].xyz;
	vec3 axis=normalize(MODEL_MATRIX[0].xyz);
	vec3 right=MODEL_MATRIX[2].xyz;
	float height=length(MODEL_MATRIX[1].xyz);
	vec3 across=MODEL_MATRIX[1].xyz/height;
	vec3 view_x=INV_VIEW_MATRIX[0].xyz, view_y=INV_VIEW_MATRIX[1].xyz;
	vec3 normal=across*cos(phi)+right*sin(phi);
	float trail=min(length(MODEL_MATRIX[0].xyz)/height,2.43);
	float w=.044;
	float fade=load;
	vec3 color=COLOR.rgb;
	vec3 p=vec3(0.);
	vec3 offset=view_y;
	heat=.64;
	if(i>=12.){
		// 逆向拉丝收向掌心，出手后反向抛离。
		float f=fract(phase*.35+r);
		float radius=mix(1.-f,f,t)+.18;
		p=normal*radius*.47-axis*(trail*(f+.13)+.25*f);
		offset=normal;
		p+=axis*(u-.5)*(.16+.48*t);
		w=(.012+r*.021)*swell;
		fade*=taper(f);
		color=mix(color,IVORY,r);
	}else if(kind==PINWHEEL){
		// 四叶刃面倾斜于球核外，蓝边和亮锋按同一角速度扫过。
		float a=mod(i,4.)*PI*.5-phase*1.92-u*.78;
		vec3 tilt=normalize(view_y+INV_VIEW_MATRIX[2].xyz*.38);
		vec3 ray=view_x*cos(a)+tilt*sin(a);
		offset=tilt*cos(a)-view_x*sin(a);
		float lane=floor(i*.25);
		p=ray*(.104+u*(.41+.27*load))+offset*.071*lane*swell;
		w=(lane>.0?.026:.165)*swell*(1.-.88*u);
		color=lane==2.?IVORY:mix(vec3(.02,.31,.75),ICE,.2+.65*u);
		heat=.93;
	}else if(kind==PRESSURE){
		float a=mod(i,2.)*PI+u*3.04+phase;
		float lane=floor(i*.5);
		vec3 fan=right*cos(a)+across*sin(a);
		p=fan*(.17+.084*lane)*(.68+t*.45)-axis*(.22+t*.87)*(lane-1.)*.54;
		offset=normalize(fan*.7+axis*.8);
		w=(.083-.009*lane)*swell;
		color=mix(vec3(.086,.37,.74),ICE,.26+.48*swell);
	}else if(kind==COMET){
		float a=phase*1.23+i*2.4-u*(2.+r);
		offset=across*cos(a)+right*sin(a);
		p=offset*(.1+.22*swell)-axis*u*(.16+trail)*(.6+.48*r)+Y*u*u*.19;
		w=(.03+.092*r)*swell*(1.-.56*u);
		color=i<3.?vec3(.22,.035,.073):mix(vec3(1.,.36,.045),vec3(.79,.008,.09),u);
		heat=i<3.?.0:.76*(1.-u);
	}else if(kind==TIDE || kind==STAR){
		// 互相倾斜的涡环与向量尾流。
		float a=phase*1.62+i*1.47+u*4.78;
		float spin=.63+.22*r;
		vec3 plane=normalize(axis*spin+cross(axis,normal));
		offset=cos(a)*normal+sin(a)*plane;
		if(i<7.){
			p=offset*(.22+i*.022);
			w=(.024+.018*r)*(1.-.88*u);
			color=mix(color,i<2.?IVORY:NAVY,r*.72);
		}else{
			float th=phi+4.*u;
			offset=right*cos(th)+across*sin(th);
			p=offset*(.27+u*.38)-axis*(.08+u*trail);
			p.y-=u*u*(1.-t)*.78;
			w=.053*(1.-u);
			fade*=1.-u;
		}
		if(kind==STAR && i<5.){
			float theta=i*2.4;
			offset=view_y*cos(theta)+view_x*sin(theta);
			p=offset*(u-.5)*(.88+load*.71);
			offset=cross(offset,INV_VIEW_MATRIX[2].xyz);
			w=.055*swell*swell;
			heat=1.;
		}
	}else if(kind==FIRE){
		// 橙色外轮廓卷起后露出柠黄的焰心。
		float a=phi+u*(3.2+1.4*r);
		offset=across*sin(a)+right*cos(a);
		float depth=(i<5.?.89:.66+r*trail);
		p=axis*(.13-u*depth)+offset*(.12+.16*r)*sin(PI*u);
		p.y+=u*u*(.18+.37*r);
		w=.19*pow(swell,.72)*(1.-.82*u);
		color=mix(vec3(1.,.77,.06),vec3(.91,.035,.002),clamp(u+.48*r,0.,1.));
		heat=.86*(1.-u);
	}else if(kind==VOLT){
		// 不同枝杈共享离散相位，消除逐顶点随机抖动。
		float zig=seed(floor(phase*2.)+floor(u*20.+.5)+i*17.)-.5;
		float reach=trail>0.02?trail:0.;
		offset=normal;
		p=-axis*u*reach+normal*(.11+r*.51+zig*.31)*swell;
		p+=right*zig*.23*swell;
		w=(i<3.?.067:.032)*(1.-.72*u);
		color=i<3.?mix(color,ICE,.45):color;
		heat=1.;
	}else if(kind==WOOD){
		float a=i*2.09+u*6.2+phase;
		offset=across*cos(a)+right*sin(a);
		p=offset*(.12+.21*r)*swell-axis*u*(trail+.17);
		w=.11*(1.-u)*(.3+.7*swell);
		color=i<4.?vec3(.52,.27,.11):mix(color,vec3(.83,1.,.27),r);
		heat=.23;
	}else if(kind==MARK || kind==GOLD){
		float plume=sin((u-.3)*4.+phi*.66);
		p=-axis*(trail*u+.18)+normal*(.1+r*.38)*plume*u;
		offset=normal;
		w=.053*swell*(1.-.7*u);
		if(i<3.){
			p=normal*(u-.5)*.97;
			offset=axis;
			w=.055*swell*swell;
		}
		color=mix(color,SUN,r);
		heat=1.;
	}else{
		float a=u*2.68-1.05;
		offset=view_y*sin(a)+view_x*cos(a);
		p=-axis*trail*u+normal*swell*(.2+i*.014);
		w=(.041+.033*r)*swell;
		if(kind==CUT || kind==PARRY || kind==COUNTER){
			p+=offset*(.54+r*.26)*(1.-t);
			w*=i<3.?1.7:.64;
		}
		color=i<3.?IVORY:color;
	}
	paint=vec4(color,fade);
	VERTEX=(VIEW_MATRIX*vec4(head+(p+offset*side*w)*height*load,1.)).xyz;
}
