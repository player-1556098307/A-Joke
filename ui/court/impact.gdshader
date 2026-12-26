shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, skip_vertex_transform;
#include "res://ui/court/brush.gdshaderinc"

// 前三条曲线沿地面扩散，接下来十四条构成术式，余下为有重力的碎片。
void vertex(){
	float u=VERTEX.x, edge=VERTEX.y, i=VERTEX.z;
	UV=vec2(u,edge);
	int kind=int(INSTANCE_CUSTOM.y*32.+.5);
	float age=INSTANCE_CUSTOM.x;
	float power=INSTANCE_CUSTOM.z;
	float key=fract(INSTANCE_CUSTOM.w+dot(MODEL_MATRIX[3].xz,vec2(.091,.173)));
	float fade=1.-smoothstep(.22,1.,age);
	float grow=1.-pow(1.-age,3.);
	float wave=.08+.92*grow;
	float burst=smoothstep(0.,.22,age)*(1.-smoothstep(.28,.96,age));
	float swell=taper(u);
	float k=i-3.;
	float r=seed(i+key), f=seed(i*3.74+key+.49);
	float angle=k*2.4+key;
	bool assist=(kind>=GUARD && kind<=CHARGE) || kind==WARD || kind==BELL || kind==ARSENAL;
	vec3 center=MODEL_MATRIX[3].xyz;
	vec3 axis=normalize(MODEL_MATRIX[0].xyz);
	float size=length(MODEL_MATRIX[1].xyz);
	vec3 vx=INV_VIEW_MATRIX[0].xyz;
	vec3 vy=INV_VIEW_MATRIX[1].xyz;
	vec3 face=INV_VIEW_MATRIX[2].xyz;
	if(dot(axis,vx)<0.)vx=-vx;
	vec3 dir=radial(angle);
	vec3 tang=cross(dir,Y);
	vec3 color=COLOR.rgb;
	vec3 p=vec3(0.);
	vec3 offset=vx;
	float w=.04;
	heat=.69;
	if(i<3.){
		// 地面压痕随动量外推。聚气是逆向的收束。
		float a=i*TAU/3.+1.98*u+age*(assist?3.8:1.2);
		float extent=assist?.84:(kind==TIDE?2.14:1.48)+power*.75;
		offset=radial(a);
		p=offset*extent*(kind==CHARGE?1.-grow:wave);
		w=(.029+.1*(1.-grow))*swell;
		heat=.79;
		if(kind==ARSENAL){
			offset=radial(u*TAU+age*1.17);
			p=offset*(.72+.51*grow+.11*i);
			w=(.021+.021*i)*(.4+.6*grow);
			if(i>1.)fade*=smoothstep(.15,.6,abs(sin(u*TAU*7.)));
		}
	}else if(i>=17.){
		// 碎石和光粒使用同一批实例。发射方向由入射向量偏置。
		float t=clamp(age*(1.+r*.46),0.,1.);
		float scale=.91+power*.51;
		float h=assist?1.28:1.13+1.48*f;
		vec3 motion=(dir*(.75+r*1.53)+axis*.53)*scale;
		float rise=t*(1.-t)*h*2.79;
		p=motion*t*(2.-t)+Y*(rise+(1.-t)*.56);
		if(kind==FIRE || kind==COMET)p.y+=.87*t;
		if(assist || kind==BLINK){
			p=dir*(.35+r*.59)+Y*(.11+2.17*t);
			motion=Y;
		}
		bool petal=kind==WOOD || kind==HEAL;
		bool chip=!assist && r<.19 && (power>.0 || kind==TIDE);
		float stretch=.10+r*.28;
		if(petal || chip){
			motion=vx*cos(f+age*7.)+vy*sin(f+age*7.);
			stretch=.07+r*.20;
		}
		p+=motion*(u-.5)*stretch;
		offset=normalize(cross(motion,face)+vec3(.0001));
		w=(petal?.042:.025)*swell*(.62+f);
		if(chip){
			// 拆成有明暗两面的偏心三角碎片，命中首帧先让开接触点。
			p+=dir*(.21+.34*f)+Y*(.07+.09*f);
			p+=offset*stretch*(.4*u-.13*swell)+face*.031*swell;
			w=(.016+.022*f)*(1.-u);
			color=mix(vec3(.23,.18,.26),mix(vec3(.53,.46,.41),color,.27),.5+.5*edge);
		}
		else if(petal)color=mix(vec3(1.,.49,.76),IVORY,r);
		else if(r<.39)color=IVORY;
		else if(kind==FIRE)color=mix(color,SUN,r);
		heat=chip?.0:.71;
		fade*=1.-smoothstep(.62,1.,t);
	}else if(kind==PRESSURE){
		// 气压拳。收束的弧形虎牙与双层气锥沿拳路炸开。
		if(k<8.){
			float side=mod(k,2.)*2.-1.;
			float lane=floor(k*.5);
			float span=.68+.087*lane;
			float bend=.06+.4*swell;
			p=Y*.73+vx*(u*1.45-.6+grow*.51)+vy*side*(bend+lane*.142)*span;
			p+=face*(.24+.04*lane);
			offset=normalize(vy*side+vx*(u-.3));
			w=(.052-.01*lane)*swell;
			color=mix(IVORY,vec3(.064,.37,.7),sqrt(u)*.96);
		}else{
			float a=u*5.24+k;
			float lane=k-8.;
			vec3 turn=normalize(vy*cos(a)+cross(axis,Y)*sin(a));
			p=Y*.65+axis*(grow-.56+lane*.26)+turn*(.32+grow*(.68+.16*lane));
			offset=normalize(turn*.58+axis);
			w=.053*(1.-u);
			color=mix(vec3(.06,.36,.63),ICE,r);
			fade*=.68;
		}
		heat=.94;
	}else if(kind==COMET){
		// 赤黑踏击的弯锋经过脚下切线，向出脚方向跃起。
		float sign_arc=mod(k,2.)*2.-1.;
		float a=u*3.37-2.91+age*1.9+sign_arc*.11;
		float reach=.48+r*.53+.21*grow;
		offset=vx*cos(a)+vy*sin(a);
		p=Y*(.75+.29*grow)+offset*reach+face*(.19+f*.17);
		p+=vx*(1.-u)*(.53*u-1.13);
		p.y=abs(p.y);
		w=(.031+.13*r)*(1.-u)*swell;
		color=sign_arc>.0?mix(vec3(1.,.43,.036),vec3(.94,.02,.034),u):vec3(.25,.017,.075);
		heat=sign_arc>.0?.79*(1.-u):.0;
	}else if(kind==ARSENAL){
		// 无伤害结界。钢蓝剑身从金色术环的后侧依次升起。
		float blade=mod(k,7.);
		float th=.22+blade*TAU/7.;
		vec3 base=radial(th);
		float rise=smoothstep(.0,.25,age+.08*cos(th));
		float height=(1.51+.3*cos(3.*th))*rise;
		float forward=max(0.,dot(base,face));
		height*=1.-forward*.45;
		vec3 steel=Y+base*(.21+.23*forward);
		p=base*(.79+grow*.39)+vx*sign(dot(base,vx))*.34*forward;
		if(k<7.){
			p+=steel*u*height;
			offset=vx;
			w=.08*rise*smoothstep(0.,.16,u)*(1.-.55*smoothstep(.64,.71,u));
			color=mix(vec3(.06,.13,.28),ICE,.65*u);
			if(u>.68)color=mix(vec3(.28,.1,.02),SUN,smoothstep(.86,.93,u));
			heat=.81;
		}else{
			p+=steel*.69*height+vx*(u-.5)*.52+Y*.083*(1.-swell);
			offset=Y;
			w=.056*rise*sqrt(swell);
			color=SUN;
			heat=1.;
		}
	}else if(kind==PINWHEEL){
		float lane=mod(k,4.);
		float a=lane*PI*.5-age*7.6-u*.83;
		vec3 tilt=normalize(vy+face*.32);
		vec3 ray=vx*cos(a)+tilt*sin(a);
		offset=tilt*cos(a)-vx*sin(a);
		p=Y*.76+face*.16+ray*(.13+grow*.78+u*(.75+.51*grow));
		w=(k<4.?.28:.051)*swell*(1.-u);
		if(k>=4.)p+=offset*(k<8.?.35:-.25)*swell;
		if(k>=12.){
			offset=radial(u*TAU+age*3.);
			p=Y*(.25+.21*(k-12.))+offset*(.51+grow);
			w=.033;
		}
		color=mix(vec3(.013,.22,.82),ICE,min(1.,.13+u+r*.42));
		heat=.96;
	}else if(kind==FIRE){
		// 近侧火舌低，远侧高，留下角色上半身的轮廓。
		float lift=(.57+1.41*r)*(.53+.47*burst);
		if(dot(dir,face)>.19)lift*=.65;
		float bend=(.13+.19*r)*sin(angle+u*6.2-age*8.);
		p=dir*(.26+.52*grow+.14*f)+tang*bend*u+axis*u*.37;
		p.y=u*lift+.04*age;
		offset=normalize(vx*(.87+.2*r)+tang*.45);
		w=(.19+r*.155)*(1.-u)*(.34+swell*.87);
		color=mix(vec3(1.,.78,.09),vec3(.89,.048,.004),min(1.,u+.38*f));
		heat=.92*(1.-u);
	}else if(kind==VOLT){
		float zig=seed(15.*i+floor(u*20.+.5)+floor(age*14.))-.5;
		float side=mod(i,2.)*2.-1.;
		float width=(k<2.?.077:.037)*(1.-age);
		if(k<2.){
			p=Y*(u*2.34)+vx*(.43*side+zig*.37+sin(8.*u)*.19-u*.23);
			w=width*(.49+.56*swell);
		}else if(k<7.){
			p=Y*(.16+u*1.26)+vx*side*(1.1+.21*f-u*.73+zig*.21)+face*.09;
			w=width*(.18+.64*u);
		}else{
			p=dir*u*(1.+1.04*grow)+tang*zig*.28*swell;
			p.y=.13*abs(sin(PI*u*3.));
			offset=tang;
			w=width*(1.-u);
		}
		heat=1.;
		fade*=1.-smoothstep(.32,.71,age);
	}else if(kind==WOOD){
		float a=mod(k,7.)*TAU/7.+key;
		vec3 stem=radial(a);
		float height=(.33+1.29*burst)*(.72+.36*abs(stem.x));
		if(k<7.){
			float bow=sin(u*PI)*.36;
			p=stem*(.58+bow+.12*u)+Y*u*height;
			offset=normalize(vx*cos(a)+stem);
			w=(.196-.123*u)*(.94+.13*cos(5.*u));
			color=mix(vec3(.31,.11,.07),vec3(.8,.57,.21),u);
			heat=.16;
		}else{
			p=stem*(.7+.67*u)+Y*height*(1.+.26*u-.37*u*u);
			offset=vy*.81+vx*.13;
			w=.21*swell;
			color=mix(vec3(.02,.61,.34),vec3(.86,1.,.24),u);
			heat=.74;
		}
	}else if(kind==CUT){
		// 斩痕由宽墨缘、亮锋和沿切线偏移的细丝组成。
		float side=mod(k,2.)*2.-1.;
		float q=u*2.-1.;
		float slash=(1.-q*q)*.42;
		float span=1.11+.37*grow;
		vec3 run=vx*side+vy*.62;
		offset=normalize(vy-vx*side*.62);
		p=Y*.81+run*(q+age*.49)*span+offset*(slash+r*.27-.13)+face*.39;
		w=(k<2.?.123:.014+.012*r)*swell*(1.-age);
		if(k>=2.)fade*=.51*smoothstep(.08,.28,age);
		heat=.92;
	}else if(kind==STAR){
		float radius=.34+.89*grow;
		if(k<6.){
			float th=k*PI/3.+age*2.;
			float a=u*TAU+th*2.;
			vec3 x=radial(th);
			vec3 y=cross(x,Y)*.58+Y*.815;
			offset=x*cos(a)+y*sin(a);
			p=Y*(.79+age*.38)+offset*radius;
			w=.026*(.84+.33*sin(a*3.+age*9.));
			color=mix(color,ICE,r*.41);
		}else{
			float th=k*PI/4.+age*.32;
			vec3 ray=vx*cos(th)+vy*sin(th);
			offset=vy*cos(th)-vx*sin(th);
			p=Y*.87+face*.23+ray*(u*(.71+.37*mod(k,2.))+.71*grow);
			w=.12*(1.-u)*(1.-u)*(.5+.5*fade);
			heat=1.;
		}
	}else if(kind==GOLD){
		float th=mod(k,7.)*TAU/7.+.31;
		vec3 step=radial(th);
		float drop=1.-smoothstep(.0,.27,age+.08*cos(th));
		vec3 base=step*(.65+.37*grow)+Y*drop*1.18;
		vec3 blade=step*.34+Y*(1.64+.52*cos(th*3.))+vx*.21;
		if(dot(step,face)>.0)blade*=.56;
		if(k<7.){
			p=base+blade*u;
			offset=vx;
			w=.11*min(1.,u*4.)*(1.-.59*u);
		}else{
			p=base+blade*.79+vx*(u-.5)*.59;
			offset=Y;
			w=.062*swell;
		}
		color=mix(SUN,IVORY,u*.62);
		heat=1.;
	}else if(kind==TIDE){
		float a=k*2.4-u*4.57+age*5.4;
		float b=k*PI/7.;
		vec3 turn=radial(a);
		vec3 slope=radial(b);
		float radius=(.28+1.38*grow)*(.81+.4*r);
		p=Y*(.56+.25*age)+(slope*cos(a)+(Y*.58+cross(slope,Y)*.71)*sin(a))*radius;
		p.y=abs(p.y);
		offset=turn+Y*.51;
		w=smoothstep(.0,.17,u)*(1.-u)*(.113+.151*f);
		color=mix(vec3(.03,.31,.96),ICE,f);
		heat=.93;
	}else if(kind==MARK){
		float a=k*TAU/3.+age*1.27;
		if(k<3.){
			p=mix(radial(a),radial(a+TAU/3.),u)*(.45+wave*.91);
			offset=radial(a+PI/3.);
			w=.06;
		}else if(k<9.){
			p=radial(a)*(.4+.61*grow);
			p.y=u*(1.+mod(k,2.)*.86);
			w=.087*(1.-u);
		}else{
			offset=radial(a+u*2.);
			p=offset*(.31+grow)+Y*(age*.86+.22*r);
			w=.078*(1.-u);
		}
		heat=1.;
	}else if(kind==BLINK){
		p=dir*(.27+f*.43)*(1.-age)+Y*u*(1.23+1.64*r);
		p+=vx*(u-.5)*.37;
		w=.11*swell*(1.-age);
		heat=1.;
		fade*=1.-smoothstep(.31,.76,age);
	}else if(kind==GUARD || kind==WARD || kind==BELL){
		// 挡击时六棱护面依次闭合。
		float a=mod(k,6.)*PI/3.+.31;
		vec3 panel=radial(a);
		if(k<6.){
			p=mix(panel,radial(a+PI/3.),u)*.74+Y*(.08+1.35*grow);
			offset=panel;
			w=.077;
		}else if(k<12.){
			p=panel*(.66+.18*swell)+Y*(.12+u*(1.31+.16*grow));
			offset=cross(panel,Y);
			w=.34*pow(swell,.6);
			color=mix(color,ICE,.33);
			fade*=.43;
		}else{
			offset=radial(u*TAU);
			p=offset*.89+Y*(.07+(k-12.)*.33);
			w=.059;
		}
	}else if(kind==HEAL){
		float th=mod(k,7.)*TAU/7.;
		p=radial(th)*.67+Y*(.39+.23*cos(th*2.)+.96*grow);
		p+=k<7.?vx*(u-.5)*.27:vy*(u-.5)*.27;
		offset=k<7.?vy:vx;
		w=.048;
		heat=.87;
	}else if(kind==CLONE || kind==CHARGE){
		float a=k*2.4+u*1.9+age*2.24;
		offset=radial(a);
		p=offset*((.81+.23*r)*(1.-u*.67))+Y*(.13+u*(.97+f));
		w=.09*swell;
		heat=.75;
	}else{
		float a=k*TAU/14.+key;
		vec3 ray=vx*cos(a)+vy*sin(a);
		offset=vy*cos(a)-vx*sin(a);
		p=Y*.8+face*.24+ray*(u*(.46+.66*r)+grow*.72);
		w=.15*(1.-u)*(.5+.51*f);
		heat=.92;
		if((kind==PARRY || kind==COUNTER) && k<2.){
			float side=k*2.-1.;
			p=Y*.84+face*.32+(vx*side+vy)*(u-.5)*1.56;
			offset=vy-vx*side;
			w=.086*swell;
		}
	}
	// 终结时最末六枚火星变为两道方向明确的破墨和碎锋。
	if(power>.9 && i>=37.){
		float n=i-37.;
		float side=mod(n,2.)*2.-1.;
		vec3 cut=vx+vy*(.17+.067*n);
		p=Y*.78+face*.23+cut*side*(.34+.51*grow+u*(.67+.81*f));
		offset=vy-vx*.27;
		p+=offset*(.078*sin(n*2.4)+.022*swell);
		w=(.023+.043*r)*(.13+swell)*(1.-u)*(1.-age);
		color=n<2.?IVORY:(n<4.?mix(NAVY,color,.3):color);
		heat=n>=2. && n<4.?.0:1.;
		fade*=.82*(1.-smoothstep(.18,.62,age));
	}
	vec3 local=(p+offset*edge*w)*(1.+.1*power);
	float portrait=length(vec2(dot(local,vx),dot(local,vy)-1.37));
	fade*=.28+.72*smoothstep(.15,.56,portrait);
	paint=vec4(color,fade);
	VERTEX=(VIEW_MATRIX*vec4(center+local*size,1.)).xyz;
}
