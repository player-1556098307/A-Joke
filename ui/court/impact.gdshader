shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, skip_vertex_transform;
#include "res://ui/court/brush.gdshaderinc"

// 前三条曲线沿地面扩散，接下来十四条构成术式，余下为有重力的碎片。
void vertex(){
	float u=VERTEX.x, edge=VERTEX.y, i=VERTEX.z;
	UV=vec2(u,edge);
	int kind=int(INSTANCE_CUSTOM.y*64.+.5);
	float age=INSTANCE_CUSTOM.x;
	float power=INSTANCE_CUSTOM.z;
	float beat_index=floor(INSTANCE_CUSTOM.w*4.+.5);
	float key=fract(INSTANCE_CUSTOM.w+dot(MODEL_MATRIX[3].xz,vec2(.091,.173)));
	float fade=1.-smoothstep(kind==HEAL?.53:.22,1.,age);
	float grow=1.-pow(1.-age,3.);
	float wave=.08+.92*grow;
	float burst=smoothstep(0.,.22,age)*(1.-smoothstep(.28,.96,age));
	float swell=taper(u);
	float k=i-3.;
	float r=seed(i+key), f=seed(i*3.74+key+.49);
	float angle=k*2.4+key;
	bool assist=(kind>=GUARD && kind<=WARD) || kind==BELL || kind==ARSENAL || kind==IMMUNE
		|| kind==FORGE || kind==BLESSING || kind==GATE || kind==DUSK || kind==REWIND || kind==SPRING
		|| kind==INSCRIBE || kind==UNSEAL;
	bool combo=kind==SHADOW || kind==SOLAR || kind==COIL || kind==BARRAGE || kind==PRISM;
	if(combo && power<.25)fade*=1.-smoothstep(.09,.38,age);
	vec3 center=MODEL_MATRIX[3].xyz;
	vec3 axis=normalize(MODEL_MATRIX[0].xyz);
	float size=length(MODEL_MATRIX[1].xyz);
	float contact=(kind==BASIC || kind==CRUSH || kind==DRAWCUT)?INSTANCE_CUSTOM.w:(kind==CLEAVE?.12:.78);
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
		// 弧形压痕随来势前移。聚气逆向收束，生命流在地上先绽开三瓣。
		float a=i*TAU/3.+1.95*u+age*(assist?3.8:1.2);
		float extent=assist?.86:(kind==TIDE?1.89:1.39)+power*.67;
		offset=radial(a);
		p=offset*extent*(kind==CHARGE || kind==REWIND || kind==INSCRIBE?1.-grow:wave);
		w=(.033+.088*(1.-grow))*swell;
		heat=.79;
		if(!assist){
			p+=axis*grow*.31;
			w*=.58+.49*r;
			fade*=1.-smoothstep(.29,.78,age);
		}
		if(kind==BASIC){
			p*=.58;
			w*=.54;
			fade*=1.-smoothstep(.07,.46,age);
		}
		if(kind==REWIND){
			float tick=i*TAU/3.+2.045*u+age*.37;
			offset=vx*cos(tick)+vy*sin(tick);
			p=vy*.93+offset*(.94+.23*(1.-grow))-face*.51;
			color=vec3(.43,.17,.88);
			w=.031*sqrt(swell);
		}else if(kind==HEAL || kind==SPRING){
			p=offset*grow*(.54+.46*swell);
			w=.096*swell;
		}else if(kind==VOLT || kind==LANCE || kind==STORM || kind==THUNDER || kind==PINION){
			p+=offset*bolt(u,2.+i)*.19;
			w*=.77;
			fade*=1.-smoothstep(.19,.46,age);
		}else if(kind==FIRE || kind==COMET || kind==TWIN || kind==DRAGON){
			p+=offset*(.08*sin(4.*a)+.04*sin(11.*a));
			color=mix(vec3(.29,.018,.042),SUN,1.-grow);
			w*=1.14;
		}
		if(kind==ARSENAL){
			offset=radial(u*TAU+age*1.17);
			p=offset*(.72+.51*grow+.11*i);
			w=(.021+.021*i)*(.4+.6*grow);
			if(i>1.)fade*=smoothstep(.15,.6,abs(sin(u*TAU*7.)));
		}
	}else if(i>=17.){
		// 碎石和光粒使用同一批实例。发射方向由入射向量偏置。
		float t=clamp(age*(1.+r*.49),0.,1.);
		float scale=.86+power*.49;
		if(kind==BASIC)scale=.49;
		float h=.81+1.43*f;
		vec3 motion=(dir*(.61+r*1.18)+axis*.94)*scale;
		float rise=t*(1.-t)*h*2.58;
		p=motion*t*(2.-t)+Y*(rise+(1.-t)*contact);
		if(kind==FIRE || kind==DRAGON){
			motion=motion*.3+Y*.93;
			p.y+=1.17*t;
		}else if(kind==COMET || kind==TWIN){
			motion=motion*.67+Y*(.52+r);
			p+=axis*(.19+grow*.76)+Y*(.25-.73*f)*grow;
		}
		if(assist || kind==BLINK){
			p=dir*(.43+r*.61)+Y*(.06+(1.61+f)*t);
			motion=Y;
			fade*=smoothstep(.05,.27,t);
			if(kind==WARD || kind==PARRY || kind==IMMUNE){
				motion=-axis*(.34+r)+vy*(f-.52)*2.;
				p=Y*.81-axis*.61+motion*grow+dir*.28*t;
				if(kind==IMMUNE)p.y+=t*1.15;
			}else if(kind==REWIND){
				p=radial(angle-t*3.1)*(1.-t)+Y*(1.-t)*1.87;
				motion=-Y;
			}
		}
		bool petal=kind==WOOD || kind==HEAL || kind==PETALS || kind==SPRING;
		bool rubble=kind==CRUSH || kind==CLEAVE || kind==TIMBER;
		bool chip=!assist && !petal && r<(rubble?.54:.21) && (power>.0 || kind==TIDE || rubble);
		float stretch=.078+r*.21;
		if(petal || chip){
			motion=vx*cos(angle+age*7.)+vy*sin(angle+age*7.);
			stretch=.08+r*.13;
			if(petal)p+=vx*sin(angle+age*6.)*.13;
		}
		p+=motion*(u-.5)*stretch;
		offset=normalize(cross(motion,face)+vec3(.0001));
		w=(petal?.052:.026)*swell*(.62+f);
		if((assist || (combo && power<.25)) && i>31.)w=0.;
		if(chip){
			// 拆成有明暗两面的偏心三角碎片，命中首帧先让开接触点。
			p+=dir*(.21+.34*f)+Y*(.07+.09*f);
			p+=offset*stretch*(.4*u-.13*swell)+face*.031*swell;
			w=(.016+.022*f)*(1.-u);
			color=mix(vec3(.23,.18,.26),mix(vec3(.53,.46,.41),color,.27),.5+.5*edge);
			if(kind==TIMBER)color=mix(vec3(.21,.08,.03),vec3(1.,.73,.33),u);
		}
		else if(petal)color=mix(vec3(1.,.39,.64),IVORY,r);
		else if(r<.39)color=IVORY;
		else if(kind==FIRE)color=mix(color,SUN,r);
		heat=chip?.0:.71;
		fade*=1.-smoothstep(.62,1.,t);
		if(!assist && kind!=BLINK && kind!=WAKE && i>=33. && (!combo || power>.0)){
			// 接触前缘只保持几帧。短反向碎锋留在拳侧，长主锋顺着冲量穿出。
			float a=(i-33.)*2.4;
			float dx=cos(a);
			vec3 ray=vx*dx+vy*sin(a);
			offset=vy*dx-vx*sin(a);
			p=Y*contact+face*.17+ray*(.048+grow*.45+u*(.22+.26*r+.18*dx)*scale);
			p+=axis*(.41*grow-(kind==BASIC || kind==CRUSH?.0:.15));
			w=(.019+.042*f)*swell*(1.-u*.68);
			color=i<37.?mix(color,NAVY,.36):mix(color,IVORY,.55);
			heat=i<37.?.36:.95;
			fade*=1.-smoothstep(.04,.22,age);
		}
	}else if(kind==BASIC){
		// 普攻的几片短锋从拳头外沿飞散，保留承力的手掌。
		float a=(k-6.5)*.24+.16*r;
		vec3 ray=vx*cos(a)+vy*sin(a);
		offset=vy*cos(a)-vx*sin(a);
		p=Y*contact+face*.14+ray*(.063+.53*grow+u*(.18+.48*r));
		w=(.021+.033*f)*swell*(1.-u*.51);
		color=mix(color,IVORY,r*.71);
		heat=.84;
		fade*=1.-smoothstep(.09,.46,age);
	}else if(kind==DRAWCUT){
		// 短刀沿着护手至锁骨的上斜线切出，延迟结算之前不画第二次爆点。
		vec3 slash=normalize(vx+vy*.85);
		p=Y*contact+slash*(u*1.19-.47+.22*grow)+face*.09;
		offset=normalize(vy-vx*.85);
		p+=offset*(k-2.)*.052;
		w=(k<1.?.104:.023)*swell*(1.-u*.48);
		color=k<1.?IVORY:mix(vec3(.014,.16,.2),ICE,r);
		fade*=(k<5.?1.:0.)*(1.-smoothstep(.053,.26,age));
	}else if(kind==CRUSH || kind==CLEAVE){
		// 拳压先推开贴地的灰尘，前缘石片向拳路翘起后砸回地面。
		float reach=.18+.93*grow;
		if(k<8.){
			float a=k*.71+key;
			vec3 shard=radial(a);
			offset=normalize(vx+.31*cross(shard,Y));
			float rise=sin(PI*smoothstep(0.,.77,age));
			p=shard*(.37+reach*.49)+axis*(.29+u*.38)*reach;
			if(kind==CLEAVE)p=p*.59+axis*(.27+.46*r)*reach;
			p.y=u*(.31+.59*r)*rise;
			w=(.18-.083*u)*rise;
			color=mix(vec3(.18,.12,.22),vec3(.73,.65,.53),.43*u+.3*(edge+1.));
			heat=0.;
		}else{
			float a=angle+u*2.71;
			offset=radial(a);
			p=offset*(.33+reach*(.89+.39*f))+Y*(.05+swell*.34*burst);
			w=.136*swell*(1.-grow*.74);
			color=mix(color,IVORY,.72);
		}
	}else if(kind==TIMBER || kind==TOAD){
		// 木人是向前砸出的木屑，蛙组手是穿透后从目标背面膨胀的空气片。
		if(kind==TIMBER){
			p=Y*(.64+(r-.5)*.84)+axis*(grow*1.21+u*.68)+dir*.27;
			offset=normalize(vy+dir*.41);
			w=(.025+.078*f)*swell*(1.-u);
			color=mix(vec3(.27,.093,.024),vec3(.99,.68,.22),r);
			heat=.16;
		}else{
			float a=mod(k,7.)*TAU/7.+u*.83+age*1.84;
			offset=Y*sin(a)+cross(axis,Y)*cos(a);
			float lane=step(7.,k);
			p=Y*.78+axis*(.11+grow*(1.12+.37*lane))+offset*(.16+.72*grow-lane*.13);
			w=(.058-lane*.03)*swell;
			color=mix(ICE,SUN,lane);
		}
		fade*=1.-smoothstep(.12,.56,age);
	}else if(kind==PISTON || kind==ROAR){
		// 层层推出的压力锥和低空的扇形声波。
		float lane=mod(floor(k*.5),4.);
		float a=mod(k,2.)*PI+u*2.51+age+lane*.32;
		offset=cross(axis,Y)*cos(a)+Y*sin(a);
		p=Y*.71+axis*(grow*.64+lane*.31-.21)+offset*(.16+.081*lane+.4*grow);
		if(kind==ROAR){
			float turn=u*2.26-1.13+lane*.06;
			offset=vx*cos(turn)+vy*sin(turn);
			p=Y*.75+offset*(.46+lane*.21+grow*.81)-vx*.31;
			p.y=max(.0,p.y);
		}
		w=(.04-lane*.007)*swell;
		offset=normalize(offset+axis*.43);
		color=mix(color,IVORY,.31);
		if(k>=8.){
			p=Y*(.53+.63*r)+axis*(.12+grow*.9+u*(.34+.78*f))+face*.1;
			offset=vy;
			w=.023*swell;
			heat=INK_STROKE;
		}
		fade*=1.-smoothstep(.24,.66,age);
	}else if(kind==PRESSURE){
		// 四重气牙咬合在接触点前方，两道断开的音障紧随其后。
		if(k<8.){
			float side=mod(k,2.)*2.-1.;
			float lane=floor(k*.5);
			float bend=.09+.11*lane+swell*.23-u*.21;
			p=Y*.74+vx*(u*(1.19+r*.32)-.29+grow*.61)+vy*side*bend;
			p+=face*(side>.0?-.47:.14);
			offset=normalize(vy*side+vx*(u-.23));
			w=(.041-.009*lane)*swell*(1.-.77*u);
			color=mix(vec3(.043,.25,.59),ICE,u*.94);
		}else{
			float a=u*5.24+k;
			float lane=k-8.;
			vec3 turn=normalize(vy*cos(a)+cross(axis,Y)*sin(a));
			p=Y*.65+axis*(grow+.12+lane*.23)+turn*(.36+grow*(.61+.067*lane));
			offset=normalize(turn*.58+axis);
			w=lane>1.?.0:.021*swell;
			color=mix(vec3(.06,.36,.63),ICE,r);
			fade*=.68;
		}
		heat=.94;
		fade*=.74*(1.-smoothstep(.22,.64,age));
	}else if(kind==COMET || kind==TWIN){
		// 黑焰贴着足尖下缘倾泻，余火沿入射向量向目标背后撕开。
		float span=.81+.99*r;
		float run=-.24+.61*grow+u*span;
		float slope=-.71+.15*k;
		float torn=bolt(u,k+floor(age*9.))*.091;
		offset=normalize(vy-vx*slope);
		p=Y*.78+vx*run+vy*(u*slope+torn-.16*swell)+face*(k<3.?.16:-.24);
		w=(.043+.14*f)*swell*(1.-u)*(.78+.23*sin(19.*u+k));
		color=mod(k,3.)<1.?vec3(.18,.006,.031):mix(vec3(1.,.67,.11),vec3(.94,.025,.007),u+.22*f);
		if(k>=9.){
			float curl=u*(1.31+.84*r)+age*1.5;
			p=Y*.53+vx*(.21+grow*.71+u*(.68+.53*f))+vy*(.11*k-(.68+.51*r)*cos(curl-.49)-.61);
			p.y=max(.04,p.y);
			offset=normalize(vy-vx*1.6*sin(curl));
			w=(.042+.097*r)*swell*(1.-.82*u);
			fade*=.82*(1.-smoothstep(.3,.76,age*2.+u*r));
		}
		heat=INK_STROKE;
		if(kind==TWIN && k>=6.){
			float a=u*(2.91+.53*r)+age*2.76-.81;
			offset=vx*sin(a)+vy*cos(a);
			p=Y*.86+vx*(.33+grow*.57)+offset*(.54+.056*(k-6.)+.37*grow)-face*.42;
			w=(.069+.134*r)*swell*(1.-.81*u);
			color=k<8.?vec3(.27,.025,.035):mix(SUN,IVORY,u);
		}
		fade*=1.-smoothstep(.17,.67,age);
	}else if(kind==ARSENAL){
		// 剑阵的实体刃面从石板拔出。外环的金色碎芒沿剑身上行。
		float th=PI*.5+(mod(k,7.)+.5)*TAU/7.;
		vec3 base=radial(th);
		float rise=smoothstep(.0,.21,age-.032*base.z);
		p=base*(1.06+u*.26)+Y*(.09+u*rise*(1.37-.42*base.z));
		p+=vx*sign(dot(base,vx))*.21*max(.0,dot(base,face));
		if(k>=7.)p+=vx*.079;
		w=.032*swell*rise;
		color=mix(SUN,IVORY,u);
		heat=.91;
		fade*=.64*(1.-smoothstep(.13,.51,age));
	}else if(kind==PINWHEEL){
		float lane=mod(k,4.);
		float a=lane*PI*.5-age*9.6-u*1.13;
		vec3 tilt=normalize(vy+face*.56);
		vec3 ray=vx*cos(a)+tilt*sin(a);
		offset=tilt*cos(a)-vx*sin(a);
		p=Y*.76+face*.21+ray*(.11+grow*.74+u*(.89+.47*grow));
		p-=face*.77*smoothstep(.91,1.14,p.y);
		w=(k<4.?.24:.036)*swell*(1.-.84*u);
		if(k>=4.)p+=offset*(k<8.?.23:-.25)*swell;
		if(k>=12.){
			offset=radial(u*5.4+age*4.+k*PI);
			p=Y*(.09+u*.61)+offset*(.43+grow*1.37);
			w=.074*swell;
		}
		color=mix(vec3(.018,.13,.61),ICE,min(1.,.05+u+r*.31));
		heat=.87;
		fade*=1.-smoothstep(.27,.91,age);
	}else if(kind==WAKE){
		// 副目标仅承受外扩气浪，避免生成第二枚同强度的风刃。
		float a=k*2.4+u*3.12+age*2.76;
		offset=radial(a);
		p=Y*(.06+u*(.53+.83*grow))+offset*(.53+grow*.42)+axis*grow*.34;
		w=k<6.?.069*swell:.0;
		color=mix(color,ICE,.51);
		fade*=.81*(1.-smoothstep(.16,.73,age));
	}else if(kind==FIRE || kind==DRAGON){
		// 低位爆燃和卷起的火星受入射方向偏置，留出主火舌的负形。
		float lift=(.69+.68*r)*(.31+.69*burst);
		if(dot(dir,face)>.21)lift*=.57;
		float bend=sin(angle+u*6.8-age*9.)*.22;
		p=dir*(.14+.58*grow+.16*swell)+tang*bend*u+axis*u*.38;
		p.y=.02+u*lift+.38*age*age;
		offset=normalize(vx+tang*.47);
		w=(.119+r*.137)*(1.-u)*(.16+.91*swell);
		color=mix(vec3(1.,.72,.042),vec3(.95,.027,.012),smoothstep(.13,.86,u+.32*f));
		heat=INK_STROKE;
		if(k>=7.){
			float a=u*3.56+age*5.+k*.43;
			offset=radial(a);
			p=offset*(.36+grow*.51)+Y*(.17+u*(.62+.49*r))+axis*u*.29;
			w=(kind==DRAGON?.083:.036)*swell*(1.-.64*u);
			color=mix(vec3(.86,.005,.014),SUN,.21+.74*r);
		}
		fade*=1.-smoothstep(.31,.79,age);
	}else if(kind==STORM || kind==THUNDER){
		// 一条斜劈的雷干和枝杈，神罚则在身后同时立起三根直雷柱。
		float beat=floor(age*15.);
		float root=k<2.?u:.05*(4.+mod(k*7.,13.));
		float trunk=kind==STORM?-.09-.87*root-.48*smoothstep(.02,.47,root):(mod(k,3.)-1.)*.72;
		if(kind==THUNDER && k<9.)root=u;
		float bend=bolt(root,beat+(kind==STORM?.0:mod(k,3.)));
		p=Y*(root*3.21+.06)+vx*(trunk+.53*bend)-face*.21;
		w=(k<1.?.044:.022)*(.41+.62*swell);
		if(kind==STORM && k>=2. && k<9.){
			float h=mod(k,2.)*2.-1.;
			p+=vx*(h*u*(.26+.96*r)+bolt(u,k+beat)*.28)-Y*u*(.3+.74*f);
			w=.031*(1.-u);
		}else if(k>=9.){
			p=dir*u*(.61+grow*1.53)+tang*bolt(u,k+beat)*.39;
			p.y=.16*swell;
			offset=tang;
			w=.058*(1.-u);
		}
		color=mix(vec3(.12,.23,.93),ICE,.23+.66*r);
		if(kind==THUNDER){
			if(k>=3. && k<9.){
				float a=u*TAU+k;
				offset=radial(a);
				p=offset*(.54+.61*grow+.27*mod(k,2.))+Y*(.04+.21*(k-3.));
				w=.039*swell;
			}
			color=mix(SUN,IVORY,r);
		}
		heat=1.;
		fade*=(.82+.18*cos(beat*PI))*(1.-smoothstep(.23,.61,age));
	}else if(kind==PINION){
		// 蓄势的逆羽在接触点翻向来势前方。先看见整束，后断成电枝落地。
		float beat=floor(age*17.);
		float open=smoothstep(.0,.14,age);
		if(k<10.){
			float lane=mod(k,5.)-2.;
			float a=lane*(.133+.07*open)-.23-.11*step(1.5,lane)*open;
			vec3 ray=vx*cos(a)+vy*sin(a);
			offset=vy*cos(a)-vx*sin(a);
			float reach=(1.13+.78*open)*(1.-.139*abs(lane));
			float slide=.43*smoothstep(.12,.42,age);
			float run=slide+u*reach;
			p=Y*.77-vx*.22+face*.168+ray*run+offset*(bolt(u,beat+lane)*.17+.028*lane*swell);
			w=(k<5.?.086:.053)*quill(u,lane+2.)*(1.-.62*open);
			color=k<5.?NAVY:mix(ICE,vec3(.06,.22,.96),u*.83);
			heat=k<5.?INK_STROKE:1.;
			fade*=1.-smoothstep(.13,.39,age);
		}else if(k<12.){
			// 指尖离开前保留一记极短的两色交叉闪。
			vec3 ray=k<11.?vx-vy*.57:vy+vx*.57;
			offset=cross(face,ray);
			p=Y*.79-vx*.228+face*.205+ray*(u-.5)*(.44-.21*open);
			w=.061*swell*swell;
			color=ICE;
			heat=1.;
			fade*=1.-smoothstep(.025,.13,age);
		}else{
			float lane=k-12.;
			p=axis*(.29+.19*lane+u*(.45+.41*lane)+bolt(u,beat+lane)*.24);
			p.y=.77*(1.-u)+swell*(.077+.21*bolt(u,beat));
			p-=face*.12;
			w=.019*swell*(1.-.69*u);
			color=mix(ICE,color,r);
			heat=1.;
			fade*=smoothstep(.04,.17,age)*(1.-smoothstep(.21,.46,age));
		}
	}else if(kind==VOLT || kind==LANCE){
		float beat=floor(age*14.);
		float root=k<2.?u:.05*(4.+mod(k*7.,12.));
		float run=root*(kind==LANCE?2.41:1.91)-.31;
		float zig=kind==LANCE?-.04*root:bolt(root,beat)*.39-.08*root;
		p=Y*.81+vx*run+vy*zig+face*.17;
		offset=vy;
		w=(k<1.?.056:.021)*(.11+swell)*(1.-u*.84);
		color=k<1.?vec3(.068,.17,.91):mix(vec3(.16,.41,1.),ICE,.43+.49*r);
		if(kind==LANCE && k>=2. && k<6.){
			float a=k*PI*.5+u*2.8;
			vec3 turn=Y*cos(a)+cross(axis,Y)*sin(a);
			p=Y*.79+axis*(.16+.74*grow)+turn*(.23+.06*k+.18*grow);
			offset=axis;
			w=.052*swell;
		}else if(k>=2. && k<10.){
			float h=mod(k,2.)*2.-1.;
			float yaw=.81*f+.07;
			vec3 fork=vy*h+vx*yaw;
			offset=normalize(vx-vy*h*yaw);
			p+=fork*u*(.17+.79*r)+offset*bolt(u,beat+k)*.19;
			w=(.014+.026*f)*(1.-u)*(.72+.31*swell);
			fade*=step(.26,seed(k+beat));
		}else if(k>=10.){
			p=dir*u*(.61+.81*grow)+tang*bolt(u,beat+k)*.21;
			p.y=.13*abs(sin(PI*u*3.));
			offset=tang;
			w=.029*(1.-u);
		}
		float surge=1.-smoothstep(.0,.24,abs(u-fract(age*5.)));
		color=mix(color,ICE,surge);
		w*=1.+.54*surge;
		heat=1.;
		fade*=(.84+.16*cos(beat*PI))*(1.-smoothstep(.13,.51,age));
	}else if(kind==PALMS){
		// 主目标后方的实体木臂按扇面展开，其余目标只受掌风波及。
		float lane=mod(k,7.);
		float angle_fan=(lane-3.)*.425;
		float reach=smoothstep(.0,.16,age+.11-.019*abs(lane-3.));
		vec3 forearm=vy*cos(angle_fan)+vx*sin(angle_fan);
		vec3 wrist=vx*cos(angle_fan)-vy*sin(angle_fan);
		float lengthwise=.46+.94*reach;
		p=Y*.23-face*.46;
		if(k<7.){
			p+=forearm*(.33+u*lengthwise)+wrist*.18*swell;
			offset=wrist;
			w=.034*reach*swell;
			color=mix(vec3(.043,.58,.36),SUN,.64*u);
		}else{
			float a=(lane-3.)*.426+(u-.5)*.41;
			offset=vy*cos(a)+vx*sin(a);
			p+=offset*(lengthwise+.49);
			w=.022*reach*sqrt(swell);
			color=SUN;
		}
		fade*=1.-smoothstep(.32,.73,age);
	}else if(kind==WOOD || kind==PETALS){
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
		if(kind==PETALS){
			if(k<7.){
				p+=stem*.24*swell;
				p.y*=.72;
				w*=.48;
			}else{
				p=stem*(.23+.92*u)+Y*(.17+burst*(.18+u*u*.71));
				offset=cross(stem,Y);
				w=.19*swell;
				color=mix(vec3(.93,.12,.35),vec3(1.,.82,.69),u);
				heat=.43;
			}
		}
	}else if(kind==REAP || kind==ABYSS){
		// 魂刃的断面横向分开，冥棘则由外向内合拢。
		float a=k*TAU/14.+age*.91;
		float distance_to_core=kind==ABYSS?1.-.69*burst:.48+.83*grow;
		vec3 ray=vx*cos(a)+vy*sin(a);
		offset=vy*cos(a)-vx*sin(a);
		p=Y*.79-face*.51+ray*(distance_to_core+u*(.31+.46*r))+offset*swell*.21;
		w=(kind==ABYSS?.204:.072)*swell*(1.-u);
		color=mod(k,2.)<1.?vec3(.12,.031,.21):mix(vec3(.49,.069,.67),IVORY,u);
		heat=INK_STROKE;
	}else if(kind==SEVER || kind==RIFT){
		// 血戒落刃沿竖向合闸。相位滑剑将同一条斩线切进错位平面。
		if(kind==SEVER){
			float h=mod(k,2.)*2.-1.;
			float drop=1.-smoothstep(.0,.24,age);
			if(k<4.){
				p=Y*(.13+u*1.82)+vx*h*(.61+.08*floor(k*.5))-face*.86;
				w=(k<2.?.037:.017)*sqrt(swell);
			}else if(k<9.){
				p=Y*(.14+.41*drop+.21*u+.042*(k-4.))+vx*(u-.36)*1.47+face*.11;
				offset=Y;
				w=(k<6.?.067:.019)*sqrt(swell);
			}else{
				float a=u*1.11+k*TAU/5.+age*1.43;
				offset=vx*cos(a)+vy*sin(a);
				p=Y*.91+offset*.78-face*.65;
				w=.027*swell;
			}
			color=mod(k,2.)<1.?vec3(.17,.015,.093):vec3(.96,.036,.14);
			heat=mod(k,2.)<1.?.0:.56;
		}else{
			float x=(u-.5)*.97+(k-7.)*.136+.42*grow;
			p=Y*.79+vx*x+vy*((k-7.)*.092+.29*u)+face*(.15+r*.19);
			offset=vy;
			w=(.021+.045*r)*swell;
			color=mix(vec3(.076,.036,.19),COLOR.rgb,mod(k,2.));
			heat=.47;
		}
		fade*=1.-smoothstep(.29,.79,age);
	}else if(kind==CLAW || kind==SOLAR || kind==SHADOW){
		float sign_y=mod(beat_index,2.)*2.-1.;
		float q=u*2.-1.;
		vec3 run=vx+vy*sign_y*.49;
		offset=normalize(vy-vx*sign_y*.49);
		p=Y*.79+face*.19+run*(q*.91+grow*.49)+offset*(.036*k-.11);
		w=(k<1.?.14:.036)*swell;
		if(kind==CLAW){
			p+=offset*(mod(k,3.)-.79)*.21+vx*(swell*.25);
			w=(k<3.?.091:.023)*swell*(1.-.69*u);
			color=mix(vec3(.59,.012,.11),SUN,u);
		}else if(kind==SOLAR){
			float a=2.28*u-1.25+beat_index*PI+age*2.3;
			offset=vx*cos(a)+vy*sin(a);
			p=Y*.8+face*.13+offset*(.41+.44*grow+.11*k);
			color=mix(vec3(.94,.139,.018),SUN,r);
			if(k>4.)w=.0;
		}else{
			color=k<2.?vec3(.026,.056,.14):mix(vec3(.018,.94,.71),ICE,r);
			heat=k<2.?0.:.78;
		}
		if(k>4.)fade*=.31*smoothstep(.02,.12,age);
	}else if(kind==BARRAGE || kind==COIL || kind==DRILL){
		float a=angle+u*4.2+age*7.;
		offset=Y*cos(a)+cross(axis,Y)*sin(a);
		p=Y*.79+axis*(u*1.51-.39+grow*.42)+offset*(.15+.41*swell);
		w=(k<4.?.071:.024)*swell*(1.-u*.73);
		if(kind==BARRAGE){
			float skew=mod(beat_index,2.)-.5;
			float lane=mod(k,3.)-1.;
			p=Y*.81+vx*(u-.44+grow*.58)+vy*(lane*.24+skew*u*.72)+face*.17;
			offset=normalize(vy-vx*skew);
			w=(k<3.?.096:.023)*swell*(1.-.89*u);
		}else if(kind==DRILL){
			p-=offset*(.33*u);
			color=mod(k,2.)<1.?vec3(.16,.029,.064):mix(COLOR.rgb,SUN,u);
		}else color=mix(vec3(.083,.26,.68),ICE,r);
		heat=.76;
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
	}else if(kind==PRISM){
		// 星棱解体，六块双面晶片穿出，前景留一枚十字星。
		if(k<12.){
			float a=mod(k,6.)*PI/3.+age*.71+.12;
			vec3 ray=vx*cos(a)+vy*sin(a);
			offset=vy*cos(a)-vx*sin(a);
			p=Y*.79+ray*(.29+grow*.57+u*(.46+.51*mod(k,2.)))-face*.2;
			float bevel=1.-abs(2.*u-1.);
			w=.088*bevel;
			p+=offset*w*(k<6.?1.:-1.);
			color=k<6.?vec3(.29,.027,.57):vec3(.89,.47,1.);
			heat=.15;
		}else{
			p=Y*.76+face*.14+(k<13.?vx:vy)*(u-.5)*1.47;
			offset=k<13.?vy:vx;
			w=.054*swell*swell;
			heat=1.;
		}
	}else if(kind==MOTH || kind==DUSK){
		// 星屑沿翅根抛离。翼面由召唤网格单独折叠。
		float h=mod(k,2.)*2.-1.;
		vec3 ray=vx*h+vy*(r-.36);
		p=Y*.91+ray*(.47+.61*grow+.14*f)+vy*.49*age-face*.22;
		if(k<6.){
			offset=vy;
			p+=vx*h*(u-.5)*.26;
			w=.043*swell*swell;
		}else{
			p+=vy*(u-.5)*.34;
			w=.039*swell*swell;
		}
		color=mix(SUN,IVORY,r);
		heat=.82;
		fade*=smoothstep(.0,.13,age)*(1.-smoothstep(.39,.74,age));
	}else if(kind==ECLIPSE){
		// 逆向收束至暗核，再留一圈撕开的日冕。
		float a=k*2.4+u*2.26-age*4.;
		offset=vx*cos(a)+vy*sin(a);
		p=Y*.88+offset*(.65+.22*burst+(1.-grow)*u*.61)-face*.47;
		w=k<5.?.42:.048*swell;
		color=k<5.?vec3(.062,.017,.13):mix(vec3(.71,.17,.88),IVORY,u);
		heat=k<5.?0.:.59;
		if(k>=10.)p+=offset*grow*u*.87;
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
	}else if(kind==GATE || kind==CHIME || kind==FORGE){
		// 实体法器占主轮廓，带状网格只表现穿过门柱的封索、余音和锻火。
		if(kind==GATE){
			float h=mod(k,2.)*2.-1.;
			p=vx*(u-.5)*1.13+Y*(.27+.09*h*(2.*u-1.)+.072*k)+face*(k<4.?.24:-.17);
			offset=Y;
			w=k<7.?.023*sqrt(swell):.0;
			color=mod(k,2.)<1.?vec3(.91,.048,.015):SUN;
			fade*=smoothstep(.0,.13,age);
		}else if(kind==CHIME){
			float lane=floor(k*.5);
			float a=mod(k,2.)*PI+u*3.;
			offset=radial(a);
			p=-vx*.41+offset*(.37+grow*(.68+.19*lane))+Y*(.12+.14*lane);
			w=.038*swell;
			color=mix(SUN,IVORY,r);
			fade*=1.-smoothstep(.13,.75,age+.026*lane);
		}else{
			float a=u*3.+k*2.4+age*5.;
			offset=radial(a);
			p=-vx*.83+Y*(.12+u*1.31+.52*grow)+offset*(.18+.25*grow);
			w=.052*(1.-u)*swell;
			color=mix(SUN,ICE,r);
		}
	}else if(kind==VERDICT){
		// 七支翼枪的细长落迹。停住后由下而上撤去光束。
		float lane=mod(k,7.)-3.;
		float drop=1.-smoothstep(.0,.19,age-.02*abs(lane));
		p=vx*lane*(.47+.09*u)+Y*(.31+drop+.11*k+u*.82)-face*.74;
		w=(k<7.?.029:.018)*swell;
		color=mix(SUN,IVORY,u);
		fade*=1.-smoothstep(.09,.49,age);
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
	}else if(kind==TIDE || kind==GIANT){
		// 涡核锁在掌胸之间，沿入射轴喷出逐级扩张的螺旋气柱。
		float a=k*2.4+age*11.+u*(2.18+1.42*r);
		vec3 turn=cross(axis,Y)*cos(a)+Y*sin(a);
		if(k<1.){
			offset=vx;
			p=Y*.78-axis*.19+face*.27+vy*(u-.5)*.37;
			w=.151*sqrt(swell);
			fade*=1.-smoothstep(.04,.26,age);
		}else if(k<4.){
			offset=vx*cos(a)+vy*sin(a);
			p=Y*.78-axis*.19+face*.18+offset*(.064+u*.21);
			w=.036*swell*(1.-.4*u);
			fade*=1.-smoothstep(.08,.39,age);
		}else if(k<11.){
			float radius=.088+(.29+.22*r)*u+.35*grow;
			p=Y*.78+turn*radius+axis*(.29*grow+u*(.76+.62*f)-.17);
			offset=normalize(turn+axis*.31);
			w=(.025+.061*r)*swell*(1.-.79*u);
		}else{
			offset=normalize(turn*.46+axis);
			p=Y*.78+turn*(.19+.49*grow+.073*(k-11.))+axis*(.13+.29*(k-11.)+grow*.97);
			w=.031*swell;
		}
		color=mix(vec3(.019,.27,.84),ICE,.17+.69*f);
		heat=.89;
		if(k<1.){
			heat=WHIRL;
			color.r=age;
		}
		if(kind==GIANT){
			p=Y*.78+(p-Y*.78)*1.45;
			w*=1.21;
		}
		fade*=1.-smoothstep(.28,.74,age);
	}else if(kind==INSCRIBE || kind==UNSEAL){
		float converge=smoothstep(.0,.42,age);
		float split=smoothstep(.39,.79,age);
		float a=floor(k*.25)*TAU/3.+converge*1.22;
		offset=vx*cos(a)+vy*sin(a);
		vec3 palm=vx*.62+Y*.83+face*.17;
		if(kind==INSCRIBE){
			vec3 ray=mod(k,2.)<1.?vx:vy;
			p=palm+offset*(1.-converge)*.89+ray*(2.*u-1.)*(.19+.23*converge);
			offset=mod(k,2.)<1.?vy:vx;
			w=.07*swell*swell*(1.-split);
		}else{
			p=palm+offset*(.08+split*(.62+.63*f)+u*.34);
			offset=normalize(cross(offset,face));
			w=.041*swell*(1.-split)*smoothstep(.31,.4,age);
		}
		color=mix(SUN,IVORY,f);
		heat=1.;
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
	}else if(kind==WARD){
		// 护盾拦截点偏向来袭的一侧，波纹从切点沿弧面传开。
		vec3 span=normalize(cross(axis,Y)-axis*.37);
		vec3 tap=Y*.8-axis*.62;
		float a=k*PI/3.;
		if(k<6.){
			float reach=.11+.76*grow;
			a+=u*1.04;
			offset=span*cos(a)+Y*sin(a);
			p=tap+offset*reach+axis*.31*reach*reach;
			w=.042+.07*(1.-grow);
		}else if(k<12.){
			p=tap+Y*(u-.5)*1.48+axis*.29*(1.-swell);
			p+=span*(k-8.5)*.21;
			offset=span;
			w=.105*sqrt(swell);
			fade*=.42;
			heat=.3;
		}else{
			a=u*TAU;
			offset=span*cos(a)+Y*sin(a);
			p=tap+offset*(.66+.13*(k-12.))+axis*.13;
			w=.036;
		}
		fade*=1.-smoothstep(.23,.84,age);
	}else if(kind==IMMUNE){
		// 免疫时来势沿两侧消解，不出现红色破片或放射伤痕。
		float h=mod(k,2.)*2.-1.;
		float a=h*(u*PI+age*.8);
		offset=normalize(-axis*cos(a)+cross(axis,Y)*sin(a));
		p=offset*(.58+.31*grow)+Y*(.79+(u+age-.45)*(.31+.12*k));
		w=(k<2.?.089:.036)*swell*(1.-age);
		color=mix(color,IVORY,r);
		heat=.89;
	}else if(kind==GUARD || kind==BELL || kind==BLESSING){
		// 授盾时弧面从脚下向顶点合拢。
		float a=mod(k,6.)*PI/3.+.23;
		vec3 panel=radial(a);
		float latitude=PI*u*(.06+.94*grow);
		p=panel*.88*sin(latitude)+Y*(.89-.87*cos(latitude));
		offset=cross(panel,Y);
		w=.04*sqrt(swell);
		if(k>=6. && k<12.){
			w=.43*sin(latitude);
			fade*=.24;
		}else if(k>=12.){
			offset=radial(u*TAU);
			p=offset*(.74+.11*(k-12.))+Y*(.11+.54*grow);
			w=.038;
		}
		heat=.71;
		if(kind==BLESSING){
			color=mix(IVORY,SUN,r);
			if(k>=6. && k<12.){
				vec3 tip=radial(a);
				p=tip*(.33+u*.74)+Y*(.29+.66*u*u+.21*grow);
				offset=cross(tip,Y);
				w=.19*swell;
				fade*=2.08;
			}
		}
	}else if(kind==REWIND){
		// 表盘悬在席位后方，长短针逆走时将光粒收回脚下。
		float a=k*TAU/12.;
		p=vy*.93-face*.49;
		if(k<12.){
			vec3 mark=vx*cos(a)+vy*sin(a);
			p+=mark*(.94+.23*(1.-grow)-u*(mod(k,3.)<1.?.26:.13));
			offset=vy*cos(a)-vx*sin(a);
			w=.037*swell;
		}else{
			a+=grow*(k<13.?TAU:TAU*.31);
			p+=(vx*cos(a)+vy*sin(a))*u*(k<13.?.93:.63);
			offset=vy*cos(a)-vx*sin(a);
			w=.058*swell;
		}
		color=mix(vec3(.28,.061,.71),IVORY,.23*u);
		heat=.94;
	}else if(kind==SPRING){
		// 回春在足边舒展双层花瓣，两层相错半瓣。
		float a=k*TAU/7.+age*.74+(k<7.?.0:PI/7.);
		float reach=k<7.?.97:.69;
		vec3 stem=radial(a);
		p=stem*u*reach*(.48+.83*grow)+Y*(.04+u*u*(1.17-.72*grow));
		if(k>=7.)p.y+=u*.43;
		offset=cross(stem,Y);
		w=.31*swell*reach;
		color=mix(k<7.?vec3(.037,.51,.35):vec3(.94,.34,.63),IVORY,u);
		heat=.47;
	}else if(kind==HEAL){
		// 六瓣花萼托住双螺旋上升的生命流，十字留在轮廓两侧。
		float a=k*PI/3.+key;
		if(k<6.){
			vec3 stem=radial(a);
			offset=cross(stem,Y);
			p=stem*(.19+u*(.22+.66*grow))+Y*(.03+u*u*(.76-.34*grow));
			w=.197*swell;
			color=mix(vec3(.018,.55,.49),vec3(.76,1.,.53),u);
		}else if(k<10.){
			a+=u*2.8+age*3.51;
			offset=radial(a);
			p=offset*(.64+.29*u)+Y*(.07+(1.24*grow+.65)*u);
			w=.067*swell;
			color=mix(color,IVORY,u*.53);
			fade*=.74;
		}else{
			float sign_x=k<12.?1.:-1.;
			bool along=mod(k,2.)<1.;
			offset=along?vx:vy;
			p=vx*sign_x*.86+Y*(.54+.83*grow+.18*sign_x)+face*.23;
			p+=(along?vy:vx)*(u-.5)*.33;
			w=.046;
			color=vec3(.0,.68,.47);
		}
		heat=.72;
	}else if(kind==CLONE){
		// 分身各自落在一团横向翻开的烟里，聚气保留向内吸入的运动方向。
		float h=mod(k,2.)*2.-1.;
		float a=angle+u*4.14+age*3.3;
		offset=vx*cos(a)+vy*sin(a);
		p=vx*h*(.31+.61*grow)+vy*(.23+.26*f+.23*age)+offset*(.16+.13*r);
		p.y=max(.0,p.y);
		w=(.046+.11*r)*swell;
		color=mix(vec3(.22,.39,.52),IVORY,r);
		heat=-.54;
		fade*=.71*(1.-smoothstep(.14,.69,age));
	}else if(kind==CHARGE){
		float a=k*2.4+u*1.9+age*2.24;
		offset=radial(a);
		p=offset*((.81+.23*r)*(1.-u*.67))+Y*(.13+u*(.97+f));
		w=.09*swell;
		heat=.75;
	}else if(kind==PARRY || kind==COUNTER){
		float h=mod(k,2.)*2.-1.;
		p=Y*.74+face*.14-vx*.56+(vx*h+vy)*(u-.5)*(.66+.19*grow);
		offset=normalize(vy-vx*h);
		w=(k<2.?.066:.017)*swell;
		if(k>=2.)p+=offset*(r-.5)*grow*.48;
		if(k>=6.)w=.0;
		color=mix(color,IVORY,u);
		heat=.94;
		fade*=1.-smoothstep(.17,.67,age);
	}else{
		float a=k*TAU/14.+key;
		vec3 ray=vx*cos(a)+vy*sin(a);
		offset=vy*cos(a)-vx*sin(a);
		p=Y*.8+face*.24+ray*(u*(.46+.66*r)+grow*.72);
		w=.15*(1.-u)*(.5+.51*f);
		heat=.92;
	}
	// 终结时最末六枚火星变为两道方向明确的破墨和碎锋。
	if(power>.9 && i>=37.){
		float n=i-37.;
		float side=mod(n,2.)*2.-1.;
		vec3 cut=vx+vy*(.17+.067*n);
		p=Y*.78+face*.16+cut*side*(.23+.39*grow+u*(.43+.57*f));
		offset=vy-vx*.27;
		p+=offset*(.078*sin(n*2.4)+.022*swell);
		w=(.014+.029*r)*(.13+swell)*(1.-u)*(1.-age);
		color=n<2.?IVORY:(n<4.?mix(NAVY,color,.3):color);
		heat=n>=2. && n<4.?.0:1.;
		fade*=.82*(1.-smoothstep(.18,.62,age));
	}
	vec3 local=(p+offset*edge*w)*(1.+.1*power);
	vec2 screen=vec2(dot(local,vx),dot(local,vy));
	if(kind==BASIC && contact>1.24){
		// 高位刀花缩在刃侧，给被击者的眼睛留白。
		fade*=1.-smoothstep(.13,.53,length(screen-vec2(0.,contact)));
	}else{
		float portrait=length(screen-vec2(.083,1.36));
		fade*=.11+.89*smoothstep(.22,.57,portrait);
		if(kind==COMET || kind==VOLT || kind==PINION || kind==BASIC || kind==TIDE || kind==PRESSURE || kind==SEVER || kind==PARRY || kind==CUT){
			fade*=1.-.97*smoothstep(.99,1.25,screen.y)*(1.-smoothstep(.24,.65,screen.x));
		}
	}
	paint=vec4(color,fade);
	VERTEX=(VIEW_MATRIX*vec4(center+local*size,1.)).xyz;
}
