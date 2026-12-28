// node tests/web_actor_motion.mjs <browser_catalog 或 build_browser 的输出目录>
// 读取实际烘焙文件核对 WebGL 输入、时间和图集。此测试不测绘制速度。
import assert from 'node:assert/strict'
import {readFileSync,existsSync} from 'node:fs'
import {resolve} from 'node:path'
import {runInNewContext} from 'node:vm'

const root=resolve(process.argv[2]||'builds/A-Joke-Browser')
const catalog=JSON.parse(readFileSync(resolve(root,'catalog.json'),'utf8')), rig=catalog.rig
for(const name in catalog.elements){
  assert(catalog.contacts[name]>168&&catalog.tiers[name]>=1&&catalog.tiers[name]<=4,name)
}
assert.equal(catalog.tiers['地狱魔杀'],3)
assert.equal(catalog.tiers['神大罚'],4)
assert.deepEqual(catalog.itemCuts,{'回春':'spring','斩魂':'soul_slash'})
for(const id of ['zeus_phase1','zeus_phase2']){
  assert.equal(catalog.cuts[id],'cut-'+id)
  assert.deepEqual(catalog.icons[id]['神大罚'],['spire_skills',2,0,4,4])
}
assert.deepEqual(Object.keys(rig.victors).sort(),Object.keys(rig.tracks).sort())
assert.deepEqual(Object.keys(rig.actions).sort(),Object.keys(rig.tracks).sort())
assert.deepEqual(Object.keys(rig.items).sort(),['medic','ruined_king','sorcerer'])
if(existsSync(resolve(root,'index.html'))){
  for(const enemy of Object.values(catalog.enemies)){
    assert.equal(Boolean(enemy.portrait),existsSync(resolve(root,'face-'+enemy.id+'.webp')),enemy.sprite+' portrait fallback')
  }
  for(const image of new Set([...Object.values(rig.items).map(w=>w.image),...Object.values(rig.victors).map(v=>v[0]),'fx-techniques','spire_skills'])){
    assert(existsSync(resolve(root,image+'.webp')),image)
  }
}
assert.match(catalog.tints['麒麟'],/^#[\da-f]{6}$/i)
for(const [id,image] of Object.entries(catalog.cuts)){
  assert.equal(image,'cut-'+id)
  if(existsSync(resolve(root,'index.html')))assert(existsSync(resolve(root,image+'.webp')))
}
const file=readFileSync(resolve(root,'motion.bin'))
const data=file.buffer.slice(file.byteOffset,file.byteOffset+file.length)
const source=readFileSync(new URL('../browser/actors.js',import.meta.url),'utf8')
const chains={2:[0,118],3:[0,118,285],4:[0,118,222,389],6:[0,118,222,326,430,597]}
const CourtActors=runInNewContext(source+'\nCourtActors',{
  getComputedStyle:()=>({opacity:1}),hitOffset:(i,n)=>chains[n][i]
})
const uniforms={}
let group,texture
const gl={
  getUniformLocation:(_,name)=>name,bindVertexArray:mesh=>{if(mesh!=null)group=mesh},
  uniform4f:(name,...values)=>{uniforms[name]=values},uniform4fv:(name,values)=>{uniforms[name]=Array.from(values)},
  bindTexture:(_,value)=>{texture=value},useProgram(){},disable(){},enable(){},blendFunc(){},
  activeTexture(){},uniform1i(){},drawElementsInstanced(){}
}
const actors=new CourtActors(gl,()=>{},rig,data,(vertices,layout,indices)=>{
  const count=vertices.length/10
  assert.equal(count,Math.floor(count))
  assert(indices.data.every(i=>i<count))
  for(let i=0;i<vertices.length;i+=10){
    assert(vertices.subarray(i+2,i+6).every(v=>Number.isInteger(v)&&v>=0&&v<rig.bones))
    assert(Math.abs(vertices.subarray(i+6,i+10).reduce((a,b)=>a+b)-1)<.0001)
  }
  return group=(group??-1)+1
})
assert.equal(rig.poses+rig.poseCount*rig.bones*4,actors.samples.length)
for(let i=rig.poses;i<actors.samples.length;i+=4){
  assert(Math.abs(Math.hypot(actors.samples[i],actors.samples[i+1])/32767-1)<.0001,'rigid rotation')
}
const style={getPropertyValue:()=>''}
const node={dataset:{},parentElement:{style,dataset:{id:'1'}},style,classList:{add(){}},
  getBoundingClientRect:()=>({left:20,right:120,bottom:240,width:100})}
const canvas={getBoundingClientRect:()=>({width:960}),parentNode:{querySelectorAll:()=>[node]}}
let frames=0
const attacks=new Set()
for(const [id,clips] of Object.entries(rig.tracks)){
  node.dataset.sheet=id
  actors.state.set(id,id)
  if(rig.items[id])actors.state.set(rig.items[id].image,null)
  if(['warden','gargoyle','bloom','zeus_phase1','zeus_phase2'].includes(id)){
    for(const speed of [.5,1,3]){
      node.motion={name:'guard',start:0,speed}
      assert.equal(actors.sample(node,380/speed),3,id+' braces at the shield beat')
      assert.equal(actors.sample(node,556/speed),0,id+' releases the shield')
    }
  }
  for(const [name,[offset,count,duration]] of Object.entries(clips)){
    if(rig.items[id]){
      const grip=rig.items[id].tracks[name]
      assert.equal(grip.length,3*(count+1))
      assert(grip.every(v=>Number.isInteger(v)&&Math.abs(v)<32768))
      const active=rig.items[id].tracks['action_'+name]
      if(active){
        assert.equal(active.length,grip.length)
        assert(active.every(v=>Number.isInteger(v)&&Math.abs(v)<32768))
      }
      if(name==='idle'||name==='finish'){
        const victory=rig.items[id].tracks['victory_'+name]
        const angle=id==='ruined_king'?-2:-.04
        assert.equal(victory.length,grip.length)
        assert(victory.every((v,i)=>i%3!==2||v===Math.round(angle*4096)))
      }
    }
    let last=-1
    for(let k=0;k<=count;k++){
      const [ms,pose,frame,cel]=actors.samples.subarray(offset+8*k,offset+8*k+4)
      assert(ms>last&&(k>0||ms===0))
      assert((pose&65535)<rig.poseCount&&frame>=0&&frame<8&&cel>=-1&&cel<4)
      last=ms
      frames++
    }
    assert.equal(last,duration,name)
  }
  for(const speed of [.5,1,1.5,2,3]){
    for(const [name,skill_name] of [['attack','普攻'],['cast','飞雷神'],['rush','千鸟'],['ultimate','麒麟'],['ultimate_rush','夜凯']]){
      const contact=catalog.contacts[skill_name]
      const move=node.motion={name,skill_name,start:0,speed,contact,hold:60}
      const melee=name.endsWith('rush')||name==='attack'&&catalog.melee.includes(id)
      assert.equal(actors.sample(node,(contact-168)/speed),melee?4:5,id+' release')
      assert.equal(CourtActors.time(move,contact/speed),380)
      assert.equal(actors.sample(node,contact/speed),5,id+' impact')
      const pose=Array.from(actors.pose)
      if(name==='attack')attacks.add(pose.join(','))
      actors.sample(node,(contact+50)/speed)
      assert.deepEqual(Array.from(actors.pose),pose)
      assert.equal(actors.sample(node,(contact+clips[name][2]-380+60)/speed),0,id+' recover')
    }
  }
  const action=rig.actions[id]
  if(!action)continue
  const skill_name=action.skills[0],contact=catalog.contacts[skill_name]??380
  if(id==='ruined_king'){
    node.motion={name:'attack',skill_name,contact,speed:1,start:0}
    actors.state.set(action.image,action.image)
    assert.equal(clips.attack[2],680)
    for(const [t,cel] of [[71,0],[212,-1],[265,1],[380,-1],[532,-1],[550,2],[615,3],[680,-1]]){
      const now=(t<212?t*(contact-168)/212:t+contact-380)
      const frame=actors.sample(node,now)
      assert.equal(actors.cel,cel,'sword handover '+t)
      if(t===380||t===532)assert.equal(frame,5)
      if(cel>=0){
        const m=action.marks[cel]
        assert(Math.abs(actors.gripX-(m[2]/627-.5))<.06&&Math.abs(actors.gripY-(.5-m[3]/627))<.06,'hilt in palm')
      }
    }
    continue
  }
  node.motion={name:'rush',skill_name,contact,speed:1,start:0}
  actors.state.set(action.image,null)
  const draw=()=>actors.draw(canvas,960,.1,.4,contact,null,[0,0,1])
  draw()
  assert.equal(texture,id,'standard atlas until loaded')
  actors.state.set(action.image,action.image)
  draw()
  assert.equal(texture,action.image)
  assert.equal(group,action.groups[2])
  assert.deepEqual(uniforms.cell,action.cells[2])
  assert.equal(uniforms.adjust[1],action.marks[2][1]/627)
  assert(actors.palm(node,contact).every(x=>Number.isFinite(x)&&Math.abs(x)<1))
  if(existsSync(resolve(root,'index.html')))assert(existsSync(resolve(root,action.image+'.webp')))
  node.motion.skill_name=''
  draw()
  assert.equal(texture,id,'ordinary skills retain the base sheet')
  if(id==='shisui'||id==='shisui_new'){
    const skill_name=id==='shisui'?'宇智波流·日晕舞':'日影舞',contact=catalog.contacts[skill_name]
    for(const seq of Object.values(chains))for(const speed of [.5,1,1.5,2,3]){
      actors.lastFrame=undefined
      const move=node.motion={name:'cast',start:0,contact,hold:62,speed,skill_name,segments:seq.length}
      for(let i=0;i<seq.length;i++){
        if(i){
          const at=(contact+(seq[i-1]+seq[i])/2)/speed
          assert.equal(actors.sample(node,at),3,id+' draws back')
          assert.equal(actors.cel,1)
        }
        const at=(contact+seq[i])/speed
        assert(Math.abs(CourtActors.time(move,at)-380)<.00001)
        assert.equal(actors.sample(node,at),5,id+' strikes')
        assert.equal(actors.cel,2)
        actors.sample(node,Math.ceil(at*.06-1e-8)*1000/60)
        assert.equal(actors.cel,2,id+' first rendered contact')
      }
      const last=contact+seq.at(-1)
      assert.equal(CourtActors.time(move,(last+50)/speed),380)
      assert.equal(actors.sample(node,(last+62+clips.cast[2]-380)/speed),0,id+' recovers')
      assert.equal(actors.cel,-1)
    }
    const directions=[-1,1,-1,1]
    for(const hz of [30,37,45,59.94,60,73])for(const speed of [1,1.5,2,3]){
      actors.lastFrame=undefined
      node.motion={name:'cast',start:0,contact,hold:62,speed,skill_name,segments:4,directions}
      for(const [i,delta] of chains[4].entries()){
        const tick=1000/hz
        const at=Math.ceil((contact+delta)/(speed*tick)-1e-8)*tick
        actors.lastFrame=at-tick
        actors.draw(canvas,960,.1,.4,at,null,[0,0,1])
        assert.equal(actors.cel,2,`${id} ${hz}Hz ${speed}x strike ${i}`)
        assert.equal(uniforms.adjust[2],directions[i],'retain impact direction across a dropped frame')
      }
    }
  }
}
assert.equal(attacks.size,Object.keys(rig.x).length)
console.log('Web motion OK',attacks.size,'atlases,',Object.keys(rig.actions).length,'action sheets,',frames,'samples,',rig.poseCount,'poses')
