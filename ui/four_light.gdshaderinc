// 与战场的脚点投影共用坐标。x 向右，y 向上，z 朝向镜头，以画幅高度为单位。
uniform vec3 lamp_position;
uniform vec3 lamp_energy;

vec3 floor_at(vec2 p, float aspect) {
	float s = .62 + .54*p.y;
	return vec3((p.x-.5)*aspect/s, 0., (p.y-.54)/(.545*s));
}

vec3 receive(vec3 base, vec3 p, vec3 n, float gloss) {
	vec3 dir = lamp_position-p;
	float d = max(.003,length(dir));
	dir /= d;
	float diffuse = max(dot(n,dir),0.);
	float spec = pow(max(dot(n,normalize(dir+vec3(0.,.55,.84))),0.),gloss);
	float falloff = (1.-smoothstep(.22,.75,d))/(1.+55.*d*d);
	vec3 reflected = (base+.082)*diffuse + .19*spec;
	vec3 added = lamp_energy * falloff * reflected;
	return base + added/(1.+added*1.32);
}
