// 庭院和尖塔共用 Godot 导出的世界坐标网格，界面和点击仍使用原网页座位。
'use strict'
window.Court3D=(()=>{
  const common=`
precision highp float;
precision highp int;
uniform vec3 eye, rightAxis, upAxis, forwardAxis, sun, lightX, lightY, tint, lamp;
uniform float aspect, clock, night, warm, eclipse, wave;
uniform vec2 center;
uniform vec3 lens;
uniform int kind;
uniform bool shadowPass, tower;
const float PI=3.14159265;
vec3 lightSpace(vec3 p){
  return vec3(dot(p,lightX),dot(p,lightY),-dot(p,sun))/vec3(14.,14.,28.);
}
`
  const vertex=`#version 300 es
${common}
layout(location=0) in vec3 position;
layout(location=1) in vec3 normal;
layout(location=2) in vec2 coord;
layout(location=3) in vec3 color;
out vec3 world;
out vec3 n;
out vec2 uv;
out vec3 albedo;
void main(){
  vec3 p=position;
  uv=coord; albedo=color; n=normal;
  if(kind==6){
    gl_Position=vec4(p.xz,1.,1.);
    world=forwardAxis+(.394/lens.z)*((p.x-lens.x)*aspect*rightAxis+(p.z-lens.y)*upAxis);
    return;
  }
  float wind=.14+.09*sin(clock*1.36)+.1*sin(clock*.64)+.4*pow(.5+.5*sin(clock*.92),6.);
  if(kind==1){
    float dist=length(p.xz-center);
    float pulse=wave*sin(clock*8.-dist*1.6)*exp(-.17*dist);
    float phase=p.x*1.04+p.z*.68;
    float sway=(.09+wind*.3)*(sin(clock*1.75+phase)+.44*sin(clock*2.6+phase*2.3+p.y*1.43));
    p.x+=sway;
    p.y+=.066*sin(phase*2.1+clock*2.4)+sway*.37+pulse*.48;
    p.xz+=(p.xz-center)*.108*pulse;
  }else if(kind==2){
    float phase=clock*2.63-p.x*.73+p.z*.44-uv.y*4.16;
    float sway=sin(phase)+.28*sin(phase*1.74-uv.x);
    float force=wave*exp(-length(p.xz-center)*.186);
    float fold=sin(uv.x*10.+sway*.84-uv.y*2.4);
    float bend=uv.y*(.38+.62*uv.y);
    p.x+=bend*((.126+wind*.4)*sway+.22*wind+force*sign(p.x-center.x));
    p.z+=uv.y*(.053*fold+(.095+wind*.189)*cos(phase-uv.y*1.4));
    p.y+=bend*.055*sway*sway;
    albedo=vec3(.89+.13*fold);
  }else if(kind==4){
    float a=clock*.14;
    p.xy=mat2(cos(a),sin(a),-sin(a),cos(a))*(p.xy-vec2(0.,3.32))+vec2(0.,3.32);
  }
  world=p;
  if(shadowPass){gl_Position=vec4(lightSpace(p),1.);return;}
  vec3 q=p-eye;
  float z=dot(q,forwardAxis);
  gl_Position=vec4(dot(q,rightAxis)/(.394*aspect),dot(q,upAxis)/.394,z*1.002-.36,z);
  gl_Position.xy=gl_Position.xy*lens.z+lens.xy*z;
}`
  const fragment=`#version 300 es
${common}
in vec3 world;
in vec3 n;
in vec2 uv;
in vec3 albedo;
uniform sampler2D skyTex, cloudTex, slate, maple;
uniform highp sampler2DShadow shade;
out vec4 outColor;
float stroke(float d,float w){
  float edge=clamp(fwidth(d)*.65,.002,.041);
  return 1.-smoothstep(w-edge,w+edge,abs(d));
}
vec3 sky(){
  vec3 ray=normalize(world);
  vec2 q=clamp(vec2(.462+.514*atan(atan(ray.x,-ray.z)),.19-1.52*ray.y),.001,.999);
  if(tower){
    vec2 pos=vec2(.5+.54*ray.x,clamp(.067-.36*ray.y,.001,.194));
    return mix(texture(skyTex,pos).rgb,texture(cloudTex,pos).rgb,eclipse);
  }
  vec3 day=texture(skyTex,q).rgb;
  float skyline=smoothstep(.03,.42,q.y);
  day=mix(day*vec3(.965,.96,.978),vec3(.63,.76,.89),.064+.125*skyline);
  day=mix(day,vec3(.105,.184,.405),smoothstep(.11,.48,ray.y)*.71);
  vec3 dusk=mix(day*vec3(.46,.33,.68)+vec3(.19,.041,.036),day*vec3(.91,.62,.46)+vec3(.31,.108,.026),skyline);
  vec3 dark=day*vec3(.114,.15,.4)+vec3(.011,.017,.058);
  vec2 cell=q*vec2(460.,140.);
  float noise=fract(sin(dot(floor(cell),vec2(127.45,53.8)))*5318.11);
  dark+=vec3(.8,.9,1.)*step(.91,noise)*(1.-smoothstep(0.,.19,length(fract(cell)-.5)))*(.65+.35*sin(clock+noise*820.))*(1.-skyline);
  vec3 rgb=mix(mix(day,dusk,warm),dark,night);
  float dist=length((q-vec2(.47+.13*sun.x,.22+.22*(1.-sun.y)))*vec2(3.,1.));
  float haze=(.28+warm*.25)*exp(-dist*4.)+.62*exp(-dist*16.);
  rgb+=mix(vec3(1.,.86-.38*warm,.43),vec3(.55,.73,1.),night)*max(vec3(0.),1.-rgb)*haze*(1.-night*.69);
  rgb=mix(rgb,mix(vec3(1.,.99,.88),vec3(.68,.86,1.),night),1.-smoothstep(.023,.026,dist));
  for(int i=0;i<2;i++){
    float index=float(i);
    vec2 c=vec2(fract(q.x*(3.65-index*1.6)-clock*(.016+index*.012)),(q.y-.214-index*.107)*(10.-index*3.)+.5);
    vec4 bank=texture(cloudTex,clamp(c,0.,1.));
    vec3 light=mix(vec3(1.,.97-.23*warm,.92-.33*warm),vec3(.47,.51,.78),night);
    if(i==0)light*=vec3(.84,.91,1.);
    rgb=mix(rgb,bank.rgb*light,bank.a*(.7+.12*index)*step(abs(c.y-.5),.5));
  }
  return rgb;
}
vec3 paving(vec2 p){
  vec3 stone=texture(slate,p/vec2(7.8,9.)).rgb;
  float fleck=smoothstep(.65,.912,dot(stone,vec3(.25,.61,.14)));
  float drift=sin(p.x*.71+p.y*.37-clock*.17)+.67*sin(p.y*.86-p.x*.295+clock*.11);
  float light=smoothstep(-.56,.52,drift+.51*fleck)*(1.-night);
  vec3 tile=(stone*1.18-.148)*mix(vec3(.649,.741,.845),vec3(.756,.793,.83),light);
  tile*=1.-.13*smoothstep(.68,1.12,max(abs(p.x)*.11,abs(p.y)*.141));
  float d=length(p);
  float a=atan(p.y,p.x+.0001);
  float outer=max(abs(p.x)-8.7,abs(p.y)-6.4);
  float band=max(stroke(d-4.85,.24),stroke(outer,.16));
  float gold=max(max(stroke(d-4.49,.023),stroke(d-5.21,.028)),max(stroke(outer-.12,.021),stroke(outer+.12,.018)));
  float gem=abs(d-4.85)+abs(fract(a*4./PI+.5)-.5)*2.95;
  gold=max(gold,max(stroke(gem-.29,.033),stroke(d-4.85,.025)));
  gold=max(gold,1.-smoothstep(.13,.15,gem));
  float centerline=abs(fract(a*2./PI+.5)-.5);
  float ink=max(stroke(d-1.47,.033),stroke(d-(1.24-2.1*centerline),.065)*smoothstep(.3,.7,d));
  ink=max(ink,stroke(d-.34,.061));
  if(tower){
    tile*=mix(vec3(.42,.322,.532),vec3(.594,.277,.38),eclipse);
    float aisle=p.x+.296*p.y;
    float glass=smoothstep(.05,.91,cos(aisle*1.82))*(1.-smoothstep(2.,7.6,abs(aisle)));
    tile+=glass*(.36+.37*fleck)*mix(vec3(.081,.068,.126),vec3(.144,.047,.042),eclipse);
  }
  tile=mix(tile,vec3(.102,.162,.225)+stone*.14,.81*band+.31*ink);
  vec3 brass=mix(vec3(.49,.345,.219),vec3(.899,.677,.354),fleck);
  return mix(tile,brass,gold*(.58+.28*fleck));
}
void main(){
  vec3 rgb=albedo;
  if(kind==6){outColor=vec4(sky(),1.);return;}
  if(kind==1){
    vec4 leaf=texture(maple,uv);
    if(leaf.a<.47)discard;
    rgb=mix(rgb*leaf.rgb*.946,vec3(.3,.42,.566),smoothstep(11.,28.,length(world-eye))*.16);
  }
  if(shadowPass){outColor=vec4(1.);return;}
  if(kind==2){
    vec2 p=(uv-.5)*vec2(1.,3.);p.y+=.16;
    float gold=max(stroke(length(p)-.292,.024),stroke(abs(p.x)-.42,.015));
    gold=max(gold,stroke(abs(p.x)+abs(p.y)*.53,.113));
    gold=max(gold,stroke(abs(uv.y-.5)-.462,.008));
    rgb=mix(vec3(.034,.084,.24),vec3(.93,.69,.32),gold)*albedo;
  }
  if(kind==5)rgb=paving(world.xz);
  vec3 shadow=lightSpace(world)*.5+.5;
  float lit=0.;
  for(int x=-1;x<=1;x++)for(int y=-1;y<=1;y++){
    lit+=texture(shade,vec3(shadow.xy+vec2(x,y)*.0011,shadow.z-.0016))/9.;
  }
  float diffuse=kind==1?.65:max(0.,dot(n,sun));
  vec3 ambient=mix(mix(vec3(.665,.72,.83),vec3(.78,.56,.59),warm),vec3(.325,.36,.64),night);
  vec3 direct=mix(mix(vec3(.66,.56,.4),vec3(.99,.515,.24),warm),vec3(.27,.29,.52),night);
  if(tower){
    ambient=mix(vec3(.63,.57,.91),vec3(.89,.53,.57),eclipse);
    direct=mix(vec3(.33,.33,.66),vec3(.76,.21,.14),eclipse);
  }
  rgb*=ambient+direct*diffuse*lit;
  if(kind==3)rgb=vec3(1.,.85,.44);
  if(kind==4)rgb+=vec3(.38,.197,.02);
  float reach=length(world-lamp);
  rgb+=tint*max(vec3(0.),1.-rgb*.72)*(.72*exp(-reach*1.26)+.27*exp(-reach*reach*.16));
  outColor=vec4(rgb,1.);
}`

const normalize=v=>{const len=Math.hypot(...v);return v.map(x=>x/len)}
  const cross=(a,b)=>[a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]]
  const combine=(a,b,t)=>a.map((v,i)=>v+b[i]*t)
  const up=[0,1,0],tau=2*Math.PI
  const clamp=x=>Math.max(0,Math.min(1,x))
  const smooth=x=>clamp(x)**2*(3-2*clamp(x))
  const lightColor=hex=>[1,3,5].map(i=>parseInt(hex.slice(i,i+2),16)/255)
  const palette={seal:'#ffd25b',flash:'#ffbd32',vortex:'#40daff',spark:'#a68cff',bloom:'#69e291',ember:'#ff6029',
    phase:'#56fadb',nova:'#dc7fff',heal:'#6affa9',shield:'#68cfff',blink:'#ffe470',charge:'#ffe183',ward:'#fad578',immune:'#9edbff',parry:'#ffd45b',strike:'#ffbf60'}
  let scene=null
  function compile(gl,vertex,fragment){
    const program=gl.createProgram()
    for(const [type,source] of [[gl.VERTEX_SHADER,vertex],[gl.FRAGMENT_SHADER,fragment]]){
      const shader=gl.createShader(type)
      gl.shaderSource(shader,source)
      gl.compileShader(shader)
      if(!gl.getShaderParameter(shader,gl.COMPILE_STATUS))throw Error(gl.getShaderInfoLog(shader))
      gl.attachShader(program,shader);gl.deleteShader(shader)
    }
    gl.linkProgram(program)
    if(!gl.getProgramParameter(program,gl.LINK_STATUS))throw Error(gl.getProgramInfoLog(program))
    return program
  }
  class Stage {
    constructor(canvas,overlay,tower,rig) {
      this.rig=rig
      this.canvas=canvas
      this.ctx=overlay.getContext('2d')
      this.cinema=new CourtCinema(canvas,this.ctx)
      this.tower=tower
      this.age=0
      this.day=.06
      this.goal=null
      this.view=0
      this.tilt=0
      this.clearance=0
      this.eclipse=0
      this.events=[]
      this.stamps=[]
      this.drift=[]
      this.mask=0
      this.enabled=false
      if(!matchMedia('(prefers-reduced-motion: reduce)').matches)this.start()
    }
    init(){
      this.gl=this.canvas.getContext('webgl2',{alpha:false,antialias:false,powerPreference:'low-power'})
      if(!this.gl)return this.fallback(true)
      this.canvas.addEventListener('webglcontextlost',()=>{
        this.loaded=false
        this.fallback(true)
      })
      this.ready=this.load().catch(err=>{
        if(!this.stopped)console.warn('使用静态战场',err)
        this.fallback(true)
      })
    }
    fallback(unavailable=false){
      this.unavailable=unavailable
      this.enabled=false
      this.events=[]
      this.cinema.portrait=null
      this.mask=0
      this.canvas.hidden=true
      this.ctx.canvas.hidden=true
      cancelAnimationFrame(this.task)
    }
    async load(){
      const gl=this.gl
      const names=this.tower?['spire_nave','spire_eclipse','court-slate','court-maple']:['court-peaks','court-cloud','court-slate','court-maple']
      const [data,rigData,...images]=await Promise.all([
        fetch(this.tower?'sanctum.bin':'garden.bin').then(r=>{if(!r.ok)throw Error('mesh');return r.arrayBuffer()}),
        this.rig?fetch('motion.bin').then(r=>{if(!r.ok)throw Error('skeleton');return r.arrayBuffer()}):null,
        ...names.map(async name=>{const img=new Image();img.src=name+'.webp';await img.decode();return img})
      ])
      if(this.stopped)return
      const program=compile(gl,vertex,fragment)
      this.program=program
      // 同一拓扑只上传一次索引，顶点布局按每个属性的浮点数个数描述。
      const mesh=(vertices,layout,index)=>{
        const vao=gl.createVertexArray()
        gl.bindVertexArray(vao)
        gl.bindBuffer(gl.ARRAY_BUFFER,gl.createBuffer())
        gl.bufferData(gl.ARRAY_BUFFER,vertices,gl.STATIC_DRAW)
        const stride=layout.reduce((sum,n)=>sum+n)*4
        let offset=0
        layout.forEach((n,slot)=>{
          gl.vertexAttribPointer(slot,n,gl.FLOAT,false,stride,offset)
          gl.enableVertexAttribArray(slot)
          offset+=4*n
        })
        gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER,index.buffer??=gl.createBuffer())
        if(index.data){
          gl.bufferData(gl.ELEMENT_ARRAY_BUFFER,index.data,gl.STATIC_DRAW)
          index.data=null
        }
        return vao
      }
      if(rigData)this.actors=new CourtActors(gl,compile,this.rig,rigData,mesh)
      gl.useProgram(program)
      this.u=Object.fromEntries('eye rightAxis upAxis forwardAxis sun lightX lightY tint lamp aspect clock night warm eclipse wave center lens kind shadowPass tower skyTex cloudTex slate maple shade'.split(' ').map(k=>[k,gl.getUniformLocation(program,k)]))
      gl.uniform1i(this.u.tower,+this.tower)
      for(let i=0;i<images.length;i++){
        const texture=gl.createTexture()
        gl.activeTexture(gl.TEXTURE0+i)
        gl.bindTexture(gl.TEXTURE_2D,texture)
        gl.texImage2D(gl.TEXTURE_2D,0,gl.RGBA,gl.RGBA,gl.UNSIGNED_BYTE,images[i])
        gl.generateMipmap(gl.TEXTURE_2D)
        gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MIN_FILTER,gl.LINEAR_MIPMAP_LINEAR)
        gl.uniform1i(this.u[['skyTex','cloudTex','slate','maple'][i]],i)
      }
      this.depth=gl.createTexture()
      gl.activeTexture(gl.TEXTURE4)
      gl.bindTexture(gl.TEXTURE_2D,this.depth)
      gl.texImage2D(gl.TEXTURE_2D,0,gl.DEPTH_COMPONENT24,1024,1024,0,gl.DEPTH_COMPONENT,gl.UNSIGNED_INT,null)
      gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_COMPARE_MODE,gl.COMPARE_REF_TO_TEXTURE)
      for(const prop of [gl.TEXTURE_MIN_FILTER,gl.TEXTURE_MAG_FILTER])gl.texParameteri(gl.TEXTURE_2D,prop,gl.LINEAR)
      for(const prop of [gl.TEXTURE_WRAP_S,gl.TEXTURE_WRAP_T])gl.texParameteri(gl.TEXTURE_2D,prop,gl.CLAMP_TO_EDGE)
      gl.uniform1i(this.u.shade,4)
      this.fbo=gl.createFramebuffer()
      gl.bindFramebuffer(gl.FRAMEBUFFER,this.fbo)
      gl.framebufferTexture2D(gl.FRAMEBUFFER,gl.DEPTH_ATTACHMENT,gl.TEXTURE_2D,this.depth,0)
      gl.drawBuffers([gl.NONE]);gl.readBuffer(gl.NONE)
      if(gl.checkFramebufferStatus(gl.FRAMEBUFFER)!==gl.FRAMEBUFFER_COMPLETE)throw Error('shadow buffer')
      gl.bindFramebuffer(gl.FRAMEBUFFER,null)
      const upload=(kind,vertices,indices)=>({kind,vao:mesh(vertices,[3,3,2,3],{data:indices}),count:indices.length})
      const quad=(kind,w,h)=>upload(kind,new Float32Array([[-w,-h],[w,-h],[w,h],[-w,h]].flatMap(([x,z])=>[x,0,z,0,1,0,0,0,1,1,1])),new Uint32Array([0,1,2,0,2,3]))
      this.back=quad(6,1,1)
      this.floor=quad(5,12.5,9.5)
      this.parts=[]
      for(let cursor=0;cursor<data.byteLength;){
        const [kind,n,m]=new Uint32Array(data,cursor,3)
        cursor+=12
        const vertices=new Float32Array(data,cursor,n*11)
        cursor+=44*n
        this.parts.push(upload(kind,vertices,new Uint32Array(data,cursor,m)))
        cursor+=4*m
      }
      this.loaded=true
      // 演出图集异步解码，首帧和低配模式不等待。缺图时继续用笔触和网格。
      if(catalog.runes)for(const [i,id] of ['invocations','rites','accents','techniques'].entries()){
        prepareArt('fx-'+id).then(img=>{this.stamps[i]=img})
      }
      if(this.enabled)this.render()
    }
    start(){
      if(this.stopped||this.enabled||this.unavailable)return
      this.enabled=true
      if(!this.gl)return this.init()
      if(this.loaded)this.render()
    }
    render(){
      this.last=performance.now()
      this.canvas.hidden=this.ctx.canvas.hidden=false
      this.tick(this.last)
    }
    tick(now){
      if(!this.enabled||this.stopped||!this.canvas.isConnected)return
      this.task=requestAnimationFrame(t=>this.tick(t))
      const dt=Math.min(.08,(now-this.last)/1000)
      this.last=now
      this.age+=dt
      if(this.goal!=null){
        const diff=this.goal-this.day
        this.day+=Math.sign(diff)*Math.min(dt*.18,Math.abs(diff))
        if(Math.abs(diff)<.001)this.goal=null
      }else this.day+=dt/124
      this.eclipse+=((this.state==='spire_eclipse'?1:0)-this.eclipse)*Math.min(1,dt*4.)
      this.tilt+=([0,1,-.74][this.view]-this.tilt)*Math.min(1,dt*5)
      const c=this.canvas,over=this.ctx.canvas
      const width=c.parentNode.clientWidth, height=540
      const factor=Math.min(1.5,devicePixelRatio*c.getBoundingClientRect().width/Math.max(1,width))
      if(!width||!factor)return
      if(c.width!==Math.round(width*factor)||c.height!==Math.round(height*factor)){
        over.width=c.width=Math.round(width*factor)
        over.height=c.height=Math.round(height*factor)
        this.ctx.setTransform(factor,0,0,factor,0,0)
        this.drift=[]
      }
      this.draw(width,dt)
    }

    draw(w,dt){
      const gl=this.gl,u=this.u, clock=this.age
      gl.useProgram(this.program)
      const aspect=w/540
      // 七八席后排离树丛更近。召唤补位时逐步靠近，减员时保持构图。
      if(this.crowded&&this.clearance<1)this.clearance=Math.min(1,this.clearance+dt*pref.speed/.46)
      const framing=1-.10*(1-this.tilt)*smooth(this.clearance/.9)
      const radius=Math.max(.46,Math.min(1.1,(1.67-.15*smooth((aspect-2.25)/.69))/aspect))*12.615*framing
      const yaw=this.tilt*.105+.015*Math.sin(clock*.19),pitch=.439+.088*this.tilt
      const forward=[-Math.sin(yaw)*Math.cos(pitch),-Math.sin(pitch),-Math.cos(yaw)*Math.cos(pitch)]
      const right=normalize(cross(forward,up)),rise=cross(right,forward)
      const eye=combine([0,.47,-.04],forward,-radius)
      const phase=this.day*tau
      const height=Math.cos(phase)
      const warmth=1-smooth((Math.abs(height)-.04)/.78)
      const curtain=smooth((this.mask-clock)/.7), time=this.day-Math.floor(this.day)
      const night=Math.max(1-smooth((height+.68)/.66),curtain)
      // 与 Godot Garden.period() 同步，切换天色时不重建状态按钮。
      this.canvas.classList.toggle('night',!this.tower&&(time>=.316&&time<.684||curtain>=.5))
      const sun=normalize(this.tower?[-4+2.1*Math.sin(clock*.125),9,-10]:
        [11*Math.sin(phase)-4,4.3+Math.abs(height)*8.4,-4.4-2*height])
      const xlight=normalize(cross(up,sun)),ylight=cross(sun,xlight)
      const pick=(x,y)=>{
        const ray=combine(combine(forward,right,(x-w*.5)*.788/540),rise,(270-y)*.788/540)
        return combine(eye,ray,-eye[1]/Math.min(-.03,ray[1]))
      }
      const ctx=this.ctx
      ctx.clearRect(0,0,w,540)
      const [dx,dy,zoom]=this.cinema.lens(w,this.last)
      gl.uniform3f(u.lens,zoom-1+2*dx/w,1-zoom-dy/270,zoom)
      ctx.save()
      ctx.translate(dx,dy)
      ctx.scale(zoom,zoom)
      let lamp=[0,1,0],tint=[0,0,0],wave=0,center=[0,0],power=0
      const reactions=[]
      this.events=this.events.filter(e=>{
        e.t=e.hit+(this.last-e.at)*.001*e.speed
        if(e.t<0||!e.primary&&e.t<e.hit-.168)return true
        // 反击在突进收势前命中，跟随真实身体到击中帧才锁定。
        if(!e.spent&&e.reply?.isConnected){
          const area=this.canvas.getBoundingClientRect(),rect=e.reply.getBoundingClientRect(),s=w/area.width
          if(rect.width>0)e.b=[(rect.left-area.left+rect.width*.5)*s,(rect.bottom-area.top-rect.width*.44)*s-2]
        }
        const anchored=e.rush&&!e.glow&&['strike','crush','drawcut'].includes(e.form)
        if(e.sprite?.isConnected&&!e.released&&(e.t<e.hit||anchored&&!e.spent)){
          // 跨过离手帧时精确采样松手姿态，避免倍速下把弹道锁在上一帧的肘边。
          const release=e.at-Math.min(168,e.hit*1000)/e.speed
          const hand=this.actors?.palm(e.sprite,Math.min(this.last,e.rush?e.at:release))
          if(hand){
            const area=this.canvas.getBoundingClientRect(),rect=e.sprite.getBoundingClientRect(),s=w/area.width
            const facing=this.actors.contactDir||Number(e.sprite.style.getPropertyValue('--flip'))||e.dir
            if(rect.width>0){
              const reach=e.sprite.dataset.sheet==='ruined_king'?0:.058
              e.hand=[(rect.left-area.left+rect.width*(.5+facing*(hand[0]+reach)))*s,(rect.bottom-area.top-hand[1]*rect.width)*s-2]
              e.released=!e.rush&&this.last>=release
            }
          }
        }
        const {point,intensity}=paintImpact(ctx,e)
        const light=intensity*(e.primary?1:.52)
        if(light>power){
          power=light
          const p=pick(point[0],point[1]+e.h*.4)
          lamp=[p[0],1,p[2]]
          tint=(e.t<e.hit&&e.chargeRGB||e.rgb).map(x=>x*light)
          wave=clamp(1.-Math.abs(e.t-e.hit)*1.6)
          center=[p[0],p[2]]
        }
        if(e.primary&&e.t<=e.hit&&['vortex','pinwheel','nova'].includes(e.kind))reactions.push([point[0],point[1],-dt*18])
        if(!e.spent&&e.t>=e.hit){
          reactions.push([e.b[0],e.b[1],1])
          e.spent=true
        }
        return e.t<e.hit+(e.finisher?.84:e.heavy?.76:.62)
      })
      this.scatter(ctx,dt,w,reactions)
      ctx.restore()
      this.cinema.draw(w,this.last)
      const uniforms={eye,forwardAxis:forward,rightAxis:right,upAxis:rise,sun,lightX:xlight,lightY:ylight,lamp,tint}
      for(const [name,value] of Object.entries(uniforms))gl.uniform3fv(u[name],value)
      for(const [name,value] of Object.entries({aspect,night,clock,warm:warmth,eclipse:this.eclipse,wave}))gl.uniform1f(u[name],value)
      gl.uniform2fv(u.center,center)
      const drawPart=m=>{
        gl.bindVertexArray(m.vao)
        gl.uniform1i(u.kind,m.kind)
        gl.drawElements(gl.TRIANGLES,m.count,gl.UNSIGNED_INT,0)
      }
      gl.enable(gl.DEPTH_TEST)
      gl.depthFunc(gl.LEQUAL)
      gl.activeTexture(gl.TEXTURE4)
      gl.bindTexture(gl.TEXTURE_2D,null)
      gl.bindFramebuffer(gl.FRAMEBUFFER,this.fbo)
      gl.viewport(0,0,1024,1024)
      gl.clear(gl.DEPTH_BUFFER_BIT)
      gl.uniform1i(u.shadowPass,1)
      this.parts.forEach(drawPart)
      gl.bindFramebuffer(gl.FRAMEBUFFER,null)
      gl.viewport(0,0,this.canvas.width,this.canvas.height)
      gl.bindTexture(gl.TEXTURE_2D,this.depth)
      gl.clear(gl.COLOR_BUFFER_BIT|gl.DEPTH_BUFFER_BIT)
      gl.uniform1i(u.shadowPass,0)
      drawPart(this.back);drawPart(this.floor);this.parts.forEach(drawPart)
      this.actors?.draw(this.canvas,w,night,-sun[0]*.74,this.last,this.cinema.finish,[dx,dy,zoom])
      this.canvas.parentNode.style.setProperty('--shadow-x',(-sun[0]*.74).toFixed(2))
      this.canvas.parentNode.style.setProperty('--sunlight',(1-night*.22).toFixed(2))
    }
    scatter(ctx,dt,w,forces){
      if(!this.drift.length){
        for(let i=0;i<128;i++)this.drift.push({x:w*Math.random(),y:Math.random()*462,z:Math.random()*60,vx:0,vy:0,vz:0,i})
      }
      const drag=Math.exp(-dt*3.8),speed=this.tower?-.36:1
      for(const p of this.drift){
        const flying=p.i<45||p.z>0
        if(flying){
          p.x+=dt*(18+14*Math.sin(p.i+this.age*1.4))
          p.y+=dt*(16+6*Math.cos(p.i*2.12))*speed
          if(p.y>462||p.x>w+20||p.y<0){
            p.x=Math.random()*w;p.y=this.tower?450:0;p.z=0
          }
        }
        for(const [x,y,a] of forces){
          const dx=p.x-x,dy=p.y-y,d=Math.hypot(dx,dy)
          if(d>175)continue
          const k=(1-d/175)*a
          p.vx+=k*(dx*6+(a<0?dy*6:0))
          p.vy+=k*(dy*6-(a<0?dx*6:0))
          p.vz+=Math.abs(k)*165
        }
        p.x+=p.vx*dt;p.y+=p.vy*dt;p.z=Math.max(0,p.z+dt*p.vz)
        p.vx*=drag;p.vy*=drag;p.vz=p.z?Math.max(-190,p.vz-266*dt):0
        if(p.i>=45&&p.y<177)continue
        ctx.save()
        ctx.translate(p.x,p.y-p.z)
        ctx.rotate(p.i+(flying?this.age*1.82:0))
        ctx.fillStyle=this.tower?'#ffd087':['#d84e26','#f09d2c','#c1311e'][p.i%3]
        const r=this.tower?1.85:(2.3+p.i%3)*(flying?.62:1)
        ctx.beginPath()
        ctx.moveTo(0,-r);ctx.lineTo(r*.64,-r*.66);ctx.lineTo(0,r);ctx.lineTo(-r*.83,0)
        ctx.fill();ctx.restore()
      }
    }

    cast(source,target,kind,speed,hit=.38,lag=0,options={}){
      if(!this.enabled||!this.loaded)return
      const from=document.getElementById('p'+source),to=document.getElementById('p'+target)
      if(!from||!to)return
      const w=this.canvas.parentNode.clientWidth
      const mid=node=>[parseFloat(node.style.left)*w/100,parseFloat(node.style.top)*5.4-parseFloat(node.style.getPropertyValue('--w'))*.44]
      const a=mid(from),b=mid(to),h=parseFloat(to.style.getPropertyValue('--w'))
      if(!w||!(h>0)||![...a,...b].every(Number.isFinite))return
      const dir=Math.sign(b[0]-a[0])||1
      if(source!==target)a[0]+=Math.sign(b[0]-a[0])*parseFloat(from.style.getPropertyValue('--w'))*.32
      const intercept=['immune','ward','parry'].includes(kind)
      const flight=intercept?(catalog.signatures?.[options.name]||catalog.elements?.[options.name]||'strike'):kind
      const form=catalog.motifs?.[options.name]||flight
      const rune=['木龙之术','木龙之术·豪','仙法·木龙覆花海'].includes(options.name)?3:catalog.runes?.[form]
      const art=options.name==='普攻'&&from.querySelector('[data-sheet]')?.dataset.sheet
      const item=catalog.rig.items?.[art],missile=catalog.throws?.[art]
      const color=(!intercept&&(missile?.[1]||item?.tint||catalog.tints?.[options.name]))||catalog.colors?.[kind]||palette[kind]||palette.strike
      const rgb=lightColor(color)
      const result={from,to,a,b,h,kind,flight,form,rune,missile:missile?.[0],stamps:this.stamps,color,rgb,speed,hit,at:performance.now()+(hit+lag)*1000/speed,
        t:-lag,spent:false,primary:true,source,target,...options}
      if(source!==target)result.sprite=from.querySelector('[data-sheet]')
      if(kind==='counter')result.reply=to.querySelector('[data-sheet]')
      if(result.rush)result.rushDir=result.sprite?.motion?.rushDir
      result.dir=result.rushDir||(source===target?Number(from.style.getPropertyValue('--idle'))||1:dir)
      if(intercept){
        result.glow=missile?.[1]||catalog.tints?.[result.name]||catalog.colors?.[flight]||color
        result.chargeRGB=lightColor(result.glow)
      }
      this.events.push(result)
      return result
    }
    stop(){
      this.cinema.stop?.()
      this.stopped=true
      this.fallback()
      this.gl?.getExtension('WEBGL_lose_context')?.loseContext()
    }
  }
  return {
    enter(canvas,fx,tower,rig){
      scene?.stop()
      scene=new Stage(canvas,fx,tower,rig)
    },
    exit(){scene?.stop();scene=null},
    setStage(name,seats){
      if(!scene)return
      if(!scene.tower&&seats>=7){
        scene.crowded=true
        if(!scene.state)scene.clearance=1
      }
      if(scene.state===name)return
      const phase={sun_court:.06,dusk_court:.25,stellar_court:.5}[name]
      if(phase!=null){
        if(!scene.state)scene.day=phase
        else scene.goal=phase+Math.round(scene.day-phase)
      }
      scene.state=name
    },
    cast(...args){return scene?.cast(...args)},
    signature(...args){if(scene?.enabled&&scene.loaded)scene.cinema.signature(...args)},
    finish(hit,name,done){
      if(!scene?.enabled||!scene.events.includes(hit)||(performance.now()-hit.at)*hit.speed>480)return false
      return scene.cinema.begin(hit,name,done)
    },
    toggle(){if(scene?.enabled)scene.fallback();else scene?.start()},
    camera(){if(scene)scene.view=(scene.view+1)%3},
    time(){if(scene&&!scene.tower)scene.goal=(Math.round(scene.day*4)+1)/4},
    rewind(){if(scene){scene.events=[];scene.mask=0;scene.cinema.portrait=null}},
    darken(){if(scene)scene.mask=scene.age+2.55},
    get available(){return !!scene&&!scene.unavailable},
    get enabled(){return !!(scene?.enabled&&scene?.loaded)}
  }
})()
