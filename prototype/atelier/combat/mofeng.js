'use strict'
;(()=>{
const {e}=K
const {catalog,sigils}=FieldProof
K.sealChoice=()=>K.sealView || SealResults.choices[0] || 'base'
const rules=[...catalog.items,{...catalog.singleShield,field:'holy',tone:'gold'}]
const original=[...new DOMParser().parseFromString(sigils,'image/svg+xml').documentElement.children]
const style=document.createElement('style')
style.textContent=Object.values(SealDesigns).map(d=>d.css).join('\n')
document.head.append(style)

K.mofengTag=(p,i,self,badge,n)=>{
 const width=n>=6?152:186,critical=p.hp<=p.max/4
 const side=self?' mine':badge==='友'?' ally':''
 return `<button class="y-tag mf-tag state${side}${critical?' critical':''}" data-do="${p.action||'unit:'+i}" aria-label="${e(badge+p.name)}，生命 ${p.hp}/${p.max}，${p.qi||0} 气${critical?'，危血':''}" style="--plate:${width}px">
   ${InkHealth.label(p.name,p.qi||0,badge,width)}
   <div class="life">${InkHealth.meter(p.hp,p.max,width)}</div></button>`
}
K.mofengItem=(text,index,statuses)=>{
 const [name,value='']=text.split(' '),[id,title]=statuses[name]||[-1,name]
 const rule=rules.find(r=>r.icon===(value==='全'?30:id))
 const field=rule?.field||name,label=value==='全'?rule.label:title
 const count=value==='全'?'':name==='翻倍'?'2':value
 const svg=name==='苦无'?'<i class="mf-kunai"></i>':!rule?e(name):K.sealChoice()==='base'?
   `<svg aria-hidden="true" viewBox="0 0 24 24">${original[rule.icon].innerHTML}</svg>`:SealArt[field]
 return {name,index,field,label,count,tone:catalog.colors[rule?.tone||'white'],priority:SealRules.priority(field),svg}
}
function darkStrip(u){
 const hidden=u.items.length-u.visible
 const buttons=u.items.slice(0,u.visible).map(({index,svg,count})=>
   `<button type="button" data-i="${index}" style="width:${count?20+count.length*7:23}px">${svg}${count?'<b>'+count+'</b>':''}</button>`)
 if(hidden)buttons.push(`<button type="button" data-i="more">+${hidden}</button>`)
 return `<div class="ribbon mf-strip" style="max-width:${u.maxWidth}px">${buttons.join('')}</div>`
}
K.mofengRail=(p,i,n,items)=>{
 const [x,y]=K.seats[n][i],side=x<=.5?'left':'right',tight=n===6&&y>.7
 const key=K.sealChoice()
 const gap=key==='a'?(n>=6?2:5):(y<.5||tight?32:43)
 const maxWidth=key==='a'?108:tight?86:Math.min(108,Math.floor(960*Math.min(x,1-x)-gap-3))
 const visible=key==='a'?SealRules.badgeSlots(items):tight&&items.length>3?2:Math.min(3,items.length)
 const u={name:p.name,me:p.self,danger:p.hp<=p.max/4,side,gap,plateWidth:n>=6?144:178,maxWidth,visible,items,night:K.s.sky==='night'||n<=2}
 const design=SealDesigns[key]||{render:darkStrip}
 if(key==='a'||key==='b')u.arranged=SealRules.arrange(u)
 const hidden=(design.order?.(u)||u.arranged||items).slice(u.visible)
 const s=K.s,active=s.modal==='cfBadge'&&s.fight.inspect===i?s.fight.badge:''
 const html=design.render(u).replace(/data-i="(more|\d+)"/g,(attr,key)=>{
   const more=key==='more',item=more?hidden[0]:items[key]
   const label=more?'另有 '+hidden.length+' 项状态，查看'+item.label:item.label+' '+item.count
   const pressed=more?hidden.some(h=>h.name===active):item.name===active
   return `${attr} data-do="cfBadge:${i}:${item.name}" aria-pressed="${pressed}" aria-label="${e(p.name+' · '+label.trim())}"`
 })
 return `<div class="cf-states mf-rail ${side}${key==='a'?' at-foot':''}" style="--gap:${gap}px">${html}</div>`
}
})()
