// 每个事件用同一时钟、落点驱动出手、命中和场景光。路径只在脚本加载时构建。
globalThis.paintImpact=(()=>{
  const tau=Math.PI*2, {cos,sin}=Math
  const clamp=v=>Math.max(0,Math.min(1,v))
  const smooth=v=>clamp(v)**2*(3-2*clamp(v))
  const noise=v=>(v*(v*13.7317+.317))%1
  const ink='#112346',ivory='#fffde8',gold='#ffcc47',ice='#a5ffff'
  const signatures={comet:'#ff372b',pressure:'#a8ecff',arsenal:'#ffc35c',pinwheel:'#4ddcff'}
  const orbs=new Set(['vortex','nova','pinwheel'])
  const assist=new Set(['shield','bell','ward','immune','parry','heal','clone','charge','aura','arsenal'])
  const depth={pressure:'#3271a2',pinwheel:'#145bce',comet:'#531224',vortex:'#1155c9',nova:'#522091',ember:'#c92825',bloom:'#187052',
    spark:'#453aa5',phase:'#146895',heal:'#167560',shield:'#2673b5',clone:'#087989'}
  const shape=(...layers)=>layers.map(d=>new Path2D(d))
  // 每组由暗边、主色和高光组成。原点为刀尖、掌心或触地点。
  const quill=shape('M0 0 Q-19 -10 -100 4 Q-25 3 0 0','M0 0 Q-27 -6 -97 4 Q-35 2 0 0','M0 0 Q-17 -3 -83 3 Z')
  const feather=shape('M0 0 L23 -6 37 -3 58 -8 73 -4 95 -6 71 0 57 -2 39 6 26 3 Z',
    'M0 0 L24 -4 38 -1 57 -6 73 -3 92 -6 71 -1 57 -4 39 4 25 2 Z','M0 0 L24 -2 39 1 57 -5 39 3 Z')
  const slash=shape('M-63 12 Q8 -30 68 5 Q7 -8 -63 12','M-60 11 Q8 -26 65 4 Q7 -12 -60 11','M-48 6 Q3 -17 51 -1 Q9 -15 -48 6')
  const swirl=shape('M-31 6 C-24 -36 34 -28 17 -1 C26 -20 -17 -28 -31 6',
    'M-29 2 C-16 -31 28 -24 18 -3 C21 -23 -17 -22 -29 2','M-22 -8 Q-10 -24 9 -18 Q-8 -21 -22 -8')
  const fire=shape('M-7 0 C-32 -22 -5 -37 -14 -56 L-4 -47 Q4 -64 -1 -88 C25 -60 4 -35 19 -43 Q26 -16 6 0 Z',
    'M-4 0 Q-21 -17 -9 -39 L-6 -27 Q8 -53 3 -75 C21 -39 3 -41 14 -32 Q17 -13 4 0 Z',
    'M-4 0 Q-12 -13 0 -28 L-2 -14 Q5 -20 6 -41 Q17 -9 1 0 Z')
  const bolt=shape('M-20 -94 L7 -59 -2 -57 17 -28 8 -27 0 0 3 -21 -17 -53 -26 -41 -18 -58 -9 -62 Z M6 -22 L25 -45 17 -50 39 -67 23 -50 31 -45 Z',
    'M-18 -89 L4 -59 -5 -57 14 -28 7 -27 0 0 5 -22 -15 -54 -22 -47 -15 -58 -7 -61 Z M6 -22 L28 -45 20 -50 39 -67 23 -50 31 -45 Z',
    'M-18 -87 L1 -58 -7 -57 11 -26 6 -23 0 0 5 -22 -12 -57 -3 -59 Z')
  const stem=shape('M-11 0 C-6 -24 -37 -30 -22 -66 L-25 -49 Q-12 -72 -4 -72 C-20 -49 20 -26 9 1 Z',
    'M-8 0 Q-6 -15 -16 -29 Q-27 -50 -9 -68 C-23 -42 16 -29 7 0 Z','M-6 0 Q0 -14 -13 -31 Q-21 -45 -14 -54 Q-17 -42 -6 -31 Q6 -17 -6 0')
  const leaf=shape('M0 0 Q-5 -26 31 -21 Q26 3 0 0','M2 -1 Q6 -21 29 -20 Q23 -1 2 -1','M1 0 Q18 -10 28 -19 Q11 -11 1 0')
  const blade=shape('M0 0 L-5 -13 -3 -53 -15 -56 -12 -60 -3 -58 -1 -72 2 -72 4 -58 14 -60 15 -56 4 -53 5 -13 Z',
    'M0 0 L-3 -14 -2 -53 -12 -57 -2 -56 1 -68 2 -56 12 -57 2 -53 4 -14 Z','M0 0 L0 -52 2 -54 3 -14 Z')
  const knife=shape('M-21 -2 H-6 L10 -12 5 -4 24 0 5 4 10 12 -6 2 H-21 Z',
    'M-16 -2 H-6 L8 -10 0 -3 21 0 0 3 8 10 -6 2 H-16 Z','M-2 -1 L22 0 -2 2 Z')
  const spark=shape('M-4 -2 L0 -17 3 -4 13 0 3 3 0 17 -3 4 -13 0 Z','M0 -12 L2 -2 9 0 2 2 0 12 -2 2 -9 0 -2 -2 Z')
  const chip=shape('M-6 0 L-2 -5 6 -2 4 4 -1 5 Z','M-6 0 L-2 -5 6 -2 0 1 Z')
  const stone=shape('M-16 -6 L-5 -15 8 -12 17 0 9 14 -8 13 -17 5 Z',
    'M-14 -5 L-5 -13 7 -10 14 0 -1 4 -11 10 -15 4 Z','M-5 -13 L7 -10 2 -2 -14 -5 Z')
  const shuttle=shape('M-21 0 L-2 -8 27 0 -2 8 Z','M-17 0 L-2 -6 25 0 -1 5 Z','M-2 -6 L25 0 -5 1 Z')
  const cross=shape('M-3 -9 H3 V-3 H9 V3 H3 V9 H-3 V3 H-9 V-3 H-3 Z','M-2 -7 H2 V-2 H7 V2 H2 V7 H-2 V2 H-7 V-2 H-2 Z')
  const wind=shape('M14 4 Q7 -29 -84 -39 Q-18 -25 -29 -7 L-49 -11 Q-21 4 14 4',
    'M12 2 Q3 -24 -81 -38 Q-13 -24 -25 -6 L-42 -9 Q-21 0 12 2','M11 2 Q4 -17 -56 -30 Q-5 -16 11 2')
  const fang=shape('M-12 -22 Q0 -17 12 -23 Q9 7 -4 23 Q-2 0 -12 -22',
    'M-9 -19 Q-4 -5 -3 18 Q7 1 10 -20 Z','M-5 -17 Q0 -6 -3 17 Q4 4 4 -17 Z')
  const wing=shape('M-2 -9 Q29 -28 57 -14 Q33 -10 6 12 Z','M1 -8 Q31 -26 53 -14 Q27 -10 6 9 Z','M4 -7 Q29 -21 48 -15 Q23 -12 8 1 Z')
  const bell=shape('M-2 -13 H2 V-10 C13 -9 7 4 13 7 H-13 C-7 4 -13 -9 -2 -10 Z M-4 9 H4 L1 12 H-1 Z',
    'M0 -10 Q8 -8 7 2 H-7 Q-8 -9 0 -10 Z M-9 4 H9 L10 6 H-10 Z','M-6 0 Q-8 -5 -1 -8 L-3 -2 Z')
  const petals=['#d36798','#ff9fbd',ivory], bark=['#402a37','#985339','#f3b853']

  function stamp(c,art,colors,x,y,angle,w=1,h=w){
    c.save()
    c.translate(x,y);c.rotate(angle);c.scale(w,h)
    for(let i=0;i<art.length;i++){c.fillStyle=colors[i];c.fill(art[i])}
    c.restore()
  }
  function ring(c,x,y,rx,ry,rot,from,span,tint,width){
    c.beginPath();c.ellipse(x,y,rx,ry,rot,from,from+span)
    c.strokeStyle=tint;c.lineWidth=width;c.stroke()
  }
  function glow(c,r,tint,alpha){
    const g=c.createRadialGradient(0,0,0,0,0,r)
    g.addColorStop(0,ivory);g.addColorStop(.16,tint)
    g.addColorStop(1,tint[0]==='#'&&tint.length===7?tint+'00':'transparent')
    c.save();c.globalAlpha*=alpha
    c.fillStyle=g;c.fillRect(-r,-r,2*r,2*r);c.restore()
  }
  function seal(c,p,foot,sides,r,turn){
    c.save();c.translate(0,foot);c.scale(1,.36);c.rotate(turn)
    ring(c,0,0,r*1.11,r*1.11,0,0,tau,p[0],4)
    ring(c,0,0,r*1.11,r*1.11,0,0,tau,p[1],2)
    c.beginPath()
    for(let i=0;i<sides;i++)c.lineTo(r*cos(i*tau/sides),r*sin(i*tau/sides))
    c.closePath();c.strokeStyle=ivory;c.lineWidth=2;c.stroke()
    c.restore()
  }
  function orb(c,p,t,kind){
    if(kind==='pinwheel')for(let i=0;i<4;i++)stamp(c,wing,p,0,0,t*14+i*tau/4,.84,1)
    const g=c.createRadialGradient(-5,-4,0,0,0,21)
    g.addColorStop(0,ivory);g.addColorStop(.33,p[2]);g.addColorStop(.71,p[1]);g.addColorStop(1,p[0])
    c.fillStyle=g;c.beginPath();c.arc(0,0,21,0,tau);c.fill()
    if(kind==='nova'){
      for(let i=0;i<3;i++)ring(c,0,0,29,10,i*2.1+t*3,t*10,5.7,i?ivory:p[1],1.6)
      stamp(c,spark,[p[0],ivory],0,0,t*2,1.1)
    }else{
      for(let i=0;i<5;i++)stamp(c,swirl,p,0,0,t*15+i*2.4,1.12-i*.134)
      for(let i=0;i<3;i++)ring(c,0,0,26,18,t*6+i*2.1,i+t*18,3.29,ivory,1.45)
    }
  }

  // 飞行时电羽在腕下收束，命中时反向散开。余电避开脸和头顶的数值。
  function pinion(c,dir,age){
    const out=smooth(age/.32),sweep=age<0?smooth(1+age/.21):1-out
    c.scale(age<0?-dir:dir,1)
    c.globalAlpha*=1-out
    for(let i=0;i<4;i++){
      const turn=.065+i*.16+.05*sin(71*age+i*3)
      stamp(c,feather,[ink,'#3886ff',ice],0,0,turn,(.31+.53*sweep+.4*out)*(1-i*.08),.7-out*.52)
    }
    for(let i=0;i<3;i++)stamp(c,bolt,['#3563d3',ice,ivory],0,0,i*2+age*18,.25,.29+sweep*.1)
    stamp(c,spark,['#1680e9',ivory],0,0,-.35,1.12-out)
  }

  // 图集角落留出采样边界。读图失败时保留原有程序笔触。
  function tile(c,e,index,x,y,w,h,turn=0,alpha=1){
    const img=e.stamps[index>>2]
    if(!img||!alpha)return
    const d=img.width*.5, pad=d*.014
    c.save();c.translate(x,y);c.rotate(turn);c.scale(w,h);c.globalAlpha*=alpha
    c.drawImage(img,(index%2)*d+pad,((index>>1)%2)*d+pad,d-2*pad,d-2*pad,-.5,-.5,1,1)
    c.restore()
  }

  // 来袭的兽首跟随手和弹道。掌阵、门和裁决剑按目标的脚点展开。
  function invoke(c,e,age,fly,dir,point,scale,foot){
    const {rune,form}=e
    if(rune==null||!e.stamps?.[rune>>2]||e.primary===false||age<=-.31||age>=.32||age>=0&&e.glow)return
    const k=smooth((age+.31)/.16)*(1-smooth((age-.01)/.31))
    const rise=smooth(age/.28)
    c.save();c.globalAlpha*=k*.93
    if([4,6,7,15].includes(rune)||form==='dusk')c.translate((e.b[0]-point[0])/scale,(e.b[1]-point[1])/scale)
    c.scale(dir,1)
    if(rune===12){
      const out=smooth(age/.22),span=39+46*fly-28*out
      tile(c,e,12,-span*.47-out*50,0,span,span,0,1-out)
    }else if(rune===13){
      const split=smooth((age+.021)/.27)
      for(const side of [-1,1]){
        c.save()
        c.translate(34+side*46*split,-22*side*split)
        c.rotate(side*split*.72)
        c.beginPath();c.rect(0,-40,36*side,80);c.clip()
        tile(c,e,13,0,0,65,65,0,1-split)
        c.restore()
      }
    }else if(rune===14){
      const push=smooth((age+.047)/.227)
      tile(c,e,14,push*63-13,0,41,61,0,(1-push)*smooth((age+.12)/.08))
    }else if(rune===15){
      const fall=smooth((age+.12)/.12)
      tile(c,e,15,-24-(1-fall)*17,foot-51-(1-fall)*39,108,108,0,fall*(1-smooth((age-.014)/.18)))
    }else if(rune===1){
      const push=smooth((age+.09)/.16),span=62+18*fly+39*push
      tile(c,e,1,6+65*push,11+9*fly,span,span)
    }else if(form==='twin'){
      const span=55+31*fly
      for(const j of [-1,1])tile(c,e,2,14-37*fly,9+34*j,span,span,-j*.17)
    }else if(rune<4){
      const span=66+64*fly+16*rise
      tile(c,e,rune,30-(30+span*.49)*fly+rise*22,-9-(rune===0?25:13)*fly+9*rise,span,span)
    }else if(rune===4){
      for(const j of [-3,-2,-1,1,2,3]){
        const up=smooth((age+.17-.02*Math.abs(j))/.22),a=j*(.27+.13*up)
        tile(c,e,4,Math.sign(j)*12+72*sin(a),foot-9-66*cos(a)*up,Math.sign(j)*74,79,a,up)
      }
    }else if(rune===5){
      const span=54+56*fly+32*rise,flap=cos(.42+.44*sin(age*19))
      if(form==='dusk'){
        for(const side of [-1,1])tile(c,e,5,side*(41+13*fly),5-32*rise,40*flap,40,.31*side)
      }else tile(c,e,5,34-99*fly,-4-26*rise,span*flap,span,.07*sin(age*13))
    }else{
      const y=foot-84-166*(1-smooth(fly))-9*sin(30*age)*Math.exp(-11*Math.max(0,age))
      if(rune===7)for(const j of [-2,-1,1,2]){
        const t=smooth((age-.025*Math.abs(j))/.11)
        tile(c,e,7,j*47,foot-96+53*t,50,79,.12*j,t*.8)
      }
      tile(c,e,rune,rune===6?0:-55,y,174,174)
    }
    c.restore()
  }

  // 拖尾始终指向上一段弹道，近战只保留手部到落点的一段。
  function launch(c,e,p,load,k,dx,dy,dir){
    const kind=e.flight||e.kind,t=e.t,angle=dx||dy?Math.atan2(dy,dx):Math.atan2(e.b[1]-e.a[1],e.b[0]-e.a[0]),len=Math.min(149,Math.hypot(dx,dy))
    c.scale(load,load)
    if(kind==='strike'&&e.sprite?.dataset?.sheet==='ruined_king')return
    if(e.form==='inscribe'||e.form==='unseal'){
      if(e.form==='inscribe')for(let i=0;i<3;i++){
        const a=i*tau/3+k*1.23,r=54*(1-k)
        stamp(c,spark,[gold,ivory],dir*(35+cos(a)*r),sin(a)*r,a,.69)
      }
      return
    }
    if(e.form==='pinion'){
      glow(c,41,ice,.43)
      return pinion(c,dir,t-e.hit)
    }
    if(len>1){
      stamp(c,quill,p,0,0,angle,len*.01,kind==='ember'?3.85:1.7)
      for(let i=-1;i<=1;i+=2)stamp(c,quill,[p[1],p[2],ivory],0,6*i,angle+i*.12,len*.008,.53)
    }
    glow(c,52,p[1],.55)
    if(e.primary&&e.rune!=null&&e.stamps?.[e.rune>>2]&&t>e.hit-.17)return
    if(e.missile==='stone'){
      stamp(c,stone,[ink,'#756373','#e8d1b6'],0,0,t*23*dir,.92)
    }else if(e.missile==='shuttle'){
      stamp(c,shuttle,['#431278','#953bef','#ffe7ff'],0,0,angle)
      ring(c,0,0,3,10,angle+.43*cos(36*t),0,tau,gold,1.9)
    }else if(orbs.has(kind)){
      orb(c,p,t,kind)
    }else if(kind==='pressure'||kind==='comet'){
      for(const side of [-1,1]){
        stamp(c,wind,p,0,0,angle,.47+k,.65*side)
        stamp(c,wind,[p[1],p[2],ivory],-5,0,angle,.84+k,.36*side)
      }
      stamp(c,spark,[p[1],ivory],0,0,angle,1.26)
    }else if(kind==='ember'){
      for(let i=-1;i<=1;i++)stamp(c,fire,p,0,i*7,angle-Math.PI/2+i*.21,.67,.46+k*.53+.17*sin(i+t*13))
      stamp(c,spark,[gold,ivory],0,0,t*2,.81)
    }else if(kind==='flash'||kind==='arsenal'){
      stamp(c,blade,[ink,p[1],ivory],0,0,angle-Math.PI/2,.78,.52)
      stamp(c,spark,[p[1],ivory],0,0,t,.74)
    }else if(kind==='seal'){
      stamp(c,knife,p,0,0,angle,1,.54+.48*Math.abs(cos(t*22)))
      ring(c,-20*cos(angle),-20*sin(angle),4,4,0,0,tau,p[1],2.4)
    }else if(kind==='spark'){
      for(let i=0;i<3;i++)stamp(c,bolt,p,0,0,angle-Math.PI/2+(k ? .17:2.1)*(i-1),i===1?-.69 : .63,k?len/94 : .28)
    }else if(kind==='bloom'){
      for(let i=0;i<4;i++)stamp(c,leaf,p,0,0,i*1.57+t*10,.72)
    }else if(kind==='phase'||kind==='parry'||kind==='counter'){
      stamp(c,slash,p,0,0,angle+1.2,.64,.81)
    }else{
      for(let i=0;i<2;i++)ring(c,0,0,14+i*4,12+i*4,t*5,i*3,3.2,p[i+1],2.3)
      stamp(c,spark,[p[1],ivory],0,0,t*5,.76)
    }
  }

  function guard(c,p,k,grow,turn,kind){
    const radius=44+10*grow
    c.save();c.translate(0,1);c.rotate(turn*.17)
    c.beginPath()
    for(let i=0;i<6;i++)c.lineTo(radius*sin(i*tau/6),radius*cos(i*tau/6))
    c.closePath()
    const g=c.createLinearGradient(0,-radius,0,radius)
    g.addColorStop(0,p[1]);g.addColorStop(.18,'#ffffff00');g.addColorStop(.52,'#ffffff00');g.addColorStop(1,p[1])
    c.fillStyle=g;c.save();c.globalAlpha*=.48;c.fill();c.restore()
    c.strokeStyle=p[0];c.lineWidth=5;c.stroke()
    c.strokeStyle=p[1];c.lineWidth=3;c.stroke()
    c.scale(.91,.91);c.strokeStyle=p[2];c.lineWidth=1.35;c.stroke();c.restore()
    if(kind==='bell')stamp(c,bell,p,33,22,-.4+.9*sin(turn*3),1.2)
    if(kind==='ward')ring(c,0,0,radius*.99,radius*.99,turn,0,5.33,ivory,1.6)
    stamp(c,spark,[p[1],ivory],-radius*cos(k*3),radius*sin(k*3),k,.7)
  }

  function burst(c,e,p,k,grow,rise,seed,foot,dir){
    const kind=e.kind,turn=k*5.3+seed, pulse=sin(k*Math.PI),r=32+27*grow
    if(kind==='spark'&&e.form==='pinion')return pinion(c,dir,e.t-e.hit)
    if(kind==='seal'&&['inscribe','unseal'].includes(e.form)){
      stamp(c,spark,[gold,ivory],dir*35,0,.13,(1-grow)*1.37)
      return
    }
    if(kind==='bloom'&&e.form==='timber'){
      for(let i=0;i<9;i++)stamp(c,chip,['#533420','#d58e38'],dir*(12+grow*70)*(1-.42*noise(i)),(i-4)*13*grow,turn+i,(1-k)*.82)
      return
    }
    if(kind==='phase'&&e.form==='drawcut'){
      stamp(c,slash,p,0,0,-dir*.78,dir*1.2,.52*(1-smooth(k/.28)))
      return
    }
    if(kind==='phase'&&e.form==='toad'){
      for(let i=0;i<3;i++)ring(c,dir*(6+grow*(44+i*16)),0,9+11*grow,20+34*grow,0,turn+i,4.81,i?ivory:p[1],1.8*(1-grow))
      return
    }
    if(e.primary&&e.stamps?.[2]&&k<.59&&!assist.has(kind)){
      const fade=1-smooth((k-.1)/.49)
      if(kind==='ember'&&e.form!=='twin'||kind==='comet')tile(c,e,8,dir*(38+28*grow),foot-37-17*rise,dir*84,95+28*rise,0,fade)
      if(kind==='phase'&&e.form!=='crush'&&e.form!=='cleave')tile(c,e,10,dir*(grow*32-14),5,dir*105,54,0,fade)
      if(kind==='pressure')tile(c,e,11,dir*(58+74*grow),28,dir*74,89,0,fade)
      if(e.form==='crush'||e.form==='piston')tile(c,e,9,dir*(43+35*grow),foot-17,dir*104,62,0,fade)
    }
    if((['crush','cleave'].includes(e.form)&&kind==='phase')||(e.form==='palms'&&kind==='bloom')){
      for(const side of [-1,1]){
        stamp(c,quill,p,side*31,foot-3,side>0?2.74:.40,.24+rise*.56,rise*1.6)
        ring(c,0,foot,r*1.55,r*.35,0,side*1.57+grow,2.45,side<0?ivory:p[1],.5+2*rise)
      }
    }else if((kind==='pressure'||kind==='ember'&&e.form==='twin')&&e.stamps?.[0]&&e.primary){
      for(const side of [-1,1])ring(c,dir*(3+grow*48),14,14+23*grow,30+15*grow,-dir*.37,side*1.47+grow,2.44,side<0?p[1]:ivory,1+rise*2)
    }else if((e.rune===6||e.rune===7)&&e.primary&&e.stamps?.[1]&&!assist.has(kind)){
      seal(c,[ink,e.rune===6?gold:p[1]],foot,6,35+grow*31,turn*.11)
    }else if(e.form==='storm'&&kind==='spark'){
      // 落雷从明亮触点向外分叉，侧目标只保留一根细枝。
      c.globalAlpha*=1-smooth((k-.21)/.4)
      c.beginPath()
      for(const side of e.primary?[-1,1]:[dir]){
        const jitter=Math.floor(38*e.t)+17+side*7+seed*17
        c.moveTo(0,4)
        for(let i=1;i<=8;i++){
          const x=side*(17+i*5.3+16*noise(jitter+i)),y=14-i*9+6*noise(jitter+2*i)
          c.lineTo(x,y)
          if(i===3||i===6){c.lineTo(x+side*19,y-4);c.lineTo(x+side*21,y-12);c.lineTo(x+side*30,y-14);c.moveTo(x,y)}
        }
      }
      for(let i=0;i<3;i++){c.strokeStyle=p[i];c.lineWidth=(e.primary?1:.66)*[3.2,2,1][i];c.stroke()}
    }else if(orbs.has(kind)){
      c.translate(0,15);c.scale(1,.66)
      if(kind==='pinwheel')for(let i=0;i<4;i++)stamp(c,wing,p,0,0,i*tau/4+turn,r*.024,.94)
      for(let i=0;i<4;i++){
        const a=turn+i*2.4
        ring(c,0,2,r+5,22+i*4,a,a*2,4.93,i%2?p[1]:p[2],1.9)
        if(kind!=='nova')stamp(c,swirl,p,0,5,a,r*.042,r*.026)
        else stamp(c,spark,[p[1],ivory],r*cos(a),r*.97*sin(a),k,.93)
      }
    }else if(kind==='pressure'){
      for(const side of [-1,1]){
        stamp(c,wind,p,dir*36,11,0,dir*1.43,side*.91)
        stamp(c,fang,p,side*(29+12*grow),-3,side*.37,side*.82,.36+rise*.95)
        stamp(c,fang,p,side*27,24,-side*.3,side*.6,-rise*.63)
      }
      ring(c,dir*20,10,21+grow*12,43,dir*.35,turn,5.38,ivory,2.8)
    }else if(kind==='comet'){
      for(const side of [-1,1]){
        stamp(c,fire,[ink,'#b71726','#ff6026'],side*25,foot,side*.83,1.1,rise)
        stamp(c,slash,[ink,'#83152e',p[1]],0,foot-22,dir*.66,side*(1.+.45*grow),1.6-k)
      }
    }else if(kind==='ember'){
      for(let i=0;i<7;i++){
        const a=i*tau/7+seed*.31,x=cos(a),z=sin(a)
        const h=(.42+.59*rise)*(1-.54*Math.max(0,z))*(.92+.18*cos(i*2.07+turn))
        const tint=z>.2?['#ff6823',gold,'#fff5a3']:p
        stamp(c,fire,tint,(29+grow*14)*x,foot+z*9,dir*.08+.24*x+.15*sin(turn+i),Math.sign(x)*(.76+cos(i*3)*.2),h)
      }
    }else if(kind==='bloom'){
      for(let i=-2;i<=2;i++){
        const x=i*19,side=i<0?-1:1
        const h=(.19+.89*rise)*(i===0 ? .32 : .61+.21*(Math.abs(i)-1)+.21*noise(seed+i+8))
        stamp(c,stem,bark,x,foot,.23*side,side*.71,h)
        stamp(c,leaf,p,x+side*9*h,foot-62*h,-.4*side,side*.66*rise,.6*rise)
        stamp(c,leaf,p,x-side*3,foot-45*h,.13*side,-side*.58*rise,.48*rise)
      }
    }else if(kind==='spark'){
      c.globalAlpha*=1-smooth((k-.29)/.49)
      for(const side of [-1,1]){
        stamp(c,bolt,p,side*27,foot,.16*side+.045*cos(37*k),side*.81,1.12)
        stamp(c,bolt,p,side*48,foot+6,side*1.06,-side*.49,.5)
      }
    }else if(kind==='phase'||kind==='parry'||kind==='counter'){
      for(const side of [-1,1]){
        const cut=kind==='phase',a=kind==='counter'?-dir*.45:cut?side*dir*(.5+.17*side):side*.84
        const span=cut?(side>0?1.32 : .92):kind==='counter'?1.05 : .76
        stamp(c,slash,p,side*r*k*.47,14+side*6,a,span*dir,(1.26-k)*(cut&&side<0 ? .45:1))
        stamp(c,slash,[p[1],p[2],ivory],side*14,17+side*8,a,span*dir*.84,.23)
      }
    }else if(kind==='flash'||kind==='arsenal'){
      const steel=kind==='arsenal',n=steel?7:5
      if(steel)seal(c,p,foot,n,52+grow*25,seed)
      for(let i=0;i<n;i++){
        const a=i*tau/n+.21+seed*.10,drop=1-smooth((k+.03*sin(i))/.22)
        const x=steel?cos(a)*(48+grow*22):(i-2)*(17+grow*6)
        const y=foot-(steel?sin(a)*16:0)-drop*19
        const length=(.47+.55*Math.min(1,Math.abs(x)/32))*(1-.18*drop)
        stamp(c,blade,steel?[ink,'#b8d6fa',ivory]:p,x,y,x*.005,.85,length)
        if(i%2)stamp(c,spark,[gold,ivory],x+2,y-11,k,.62)
      }
    }else if(kind==='seal'||kind==='blink'){
      if(kind==='seal')seal(c,p,foot,3,39+grow*27,turn*.12)
      else ring(c,0,8,37*(1-k),52,0,turn,5.5,p[1],3)
      for(let i=0;i<6;i++){
        const a=i*tau/6+turn*.12
        stamp(c,quill,p,r*.77*cos(a),foot+8*sin(a),Math.PI/2,.34+.61*Math.abs(cos(a)),.98)
        if(kind==='seal'&&!(i%2))stamp(c,knife,p,r*cos(a),6+r*.48*sin(a),a+Math.PI,.66)
      }
    }else if(kind==='immune'){
      for(let i=0;i<3;i++){
        const a=i*tau/3+k*2
        ring(c,0,0,r*1.3,r*.7,-.63,a,1.47,p[1],2.6*(1-k))
        stamp(c,quill,[p[1],ivory],r*cos(a),r*.82*sin(a),a+.58,.31,.53)
      }
    }else if(kind==='shield'||kind==='bell'||kind==='ward'){
      if(kind==='ward'){c.translate(-dir*.52*foot,4);c.scale(.57,1)}
      guard(c,p,k,grow,turn,kind)
    }else if(kind==='heal'){
      for(let i=0;i<6;i++){
        const a=i*2.4+turn*.4
        stamp(c,cross,[p[0],p[1]],38*cos(a),29-80*k+18*sin(i),0,.46+pulse*.37)
      }
    }else if(kind==='clone'||kind==='charge'||kind==='aura'){
      for(let i=0;i<4;i++){
        const offset=kind==='clone'?(i%2?1:-1)*grow*37:0
        ring(c,offset,foot-9-i*13-k*29,43-17*k,13+12*(i%2),turn*.07,turn+i,4.6,i>1?p[1]:p[2],3-k)
      }
    }else{
      stamp(c,slash,p,0,1,-dir*.65,dir*(.66+grow*.43),1.-k)
      stamp(c,spark,[p[1],ivory],0,0,.62,1.6*(1-k))
    }
  }

  // 小碎片依次抛起、下落，木遁与治疗改为花瓣。终结沿入射方向拉出稀疏的破墨。
  function splinters(c,e,p,k,seed,foot,dir,aid){
    // 整批细屑合并描边，七目标时也无需逐片切换色板。
    const strong=e.finisher||e.heavy||e.kind==='vortex'||e.kind==='comet'||e.kind==='pinwheel',petal=e.kind==='bloom'||e.kind==='heal'
    const count=e.primary===false?8:strong?20:14
    c.beginPath()
    for(let i=0;i<count;i++){
      const a=i*2.4+seed,z=noise(i+seed),t=clamp(k*(1+z*.41))
      if(t>=1)continue
      const d=(1-.8*(1-t)**2)*(58+z*43)*(strong?1.18:1)
      const x=aid?41*cos(a):cos(a)*d+dir*13*t
      const y=aid?foot-97*t+13*sin(a):foot-(1-t)*(37+182*t*z)*(e.form==='crush'?.53:1)+d*.25*sin(a)
      if(petal)stamp(c,leaf,petals,x,y,a+7*t,.17*(1-t),.19)
      else if(strong&&!aid&&i%4===0)stamp(c,chip,['#273148','#9f8b81'],x,y,a+8*t,.8-t*.6)
      else{
        const vx=aid?0:cos(a),vy=aid?-1:sin(a),length=(7+z*13)*(1-.48*t),w=(1-t)*1.13
        c.moveTo(x,y)
        c.lineTo(x-length*vx-w*vy,y-length*vy+w*vx)
        c.lineTo(x-length*vx+w*vy,y-length*vy-w*vx)
        c.closePath()
      }
    }
    if(!petal){
      c.fillStyle=p[1];c.strokeStyle=ivory;c.lineWidth=.44
      c.fill();c.stroke()
    }
    if(e.finisher&&!aid){
      c.globalAlpha*=1-smooth((k-.21)/.44)
      for(let i=-1;i<=1;i+=2){
        stamp(c,slash,[ink,p[1],ivory],i*89,-i*dir*26,-dir*.32,i*1.12,.96)
        stamp(c,quill,[ink,p[1],ivory],i*186,-i*dir*52,-dir*.28,i*1.26,.79)
      }
    }
  }

  return function paintImpact(c,e){
    const {a,b,h,t,hit,kind}=e,age=t-hit,life=e.finisher ? .84:e.heavy ? .76 : .62
    const fly=clamp(1+age/.168),dx=b[0]-a[0],dy=b[1]-a[1],dir=e.dir||e.rushDir||(dx<0?-1:1)
    // 蒙皮发力点与灯光共用坐标。无骨骼数据时才按原画的弧线发射。
    const near=e.rush&&age<0,step=near&&!e.hand?smooth((age+.21)/.183):0
    const free=near?smooth(1+age/.065):fly
    const k=free+(1-free)*step*.76
    const hand=near?dir*Math.min(h*.32*step*.76,Math.abs(dx)*(1-.76*step))*(1-free):0
    const lift=(dx||dy)?(near ? .1:kind==='seal' ? .44 : e.missile==='shuttle' ? .04 : .24)*h:0,jump=lift*sin(Math.PI*k)
    const contact=e.rush&&e.hand&&!e.glow&&['strike','crush','drawcut'].includes(e.form)
    const point=contact?e.hand:age>=0?b:e.hand?[e.hand[0]+(b[0]-e.hand[0])*free,e.hand[1]+(b[1]-e.hand[1])*free-(near?0:jump)]:[a[0]+dx*k+hand,a[1]+dy*k-jump]
    if(e.name==='仙法·树界降诞'&&age<0)point[1]+=h*.41*smooth(fly*4)*(1-smooth((fly-.84)/.16))
    if(t<0||age>=life||e.primary===false&&age<0&&(fly===0||e.form==='storm'||e.form==='palms'))return {point,intensity:0}
    const progress=clamp(age/life),load=e.primary===false?1:smooth(t/.19)
    const intensity=age<0?load:1-smooth(progress*1.51)
    const scale=Math.max(.75,Math.min(1.29,h/109))*(e.finisher?1.14:e.heavy?1.06:1)
    const family=age<0&&e.flight||kind,hue=age<0&&e.glow||e.color||signatures[family]||gold,aid=assist.has(kind)
    const paint=[depth[family]||ink,hue,family==='ember'?gold:family==='vortex'||family==='spark'||family==='pinwheel'?ice:ivory]
    const foot=(h*.44+(contact?b[1]-point[1]:0))/scale
    c.save();c.translate(...point);c.scale(scale,scale)
    if(age<0){
      c.save()
      c.globalAlpha*=load
      const tail=Math.max(0,k-.42)
      launch(c,e,paint,load,fly,(dx*(k-tail)+hand)/scale,(dy*(k-tail)-jump+lift*sin(tail*Math.PI))/scale,dir)
      c.restore()
      invoke(c,e,age,fly,dir,point,scale,foot)
    }else{
      let seed=0
      for(const ch of e.name||kind||'')seed=(seed*33+ch.charCodeAt(0))%997
      // 同一招的多个落点错开旋角，重放仍得到相同轨迹。
      seed=(seed/997+Math.abs((e.target||0)*.618))%1
      const grow=1-(1-progress)**3
      const rise=smooth(progress/.22)*(1-smooth((progress-.28)/.68))
      c.globalAlpha*=(1-smooth((progress-.22)/.78))*(e.primary===false ? .84:1)
      const r=(aid?53:kind==='vortex'?103:83)*(kind==='charge'?1-grow:.08+grow)
      for(let i=0;i<3;i++)ring(c,0,foot,r,r*.28,0,i*tau/3+progress*3,1.98,i?paint[1]:ivory,1+4*(1-grow))
      glow(c,71,hue,(aid ? .30 : e.primary===false ? .28 : .48)*(1-grow))
      invoke(c,e,age,fly,dir,point,scale,foot)
      c.save();burst(c,e,paint,progress,grow,rise,seed,foot,dir);c.restore()
      splinters(c,e,paint,progress,seed,foot,dir,aid)
    }
    c.restore()
    return {point,intensity}
  }
})()
