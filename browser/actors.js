// 读取 Godot 构建时输出的骨骼姿势、关节权重和原画对齐数据，界面仍使用原有输入节点。
'use strict'
class CourtActors {
  constructor(gl,compile,meta,data,mesh) {
    this.gl=gl
    this.info=meta
    this.samples=new Float32Array(data)
    this.state=new Map()
    this.program=compile(gl,`#version 300 es
precision highp float;
layout(location=0) in vec2 uv;
layout(location=1) in vec4 bones;
layout(location=2) in vec4 weights;
uniform vec4 joints[64], seat, adjust;
out vec3 uvPass;
void main(){
  vec2 rest=vec2(uv.x-.5,.5-uv.y), v=vec2(0.);
  for(int j=0;j<4;j++){
    vec4 a=joints[int(bones[j])];
    v+=weights[j]*(mat2(a.x,a.y,-a.y,a.x)*rest+a.zw);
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
uniform vec4 cell, light;
out vec4 color;
void main(){
  vec2 tex=uvPass.xy;
  vec2 uv=cell.xy+mix(vec2(.006),vec2(.994),tex)*cell.zw;
  vec4 ink=texture(sheet,uv);
  if(light.w!=0.){
    vec4 head=texture(sheet,uv-vec2(light.w*cell.z,0.));
    vec4 body=texture(sheet,uv-vec2(cell.x,0.));
    ink=mix(head,body,smoothstep(.395,.445,tex.y));
  }
  if(ink.a<.04)discard;
  color=uvPass.z<.5? vec4(.025,.057,.145,ink.a*light.x*.24):vec4(ink.rgb*light.y+light.z,ink.a*light.x);
}`)
    this.u=Object.fromEntries('joints adjust seat cell sheet light'.split(' ').map(k=>[k,gl.getUniformLocation(this.program,k)]))
    this.pose=new Float32Array(meta.bones*4)
    const index={data:new Uint32Array(data,meta.indices[0]*4,meta.indices[1])}
    this.meshes=meta.meshes.map(([start,count])=>mesh(this.samples.subarray(start,start+count),[2,4,4],index))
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
      gl.generateMipmap(gl.TEXTURE_2D)
      this.state.set(id,tex)
    })
  }
  sample(node,now){
    const {clips}=this.info, move=node.motion
    let clip=move&&clips[move.name]
    let t=move?(now-move.start)*move.speed:0
    if(!clip||t<0||t>clip[2]&&move.name!=='fall'){
      clip=clips.idle
      t=(now+Number(node.parentElement.dataset.id)*479)%clip[2]
    }
    const [offset,count,duration]=clip
    const n=Math.min(count,t*count/duration), i=Math.floor(n), k=n-i
    const stride=this.pose.length+1
    const a=offset+stride*i, b=i===count?a:a+stride
    for(let j=0;j<this.pose.length;j++){
      this.pose[j]=this.samples[a+1+j]*(1-k)+this.samples[b+1+j]*k
    }
    return this.samples[a]
  }
  draw(canvas,width,night,slant,now,finish,[dx,dy,zoom]) {
    const gl=this.gl, u=this.u, m=this.info
    const area=canvas.getBoundingClientRect(), scale=width/area.width
    const units=[]
    for(const sprite of canvas.parentNode.querySelectorAll('#field [data-sheet]')){
      const id=sprite.dataset.sheet, owner=sprite.parentElement
      if(finish&&sprite!==finish.actor&&sprite!==finish.target)continue
      if(!this.state.has(id))this.load(id)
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
      const frame=this.sample(sprite,now)
      const h=id==='edohashirama'?454/887:.5
      const row=frame>3?h:0
      const start=frame%4*.25-(id==='oberon'&&(frame===4||frame===5)?24/1774:0)
      const impact=sprite.motion?.name==='hit'&&(now-sprite.motion.start)*sprite.motion.speed<85
      gl.bindVertexArray(this.meshes[m.groups[frame]])
      gl.bindTexture(gl.TEXTURE_2D,tex)
      gl.uniform4fv(u.joints,this.pose)
      gl.uniform4f(u.seat,x,y,side,width)
      gl.uniform4f(u.cell,start,row,.25,row?1-h:h)
      gl.uniform4f(u.adjust,(m.x[id]?.[frame]||0)/444,(m.pad[id]?.[frame]??10)/444,dir,slant)
      gl.uniform4f(u.light,alpha,1-night*.21,impact?.32:0,frame===2?(m.blink[id]||.0001)/444:0)
      // 两实例共享当前姿势。先绘制投影，再绘制同一席位的人物。
      gl.drawElementsInstanced(gl.TRIANGLES,m.indices[1],gl.UNSIGNED_INT,0,2)
    }
    gl.disable(gl.BLEND)
    gl.bindVertexArray(null)
  }
}
