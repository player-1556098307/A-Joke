'use strict'
;(()=>{
const stage=document.querySelector('#stage')
const items=()=>[...stage.querySelectorAll('button:enabled,input:enabled,select:enabled,[tabindex="0"]')].filter(i=>!i.closest('[inert]')&&i.offsetWidth&&getComputedStyle(i).visibility!=='hidden')
function aim(dir){
 const available=items(),src=document.activeElement
 if(!available.includes(src))return available[0]?.focus()
 const sign=dir==='Left'||dir==='Up'?-1:1
 const horiz=dir==='Left'||dir==='Right'
 function center(i){let r=i.getBoundingClientRect();return [r.left+r.width*.5,r.top+r.height*.5]}
 const [x,y]=center(src)
 let next,dist=Infinity
 for(let b of available){
   const [bx,by]=center(b),dx=bx-x,dy=by-y,along=sign*(horiz?dx:dy),cross=Math.abs(horiz?dy:dx)
   if(along<4)continue
   const d=along+cross*2+cross*cross/along
   if(d<dist){next=b;dist=d}
 }
 next?.focus()
}
function back(){
 const s=K.s,id=s.id
 if(s.modal){K.action('close');return}
 if(id==='D14'&&s.forge>=0)return K.action('forgeBack')
 const fallback={M09:'M02',N01:'M02',T01:'M02',C01:'M02',T06:'T01',R04:s.mode==='net'?'N01':'M02',T14:'M02',M03:'M02',M04:'M02',M05:'M02',M06:'M02',M07:'M02',M08:'M02'}
 if(modules.some(m=>m.back?.(s))){K.draw();return}
 if(fallback[id])K.action(fallback[id])
 else if(K.ui.play)window.review?.command('play')
}
function pad(code){
 if(document.querySelector('dialog[open]'))return
 if(code==='A'){
  const active=document.activeElement
  if(stage.contains(active))active.click()
  else items()[0]?.focus()
 }else if(code==='B')back()
 else aim(code)
}
K.pad=pad
// Give mouse users the same grab-and-scroll roster as touch users, with a drag threshold.
let drag,coast,blockClick=false
stage.addEventListener('pointerdown',ev=>{
  cancelAnimationFrame(coast)
  blockClick=false
  const el=ev.target.closest('.en-roster,.en-skills')
  if(!el||ev.button!==0||ev.pointerType!=='mouse')return
  const box=el.getBoundingClientRect()
  if(ev.clientX>box.right-10)return
  drag={el,y:ev.clientY,start:ev.clientY,t:performance.now(),speed:0,pid:ev.pointerId,ratio:el.offsetHeight/box.height}
})
stage.addEventListener('pointermove',ev=>{
  if(!drag||ev.pointerId!==drag.pid)return
  if(!blockClick&&Math.abs(ev.clientY-drag.start)*drag.ratio<8)return
  blockClick=true
  drag.el.setPointerCapture(ev.pointerId)
  const dy=(drag.y-ev.clientY)*drag.ratio
  const now=performance.now()
  drag.speed=Math.min(2,Math.max(-2,dy/Math.max(8,now-drag.t)))
  drag.t=now
  drag.el.scrollTop+=dy
  drag.y=ev.clientY
})
function endDrag(ev){
 const item=drag
 if(!item||ev.pointerId!==item.pid)return
 drag=null
 if(!blockClick||performance.now()-item.t>90)return
 function drift(){
   item.speed*=.84
   if(!item.el.isConnected||Math.abs(item.speed)<.04)return
   item.el.scrollTop+=item.speed*16
   coast=requestAnimationFrame(drift)
 }
 drift()
}
window.addEventListener('pointerup',endDrag)
window.addEventListener('pointercancel',endDrag)
stage.addEventListener('click',ev=>{if(blockClick&&ev.detail){ev.preventDefault();ev.stopImmediatePropagation();blockClick=false}},true)
let lastUsed
document.addEventListener('keydown',ev=>{
 if(document.querySelector('dialog[open]'))return
 let edit=ev.target.matches('input,textarea,select')
 if(ev.key==='Escape'){
  if(edit&&!K.s.modal)ev.target.blur()
  else back()
  ev.preventDefault();return
 }
 if(edit){
  if(ev.key==='Enter'){
    let f=ev.target.dataset.field
    const dest={code:'join',chat:'send',towerCode:'towerJoin'}[f]
    if(dest){ev.preventDefault();K.action(dest)}
  }
  return
 }
 if(ev.ctrlKey||ev.metaKey||ev.altKey)return
 if(modules.some(m=>m.key?.(K.s,ev.key))){ev.preventDefault();return}
 if(ev.key.startsWith('Arrow')){
   ev.preventDefault()
   if(!ev.repeat||performance.now()-lastUsed>105){aim(ev.key.slice(5));lastUsed=performance.now()}
 }
 if(ev.key==='Enter'&&ev.target===document.body){ev.preventDefault();pad('A')}
 if(ev.key==='Tab'&&stage.querySelector('[aria-modal="true"]')){
   const list=items(),i=list.indexOf(document.activeElement)
   if(i<0||(!ev.shiftKey&&i===list.length-1)||(ev.shiftKey&&i===0)){
     ev.preventDefault();list[ev.shiftKey?list.length-1:0]?.focus()
   }
 }
})
let watching=false
window.addEventListener('gamepadconnected',()=>{
 if(watching)return
 watching=true
 let last=''
 function poll(){
   const pads=Array.from(navigator.getGamepads()).filter(Boolean)
   const g=pads[0]
   if(!g){watching=false;return}
   const state=[0,1,12,13,14,15].findIndex(k=>g.buttons[k]?.pressed)
   const [x,y]=g.axes
   let key=['A','B','Up','Down','Left','Right'][state]||(Math.abs(x)>.6?(x<0?'Left':'Right'):Math.abs(y)>.6?(y<0?'Up':'Down'):'')
   if(key&&key!==last&&document.hasFocus())pad(key)
   last=key
   requestAnimationFrame(poll)
 }
 poll()
})
})()
