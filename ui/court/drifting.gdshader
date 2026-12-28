shader_type particles;
render_mode disable_force, disable_velocity;

uniform bool cinders;
uniform int serial=0;
uniform int barrier=0;
uniform vec4 pulses[32];
uniform vec2 flow;
uniform vec4 swirl;
uniform vec3 viewer;

float rnd(float x){
	return fract(sin(x*91.231+53.818)*1421.287);
}
void start(){
	float i=float(INDEX);
	vec3 p=vec3((rnd(i)-.5)*16.,i<70.?(.3+6.*rnd(i+88.)):.015,(rnd(i+178.)-.5)*12.);
	TRANSFORM=mat4(1.);
	TRANSFORM[3].xyz=p;
	VELOCITY=vec3(0.);
	CUSTOM=vec4(0.,rnd(i+319.)*TAU,0.,float(serial));
	if(cinders)COLOR=vec4(1.,.89,.65,1.);
	else {
		float t=mod(i,5.);
		if(t<1.)COLOR=vec4(.82,.24,.08,1.);
		else if(t<2.)COLOR=vec4(.98,.57,.11,1.);
		else if(t<3.)COLOR=vec4(.72,.15,.06,1.);
		else if(t<4.)COLOR=vec4(.94,.73,.21,1.);
		else COLOR=vec4(.87,.34,.08,1.);
	}
}
void process(){
	float i=float(INDEX);
	float dt=min(.18,DELTA);
	float t=flow.x;
	vec3 p=TRANSFORM[3].xyz;
	if(int(CUSTOM.w)<barrier){
		VELOCITY=vec3(0.);
		CUSTOM.w=float(barrier);
	}
	for(int j=0;j<32;j++){
		if(j>=serial-int(CUSTOM.w))break;
		vec4 s=pulses[(serial-1-j)%32];
		vec2 d=p.xz-s.xy;
		float falloff=1.-smoothstep(.0,s.w,length(vec3(d,p.y)));
		vec2 outward=d/max(.001,length(d));
		VELOCITY+=vec3(outward.x,.38+rnd(i)*.57,outward.y)*s.z*falloff;
	}
	CUSTOM.w=float(serial);
	if(cinders){
		p.y=mod(p.y+dt*(.35+cos(i)*.15),6.);
		p.x+=sin(t*1.7+i)*.42*dt;
		VELOCITY*=exp(-3.*dt);
	}
	if(swirl.w>0.){
		vec3 d=swirl.xyz-p;
		vec3 tangent=vec3(-d.z,0.,d.x)/max(.001,length(d.xz));
		float strength=swirl.w*(1.-smoothstep(.01,16.,dot(d,d)));
		VELOCITY+=(d*10.7+tangent*22.+vec3(0.,5.,0.))*strength*dt;
	}
	if(cinders)CUSTOM.xyz+=vec3(1.,.73,2.)*dt;
	else if(p.y>.017||VELOCITY.y>.06){
		vec3 breeze=vec3(.72+flow.y*1.45+.53*cos(i+t),-.8-.31*sin(t*3.+i),.95*sin(i*1.8+t));
		VELOCITY=mix(VELOCITY,breeze,1.-exp(-dt*1.54));
		CUSTOM.xyz+=vec3(2.1+mod(i,3.),.59+length(VELOCITY)*.62,1.272+sin(i))*dt;
	}else{
		VELOCITY.y=0.;
		VELOCITY*=exp(-dt*4.8);
		CUSTOM.xz*=1.-min(1.,14.*dt);
	}
	p+=VELOCITY*dt;
	if(p.y<.015){p.y=.015;VELOCITY.y=max(0.,-VELOCITY.y*.21);}
	bool sky=i<70.;
	if(abs(p.x)>9.1||abs(p.z)>7.4||(sky&&p.y<.017&&length(VELOCITY)<.3)){
		p=vec3(-8.+rnd(i+t)*(sky?8.55:16.),sky?5.8+rnd(i+121.+t)*3.2:.015,-6.9+rnd(i+t+34.)*11.5);
		VELOCITY=vec3(0.);
	}
	CUSTOM.xyz=mod(CUSTOM.xyz+PI,TAU)-PI;
	float s=(cinders?.019:.048)+rnd(i+156.)*(cinders?.032:.074);
	// 贴近镜头的叶片缩至不可见，避免比眼睛更大的前景碎片切过脸部。
	s*=max(.001,smoothstep(1.75,5.3,distance(viewer,p)));
	if(sky&&!cinders)s*=1.-.62*smoothstep(.21,.64,p.y)*smoothstep(1.15,2.7,p.z);
	vec3 a=sin(CUSTOM.xyz),b=cos(CUSTOM.xyz);
	TRANSFORM[0].xyz=vec3(b.y*b.z+a.y*a.x*a.z,b.x*a.z,-a.y*b.z+b.y*a.x*a.z)*s;
	TRANSFORM[1].xyz=vec3(-b.y*a.z+a.y*a.x*b.z,b.x*b.z,a.y*a.z+b.y*a.x*b.z)*s;
	TRANSFORM[2].xyz=vec3(a.y*b.x,-a.x,b.y*b.x)*s;
	TRANSFORM[3].xyz=p;
}
