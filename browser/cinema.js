// 镜头只作用于渲染投影。结算消息先到达，才允许放大最后一次经过确认的命中。
'use strict'
class CourtCinema {
  constructor(canvas,ctx){
    this.canvas=canvas
    this.ctx=ctx
  }
  signature(name,label,info,color,speed) {
    if(!info||this.finish)return
    const [file,x,y,span]=info
    const cue={label,name,x,y,span,color,speed,start:performance.now()}
    this.portrait=cue
    prepareArt(file).then(img=>{cue.img=img})
  }
  begin(hit,name,callback) {
    const root=this.canvas.parentElement
    if(this.finish||!hit.from.isConnected||!hit.to.isConnected)return false
    this.portrait=null
    hit.finisher=true
    const actor=hit.from.querySelector('[data-sheet]'), target=hit.to.querySelector('[data-sheet]')
    this.finish={hit,name,actor,target,phase:-hit.hit,dir:hit.b[0]>=hit.a[0]?1:-1}
    root.classList.add('finish')
    const done=event=>{
      if(event){event.preventDefault();event.stopImmediatePropagation()}
      this.stop()
      callback()
    }
    const skip=ev=>{if(['Enter','Escape',' '].includes(ev.key))done(ev)}
    this.stop=()=>{
      root.classList.remove('finish')
      root.removeEventListener('click',done,true)
      window.removeEventListener('keydown',skip,true)
      clearTimeout(this.timer)
      this.finish=null
    }
    root.addEventListener('click',done,true)
    window.addEventListener('keydown',skip,true)
    this.timer=setTimeout(done,Math.max(0,hit.at-performance.now())+1430/hit.speed)
    return true
  }
  lens(w,now){
    const f=this.finish
    if(!f)return [0,0,1]
    const {hit,actor,target,dir}=f
    const phase=f.phase=(now-hit.at)*hit.speed*.001
    const smooth=t=>{t=Math.max(0,Math.min(1,t));return t*t*(3-2*t)}
    const approach=smooth((phase+.32)/.34)
    const victory=smooth((phase-.29)/.18)
    const ax=parseFloat(hit.from.style.left)*w/100,ay=parseFloat(hit.from.style.top)*5.4
    const h=parseFloat(hit.from.style.getPropertyValue('--w'))
    const bx=hit.b[0],by=hit.b[1]
    const destX=hit.rush?bx-dir*h*.75:ax
    const destY=hit.rush?by+hit.h*.44:ay
    if(phase>=0&&!f.contact){
      f.contact=true
      for(const [s,name] of [[actor,'finish'],[target,'fall']]){
        if(!s)continue
        s.motion={name,speed:hit.speed,start:hit.at}
        s.getAnimations().forEach(a=>a.cancel())
      }
    }
    if(f.contact&&actor)actor.style.translate='calc(-50% + '+(destX-ax)+'px) '+(destY-ay)+'px'
    const size=Math.max(hit.h,h)
    const impactZoom=Math.min(3.25,267/h,.93*w/(Math.abs(bx-destX)+size),431/(Math.abs(by-destY+h*.45)+size))
    const zoom=1+approach*(impactZoom-1)+(Math.min(3.45,318/h)-impactZoom)*victory
    const x=(bx+destX)*.5*(1-victory)+(destX+dir*.61*h)*victory
    const y=(by+destY-.45*h)*.5*(1-victory)+(destY-.5*h)*victory
    const shake=phase<0?0:Math.max(0,1-phase/.26)*Math.sin(phase*120)*5
    return [(w*.5-x*zoom)*approach+shake,(270-y*zoom)*approach,zoom]
  }
  draw(w,now) {
    const ctx=this.ctx
    const p=this.portrait
    if(p?.img){
      const t=(now-p.start)*p.speed/375
      const k=Math.max(0,Math.min(1,t*5,(1-t)*5))
      const count=document.querySelectorAll('#field .unit').length
      const h=73*k,y=count>4?194:count>2?316:275
      ctx.save()
      ctx.translate(w*.5,y);ctx.rotate(-.094)
      ctx.beginPath();ctx.rect(-w/2-45,-h,w+90,2*h);ctx.clip()
      const color=ctx.createLinearGradient(-320,0,260,0)
      color.addColorStop(0,p.color);color.addColorStop(1,'#061329')
      ctx.fillStyle=color;ctx.fillRect(-w,-90,w*2,180)
      for(let i=0;i<22;i++){
        ctx.fillStyle=i%2?'#12264694':'#ffefcd4a'
        ctx.fillRect(-w+i*36+t*120,-78+(53*i)%152,w*.86,i%4+1)
      }
      const side=p.img.width*p.span*(1.06-.18*t)
      ctx.drawImage(p.img,p.x*p.img.width-side*.5,p.y*p.img.height-77/560*side,side,154/560*side,-390,-77,560,154)
      ctx.textAlign='center';ctx.fillStyle='#fff7e0';ctx.strokeStyle='#071632';ctx.lineWidth=7
      ctx.font='900 38px "Songti SC",serif'
      ctx.strokeText(p.label,158,24,235);ctx.fillText(p.label,158,24,235)
      ctx.fillStyle='#ffde8f';ctx.fillRect(-w,-h,w*2,3);ctx.fillRect(-w,h-4,w*2,3)
      ctx.restore()
      if(t>=1)this.portrait=null
    }
    const f=this.finish
    if(!f)return
    const {dir,phase,hit}=f
    const burst=Math.max(0,1-Math.abs(phase-.06)/.18)
    const opacity=Math.min(1,Math.max(0,(phase-.32)*6))
    ctx.save()
    if(burst){
      ctx.translate(w/2,270)
      for(let i=0;i<94;i++){
        ctx.rotate(2*Math.PI/94)
        ctx.fillStyle=i%3?hit.color:'#fff3cf'
        ctx.globalAlpha=burst*(.24+.16*Math.cos(i*53))
        ctx.beginPath();ctx.moveTo(125+100*Math.sin(i*19)**2,0);ctx.lineTo(w,0);ctx.lineTo(w,6+40*Math.sin(i)**2);ctx.fill()
      }
      ctx.translate(-w/2,-270)
      ctx.globalAlpha=1
    }
    ctx.fillStyle='#080e23';ctx.fillRect(0,0,w,46);ctx.fillRect(0,494,w,46)
    ctx.fillStyle=hit.color;ctx.fillRect(0,45,w,2);ctx.fillRect(0,493,w,2)
    ctx.textAlign='right';ctx.fillStyle='#fff2ce';ctx.font='700 14px system-ui';ctx.fillText('轻触跳过',w-28,522)
    ctx.translate(w*(.5+dir*(.205+.11*(1-opacity))),263);ctx.rotate(-.082)
    ctx.globalAlpha=opacity
    ctx.fillStyle='#0a142cf5'
    for(let i=0;i<11;i++)ctx.fillRect(-216+32*Math.cos(i*5),-66+i*13,409+22*Math.sin(i*4),18)
    ctx.fillStyle=hit.color;ctx.fillRect(-176,-101,340,31)
    ctx.textAlign='center';ctx.fillStyle='#081327';ctx.font='900 18px system-ui';ctx.fillText(f.name,-6,-79,330)
    ctx.font='900 94px "Songti SC",serif'
    ctx.fillStyle=hit.color;ctx.fillText('终结一击',-4,45)
    ctx.fillStyle='#ffda74';ctx.fillText('终结',-94,42)
    ctx.fillStyle='#fff8e4';ctx.fillText('一击',94,42)
    ctx.fillStyle=hit.color;ctx.fillRect(-207,78,404,4)
    ctx.restore()
  }
}
