shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, skip_vertex_transform;
#include "res://ui/court/brush.gdshaderinc"

void vertex(){
	float u=VERTEX.x, side=VERTEX.y, i=VERTEX.z;
	UV=vec2(u,side);
	int kind=int(INSTANCE_CUSTOM.y*64.+.5);
	float load=clamp(INSTANCE_CUSTOM.x*2.,0.,1.);
	float t=max(0.,INSTANCE_CUSTOM.x*2.-1.);
	float seconds=INSTANCE_CUSTOM.w*4.;
	float phase=seconds*11.+t*2.31;
	float r=seed(i+.23), phi=i*2.4+phase;
	float swell=taper(u);
	vec3 head=MODEL_MATRIX[3].xyz;
	vec3 axis=normalize(MODEL_MATRIX[0].xyz);
	vec3 right=MODEL_MATRIX[2].xyz;
	float height=length(MODEL_MATRIX[1].xyz);
	vec3 across=MODEL_MATRIX[1].xyz/height;
	vec3 view_x=INV_VIEW_MATRIX[0].xyz, view_y=INV_VIEW_MATRIX[1].xyz;
	vec3 face=INV_VIEW_MATRIX[2].xyz;
	vec3 normal=across*cos(phi)+right*sin(phi);
	float trail=min(length(MODEL_MATRIX[0].xyz)/height,2.64);
	float w=.044;
	float fade=load;
	vec3 color=COLOR.rgb;
	vec3 p=vec3(0.);
	vec3 offset=view_y;
	heat=.64;
	if(i>=12.){
		// 逆向拉丝收向掌心，出手后反向抛离。
		float f=fract(phase*.19+r);
		float radius=mix(1.-f,f,t)+.18;
		p=normal*radius*.48-axis*(trail*f+.18*f);
		if(kind==FIRE || kind==DRAGON)p.y+=f*f*.43;
		if(kind==COMET || kind==TWIN || kind==TIDE || kind==VOLT || kind==PINION)p-=face*.31;
		offset=normal;
		p+=axis*(u-.5)*(.16+.48*t);
		w=(.014+r*.024)*swell;
		fade*=taper(f);
		color=mix(color,IVORY,r);
	}else if(kind==PINWHEEL){
		// 四叶刃面倾斜于球核外，蓝边和亮锋按同一角速度扫过。
		float lane=floor(i*.25);
		float a=mod(i,4.)*PI*.5-phase*1.59-u*.86;
		vec3 tilt=normalize(view_y+INV_VIEW_MATRIX[2].xyz*.38);
		vec3 ray=view_x*cos(a)+tilt*sin(a);
		offset=tilt*cos(a)-view_x*sin(a);
		p=ray*(.124+u*(.32+.34*load+.21*t))+offset*.14*lane*swell;
		w=(lane>.0?.027:.208)*swell*(1.-.78*u);
		color=lane==2.?ICE:mix(vec3(.018,.21,.71),ICE,.12+.68*u);
		if(lane>1.){
			a+=1.64*u;
			offset=view_x*cos(a)+tilt*sin(a);
			p=offset*(.54+.11*load+.19*t)-axis*trail*u*.51;
			w=.045*swell;
		}
		heat=.86;
	}else if(kind==PRESSURE || kind==PISTON || kind==CRUSH || kind==ROAR || kind==TOAD){
		float a=mod(i,2.)*PI+u*3.04+phase;
		float lane=floor(i*.5);
		vec3 fan=right*cos(a)+across*sin(a);
		float size=kind==CRUSH?.56:(kind==ROAR?1.23:1.);
		p=fan*(.17+.084*lane)*(.68+t*.45)*size-axis*(.22+t*.87)*(lane-1.)*.54*size;
		p-=face*lane*.11;
		offset=normalize(fan*.7+axis*.8);
		w=(.064-.009*lane)*swell;
		if(kind==TOAD)w*=.5;
		color=kind==PRESSURE?mix(vec3(.086,.37,.74),ICE,.26+.48*swell):mix(color,IVORY,.32+.33*swell);
		if(kind==PRESSURE){
			// 轻压风环退到虎鬃之后，留出向前伸展的手掌。
			p-=face*(.43+.48*t)+axis*.19;
			w*=.52;
			fade*=.63;
		}
	}else if(kind==COMET || kind==TWIN){
		// 足底向后抛洒的炭黑、朱红和金焰。长股放在身体之后，近侧只留几缕短锋。
		float lane=seed(i+1.79);
		float burn=sin(u*9.1-phase*1.74+i);
		float span=(.21+trail)*(.39+.67*lane);
		float lick=swell*(.11*burn+.42*r-.39)+u*u*(.07+lane*.11);
		p=axis*(.08-u*span)+view_y*(lick-.07);
		p-=face*(i<9.?.32+.77*u:.01);
		if(i>=9.)p-=view_y*(.17+.08*r)*swell;
		if(kind==TWIN && i<6.)p+=view_y*swell*(.63+.27*sin(u*4.+phase*.59))-face*.36;
		p.y=max(p.y,-head.y/height+.048);
		fade*=1.-smoothstep(.63,.88,u);
		w=(i<6.?.12+.13*r:.023+.047*r)*swell*(1.-u)*(.83+.21*burn);
		color=i<3.?vec3(.21,.011,.034):mix(vec3(1.,.51,.049),vec3(.95,.021,.018),smoothstep(.05,.64,u+.16*r));
		if(kind==TWIN && i<6.)color=mix(IVORY,SUN,r);
		heat=INK_STROKE;
	}else if(kind==TIDE || kind==STAR || kind==GIANT || kind==ECLIPSE || kind==ABYSS){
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
			p=offset*(.23+u*.24)-axis*(.08+u*trail);
			p-=face*(.14+u*.53);
			p.y-=u*u*(1.-t)*.78;
			w=.026*swell;
			fade*=.88*(1.-u);
		}
		if(kind==GIANT)p*=1.+.58*t;
		if(kind==ECLIPSE){
			float theta=i*2.4+u*3.48-phase;
			offset=view_x*cos(theta)+view_y*sin(theta);
			p=offset*(.29+u*.36+t*.15)-axis*u*trail*.53;
			color=i<6.?vec3(.067,.028,.13):mix(vec3(.58,.08,.86),IVORY,u);
			w=(i<6.?.11:.038)*swell;
			heat=i<6.?0.:.81;
		}else if(kind==ABYSS){
			float a=i*TAU/6.+phase;
			offset=view_x*cos(a)+view_y*sin(a);
			p=offset*(.14+u*.41)-axis*trail*u;
			offset=cross(offset,face);
			w=(i<6.?.139:.071)*swell*(1.-.84*u);
			color=i<6.?NAVY:mix(color,IVORY,u);
			heat=INK_STROKE;
		}else if(kind==STAR && i<5.){
			float theta=i*2.4;
			offset=view_y*cos(theta)+view_x*sin(theta);
			p=offset*(u-.5)*(.88+load*.71);
			offset=cross(offset,INV_VIEW_MATRIX[2].xyz);
			w=.055*swell*swell;
			heat=1.;
		}
	}else if(kind==FIRE || kind==DRAGON){
		// 橙色外轮廓卷起后露出柠黄的焰心。
		float a=phi+u*(2.32+1.23*r);
		vec3 flare=across*sin(a)+right*cos(a);
		float lengthwise=(.39+trail)*(.32+.67*r);
		p=axis*(.08-u*lengthwise)+flare*(.11+.16*r)*swell;
		p.y+=u*u*(.06+.18*r)+.1*sin(a*1.42-1.)*u;
		offset=normalize(across*.81+flare*.46);
		w=(i<6.?.255:.134)*pow(swell,.7)*(1.-.91*u)*(.94+.21*sin(13.*u+phi));
		color=mix(vec3(1.,.83,.092),vec3(.95,.038,.008),smoothstep(.14,.92,u+.25*r));
		if(kind==DRAGON){
			p-=axis*(.23+.33*t)+face*(.27+.23*t);
			w*=.56;
			fade*=t*(.97-.23*u);
		}
		heat=INK_STROKE;
	}else if(kind==STORM || kind==THUNDER){
		float beat=floor(seconds*16.);
		float h=mod(i,2.)*2.-1.;
		if(i<4.){
			float a=i*1.57+u*1.47-phase*.42;
			offset=view_x*cos(a)+view_y*sin(a);
			p=offset*(.29+.12*swell)-axis*u*trail-face*.12;
			w=.032*swell;
			color=kind==THUNDER?SUN:ICE;
			heat=.89;
		}else{
			p=view_x*(h*(.14+.47*r)*u+.25*bolt(u,beat+i))+view_y*u*(.21+.58*r);
			offset=view_x;
			color=kind==THUNDER?mix(SUN,IVORY,r):mix(ICE,color,r*.59);
			w=.048*swell*(1.-u);
			heat=1.;
		}
	}else if(kind==LANCE || kind==BARRAGE || kind==DRILL || kind==COIL){
		float a=i*2.4+phase+u*(kind==COIL?8.46:4.9);
		offset=right*cos(a)+across*sin(a);
		float lengthwise=.49+trail;
		p=axis*(.32-u*lengthwise)+offset*swell*(kind==COIL?.31:.14);
		w=(i<2.?.157:.05)*swell*(1.-u);
		if(kind==BARRAGE){
			p+=across*(mod(i,3.)-1.)*.23-axis*.14*mod(i,3.);
			w=.078*swell*(1.-u);
		}
		if(kind==COIL){
			float turn=i*PI+u*7.81+phase;
			offset=across*cos(turn)+right*sin(turn);
			p=axis*(.16-u*lengthwise)+offset*(.16+.061*floor(i*.5))*swell;
			w=i<2.?.083*swell:.031*swell;
			if(i>=6.)w=.0;
		}
		if(kind==LANCE || kind==DRILL){
			if(i<2.){
				p=axis*(.41-u*lengthwise);
				offset=across;
				w=.073*swell;
				color=kind==LANCE?ICE:vec3(.14,.096,.28);
			}else if(kind==LANCE)p+=across*bolt(u,i+floor(seconds*19.))*.13;
		}
		heat=kind==DRILL?.33:.97;
	}else if(kind==PINION){
		// 四束电羽向掌心收拢，低位冲刺时翻到手臂后下方，羽尖从身后掠过。
		vec3 vx=dot(axis,view_x)<0.?-view_x:view_x;
		float beat=floor(seconds*21.);
		float sweep=smoothstep(.06,.52,t);
		if(i<8.){
			float lane=mod(i,4.);
			float arc=.71-.21*lane+.24*(1.-load)-.86*sweep;
			float run=1.09-.083*lane+sweep*(.20-.15*lane);
			float plume=u*(arc-.46*(1.-u))+.095*bolt(u,beat+lane);
			p=-vx*run*u+view_y*plume-face*(.13+.29*u);
			offset=normalize(view_y+vx*arc);
			w=(i<4.?.078:.046)*quill(u,lane);
			float pulse=1.-smoothstep(.0,.26,abs(u-fract(-seconds*4.3)));
			color=i<4.?NAVY:mix(vec3(.06,.34,.99),ICE,.34+.56*pulse);
			heat=i<4.?INK_STROKE:1.;
		}else{
			float a=(i-9.5)*1.03+.32*sin(beat*1.6);
			vec3 ray=vx*cos(a)+view_y*sin(a);
			offset=view_y*cos(a)-vx*sin(a);
			p=ray*u*(.23+.22*r)+offset*bolt(u,beat+i)*.139+face*.13;
			w=.076*(1.-u)*(1.-u);
			color=mix(ICE,vec3(.11,.26,.97),u);
			heat=1.;
		}
		p.y=max(p.y,-head.y/height+.02);
	}else if(kind==VOLT){
		// 脉冲从蓄势的掌心冲出。长尾放到身后，枝杈从主干的折点引出。
		float beat=floor(seconds*19.);
		float root=i<2.?u:.05*(1.+mod(i*7.,9.));
		float extent=.47+.86*trail;
		float run=min(.32,extent*.14)-root*extent;
		p=axis*run+across*bolt(root,beat)*.23;
		p+=face*(.12-.83*smoothstep(.0,.51,-run));
		offset=across;
		w=(i<1.?.039:.019)*(.31+swell)*(1.-.83*u);
		if(i>=2. && i<8.){
			float h=mod(i,2.)*2.-1.;
			float reach=.22+.59*seed(i+beat*.31);
			float bend=h*u*reach+bolt(u,beat+i)*.12;
			p+=axis*u*(.34-.61*r)+across*bend+right*sin(phi)*u*.14;
			offset=normalize(across*.41+axis*h);
			w=(i<5.?.024:.012)*(1.-u)*(.59+.42*swell);
			fade*=step(.16,seed(i+beat));
		}else if(i>=8.){
			float a=i*PI*.5+phase*.27;
			vec3 ray=across*cos(a)+axis*sin(a);
			offset=axis*cos(a)-across*sin(a);
			p=ray*u*(.18+.18*r)+offset*bolt(u,beat+i)*.084+face*.07;
			w=.058*(1.-u)*(1.-u);
		}
		float surge=1.-smoothstep(.0,.23,abs(u-fract(-seconds*4.)));
		color=i<1.?vec3(.12,.23,.96):mix(vec3(.13,.27,.95),ICE,.28+.62*r);
		color=mix(color,ICE,surge);
		w*=1.+surge*.36;
		heat=1.;
	}else if(kind==HEAL || kind==GUARD || kind==BLESSING){
		float a=mod(i,3.)*TAU/3.+phase*.7;
		if(i<6.){
			float turn=a+u*4.7;
			offset=across*cos(turn)+right*sin(turn);
			p=offset*(.11+.16*swell)-axis*u*trail;
			w=.067*swell*(1.-.63*u);
		}else{
			float th=i*PI/3.;
			vec3 blade=view_x*cos(th)+view_y*sin(th);
			offset=view_y*cos(th)-view_x*sin(th);
			p=blade*u*(kind==HEAL?.35:.27);
			w=.081*swell;
		}
		color=mix(color,IVORY,r*.49);
		heat=.79;
	}else if(kind==BASIC){
		// 贴手的短锋，出手前不亮整圈。
		float lane=i-2.;
		p=axis*(.11-u*min(.76,trail+.18))+(across*lane*.039+right*.023)*swell-face*u*.36;
		w=(i<1.?.049:.021)*swell;
		fade*=smoothstep(.51,1.,load)*(i<5.?.98:.0);
		color=i<1.?IVORY:color;
	}else if(kind==CLEAVE || kind==DRAWCUT){
		vec3 path=normalize(axis+view_y*(kind==DRAWCUT?.83:-1.14));
		p=path*(.37-u*1.2)+view_y*(r-.5)*.28;
		w=(i<1.?.098:.022)*swell;
		fade*=smoothstep(.43,.93,t)*(i<5.?1.:0.);
	}else if(kind==WOOD || kind==PETALS || kind==PALMS || kind==TIMBER){
		float a=i*2.09+u*6.2+phase;
		offset=across*cos(a)+right*sin(a);
		p=offset*(.12+.21*r)*swell-axis*u*(trail+.17);
		w=.11*(1.-u)*(.3+.7*swell);
		p-=face*.37;
		color=i<4.?vec3(.52,.27,.11):mix(color,kind==PETALS?vec3(1.,.52,.68):vec3(.83,1.,.27),r);
		if(kind==TIMBER){
			offset=across*cos(phi)+right*sin(phi);
			p=offset*(.19+r*.12)-axis*(.72+u*trail*.8)-face*.33;
			w=.089*swell;
			color=mix(vec3(.21,.087,.052),vec3(.84,.49,.18),r);
		}
		if(kind==PALMS){
			p=axis*(.17-u*(.34+trail))+normal*(.13+.31*t);
			color=mix(SUN,vec3(.11,.47,.25),r);
			w*=.52;
		}
		heat=.23;
	}else if(kind==MOTH || kind==PRISM || kind==VERDICT){
		float a=i*TAU/6.+phase*.44;
		offset=view_y*cos(a)+view_x*sin(a);
		p=offset*(.21+.37*u)-axis*(.04+u*trail);
		if(kind==MOTH){
			p=normal*(.21+swell*.12)-axis*u*trail*.81;
			w=.025*swell;
			color=mix(vec3(.31,.057,.61),IVORY,r);
			fade*=.39*t;
		}else{
			p+=cross(offset,face)*u*.34;
			w=(i<6.?.049:.019)*swell;
			color=mix(color,IVORY,r);
		}
	}else if(kind==MARK || kind==GOLD || kind==GATE || kind==CHIME || kind==FORGE){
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
		if(kind==CUT || kind==PARRY || kind==COUNTER || kind==SEVER || kind==RIFT || kind==SHADOW || kind==SOLAR || kind==CLAW || kind==REAP){
			p+=offset*(.37+r*.26)*(1.-t);
			w*=i<3.?1.24:.47;
			p-=face*.27;
			if(kind==SHADOW && i<5.)color=vec3(.011,.126,.18);
			if(kind==SOLAR)color=mix(SUN,vec3(.91,.135,.022),u);
			if(kind==RIFT || kind==SEVER || kind==REAP){
				p=axis*(.34-u*(.52+trail))+view_y*(r-.5)*swell*.48-face*.19;
				offset=view_y;
				color=kind==SEVER?vec3(.79,.017,.16):COLOR.rgb;
				if(kind==REAP){
					fade*=.78*(1.-smoothstep(.23,.51,u));
					w*=.66;
				}
			}
		}
		color=i<3.?IVORY:color;
	}
	paint=vec4(color,fade);
	VERTEX=(VIEW_MATRIX*vec4(head+(p+offset*side*w)*height*load,1.)).xyz;
}
