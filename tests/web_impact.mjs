// 纯 Node 检查浏览器演出的时间、方向、绘制预算与画布状态，不依赖 WebGL。
import {readFileSync} from 'node:fs'
import {runInNewContext} from 'node:vm'
import assert from 'node:assert/strict'

const sandbox={Path2D:class {constructor(d){this.d=d}}}
runInNewContext(readFileSync(new URL('../browser/impact.js',import.meta.url),'utf8'),sandbox)
const {paintImpact}=sandbox
const kinds='strike ember spark bloom phase nova flash vortex seal blink shield heal clone charge parry ward counter bell aura pressure comet pinwheel arsenal'.split(' ')
const sample={a:[325,310],b:[710,210],h:109,hit:.38,t:.52,color:'#ffd66d',kind:'strike',name:'技能'}

function render(event){
  const stack=[],trace=[]
  let commands=0
  const finite=(...args)=>{for(const v of args)assert(Number.isFinite(v));trace.push(...args)}
  const c={
    globalAlpha:.77,globalCompositeOperation:'source-over',
    save(){stack.push([this.globalAlpha,this.globalCompositeOperation])},
    restore(){[this.globalAlpha,this.globalCompositeOperation]=stack.pop()},
    translate:finite,rotate:finite,scale:finite,beginPath(){},closePath(){},lineTo:finite,moveTo:finite,arc:finite,
    ellipse(x,y,rx,ry,...args){assert(rx>=0&&ry>=0);finite(x,y,rx,ry,...args)},
    createRadialGradient(...args){finite(...args);return {addColorStop(){}}},
    createLinearGradient(...args){finite(...args);return {addColorStop(){}}},
    fill(art){assert(this.globalAlpha>=0&&this.globalAlpha<=1);commands++;trace.push(art?.d)},
    stroke(){assert(this.lineWidth>0);commands++},fillRect(...args){finite(...args);commands++}
  }
  const {point,intensity}=paintImpact(c,Object.freeze(event))
  assert.equal(stack.length,0)
  assert.equal(c.globalAlpha,.77)
  assert.equal(c.globalCompositeOperation,'source-over')
  assert(point.every(Number.isFinite)&&intensity>=0&&intensity<=1)
  return {point:Array.from(point),intensity,commands,trace}
}

for(const kind of kinds){
  const e={...sample,kind}
  assert.equal(render({...e,t:-.1}).commands,0)
  assert.equal(render({...e,t:.12,primary:false}).commands,0)
  assert.deepEqual(render({...e,t:.11}).point,e.a)
  for(const t of [.27,.36,.38,.52,.67,.83]){
    const frame=render({...e,t})
    assert(frame.commands>0&&frame.commands<130,kind)
    if(t>=e.hit)assert.deepEqual(frame.point,e.b)
  }
  assert.equal(render({...e,t:1}).commands,0)
  assert(render({...e,t:1.04,heavy:true}).commands>0)
  assert(render({...e,t:1.16,finisher:true}).commands>0)
  assert.equal(render({...e,t:1.23,finisher:true}).commands,0)
  assert.deepEqual(render(e),render(e))
}
const mirrored={...sample,a:[635,310],b:[250,210],rush:true}
for(const t of [.19,.31,.375,.38]){
  const [x,y]=render({...sample,t,rush:true}).point
  const [mx,my]=render({...mirrored,t}).point
  assert(Math.abs(x+mx-960)<.001&&Math.abs(y-my)<.001)
}
const shot=render({...sample,t:.31})
assert(shot.point[0]>sample.a[0]&&shot.point[0]<sample.b[0])
assert.deepEqual(render({...sample,t:0,hit:0,kind:'arsenal',b:sample.a}).point,sample.a)
assert(new Set(kinds.map(kind=>JSON.stringify(render({...sample,kind}).trace))).size>=kinds.length-1)
console.log('Web impact OK',kinds.length,'families, mirrored rush, contact, recovery, canvas state')
