// The browser client and the review studio share the same battle drawer.
document.addEventListener('toggle',({target})=>{
  if(!target.open||!target.isConnected||!target.matches('.br-entry'))return
  const list=target.parentNode
  const diff=target.getBoundingClientRect().bottom-list.getBoundingClientRect().bottom
  if(diff>0)list.scrollTop+=Math.ceil(diff)
},true)
window.CombatReport = ({entries,team,filter,face,hand,escape:e,action})=>{
  const actor=(id,small=false,roster=team)=>{
    const p=roster.find(t=>t.id===id)
    if(!p)return ''
    return `<span class="br-who${filter===id?' br-selected':''}" title="${e(p.caption)}"><i class="br-face">${face(p)}<b>${p.id+1}</b></i>${small?'':'<strong>'+e(p.label)+'</strong>'}</span>`
  }
  const mark=i=>`<i aria-hidden="true" class="br-mark" style="background-position:${i%4*100/3}% ${i>=4?100:0}%"></i>`
  const chip=(id,label,html)=>`<button type="button" data-do="${action}:${id}" title="${e(label)}" aria-label="${e(label)}" aria-pressed="${id===filter}">${html}</button>`
  const filters=chip(-1,'全部角色','全部')+team.map(p=>chip(p.id,p.caption,actor(p.id,true))).join('')
  const list=[]
  let previous
  for(const [index,entry] of entries.entries()){
    const {text,round,source,target,kind='note',move,result,gestures=[],winners=[],extra,actors=team}=entry
    if(kind==='round')continue
    if(filter>=0&&filter!==source&&filter!==target&&!winners.includes(filter)&&!gestures.some(([id])=>id===filter))continue
    if(round&&round!==previous){
      list.push(`<div class="br-round"><b>第 ${e(round)} 回合</b></div>`)
      previous=round
    }
    if(kind==='note'){
      list.push(`<div class="br-note">${e(text)}</div>`)
      continue
    }
    const icon={hit:0,heal:1,charge:2,win:3,out:4,guard:5,buff:6}[kind]
    const involved=[...new Set([source,target,...winners,...gestures.map(g=>g[0])])].map(i=>actors.find(p=>p.id===i)).filter(Boolean)
    const tags=gestures.map(([id,g])=>`<span class="br-pick${winners.includes(id)?' br-won':''}">${id+1}${hand(g)}</span>`).join('')
    const vs=target!=null&&target!==source&&actors.some(t=>t.id===target)
    // A participant filter should describe that seat's throw, even when a different seat wins.
    const pick=gestures.find(([id])=>id===filter)?.[1]
    const lost=pick&&winners.length&&!winners.includes(filter)
    const units=pick?[filter]:winners.length?winners:[source]
    const side=units[0]==null&&gestures.length?gestures.length+' 人出拳':units.map(id=>actor(id,units.length>1,actors)).join('')
    const outcome=lost?(move==='黑白配'?'未晋级':'未胜出'):result
    const amount=outcome!=null?`<b class="br-value${lost?' br-miss':''}">${e(outcome)}</b>`:''
    list.push(`<details class="br-entry br-${kind}" data-entry="${index}">
      <summary class="br-row"><span class="br-side">${side}</span>
        <span class="br-move">${pick?hand(pick):mark(icon)}<span>${e(move)}</span>${vs?mark(7):''}</span>
        ${vs?actor(target,false,actors):''}${amount}</summary>
      <div class="br-detail">${tags?'<div class="br-picks">'+tags+'</div>':''}${e(text)}${extra?'<div>'+e(extra)+'</div>':''}
        <small>${involved.map(p=>'<span>'+e(p.caption)+'</span>').join(' ')}</small></div>
    </details>`)
  }
  return `<div class="br-filters" role="group" aria-label="按角色筛选">${filters}</div>
    <div class="br-list cf-scroll" tabindex="0">${list.join('')||'<div class="br-empty">暂无战斗记录</div>'}</div>`
}
