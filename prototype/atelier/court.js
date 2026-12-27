'use strict'
;(()=>{
// Projected feet from BattleCourt.SEATS, fixed at the approved 960×540 framing.
const seats=[
 [],[[.5,.68,170]],
 [[.276,.655,172],[.731,.637,166]],
 [[.314,.694,150],[.52,.49,125],[.806,.683,143]],
 [[.337,.694,150],[.157,.481,121],[.642,.472,125],[.843,.683,143]],
 [[.335,.694,136],[.159,.479,117],[.5,.432,111],[.841,.47,117],[.665,.694,133]],
 [[.340,.704,116],[.160,.583,115],[.338,.367,100],[.662,.367,100],[.840,.583,115],[.660,.704,116]],
 [[.5,.704,118],[.192,.694,105],[.16,.37,94],[.39,.367,94],[.61,.367,94],[.84,.37,94],[.808,.694,105]],
 [[.38,.7,109],[.16,.694,96],[.16,.37,94],[.39,.367,94],[.61,.367,94],[.84,.37,94],[.84,.694,96],[.62,.7,109]]]
const forgeCast=['caster','big_herta','sasuke','oberon','minato','emiya','shisui_new','mightgai']
const {icon,actor}=K
K.seats=seats
K.battle=function(s,opts={}){
  const forge=s.id==='D14'
  const team=opts.team|| (forge&&s.fight&&K.forgeTeam?.(s)) || (forge?forgeCast:K.party(s)).map((id,i)=>{
    const p=forge&&K.targets.find(t=>t.id===id)
    return {id,name:CAST[id].name,hp:p?.hp||CAST[id].hp,max:CAST[id].hp,qi:forge?[5,2,1,3,3,0,2,4][i]:0}
  })
  const n=team.length, sky=opts.sky||(s.mode==='tower'?(s.boss2?'eclipse':'spire'):s.sky||'day')
  const mode=opts.mode||(s.mode==='tower'?'慈悲尖塔':s.mode==='net'?(s.kind==='2v2'?'联机 2 对 2':'联机混战'):'经典对战')
  const phase=opts.phase||(forge?'圣剑锻造':n>=5?'手心手背 · 请选择':'选择手势')
  return `<div class="yard" style="background-image:url('art/${sky}${s.viewAlt?'1':''}.webp')">
  <div class="y-round"><strong>第 <em>${String(s.round||(forge?7:1)).padStart(2,'0')}</em> 回合</strong><small>${mode}　${team.filter(p=>p.hp>0).length} 人存活</small></div>
  <div class="y-phase"><strong>${phase}</strong>${opts.time===false?'':`<span>${icon('clock',16)} ${opts.time||s.seconds}</span>`}</div>
  <div class="y-tools">${opts.tools||`<button data-do="speed">1×</button><button aria-label="战报" data-do="B08">${icon('book')}</button><button aria-label="对战菜单" data-do="B09">${icon('menu')}</button>`}</div>
  ${team.map((p,i)=>{
    const [x,y,w]=seats[n][i], self=p.self??i===0, side=p.side|| (self?'我':''),height=Math.round(w*.86)
    const duplicate=team.some(q=>q!==p&&q.name===p.name)
    const badge=duplicate?((self?'我':'')+((p.seat??i)+1)+'席'):side
    const foot=forge?(n===8?(i===0||i===7?345:i===1||i===6?338:i===2||i===5?203:196):y*480):y*540
    return `<div class="y-unit ${self?'me':''} ${p.css||''}" data-seat="${i}" style="left:${x*960}px;top:${foot}px;--size:${height}px;--dir:${x<=.5?1:-1}">
      <button class="y-fig" data-do="${p.action||'unit:'+i}" aria-label="${p.name}">${actor(p.id,height,p.pose||0)}</button>
      ${K.mofengTag(p,i,self,badge,n)}
      ${p.extra||''}</div>`
  }).join('')}
  ${opts.extra||''}</div>`
}
})()
