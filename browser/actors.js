// 读取 Godot 构建时输出的骨骼姿势、关节权重和原画对齐数据，界面仍使用原有输入节点。
'use strict'
class CourtActors {
  constructor(gl,compile,meta,data,mesh) {
    this.gl=gl
    this.info=meta
    this.samples=new Int16Array(data)
    this.state=new Map()
    this.program=compile(gl,`#version 300 es
precision highp float;
layout(location=0) in vec2 uv;
layout(location=1) in vec4 bones;
layout(location=2) in vec4 weights;
uniform vec4 joints[64], seat, adjust, blade, layoutInfo;
out vec3 uvPass;
void main(){
  vec2 rest=vec2(uv.x-.5,.5-uv.y), v=vec2(0.);
  if(blade.w>0.){
    float c=cos(blade.z),s=sin(blade.z);
    v=blade.xy+mat2(c,-s,s,c)*vec2(rest.x*layoutInfo.x,layoutInfo.y-uv.y)*blade.w;
    if(gl_InstanceID==2)v=blade.xy+vec2(s,c)*layoutInfo.y*blade.w+rest*vec2(.136,.049);
  }else{
    for(int j=0;j<4;j++){
      vec4 a=joints[int(bones[j])];
      v+=weights[j]*(mat2(a.x,a.y,-a.y,a.x)*rest+a.zw);
    }
  }
  v+=vec2(adjust.x,.5-adjust.y);
  v.x*=adjust.z;
  if(gl_InstanceID==0) v=vec2(v.x+v.y*adjust.w,-v.y*.23);
  vec2 p=seat.xy+vec2(v.x,-v.y)*seat.z;
  gl_Position=vec4(2.*p.x/seat.w-1.,1.-p.y/270.,0.,1.);
  uvPass=vec3(uv,float(gl_InstanceID));
}`,`#version 300 es
precision highp float;
in vec3 uvPass;
uniform sampler2D sheet;
uniform vec4 cell, light, blade, layoutInfo;
out vec4 color;
void main(){
  vec2 tex=uvPass.xy;
  if(uvPass.z>1.5){
    float r=2.*distance(tex,vec2(.5));
    color=vec4(mix(vec3(.13,.71,.58),vec3(.014,.023,.064),smoothstep(.04,.32,r)),light.x*.86*(1.-smoothstep(.14,1.,r)));
    return;
  }
  if(blade.w>0.&&abs(tex.y-layoutInfo.y)<.035)discard;
  vec2 uv=cell.xy+mix(vec2(.005),vec2(.995),tex)*cell.zw;
  vec4 ink=texture(sheet,uv);
  if(light.w!=0.){
    vec2 eye=clamp(uv-vec2(light.w*cell.z,0.),cell.xy+.005*cell.zw,cell.xy+.995*cell.zw);
    vec4 head=texture(sheet,eye);
    vec4 body=texture(sheet,uv-vec2(cell.x,0.));
    float seam=smoothstep(layoutInfo.z-.025,layoutInfo.z+.025,tex.y);
    if(layoutInfo.w>0.)seam=max(seam,1.-smoothstep(.14,.21,tex.y));
    ink=mix(head,body,seam);
  }
  if(ink.a<.04)discard;
  color=uvPass.z<.5? vec4(.025,.057,.145,ink.a*light.x*.24):vec4(mix(ink.rgb*light.y,vec3(1.),light.z),ink.a*light.x);
}`)
    this.u=Object.fromEntries('joints adjust seat cell sheet light blade layoutInfo'.split(' ').map(k=>[k,gl.getUniformLocation(this.program,k)]))
    this.pose=new Float32Array(meta.bones*4)
    const index={data:new Uint32Array(data,meta.indices[0]*4,meta.indices[1])}
    this.meshes=meta.meshes.map(([start,count])=>mesh(new Float32Array(data,start*4,count),[2,4,4],index))
    gl.bindVertexArray(null)
  }
  load(id) {
    this.state.set(id,null)
    prepareArt(id).then(image=>{
      const gl=this.gl
      if(!image||gl.isContextLost())return
      const tex=gl.createTexture()
      gl.activeTexture(gl.TEXTURE5)
      gl.bindTexture(gl.TEXTURE_2D,tex)
      gl.texImage2D(gl.TEXTURE_2D,0,gl.RGBA,gl.RGBA,gl.UNSIGNED_BYTE,image)
      gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_WRAP_S,gl.CLAMP_TO_EDGE)
      gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_WRAP_T,gl.CLAMP_TO_EDGE)
      gl.generateMipmap(gl.TEXTURE_2D)
      this.state.set(id,tex)
    })
  }
  // 同 SkyActor._sample_time，时钟只影响姿势，最后 168 毫秒始终与弹道同步。
  static time(move,now){
    let t=(now-move.start)*move.speed
    // 逐段复用原出招轨。hitOffset 与命中事件共用，局部顿帧只留给末段。
    const elapsed=t-(move.contact||380)
    if(move.segments>1&&elapsed>0){
      let previous=0
      for(let i=1;i<move.segments;i++){
        const next=hitOffset(i,move.segments)
        if(elapsed<=next){
          const phase=(elapsed-previous)/(next-previous)
          const sweep=(a,b,u)=>{
            const p=Math.max(0,Math.min(1,u))
            return a+(b-a)*p*p*(3-2*p)
          }
          if(phase<.40)return sweep(380,164,(phase-.18)/.22)
          if(phase<.76)return sweep(164,144,(phase-.40)/.36)
          return sweep(144,380,(phase-.76)/.20)
        }
        previous=next
      }
      t-=previous
    }
    if(move.hold)t-=Math.min(move.hold,Math.max(0,t-(move.contact||(move.segments>1?380:0))))
    const extra=(move.contact||380)-380
    if(t<=0||!extra)return t
    if(extra<0&&t<212+extra)return t*212/(212+extra)
    if(extra>0&&t<145+extra){
      const phase=t/(145+extra)
      return 145*phase*(1+(phase-1)*.64*extra/(145+extra))
    }
    return t-extra
  }
  sample(node,now,skill=node.motion?.skill_name,victory=false){
    const id=node.dataset.sheet, move=node.motion, data=this.samples
    const clips=this.info.tracks[id]||this.info.clips
    let clip=move&&clips[move.name]
    let t=move?CourtActors.time(move,now):0
    this.contactDir=0
    // 低帧率下同一帧可能跨过命中和转身。先保留最近触点的刀势与朝向。
    if(move?.segments>1&&this.lastFrame<now&&clip&&t<=clip[2]){
      for(let i=move.segments-1;i>=0;i--){
        const at=move.start+((move.contact||380)+hitOffset(i,move.segments))/move.speed
        if(at>now+.00001)continue
        if(this.lastFrame+.00001<at){
          t=380
          this.contactDir=move.directions?.[i]||0
        }
        break
      }
    }
    if(!clip||t<0||t>clip[2]&&move.name!=='fall'){
      clip=clips.idle
      t=(now+720+Number(node.parentElement.dataset.id)*479)%clip[2]
    }
    const [offset,count]=clip
    let lo=0,hi=count
    while(lo<hi){
      const mid=(lo+hi+1)>>1
      if(data[offset+8*mid]<=t)lo=mid
      else hi=mid-1
    }
    const a=offset+8*lo, b=lo===count?a:a+8
    const action=this.info.actions[id]
    const active=action&&this.state.get(action.image)&&action.skills.includes(skill)
    const frame=data[a+2]
    this.cel=active?data[a+3]:-1
    // 跨原画时直接切换。相同原画内部才插值关节和掌心，避免手脚拉丝。
    const cut=frame!==data[b+2]||active&&this.cel!==data[b+3]
    const k=a===b||cut?0:(t-data[a])/(data[b]-data[a])
    const weapon=this.info.items?.[id]
    if(weapon){
      const key=clip===clips.idle?'idle':move.name
      const track=(victory&&weapon.tracks['victory_'+key])||(active&&weapon.tracks['action_'+key])||weapon.tracks[key]
      const at=lo*3
      const read=i=>k?(track[at+i]*(1-k)+track[at+i+3]*k)/4096:track[at+i]/4096
      this.gripX=read(0);this.gripY=read(1);this.angle=read(2)
      // 卸力时换回席位朝向，早于整段动画结束。
      if(id==='ruined_king'&&clip===clips.attack&&t>=590)this.contactDir=Number(node.parentElement.style?.getPropertyValue?.('--idle'))||1
    }
    let p=this.info.poses+(data[a+1]&65535)*4, q=this.info.poses+(data[b+1]&65535)*4
    const step=this.info.poseCount*4
    for(let i=0;i<this.pose.length;i+=4,p+=step,q+=step){
      for(let j=0;j<4;j++)this.pose[i+j]=(data[p+j]*(1-k)+data[q+j]*k)/32767
    }
    const hand=this.cel>=0?6:4
    this.palmX=(data[a+hand]*(1-k)+data[b+hand]*k)/32767
    this.palmY=(data[a+hand+1]*(1-k)+data[b+hand+1]*k)/32767
    return frame
  }
  palm(node,now){
    if(!node?.dataset.sheet)return null
    const frame=this.sample(node,now)
    const id=node.dataset.sheet,weapon=this.info.items?.[id]
    if(weapon&&id==='ruined_king'){
      const marks=this.cel>=0?this.info.actions[id].marks[this.cel]:null
      const dx=marks?marks[0]/627:this.info.x[id][frame]/444
      const pad=marks?marks[1]/627:this.info.pad[id][frame]/444
      const reach=this.itemHeight(id,pad)*weapon.emit
      return [this.gripX+dx+Math.sin(this.angle)*reach,this.gripY+.5-pad+Math.cos(this.angle)*reach]
    }
    return [this.palmX,this.palmY]
  }
  itemHeight(id,pad){
    const weapon=this.info.items[id],drop=-Math.cos(this.angle)
    return id==='ruined_king'&&drop>0?Math.min(weapon.height,(.66+this.gripY-pad)/(drop*weapon.pivot)):weapon.height
  }
  draw(canvas,width,night,slant,now,finish,[dx,dy,zoom]) {
    const gl=this.gl, u=this.u, m=this.info
    const area=canvas.getBoundingClientRect(), scale=width/area.width
    const units=[]
    for(const sprite of canvas.parentNode.querySelectorAll('#field [data-sheet]')){
      const id=sprite.dataset.sheet, owner=sprite.parentElement
      if(finish&&sprite!==finish.actor&&sprite!==finish.target)continue
      if(!this.state.has(id))this.load(id)
      const extra=m.actions[id]?.image
      if(extra&&!this.state.has(extra))this.load(extra)
      const victor=finish?.actor===sprite&&m.victors?.[id]
      if(victor&&!this.state.has(victor[0]))this.load(victor[0])
      const item=m.items?.[id]?.image
      if(item&&!this.state.has(item))this.load(item)
      const tex=this.state.get(id)
      if(!tex)continue
      const rect=sprite.getBoundingClientRect()
      const dir=finish?(sprite===finish.actor?finish.dir:-finish.dir):Number(sprite.style.getPropertyValue('--flip')||owner.style.getPropertyValue('--flip')||owner.style.getPropertyValue('--idle')||1)
      const away=finish&&sprite===finish.target?Math.max(0,Math.min(1,(finish.phase-.125)/.45)):0
      const widthPx=rect.width*scale
      const footX=((rect.left+rect.right)*.5-area.left)*scale-away*widthPx*.65*dir
      const footY=(rect.bottom-area.top)*scale-2-.18*widthPx*Math.sin(away*Math.PI)
      units.push({sprite,tex,id,dir,x:footX*zoom+dx,y:footY*zoom+dy,side:widthPx*zoom,alpha:(1-away)*Number(getComputedStyle(owner).opacity)})
    }
    units.sort((a,b)=>a.y-b.y)
    gl.useProgram(this.program)
    gl.disable(gl.DEPTH_TEST)
    gl.enable(gl.BLEND)
    gl.blendFunc(gl.SRC_ALPHA,gl.ONE_MINUS_SRC_ALPHA)
    gl.activeTexture(gl.TEXTURE5)
    gl.uniform1i(u.sheet,5)
    for(const {sprite,tex,id,dir,x,y,side,alpha} of units){
      sprite.classList.add('skinned')
      const winner=finish?.actor===sprite&&finish.phase>=.38&&m.victors?.[id]
      const pose=winner&&this.state.get(winner[0])
      const frame=this.sample(sprite,now,finish?.actor===sprite?finish.hit.name:sprite.motion?.skill_name,!!pose)
      const action=this.cel>=0?m.actions[id]:null
      const marks=pose?winner[4]:action?.marks[this.cel]
      const impact=['hit','wound'].includes(sprite.motion?.name)&&CourtActors.time(sprite.motion,now)<85
      gl.bindVertexArray(this.meshes[pose?m.groups[0]:action?action.groups[this.cel]:m.groups[frame]])
      gl.bindTexture(gl.TEXTURE_2D,pose||(action?this.state.get(action.image):tex))
      gl.uniform4fv(u.joints,this.pose)
      gl.uniform4f(u.seat,x,y,side,width)
      if(pose)gl.uniform4f(u.cell,winner[1]/1254,winner[2]/1254,winner[3]/1254,winner[3]/1254)
      else gl.uniform4fv(u.cell,action?action.cells[this.cel]:m.cells[id][frame])
      gl.uniform4f(u.adjust,marks?marks[0]/627:m.x[id][frame]/444,marks?marks[1]/627:m.pad[id][frame]/444,finish?dir:this.contactDir||dir,slant)
      gl.uniform4f(u.light,alpha,1-night*.21,impact?.32:0,!pose&&!action&&frame===2?(m.blink[id]||.0001)/444:0)
      const weapon=m.items?.[id]
      gl.uniform4f(u.layoutInfo,weapon?.aspect||0,weapon?.pivot||0,id==='warden'?.38:.42,+(id==='ruined_king'))
      // 两实例共享当前姿势。先绘制投影，再绘制同一席位的人物。
      gl.drawElementsInstanced(gl.TRIANGLES,m.indices[1],gl.UNSIGNED_INT,0,2)
      if(weapon&&this.state.get(weapon.image)){
        const pad=marks?marks[1]/627:m.pad[id][frame]/444
        const resting=id==='ruined_king'&&frame<=2&&this.angle<=-2.34&&!finish
        let tilt=this.angle,height=this.itemHeight(id,pad)
        if(resting){
          // 镜头前方的地面比足底靠下。按握点反解俯角，给底栏和屏幕边缘留白。
          const depth=Math.max(.03,Math.min(.293,(414-y)/side))
          const lift=.5+this.gripY-pad+depth
          const room=Math.max(.1,(dir>0?x:width-x)/side+this.gripX-.11)
          height=Math.min(weapon.height,Math.hypot(room,lift)/weapon.pivot)
          tilt=-Math.acos(-Math.min(1,lift/(weapon.pivot*height)))
        }
        gl.uniform4f(u.blade,this.gripX,this.gripY,tilt,height)
        gl.bindTexture(gl.TEXTURE_2D,this.state.get(weapon.image))
        gl.uniform4fv(u.cell,weapon.cell)
        gl.uniform4f(u.light,alpha,1-night*.1,0,0)
        gl.drawElementsInstanced(gl.TRIANGLES,m.indices[1],gl.UNSIGNED_INT,0,resting||pose&&id==='ruined_king'?3:2)
        gl.uniform4f(u.blade,0,0,0,0)
      }
    }
    gl.disable(gl.BLEND)
    gl.bindVertexArray(null)
    this.lastFrame=now
  }
}
